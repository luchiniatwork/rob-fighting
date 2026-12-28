# Rob Fighting implementation roadmap

Design intent: [game design](docs/DESIGN.md). Check results, fixes, and limitations: [work log](docs/WORKLOG.md).
A checked box means the integrated game passed its check, not that someone started writing the code.

**Phases 1–11 are complete.** Phase 12 needs original recordings and listening tests. Phase 13 has
desktop builds, with [native release checks](docs/DESKTOP.md#native-smoke-and-manual-release-gates)
still open. Phase 14 remains optional. See the [implementation plan](docs/DESIGN.md#implementation-plan).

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

- [x] Add a robot library, unrestricted sandbox, practice, and AI exhibitions.
- [x] Offer opponent difficulty, arena, hazard, and match settings. Add a second arena.
- [x] Set up local versus, independent player devices, single matches, and best-of-three/five series.

**Exit:** From the menu, choose or build robots, finish matches, rematch, and return to the menu.
Verify no wear or spending leaks into a career.

## 5 — Career vertical slice

- [x] Create a team with starting funds, a market, inventory, component wear, and repairs.
- [x] Offer at least three sponsor types with objectives, payments, renewal, and loss.
- [x] Run qualifiers, league fixtures, playoffs, and a title match. Track money and reputation.
- [x] Promote into a second division. Preserve old robots. Provide a recovery path after losses.
- [x] Save and resume a career. Apply each match result once.

**Exit:** Acquire a sponsor, build, compete, lose, recover, repair, win promotion, and reload.
Test adverse outcomes as well as the winning path.

## 6 — Full career and polish

- [x] Complete all six divisions through the heavyweight title, with returning rivals and records.
- [x] Expand contracts, parts, weapon options, venues, hazards, and tactical AI.
- [x] Finish the industrial presentation, feedback, audio, tutorials, and accessibility settings.
- [x] Balance builds and finances. Profile matches. Run regression tests from a fresh import.

**Exit:** Complete a career, revisit a lower class, and play both Free Mode variants.
Verify the main flows in a rendered build. Record performance conditions and any untested hardware.

## Original scope checkpoints

The first release candidate targeted two divisions, two venues, 30–40 parts, at least four weapon
archetypes, eight AI rivals, six sponsors, two seasons, and two local players. Phase 6 extended that target.
Phases 1–6 excluded online multiplayer, staff management, procedural manufacturing, continuous material
deformation and cinematics. The proposed phases below revisit some of those limits.

## 7 — Build-specific physics and destruction

- [x] Replace the rectangular collision hull with shapes for occupied parts on one compound chassis.
- [x] Model each installed wheel's contact, suspension, traction and loss of drive independently.
- [x] Detach broken components physically. Model lasting dents and bends that affect armor or clearance.
- [x] Drain batteries under actual load. Model weapon resistance, stalls and recovery.
- [x] Tune acceleration, inertia and impact response across all six weight divisions.

**Exit:** Pass a narrow obstacle through an empty corner, then hit it after fitting armor there.
Knock off a wheel, measure the handling change, stall a tool and run a pack down. Repeat across divisions
and confirm that flips, self-righting, count-outs and judging still work.

## 8 — Rendering, materials and visible damage

- [x] Build detailed original component models and PBR materials with normal, roughness and wear maps.
- [x] Improve lighting and dynamic reflections. Add restrained emissive bloom, color grading and graphics presets.
- [x] Add localized smoke, dust, fire and electrical effects, persistent damage marks and exposed wiring.
- [x] Add arena structures, spectators and industrial details without blocking the shared camera.

**Exit:** Compare the same intact, overturned and damaged robot in all three venues at low and high settings.
Identify exposed parts, hazards and team markers at the widest zoom. Record frame times and check reduced motion.

## 9 — Workshop and customization

- [x] Support more chassis outlines, armor materials and thicknesses, motor choices, gear ratios and wheels.
- [x] Add crushers, grapplers, clamps and articulated mechanisms using the existing socket and trigger rules.
- [x] Add custom paint, liveries, decals and sponsor branding.
- [x] Compare predicted handling, power and endurance with measurements from repeatable test runs.

**Exit:** Save and reload two differently geared builds. Compare acceleration, stall behavior and runtime in practice.
Verify clearance through a full tool stroke, reject invalid builds and load earlier blueprints without losing parts.

## 10 — Combat, arenas and AI

- [x] Give rivals distinct driving styles and let them adapt to observed opponent behavior.
- [x] Add pits, moving obstacles, configurable hazards and new match formats.
- [x] Add advanced training drills, instant replays and slow-motion highlights.

**Exit:** Demonstrate a rival changing tactics against a repeated attack without extra force or hidden information.
Play a new format against AI and locally. Replay a hazard knockout without changing the verdict or settling it twice.

## 11 — Career simulation and management

- [x] Simulate rival fixtures and let teams redesign their machines between events.
- [x] Add concurrent sponsorships, negotiations, exclusivity checks and opportunities tied to reputation.
- [x] Add research, manufacturing, upgrades, staff recruitment and workshop facilities.
- [x] Vary tournaments and season events. Support multiple independent career save slots.

**Exit:** Run two careers through different seasons. Reload without rerolling results, losing contract terms or
mixing inventories. Verify sponsor conflicts, recovery from bankruptcy, promotion and an older save migration.

## 12 — Audio and atmosphere

- [ ] Layer original machinery and industrial recordings over the existing generated sounds.
- [x] Add spatial audio, venue acoustics, crowd reactions, announcers and workshop ambience.
- [x] Add adaptive fight music and separate volume controls for effects, ambience, speech and music.

The [local WAV loader](audio/README.md) works with test fixtures. The game currently ships synthesized
audio only. Verify the mix with original field recordings before closing the first item.

**Exit:** Locate a hit by ear and distinguish a stall, break and landing during a busy fight. Check headphones
and speakers, saved mix settings, mute, pause, rematches and transitions back to the workshop.

## 13 — Desktop release and accessibility

- [x] Add keyboard and gamepad remapping, resolution and fullscreen controls, and localization.
- [ ] Profile and optimize graphics presets on native GPUs. Verify physical controllers and audio devices.
- [ ] Automate clean imports, regression tests, exports and smoke tests for Windows, Linux and macOS.
- [x] Produce standalone desktop packages that do not require the editor or a development environment.

The local builder exported and inspected all three archives. It ran the Linux native smoke test without
Godot or the Nix store installed in the sandbox. Run the automated smoke checks on Windows and macOS
before closing the cross-platform automation item. Confirm actual fullscreen transitions on native desktops.

**Exit:** On each supported OS, install a clean package, rebind controls, switch language and display mode,
play local versus with two devices, and save and resume a career. Publish the hardware and frame-time results.

## 14 — Online multiplayer (optional)

- [ ] Decide whether to pursue network play after the offline release. Prototype a two-player exhibition first.
- [ ] Validate remote builds and handle latency, packet loss, disconnects and conflicting results.

**Exit if approved:** Finish a match on two machines under simulated network faults. Both players must see the
same verdict or an explicit cancellation. Confirm that offline play still works and career saves are unchanged.
