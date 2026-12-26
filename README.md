# Rob Fighting

A PC robot combat game built with Godot 4.8 and typed GDScript. Run the team, build the robot,
then drive it into a 3D arena. The design goal: you should recognize a bad engineering decision
the moment a rival knocks the wheel off.

**Status:** Planning baseline. The first playable milestone is the combat prototype.
Follow the [roadmap](ROADMAP.md) and [test log](docs/WORKLOG.md) for verified progress.

## Two ways to compete

- **Career:** Win sponsors, budget for parts, scout rivals, and fight from antweight to heavyweight.
  Repairs, contracts, and promotion turn the last bout into the next design problem.
- **Free Mode:** Experiment without spending career funds, face AI in exhibitions, or play local
  versus on a shared screen. Use two gamepads or a keyboard and a gamepad.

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
