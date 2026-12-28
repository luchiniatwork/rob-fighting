#!/usr/bin/env python3
"""Inspect and optionally launch a trusted Rob Fighting release archive, without an editor."""
import argparse
import hashlib
import os
import platform
import plistlib
import re
import stat
import struct
import subprocess
import tempfile
import zipfile
from pathlib import Path

APP = "Rob Fighting.app/Contents/"
MAC = APP + "MacOS/Rob Fighting"
BIN = {"Linux": "rob-fighting", "Windows": "rob-fighting.exe", "macOS": MAC}
PACK = {"Linux": "rob-fighting.pck", "Windows": "rob-fighting.pck",
        "macOS": APP + "Resources/Rob Fighting.pck"}
NOTICE = "Godot-LICENSES.txt"
HOST = {"Linux": "Linux", "Windows": "Windows", "Darwin": "macOS"}.get(platform.system())
ENGINE_ERROR = re.compile(r"ERROR:|^FAIL |SCRIPT ERROR|Leaked instance|ObjectDB instances leaked", re.M)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def inspect_pack(data):
    # Godot 4.8 PCK v4, unencrypted directory, offsets relative to file base.
    header = struct.unpack_from("<4s5IQQ", data)
    require(header[:6] == (b"GDPC", 4, 4, 8, 0, 2), f"Unexpected PCK: {header}")
    base, index = header[-2:]
    count, = struct.unpack_from("<I", data, index)
    cursor = index + 4
    entries = set()
    for _ in range(count):
        length, = struct.unpack_from("<I", data, cursor)
        cursor += 4
        name = data[cursor:cursor + length].rstrip(b"\0").decode()
        cursor += length
        offset, size, _, flags = struct.unpack_from("<QQ16sI", data, cursor)
        cursor += 36
        start = base + offset
        require(flags == 0 and 0 < size <= index - start, f"Invalid PCK extent: {name}")
        require(name not in entries and ".." not in name and re.fullmatch(
            r"project\.binary|default_bus_layout\.tres\.remap|"
            r"\.godot/(global_script_class_cache\.cfg|uid_cache\.bin|imported/[\w.-]+\.ctex|"
            r"exported/\d+/[\w.-]+\.(?:res|scn))|"
            r"(?:audio|career|combat|controllers|core|data(?:/parts)?|free_mode|robot|workshop)/"
            r"[a-z_0-9]+\.(?:gdc|gd\.remap|tscn\.remap|svg\.import|gdshader)", name),
            f"Unexpected PCK entry: {name}")
        entries.add(name)
    required = {"project.binary", "core/main_menu.tscn.remap", "default_bus_layout.tres.remap",
                "workshop/component.gdshader", "core/spanish.gdc", "core/l10n.gdc",
                "controllers/bindings.gdc", "core/control_desk.gdc", "audio/arena_audio.gdc"}
    require(required <= entries, f"Missing resources: {required - entries}")
    require(any(n.endswith("-default_bus_layout.res") for n in entries), "Missing audio buses")
    for venue in ("deck", "breakwater", "switchyard"):
        require(any("/" + venue + ".svg-" in n for n in entries), f"Missing {venue} texture")
    print(f"PCK: {count} checked resources; SHA-256 {hashlib.sha256(data).hexdigest()}")
    return entries


def inspect(path, destination=None):
    with zipfile.ZipFile(path) as archive:
        names = set(archive.namelist())
        targets = [t for t in BIN if BIN[t] in names]
        require(len(targets) == 1, "Expected one native executable")
        target = targets[0]
        expected = {BIN[target], PACK[target], NOTICE}
        if target == "macOS":
            expected.update(APP + n for n in ("Info.plist", "PkgInfo", "Resources/icon.icns",
                            "Resources/PrivacyInfo.xcprivacy", "_CodeSignature/CodeResources"))
        require(names == expected and len(archive.infolist()) == len(names), "Unexpected archive layout")
        for entry in archive.infolist():
            mode = entry.external_attr >> 16
            require(stat.S_ISREG(mode) and entry.file_size > 0, f"Invalid file: {entry.filename}")
            if entry.filename == BIN[target] and target != "Windows":
                require(mode & 0o111, "Missing executable mode")
        require(archive.testzip() is None, "ZIP CRC failure")
        exe = archive.read(BIN[target])
        if target == "Linux":
            require(exe[:5] == b"\x7fELF\x02" and exe[18:20] == b">\0", "Expected x86-64 ELF")
            require(b"/nix/store/" not in exe and b"/lib64/ld-linux-x86-64.so.2" in exe,
                    "Not an ordinary standalone Linux template")
        elif target == "Windows":
            offset, = struct.unpack_from("<I", exe, 0x3C)
            require(exe[:2] == b"MZ" and exe[offset:offset+6] == b"PE\0\0\x64\x86",
                    "Expected x86-64 PE")
        else:
            info = plistlib.loads(archive.read(APP + "Info.plist"))
            require(info["CFBundleIdentifier"] == "org.robfighting.game" and
                    info["CFBundleExecutable"] == "Rob Fighting", "Invalid app metadata")
            require(struct.unpack_from(">II", exe) == (0xCAFEBABE, 2), "Not a universal app")
            cpus = set()
            for pos in (8, 28):
                cpu, _, start, size, _ = struct.unpack_from(">5I", exe, pos)
                require(start + size <= len(exe) and struct.unpack_from("<II", exe, start) ==
                        (0xFEEDFACF, cpu), "Broken Mach-O slice")
                cpus.add(cpu)
            require(cpus == {0x1000007, 0x100000C}, "Expected x86-64 and arm64")
        print(f"{path}: {target}, {len(names)} files")
        entries = inspect_pack(archive.read(PACK[target]))
        if destination:
            for name in names:
                file = Path(archive.extract(name, destination))
                if name == BIN[target]:
                    file.chmod(0o755)
        return target, entries


def smoke(path, sandbox=False, log=None):
    with tempfile.TemporaryDirectory(prefix="rob-smoke-") as folder:
        work = Path(folder)
        game = work / "game"
        target, _ = inspect(path, game)
        require(target == HOST, f"Run this package on {target} for native smoke")
        args = ["--headless", "--verbose", "--quit-after", "45"]
        env = dict(os.environ, HOME=folder, XDG_DATA_HOME=str(work / "data"),
                   XDG_CONFIG_HOME=str(work / "config"), XDG_CACHE_HOME=str(work / "cache"))
        if sandbox:
            require(target == "Linux", "--sandbox needs merged-/usr Linux and bubblewrap")
            # Only runtime libraries and /bin/sh for Godot's XDG query. No editor,
            # checkout, /nix, user profile, network or toolchain executables.
            cmd = ["bwrap", "--unshare-all", "--die-with-parent", "--ro-bind", "/usr/lib", "/usr/lib",
                   "--ro-bind", "/usr/lib64", "/usr/lib64", "--symlink", "usr/lib", "/lib",
                   "--symlink", "usr/lib64", "/lib64", "--ro-bind", "/bin/sh", "/bin/sh",
                   "--dev", "/dev", "--proc", "/proc", "--tmpfs", "/session", "--ro-bind", str(game), "/app",
                   "--clearenv", "--setenv", "HOME", "/session", "--setenv", "XDG_DATA_HOME", "/session/data",
                   "--setenv", "PATH", "/bin", "--chdir", "/session", "--", "/app/rob-fighting", *args]
        else:
            cmd = [str(game / BIN[target]), *args, "--log-file", str(work / "game.log")]
        result = subprocess.run(cmd, cwd=work, env=env, capture_output=True, timeout=90)
        output = result.stdout + result.stderr
        if (work / "game.log").exists():
            output += (work / "game.log").read_bytes()
        if log:
            log.write_bytes(output)
        text = output.decode(errors="replace")
        require(not result.returncode and not ENGINE_ERROR.search(text), text)
        for resource in ("default_bus_layout.tres", "workshop/component.gdshader", "core/main_menu.tscn",
                         "combat/match.tscn", "workshop/workshop.tscn", "career/career.tscn"):
            require(f"Completed load for: 'res://{resource}'" in text, f"Load not confirmed: {resource}")
        print(f"PASS native {target} startup, 45 iterations" + (" (sandbox)" if sandbox else ""))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("operation", choices=("inspect", "smoke"))
    parser.add_argument("archive", type=Path, nargs="+")
    parser.add_argument("--sandbox", action="store_true")
    args = parser.parse_args()
    for archive in args.archive:
        if args.operation == "inspect":
            inspect(archive)
        else:
            smoke(archive, args.sandbox)
