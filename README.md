# Rob Fighting

A PC robot combat game built with Godot 4.8 and typed GDScript. Run the team, build the robot,
then drive it into a 3D arena. The design goal: you should recognize a bad engineering decision
the moment a rival knocks the wheel off.

**Status:** Free Mode and all six career divisions are playable, from Antweight to the Heavyweight World Championship.
Follow the [roadmap](ROADMAP.md) and [test log](docs/WORKLOG.md) for verified progress.

## Play

For standalone Linux, Windows and macOS archives, see the [desktop guide](docs/DESKTOP.md).
To play from source, open `project.godot` in Godot 4.8 and press **F5**. With Godot on your path:

```sh
godot --headless --editor --path . --quit
godot --path .
```

The controls below are defaults. Use **Arrows / D-pad** to move, **Enter / A** to select, and **Esc / B** to go back.
In **Settings & controls**, use **Remap controls** to change keys and buttons for each player.
**Display & language** selects English or Spanish, window size and fullscreen. Confirm a display change
within 12 seconds or the game restores the previous settings.

- **Pit school** teaches driving, lining up and flipping an idle target. It also explains builds and contracts.
  Use the keyboard, a controller, or the lesson's on-screen controls. **Advanced drills** covers pit pushes,
  crossing sliding gates and using each of the three jaw tools.
- **Settings & controls** saves camera, robot label, sound and arena graphics preferences across modes.
  Choose **Steady** for reduced motion. **Sound mix** adjusts effects, ambience, speech and music
  separately. **Quiet** reduces all four by 12 dB; **Off** mutes them. Both retain the saved mix.
  The game synthesizes audio locally. You can also [add your own recordings](audio/README.md).
  **Low** graphics is the default. **High** adds reflections, glow, more effects and larger crowds.
- **Career** starts or resumes an autosaved team. Start with $925 and an antweight flipper plan.
  Choose **Career slots** at registration or in Team HQ for up to three independent careers.
- **Robot library** → **Open sandbox** to build, or **Practice now** to drive. All parts are available.
  Switch to **No cap** to try overweight designs. Overweight designs can only enter no-cap practice.
- **Exhibition** pits your choice of machines against three AI difficulty levels.
- **Local versus** lets two players pick builds independently. Try a single bout or race to two or three wins.
  Draws do not add wins. Each new round restores the robots.

In Exhibition and Local versus, choose Foundry, Breakwater or Switchyard. **Track** adds pits at both
ends, sliding gates or both. A fall below the red lip is a knockout. **Hazards** independently controls
floor rams and side drums. Set the clock, count-out and objective:

- **Standard:** Win by knockout or a judges' decision.
- **First blood:** Deal the first damage to a rival. Neutral hazards do not count. A same-tick trade is a draw.
- **King:** Accumulate five seconds as the only mobile robot centered inside the dotted ring.

A knockout takes priority. If nobody wins by the horn, three judges decide. In Exhibition, choose Press,
Flank, Counter or Cycle. Watch for a gold warning when a rival recognizes repeated charges or attacks.

### Your first season

1. Register a team. Check **Sponsors** before buying anything. Jack Works pays you for entering with a flipper.
2. Edit the plan in **Team HQ**. Testing is free. Buy missing parts in **Supply** before an official fight.
3. Open **Scout & fight**. Win the qualifier, play three league fixtures, then contest the playoff and title.
   **Esc / Y** pauses an official bout. Resume or confirm a forfeit. Closing the game before the verdict
   forfeits the entry, including an interruption detected on reload.
4. Check your receipt and repair estimate in **Debrief**. Use **Service** to repair parts. If funds run out,
   finish a **Loaner event** to earn $400 without risking your own hardware or league record.
5. Win the Wireworks Cup to unlock Beetleweight in **Hangar**. Each class keeps its own design and parts.
   Use **New build** in the career workshop for class-specific plans.

| Division | Cap | Equipment beyond the standard build checks |
| --- | ---: | --- |
| Antweight | 150 g | None |
| Beetleweight | 1.5 kg | Two carbon flanks, two packs, powered weapon |
| Featherweight | 13.6 kg | Two Cleat drives, Pulse pack, powered weapon |
| Lightweight | 30 kg | Powered weapons on both triggers, two packs including a Pulse |
| Middleweight | 55 kg | Two Tug drives, Roll cage, powered weapon |
| Heavyweight | 110 kg | Two drives per side, two packs, powered weapon |

### Managing the team

- **Calendar** shows the standings and rival fixtures. Check **Scout & fight** for refitted machines.
  League seasons require a win and a top-three finish. In Ladder seasons, win two of three heats.
- **Sponsors:** Sign one technical and one publicity deal. Choose signing cash or higher target fees.
  Reputation opens national offers and **Invitation** events. An invitation uses an official date,
  including wear and contract progress, but does not change the cup standings.
- **Development:** Build a machine bay and research tooling to make parts for your plan. A press adds
  a second production run. Choose a machinist for cheaper parts or a mechanic for cheaper repairs.
  Research seals to reduce routine wear on upgraded parts. Loaner events remain available for recovery.

Slot 1 keeps `user://career.json` and `user://career.backup.json`. Slots 2 and 3 use separate files
with `_2` and `_3` after `career`. Older saves upgrade on the next transaction. Opening the slot list
does not settle an interrupted fight. Resuming that team forfeits its unfinished entry.
Free Mode has five separate blueprint slots and cannot spend career cash or wear down team parts.

### Workshop

Pick a starter from **New build**, or start with an empty deck.
Click a component, then a cell. Right-click to remove. Use **R** to rotate, **G** to change trigger group,
**Ctrl+Z** to undo, and **V** to change the view. Select a tool post or fork to fit a socket attachment.
In the sandbox, **Save** and **Load** use the selected slot. In Career, **Save plan** keeps the design
without buying parts. **Test arena** runs the current valid draft without changing it.

If an older design shows **Check fit**, open it in the workshop. Move or remove any tool that crosses
the path of a lifting blade, then save the repaired design. **No cap** does not bypass clearance checks.

On a controller, **LB** focuses the toolbar and **RB** returns to the deck. In Career, use **LB** then
**Right** for **New build** and **Right** again for **Test arena**. **Y** saves the plan in Career
or starts a test in the sandbox.

Try **Split Shift**: hold group 1 to lower the fork and run both saws. Use group 2 for short bursts
from the flame jet. Saw triggers can be reassigned separately. Give spinners time to reach speed.
**Deadfall** strikes overhead with a hammer. Hold **Freight Jack**'s trigger to raise the cradle and release to lower it.
Try **Anvil Kite** to crush, **Harbor Vise** to clamp or **Tow Spade** to pull a rival closer.
Fit these tools from **Jaws** to an outward-facing arm base on the edge. Hold to close and release to open.

- **Frame & drive (T):** Choose an outline, then set gearing and tyres for one drive or all drives.
  Crosses mark unavailable cells. Fit 4, 6 or 8 mm steel, carbon or ceramic flanks from **Armor** or **Panels**.
- **Paint (P):** Choose a colour or enter six RGB hex digits. Add a livery, decal and sponsor badge.
  Career limits badges to active sponsors. Finishes do not change performance.
- **Road test (D):** Compare steering, acceleration, thrust and power with your previous test. The robot turns,
  then reverses into the wall on a fresh charge with its tools idle. A tilde (~) means projected runtime.
  Wait for depletion to measure actual runtime. **R / Start** repeats. **Esc / Y** returns to the draft.

### Arena controls

| Action | P1 | P2 (local) | Gamepad |
| --- | --- | --- | --- |
| Drive and steer | WASD | Arrows | Left stick or D-pad |
| Tool group 1 | Space | Enter | A |
| Tool group 2 | E | K | X |
| Brake | F | M | B |

Use **V** to switch camera modes. **Esc / Y** exits free play, pauses an official bout, or continues from a result.
In practice, **Tab / Back** toggles local play. **R / Start** resets practice or a Pit school lesson.
One gamepad in local play belongs to P2. Two gamepads control separate robots.

Drive close before firing the flipper. Use it again if you land upside down. A wedge works passively.
By default, an overturned robot has 10 seconds to recover. Three judges decide if time runs out.
Use **Left/Right** on the results screen to page through damaged parts and lost attachments.

### Instant replay

On a bout result, **P / X** plays up to the last 18 seconds. **H / RB** opens a quarter-speed highlight.
Use **Space / A** to pause, play or repeat, **Left/Right** to skip a second, **P / X** to change speed,
**H / RB** for the next highlight and **Home / LB** for the full recording. **Esc / Y** returns to the
result. Replays are silent and expire on rematch or exit. Lessons and road tests do not record.

## Develop with Nix

With `nix-command` and `flakes` enabled, run these commands from the project root on
x86-64 or ARM64 Linux, or Apple silicon macOS. The shell provides Godot 4.8 from `flake.lock`.

```sh
nix develop
godot --headless --editor --path . --quit
godot --path .
```

On Linux, run `nix develop -c tests/run.sh` to test your working tree, or `nix flake check -L`
to test a clean copy of the Git-tracked files. To build and play the native Linux release:

```sh
nix build
./result/bin/rob-fighting
```

The build uses the matching Godot export template from Nix. No editor setup is required.
The result depends on the Nix store; it is not a standalone distribution.

## Tests

On Linux, run `tests/run.sh` for a headless import, startup check, and isolated gameplay suites.
Set `GODOT` to an absolute executable path if necessary. Use disposable save directories for persistence tests.
For a rendered run, use a fresh `XDG_DATA_HOME` and run
`godot --path . --fixed-fps 60 --script res://tests/practice.gd -- --capture`.

For a display benchmark, run `godot --path . --resolution 1280x720 --script res://tests/benchmark.gd`
without `--fixed-fps`. With `--headless --fixed-fps 60`, the same script measures simulation cost, not display FPS.

## How the game fits together

- A grid holds the chassis components. Typed sockets attach moving tools, including multiple saws on an arm.
- A saved blueprint describes placement, not ownership or damage. One validator and builder serve both modes and AI.
- One rigid body carries the chassis. Apply drive forces and weapon impacts at their physical locations.
  Directional damage can strip armor, disable a motor, or break an attached tool.
- Human and AI drivers issue the same commands. One elevated camera keeps both robots in view.
- A knockout ends the bout. At time, three judges vote individually and explain the majority verdict.
- The match returns a report. Only career management can settle that report against funds and inventory.

See [game design](docs/DESIGN.md) for design intent and possible extensions and [AGENTS.md](AGENTS.md) for development conventions.
Keep Git history linear on `main`. Integrate tested changes without merge commits.
