# Rob Fighting

A PC robot combat game built with Godot 4.8 and typed GDScript. Run the team, build the robot,
then drive it into a 3D arena. The design goal: you should recognize a bad engineering decision
the moment a rival knocks the wheel off.

**Status:** Free Mode and the opening two career divisions are playable.
Follow the [roadmap](ROADMAP.md) and [test log](docs/WORKLOG.md) for verified progress.

## Play the prototype

Open `project.godot` in Godot 4.8 and press **F5**. With the command-line executable on your path:

```sh
godot --headless --editor --path . --quit
godot --path .
```

Use **Arrows / D-pad** to move, **Enter / A** to select, and **Esc / B** to go back.

- **Career** starts or resumes an autosaved team. Start with $925 and an antweight flipper plan.
- **Robot library** → **Open sandbox** to build, or **Practice now** to drive. All parts are available.
  Switch to **No cap** to try overweight designs. Overweight designs can only enter no-cap practice.
- **Exhibition** pits your choice of machines against three AI difficulty levels.
- **Local versus** lets two players pick builds independently. Try a single bout or race to two or three wins.
  Draws do not add wins. Each new round restores the robots.

Choose Foundry's open floor or weave between Breakwater's piers. Gold floor rams launch robots on contact
if hazards are enabled. In exhibition and local versus, you can adjust the clock and immobilization count.

### Your first season

1. Register a team. Check **Sponsors** before buying anything. Jack Works pays you for entering with a flipper.
2. Edit the plan in **Team HQ**. Testing is free. Buy missing parts in **Supply** before an official fight.
3. Open **Scout & fight**. Win the qualifier, play three league fixtures, then contest the playoff and title.
   Leaving an official bout before the verdict counts as a forfeit, including an interrupted entry on reload.
4. Check your receipt and repair estimate in **Debrief**. Use **Service** to repair parts. If funds run out,
   finish a **Loaner event** to earn $400 without risking your own hardware or league record.
5. Win the Wireworks Cup to unlock Beetleweight in **Hangar**. Each class keeps its own design and parts.
   The Rivet Series requires two carbon flanks, two power packs, and a powered weapon.

Career autosaves to `user://career.json` and `user://career.backup.json`. Free Mode has five separate
blueprint slots. Neither sandbox saves nor exhibition results spend career cash or wear down its parts.

### Workshop

Pick a starter from **New build**, or start with an empty deck.
Click a component, then a cell. Right-click to remove. Use **R** to rotate, **G** to change trigger group,
**Ctrl+Z** to undo, and **V** to change the view. Select a tool post or fork to fit a socket attachment.
Use **Save** and **Load** with the selected slot. **Test arena** runs the current valid draft without changing it.
Try **Split Shift**: hold group 1 to lower the fork and run both saws. Use group 2 for short bursts
from the flame jet. Saw triggers can be reassigned separately. Give spinners time to reach speed.

### Arena controls

| Action | P1 | P2 (local) | Gamepad |
| --- | --- | --- | --- |
| Drive and steer | WASD | Arrows | Left stick or D-pad |
| Tool group 1 | Space | Enter | A |
| Tool group 2 | E | K | X |
| Brake | F | M | B |

Use **V** for a steady camera. **Esc / Y** leaves a bout or continues from a result.
In practice only, **Tab / Back** toggles local play and **R / Start** restarts.
One gamepad in local play belongs to P2. Two gamepads control separate robots.

Drive close before firing the flipper. Use it again if you land upside down. A wedge works passively.
By default, an overturned robot has 10 seconds to recover. Three judges decide if time runs out.
Use **Left/Right** on the results screen to page through damaged parts and lost attachments.

## Tests

On Linux, run `tests/run.sh` for a headless import, startup check, and isolated gameplay suites.
Set `GODOT` to an absolute executable path if necessary. Use disposable save directories for persistence tests.
For a rendered run, use a fresh `XDG_DATA_HOME` and run
`godot --path . --fixed-fps 60 --script res://tests/practice.gd -- --capture`.

## How the game fits together

- A grid holds the chassis components. Typed sockets attach moving tools, including multiple saws on an arm.
- A saved blueprint describes placement, not ownership or damage. One validator and builder serve both modes and AI.
- One rigid body carries the chassis. Apply drive forces and weapon impacts at their physical locations.
  Directional damage can strip armor, disable a motor, or break an attached tool.
- Human and AI drivers issue the same commands. One elevated camera keeps both robots in view.
- A knockout ends the bout. At time, three judges vote individually and explain the majority verdict.
- The match returns a report. Only career management can settle that report against funds and inventory.

See [game design](docs/DESIGN.md) for concrete rules and [AGENTS.md](AGENTS.md) for development conventions.
Keep Git history linear on `main`. Integrate tested changes without merge commits.
