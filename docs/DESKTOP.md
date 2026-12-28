# Desktop controls and local release checks

## Controls and language

**Settings & controls → Remap controls** opens seven sections. Choose the player or context,
then a keyboard or gamepad cell. Press the replacement control. **Clear** frees a control before
a swap. The screen rejects a duplicate in the same context and names the conflicting action.
Esc or the on-screen cancel button aborts a capture. For pad capture, hold the indicated menu
cancel button to abort; a short press binds it. **Reset all controls** restores both players and
the shared shortcuts. Keyboard bindings use physical positions; prompts use the current layout.
Ctrl+Z is supported for Undo. Remapping uses digital buttons, not analog axes or arbitrary chords.

- Enter, keypad Enter, Esc, arrows and D-pad remain safe menu controls. Exit, select and cancel
  cannot be cleared. Esc also works as an emergency arena exit/pause. Left stick always drives.
- Local play keeps both keyboard lanes active. One pad belongs to P2. Two assigned pads can use
  the same button independently. Changing button assignments does not bind to a hardware ID.
  Shared arena and replay commands accept only assigned pads. A solo pad drives P1.
- **Display & language** changes between English and Español immediately. Choose a window size
  or native fullscreen, apply, then confirm within 12 seconds. Cancel or wait to revert.
  Window size is limited to the usable desktop. The UI targets a 1280×720 logical canvas.
- `user://free_settings.json` v4 keeps the previous switches and mix, adds `language`, `fullscreen`,
  `resolution` (e.g. `1280x720`) and `bindings` (action ID → `[key, button]`, `-1` means clear).
  The read limit is 16 KiB. Versions 1–3 load without writing. Invalid control maps reset as a
  unit; mix channels recover individually. Failed writes leave the last file in place and the new
  settings active for this session. No device IDs or translated text act as save keys.
- Add presentation templates to `core/spanish.gd` and call `L10n.t()` **before** formatting.
  Localize catalog fields when displaying them, not in the shared definitions. Team names,
  robot names, sponsor names and venue names remain identities. Existing debrief text is a
  snapshot of the language at settlement. `audio/ring_voice.gd` has both sets of generated
  calls. Optional Spanish takes use `user://audio/es_<cue>.wav` (see `audio/README.md`).

## Build all three archives locally

Use Python **3.10+**, a standard Godot **4.8.stable** editor (commit `6b1d9928d`) and the official
non-Mono **4.8.stable** template archive. The build does not download anything. For example,
on Linux, from the project root, with a disposable directory **outside** the checkout:

```sh
D=$(mktemp -d)
URL=https://github.com/godotengine/godot-builds/releases/download/4.8-stable
T=Godot_v4.8-stable_export_templates.tpz
E=Godot_v4.8-stable_linux.x86_64
(
  cd "$D" && curl -fSLO "$URL/SHA512-SUMS.txt" && curl -fSLO "$URL/$E.zip" &&
  curl -fSLO "$URL/$T" && grep -F -e " $E.zip" -e " $T" SHA512-SUMS.txt | sha512sum -c - &&
  unzip "$E.zip"
)
python3 -B tools/release.py --godot "$D/$E" --templates "$D/$T" --sandbox "$D/out"
(cd "$D/out" && sha256sum -c SHA256SUMS)
```

`--sandbox` is the strong Linux isolation check: it requires bubblewrap, enabled unprivileged
namespaces and a merged `/usr` with `/usr/lib64`. It mounts system libraries, `/bin/sh`, the unpacked
archive and a disposable home, **not** the editor, checkout, network or `/nix`. Omit it for a normal
native startup check on other systems. Use a clean test OS user on macOS or Windows. Pass the
actual editor binary (`Godot.app/Contents/MacOS/Godot` or the Windows console executable).
The same Python invocation works with a new absolute output directory. The build never changes
machine signing settings. Windows is unsigned. macOS uses Godot's built-in ad-hoc signature,
not a Developer ID signature or notarization. Do not bypass OS security policy for these tests.

The pinned Nix alternative is `nix develop -c python3 -B tools/release.py --templates "$D/$T" "$D/out"`.
Use `--sandbox` on a compatible Linux host. Ordinary `nix build` still makes a **store-dependent**
Linux executable. It now imports cleanly and launches that executable after export. `nix flake check -L`
runs the isolated Linux regression suite. Flake Git inputs see tracked files, whereas `tools/release.py`
reads working files, **including untracked sources**, from the game directories. No staging is needed.

1. The builder snapshots allowed sources twice and checks matching hashes. The checks copy contains
   tests; the release copy does not. Both start without an editor cache. Never add credentials to game
   source files. New file types/directories require explicit review of both allowlists.
2. Linux runs `tests/run.sh` with disposable XDG roots. Other systems run the same `tests/*.gd` scripts
   with a unique `RobChecks-<uuid>` application name for each suite; use a disposable login because
   these isolated profiles may remain in its Godot app-data directory. Tests use a fixed simulation rate.
3. The builder verifies the pinned TPZ SHA-512, uses only the matching release templates in a temporary
   copy of `export_presets.cfg`, exports and inspects each ZIP. The archives contain the executable,
   resource pack and Godot notices (plus bundle metadata and signature on macOS). PCK inspection checks
   the directory, extents, required assets, compiled scripts, shader, audio layout and translation.
4. All three archives, `SHA256SUMS` and `logs/` stay in the output folder. Only use output after a
   successful exit and a complete checksum manifest. This is a repeatable workflow, not a promise of
   byte-identical engine metadata/signatures across hosts. No upload, signing account or CI trigger.

## Native smoke and manual release gates

Copy the trusted archive to each target locally and compare its SHA-256 against `SHA256SUMS`.
`tools/packages.py` needs only Python, not Godot. Run `inspect` on any host; run `smoke` on the actual
matching OS. The native smoke unpacks into a temporary directory, boots the **release executable**
headlessly for 45 iterations, checks the engine log for errors, and verifies resource loads. It does
not simulate the interactive acceptance checks below. For example:

```sh
python3 -B tools/packages.py inspect /path/to/rob-fighting-*.zip
python3 -B tools/packages.py smoke /path/to/rob-fighting-linux.zip --sandbox
# On Windows: py -3 -B tools/packages.py smoke C:\path\rob-fighting-windows.zip
# On macOS: python3 -B tools/packages.py smoke /path/to/rob-fighting-macos.zip
```

On each clean OS **without an editor or Nix**, extract with a native archive tool. Linux x86-64:
`unzip` then `./rob-fighting` (keep the adjacent PCK). Windows x86-64: Extract All then launch
`rob-fighting.exe`. macOS on both Intel and Apple silicon: `ditto -x -k <archive> <folder>`, verify
`codesign --verify --deep --strict 'Rob Fighting.app'`, then open the app. Record security prompts
or distribution blocks as failures, not passes. Test an installed OpenGL compatibility driver.

- In a fresh profile, navigate by D-pad, rebind P1 and P2 independently, try a conflict, clear,
  cancel and reset. Rebind again. Change language and audio levels. Check 960×540, 1024×768,
  1280×720 and native fullscreen, confirmation timeout, focus, text clipping and monitor changes.
- Play Local versus with both keyboard lanes, keyboard + one pad and two actual pads. Disconnect,
  reconnect, try a third pad, finish and replay a bout. Confirm no unwanted second win or device swap.
  Check lesson, workshop, replay and pause prompts, text entry, and an official resume/forfeit.
- Register teams in all three slots, buy different kits, play a qualifier, exit and relaunch. Verify
  the team, standings, wear, settings and other slots. Repeat with disposable copies of old saves.
- Listen on headphones and speakers: left/right localization, speech in both languages, stalls,
  hits, breaks, landing, Quiet, Off, mix persistence and silence on pause/replay/exit. Generated calls
  are not field recordings. Record the audio device, driver and any clipping or latency.
- On a native GPU, import the source separately on a profiling machine. Run
  `godot --path . --resolution 1280x720 --script res://tests/benchmark.gd` and repeat with `-- --high`.
  Do **not** use headless or fixed FPS for display timing. Record OS, CPU, GPU/driver, resolution,
  V-Sync, venue, quality, hits, mean and p95 frame interval and draw calls. Repeat under stable load.
  Compare wide damaged and overturned robots in all venues with `tests/rendering.gd -- --capture`
  at fixed 60 FPS. Use fresh profiles; never point regression tests at player saves.
