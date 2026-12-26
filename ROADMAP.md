# Rob Fighting implementation roadmap

Design intent: [game design](docs/DESIGN.md). Check results, fixes, and limitations: [work log](docs/WORKLOG.md).
A checkbox means the integrated game passed its check, not that someone started writing the code.

## 1 — Combat prototype

- [x] Set up Godot, an enclosed neutral arena, and a dynamic elevated camera.
- [x] Drive two predefined rigid-body robots with independent keyboard/controller inputs.
- [x] Implement a wedge, an active flipper, basic AI, and local two-player combat.
- [x] Add the clock, immobilization count, knockout, match result, and restart.

**Exit:** Drive, push, and overturn an opponent in an actual match. Restart and repeat with two players.
Check collision response, camera framing, count-out recovery, and input isolation.

## 2 — Robot workshop

- [x] Define reusable parts, grid footprints, controls, and attachment sockets.
- [x] Place, rotate, remove, inspect, and validate parts in a 3D grid editor.
- [x] Show weight, balance, handling, price, power, clearance, and invalid placements.
- [x] Save and load versioned blueprints. Keep runtime condition separate.
- [x] Build physics robots from blueprints. Provide a risk-free testing area.

**Exit:** Save and reload two distinct designs. Compare handling and balance in the arena.
Reject overlapping, overweight, incompatible, and disconnected assemblies without losing the draft.

## 3 — Damage, weapons, and judging

- [x] Resolve directional hits through armor to individual components and their functions.
- [x] Implement horizontal and vertical spinners, self-righting, articulated saws, and flame effects.
- [x] Support multiple payloads and independent weapon groups, including parent failure.
- [x] Add impact sound, sparks, debris, visible breakage, and a damage report.
- [x] Show three personal judge ballots, reasons, and a majority decision on timeout.

**Exit:** Demonstrate a functional loss, a twin-saw arm, a flame attack, a knockout, and both split
and unanimous decisions. Compare glancing and centered impacts. Verify fast weapons do not skip targets.

## 4 — Free Mode

- [ ] Add a robot library, unrestricted sandbox, practice, and AI exhibitions.
- [ ] Offer opponent difficulty, arena, hazard, and match settings. Add a second arena.
- [ ] Set up local versus, independent player devices, single matches, and best-of-three/five series.

**Exit:** From the menu, choose or build robots, finish matches, rematch, and return to the menu.
Verify no wear or spending leaks into a career.

## 5 — Career vertical slice

- [ ] Create a team with starting funds, a market, inventory, component wear, and repairs.
- [ ] Offer at least three sponsor types with objectives, payments, renewal, and loss.
- [ ] Run qualifiers, league fixtures, playoffs, and a title match. Track money and reputation.
- [ ] Promote into a second division. Preserve old robots. Provide a recovery path after losses.
- [ ] Save and resume a career. Apply each match result once.

**Exit:** Acquire a sponsor, build, compete, lose, recover, repair, win promotion, and reload.
Test adverse outcomes as well as the winning path.

## 6 — Full career and polish

- [ ] Complete all six divisions through the heavyweight title, with returning rivals and records.
- [ ] Expand contracts, parts, weapon options, venues, hazards, and tactical AI.
- [ ] Finish the industrial presentation, feedback, audio, tutorials, and accessibility settings.
- [ ] Balance builds and finances. Profile matches. Run regression tests from a fresh import.

**Exit:** Complete a career, revisit a lower class, and play both Free Mode variants.
Verify the main flows in a rendered build. Record performance conditions and any untested hardware.

## Scope checkpoints

The first release candidate target is two divisions, two venues, 30–40 parts, at least four weapon
archetypes, eight AI rivals, six sponsors, two seasons, and two local players. Phase 6 extends that target.
The full run includes Phase 6. Keep online multiplayer, staff management, procedural manufacturing,
continuous material deformation, and cinematics out of this implementation.
