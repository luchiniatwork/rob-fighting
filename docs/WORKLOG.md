# Implementation and test log

Record integrated changes, checks, failures, fixes, and remaining gaps here. Keep task metadata and local
machine paths outside the repository. See the [roadmap](../ROADMAP.md) for acceptance criteria.

## Planning

- Confirmed 3D direct control, shared elevated camera, grid construction, sandbox, and local versus.
- Added socket-mounted tools, combined weapons, visible functional damage, and three individual judge votes.
- Verified the official Linux x86-64 Godot 4.8 binary and its published SHA-256. No gameplay tests yet.
- Integration policy: local commits on main. No remote, push, or pull request for this run.

## Phase 1 — Combat prototype

- Integrated the Foundry arena, flipper and wedge, live keyboard/pad controls, AI, local versus,
  camera, timer, movement count, decisions, and restart. Fixed a HUD label that rendered behind other UI.
- Reimported on main and launched the default scene. All 35 checks in `tests/combat.gd` passed at a fixed
  60 Hz, including a physical flip, recovery, simultaneous KO, full 180-second clock, and device isolation.
- Ran the rendered suite with `godot --path . --fixed-fps 60 --script res://tests/combat.gd -- --capture`.
  Xvfb and Mesa llvmpipe rendered six states; inspected the start, mid-flip, and decision screens.
  A V-Sync warning is expected on this software display. Gamepad events were simulated, not hardware-tested.
- The impact judge currently scores disabling hits. Phase 3 will use damage to individual parts.
- Independent QA played an AI knockout, tested the horn, and checked 4:3 and ultrawide rendering.
  Holding a direction across restart lost drive. Hotplug order could swap controller ownership on rematch.
  Disconnecting a pad could discard a queued keyboard flip. Reproduced all three before fixing them.
  Rematches now preserve devices and held inputs but discard old taps. Keyboard and pad taps are separate.
  Released the simulated stick between scenarios in the original test. Both suites now pass: 35 combat
  checks and 22 in `tests/combat_qa.gd`. Physical pad testing remains outstanding.
