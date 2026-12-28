#!/usr/bin/env python3
"""Local Godot 4.8 standalone build. No network, signing identity or editor setup."""
import argparse
import hashlib
import os
import shutil
import subprocess
import tempfile
import uuid
import zipfile
from pathlib import Path

from packages import BIN, ENGINE_ERROR, HOST, NOTICE, PACK, inspect, require, smoke

ROOT = Path(__file__).resolve().parents[1]
# https://github.com/godotengine/godot-builds/releases/download/4.8-stable/SHA512-SUMS.txt
TEMPLATE_SHA512 = ("1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed49"
                   "7fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307")
TEMPLATES = {"Linux": "linux_release.x86_64", "Windows": "windows_release_x86_64.exe",
             "macOS": "macos.zip"}
GAME_DIRS = ("audio", "career", "combat", "controllers", "core", "data", "free_mode", "robot", "workshop")
EXTENSIONS = (".gd", ".gd.uid", ".tscn", ".gdshader", ".gdshader.uid", ".svg", ".svg.import")


def checksum(path, algorithm="sha256"):
    digest = hashlib.new(algorithm)
    with path.open("rb") as file:
        for chunk in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def snapshot(dest, testing):
    # Include working-tree additions without staging. Never copy caches, credentials,
    # general config, local takes, exports, or the developer's editor settings.
    sources = [ROOT / "project.godot", ROOT / "default_bus_layout.tres", ROOT / "export_presets.cfg"]
    dirs = GAME_DIRS
    if testing:
        dirs += ("tests",)
        sources.extend([ROOT / "tests/run.sh", ROOT / "tools/notices.gd"])
    for folder in dirs:
        for file in (ROOT / folder).rglob("*"):
            if file.name.endswith(EXTENSIONS) and file.is_file():
                sources.append(file)
    manifest = []
    for source in sorted(sources):
        rel = source.relative_to(ROOT)
        require(source.resolve() == source and not any(p.startswith(".") for p in rel.parts),
                f"Not a plain project source: {rel}")
        copy = dest / rel
        copy.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, copy)
        manifest.append(f"{checksum(copy)}  {rel.as_posix()}\n")
    return "".join(manifest)


def configure(project, templates, scratch):
    require(checksum(templates, "sha512") == TEMPLATE_SHA512, "Wrong 4.8 template archive digest")
    cfg = project / "export_presets.cfg"
    presets = cfg.read_text(encoding="utf-8")
    with zipfile.ZipFile(templates) as archive:
        require(archive.read("templates/version.txt").strip() == b"4.8.stable", "Template version")
        for name in TEMPLATES.values():
            file = Path(archive.extract("templates/" + name, scratch))
            file.chmod(0o755)
            presets = presets.replace('custom_template/release=""',
                                      f'custom_template/release="{file.as_posix()}"', 1)
    cfg.write_text(presets, encoding="utf-8")


def archive_game(platform, output, product, notices):
    archive = output / f"rob-fighting-{platform.lower()}.zip"
    with zipfile.ZipFile(archive, "x") as zip_file:
        def add(name, data):
            # Stable outer ZIP timestamps and POSIX modes, also when built on Windows.
            info = zipfile.ZipInfo(name)
            info.create_system = 3
            info.external_attr = (0o100755 if name == BIN[platform] else 0o100644) << 16
            zip_file.writestr(info, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=6)

        add(NOTICE, notices.read_bytes())
        if platform == "macOS":
            with zipfile.ZipFile(product) as bundle:
                for name in sorted(bundle.namelist()):
                    add(name, bundle.read(name))
        else:
            for name in (BIN[platform], PACK[platform]):
                add(name, (product.parent / name).read_bytes())
    return archive


def build(editor, templates, output, sandbox):
    require(output != ROOT and ROOT not in output.parents and not output.exists(),
            "Use a NEW directory outside the checkout")
    version = subprocess.check_output([editor, "--version"], timeout=30, text=True).strip()
    require(version.startswith("4.8.stable.") and version.endswith(".6b1d9928d"), version)
    require(HOST in BIN, "Run on Linux, Windows or macOS")
    logs = output / "logs"
    logs.mkdir(parents=True)
    (logs / "engine.txt").write_text(version + "\n" + checksum(editor) + "\n")
    with tempfile.TemporaryDirectory(prefix="rob-release-", dir=output) as folder:
        temp = Path(folder)
        tests, project = temp / "checks", temp / "export"
        checked = snapshot(tests, True)
        shipped = snapshot(project, False)
        require(set(shipped.splitlines()) <= set(checked.splitlines()), "Sources changed during copy")
        (logs / "sources.sha256").write_text(shipped, encoding="utf-8")
        configure(project, templates, temp)
        env = dict(os.environ, HOME=folder, GODOT=str(editor), ROB_TEST_LOGS=str(logs),
                   XDG_CONFIG_HOME=str(temp / "config"),
                   XDG_CACHE_HOME=str(temp / "cache"))

        def run(name, cwd, *args):
            print(name, flush=True)
            env["XDG_DATA_HOME"] = str(temp / ("data-" + name))
            cmd = ["sh", "tests/run.sh"] if name == "regression" else [editor, "--headless", "--path", ".", *args]
            log = logs / (name + ".log")
            with log.open("wb") as file:
                result = subprocess.run(cmd, cwd=cwd, env=env, stdout=file, stderr=subprocess.STDOUT,
                                        timeout=1800 if name == "regression" else 300)
            text = log.read_text(encoding="utf-8", errors="replace")
            require(not result.returncode and not ENGINE_ERROR.search(text), f"{log}\n{text[-3000:]}")

        # The Linux runner sets a fresh data root for every suite. Other OSes
        # derive user:// from the application name instead of XDG_DATA_HOME.
        run("clean-import", tests, "--editor", "--quit")
        if HOST == "Linux":
            run("regression", tests)
        else:
            suites = sorted((tests / "tests").glob("*.gd"))
            config = tests / "project.godot"
            original = config.read_text(encoding="utf-8")
            require('config/name="Rob Fighting"' in original, "Test profile isolation failed")
            for suite in [None, *suites]:
                config.write_text(original.replace('config/name="Rob Fighting"',
                                  f'config/name="RobChecks-{uuid.uuid4()}"'), encoding="utf-8")
                if suite:
                    run(suite.stem, tests, "--fixed-fps", "60", "--script", f"res://tests/{suite.name}")
                else:
                    run("startup", tests, "--quit-after", "10")
        notices = temp / NOTICE
        run("notices", tests, "--script", "res://tools/notices.gd", "--", notices)
        run("export-import", project, "--editor", "--quit")
        hashes = []
        for target in TEMPLATES:
            work = temp / target
            work.mkdir()
            product = work / ("bundle.zip" if target == "macOS" else BIN[target])
            run("export-" + target, project, "--export-release", target, product)
            path = archive_game(target, output, product, notices)
            actual, entries = inspect(path)
            require(actual == target, "Unexpected platform")
            for script in project.glob("**/*.gd"):
                name = script.relative_to(project).as_posix() + "c"
                require(name in entries, f"Missing compiled script: {name}")
            (logs / (target + ".files")).write_text("\n".join(sorted(entries)) + "\n")
            if target != "macOS":
                require(checksum(product) == checksum(temp / "templates" / TEMPLATES[target]),
                        "Unexpected change to official release executable")
            hashes.append(f"{checksum(path)}  {path.name}\n")
            if target == HOST:
                smoke(path, sandbox, logs / "smoke.log")
            else:
                print(f"Native {target} launch still required", flush=True)
        (output / "SHA256SUMS").write_text("".join(hashes))
    print("Packages and logs:", output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot", help="4.8 editor binary on PATH or absolute path")
    parser.add_argument("--templates", type=Path, required=True, help="Official 4.8 TPZ (SHA-512 checked)")
    parser.add_argument("--sandbox", action="store_true", help="Run Linux smoke without /nix via bubblewrap")
    parser.add_argument("output", type=Path, help="New directory outside this checkout")
    args = parser.parse_args()
    engine = shutil.which(args.godot)
    require(engine, f"Cannot find {args.godot}")
    build(Path(engine).resolve(), args.templates.resolve(), args.output.resolve(), args.sandbox)
