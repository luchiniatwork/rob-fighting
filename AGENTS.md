# Rob Fighting contributor instructions

Read [README.md](README.md), [ROADMAP.md](ROADMAP.md), and the relevant sections of
[docs/DESIGN.md](docs/DESIGN.md) before editing. Check [docs/WORKLOG.md](docs/WORKLOG.md) for known failures.

## Ownership and Git

- Keep **linear Git history** on `main`. Do not create merge commits. Never force-push or rewrite published history.
- Work only in the assigned checkout. Inspect status and diffs first. Preserve other contributors' changes.
- In coordinated runs, the coordinator owns integration, staging, commits, and milestone records.
  Leave changes in the assigned worktree unless the coordinator explicitly requests a commit.
- Use small, focused Conventional Commits. Stage explicit paths. Do not commit caches, binaries, local saves, or credentials.
- Do not create remotes, push, or open pull requests without explicit approval.

## Boundaries

- Target Godot 4.8, typed GDScript, desktop, and original assets. Prefer small scenes and scripts with one owner.
- Keep reusable part, sponsor, league, and opponent definitions in `data/`. Treat shared Resources as immutable.
- Keep blueprints, placement validation, assembly, drive, power, and damage in `robot/`.
  Use stable instance IDs and versioned save data. Never persist live nodes or use display names as keys.
- `workshop/` edits drafts. One grid layer supports rotated footprints. Named sockets carry tools.
  Check cycles, single occupancy, compatibility, clearance, mass, and power. Count each part once.
- Generate the same robot for practice, AI, local play, and career. Separate part condition from definitions.
  Use one compound RigidBody3D chassis, a mass-weighted center, and localized forces in the physics step.
  Keep units explicit. Do not create a joint for every part.
- `controllers/` sends equivalent drive, weapon, and utility commands from AI and humans.
  Route each device to its own player. Keep input polling out of the robot.
- `combat/` owns match state, arena, shared camera, damage events, time, and results.
  Three judges vote separately at timeout. Never decide a knockout by score.
- `career/` owns money, inventory, contracts, schedules, and progression. Apply an official result once.
  `free_mode/` and tests must not mutate career state. Keep routing and persistence in `core/`.
- Keep UI and visual effects separate from rules. Show focus, labels, readable contrast, and non-color cues.
  Support reduced motion. Keep damage readable without obscuring the fight.

## Verification

1. Run focused tests for the changed rules. Add negative cases for validation and persistence.
   Use `tests/run.sh` on Linux for isolated saves. Add each new regression suite to the runner.
2. Import the project with `godot --headless --editor --path . --quit` before running tests on a clean checkout.
3. Run the game. Exercise affected controls and transitions in a real scene. Check the engine log for script errors.
4. Check rendered behavior for camera, UI, or effects changes. Distinguish simulated inputs from physical device tests.
5. Report commands, results, reproduction steps, fixes, and gaps. The coordinator updates the log and roadmap
   only after integrating and verifying the changes on `main`.
