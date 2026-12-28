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

## Phase 2 — Robot workshop and practice

- Added a 6×7 editor, 22 part definitions, three starter designs, 5 versioned save slots, six class caps,
  named sockets, trigger groups, and validation. Weight classes use normalized geometry and part mass
  fractions. The first career releases must differentiate divisions beyond the cap.
- Connected **Test arena** to the real match. The editor retains its draft and undo stack. The fighter
  uses the placed visuals, mass, center of mass, drive ratings, and ramp location. Extended the ramp lip
  to reach under rivals. Removed the invisible default ramp from non-ramp builds. Aligned the drive hubs
  with the floor and animated them. Tire contacts remain simplified support points.
- All five suites passed via `tests/run.sh`. The practice test saved and reloaded two designs, drove
  each for 52 physics ticks, and verified a physical launch and an unchanged draft and slot on return.
  Measured reverse speed was about 7.5 m/s (armored flipper) vs 9.7 m/s (sprint wedge).
- Inspected rendered workshop, practice, and launch frames at 1280×720. The editor also passed
  an independent 1024×768 run. The advanced weapons have placement and visuals; Phase 3 adds their effects.

## Phase 3 — Damage, weapons, and judging

- Integrated component condition, directional armor hits, reduced steering and power, lost mounts and
  attachments, two trigger groups, articulated saws, flame exposure and cooldown, and spinner sweeps.
  Sparks and cosmetic scrap signal impacts. Detached parts do not become additional physics bodies.
- The three ballots prioritize damage, aggression, and control respectively. The results screen explains
  each vote, including secondary criteria or a shared neutral draw for an exact tie. The report now carries
  damage by robot and part ID, plus each robot's match metrics. Practice discards all wear on return.
- All six suites passed on main, including the new damage suite. Rendered a 960×540 match sequence
  with Xvfb and inspected the twin saws hitting a battery, the heat cone, and a 2–1 verdict.
  The implementation run also covered 1280×720 and 960×720. Audio used a dummy driver.
  Physical sound quality and controller hardware remain unverified.
- Independent QA found seven defects. Added the reproductions to `tests/build_qa.gd` and fixed them:
  - Require contact and active pushing to score pins. Braking short of a rival no longer earns control.
  - Validate the real arm stroke for every mounted payload, including flame nozzles.
  - Keep held inputs with their source device across mode changes. Drop queued taps.
  - Wrap long weapon readouts between tools. Compute reload seconds from the damaged flipper's output.
  - Ignore repeated exit input from a departing bout. Reuse vacant part IDs at the serialization limit.
- All seven headless suites passed, including 32 independent and follow-up build checks. A rendered 1024×768
  run also passed. Inspected the rewired arm and front/rear flame jets with both readouts visible.
  Audio playback was observed through the dummy driver, not evaluated by ear.

## Phase 4 — Free Mode

- Added the main menu, settings, slot library, optional no-cap practice, AI exhibitions and local series.
  Managed rounds block the opponent-switch and restart shortcuts; the host handles progression.
  Breakwater adds twin piers. Both venues support pressure-triggered floor rams.
- All ten suites passed. Free Mode checks include a complete menu-to-KO match with real drive inputs,
  a tied round in a series, first to two/three wins, rematches, early exit, controller assignment, and
  rejection of overweight entries outside unrestricted practice. A sentinel profile remained byte-identical.
- Rendered the menu, workshop, exhibitions, local matches, series, and results in software. Checked the
  main screen, exhibition setup, and Breakwater at 1280×720. The implementation run also covered 1024×768.
  Test again with a real career save during Phase 5.

## Phase 5 — Two-division career

- Added team creation, six sponsor offers, the market, persistent part condition, repairs and a loaner
  recovery event. Each division has separate machines, inventory, standings and rivals. A registered entry
  settles once, even after duplicate signals. An interrupted official entry becomes a forfeit on resume.
- Integrated Career into the main menu and wired its return focus. Replaced the profile sentinel with
  a real team. The test signs Jack Works, buys the plan and wins the qualifier, then runs all free modes.
  Both career files stayed byte-identical. Reopening restored the same team, cash, contract, wear and standings.
- All 13 suites passed on main. The 12-bout campaign drove real matches without modifying time, results
  or poses. It recovered from a league loss, won the Wireworks Cup and Rivet Series, reloaded, and started
  a second antweight season. Other checks covered zero cash, sponsor loss and renewal, save retry and recovery.
- Inspected rendered registration and settlement at 1280×720. The qualifier receipt showed $180 prize
  money, $85 from the sponsor, and $50 estimated repairs, separate from the actual cash balance.

## Phase 6 — World championship and expanded equipment

- Completed the six-class ladder with 17 rival identities, 28 class entries, 14 sponsors, 30 components,
  four AI tactics and three venues. Added an overhead hammer, powered lifter, and Switchyard's side drums.
  Sponsors can offer a larger advance or a higher performance bonus on renewal.
- Career v2 validates v1 against its original ladder before unlocking an earned Featherweight garage.
  Verified the actual Phase 5 double-champion save in an isolated copy: no write on load, both titles
  retained, next garage unlocked, new kit purchased, v2 resumed. Blueprint format stays at v1.
- All 15 headless suites passed. The campaign drove 37 real bouts through the production controls,
  won all six titles, restored the original garage and won a new qualifier. Separate rendered tests
  covered weapon strikes, hazards, sponsor choices and trophy screens. The campaign renders menus,
  not every physics frame; the actuator run on main rendered the hammer and lifter in combat.

## Phase 6 — Presentation, onboarding and performance

- Added Pit school, a hands-on driving and flipper lesson, clearer damage feedback, machinery audio,
  optional team markers, and shared sound and steady-camera settings. Leaving an official match now
  pauses for confirmation with **Resume** focused. The forfeit prompt shows the penalty.
- All 18 headless suites passed on main. Inspected rendered home, lesson hit, and forfeit screens at
  1280×720. The implementation check also covered 1024×768 and verified motor sound stream lifecycle
  through the dummy driver. Reduced motion suppresses impact recoil.
- Checked all 14 sponsor offers. Starter kits cost $885–$1,478. Service after ordinary fatigue costs
  $14–$29. Rebuilding after total destruction costs $621–$1,042, covered by two or three loaner events.
  On the six-title route, two repair estimates exceeded the corresponding bout income; reserves covered both.
- Reduced shadow texture size and redundant cascades. Ran `tests/benchmark.gd` on a Xeon Platinum 8481C,
  eight logical CPUs, Godot 4.8 OpenGL Compatibility, Xvfb, Mesa 26.0.2 llvmpipe and dummy audio.
  At 1280×720, over about six wall-clock seconds per bout, Foundry measured 26.87 FPS (37.21 ms/frame),
  Breakwater 20.00 (50.00 ms), and Switchyard 23.73 (42.14 ms). These are **software-rendered** results,
  not a GPU estimate. A separate headless run measured 0.37, 0.63 and 0.74 ms per simulation step
  respectively, over 360 ticks per matchup. No hardware controller, speaker or native GPU checks yet.

## Release verification

- Independent QA ran from a fresh worktree and verified 37 career bouts, all six titles, a save/reload
  and a second antweight season. Rendered checks covered Pit school, construction, damage, a split verdict,
  a three-bout local series ending 2–1, forfeiting and repairing. Six isolated failure scenarios passed.
- QA reproduced one remaining defect: the career workshop consumed D-pad input at the edge of the deck,
  and the preset picker was outside the controller focus path. Fixed in `0722a46`. Confirmed at 1280×720
  with injected controller events that **LB → Right → Right** reaches **Save plan → New build → Test arena**.
- Added `tests/release_qa.gd`. Won a qualifier while writes were blocked, retried the settlement exactly
  once, recovered a torn primary file from its backup, repaired parts, and navigated back to the test arena.
- Exported the committed source tree at `0722a46` with `git archive` into an empty directory. Godot 4.8
  imported without an existing editor cache. Startup and all **19 suites** passed via `tests/run.sh`.
- Remaining manual checks: physical gamepads, audible sound quality, and GPU-native frame rates.
  Gameplay was tested in the Godot runtime, not a platform-specific distribution package.

## Phase 7 — Build-specific physics and destruction

- Reproduced a collision in an empty corner of the old rectangular hull. Replaced it with a compound
  body built from the installed parts and wheel contacts. In all six divisions, a 7 cm post passed through
  an empty F1 cell and struck the fitted armor on the same approach.
- Added independent suspension, drive and grip, load-based battery drain, rotor stalls and recovery.
  Chassis mass and diagonal inertia change when parts break off. Bent armor changes clearance.
  Up to eight loose bodies per fighter collide with the arena, not other robots, and expire after four seconds.
- On Godot 4.8, the headless import, startup and all 21 isolated suites passed via `tests/run.sh`.
  The 102 chassis checks included missing wheels, class-specific handling, flips, self-righting and verdicts.
  Updated driving and trigger timing for the new contact geometry. The 37-bout campaign won all six
  championships, reloaded and won a new qualifier using production controls.
- The extended `tests/power.gd -- --all-divisions` run exhausted 52 Wh under wall load in 310.67–354.40 s
  with a 420 s test clock. Each class then lost by mobility count. At constant 781 W, measured runtime
  was 239.700 s against a 239.693 s workshop estimate.
- Inspected 1280×720 combat, detached parts and stall feedback using Xvfb, Mesa llvmpipe and dummy audio.
  Inputs were simulated. No native GPU, physical controller or listening test.

### Phase 7 — Independent QA corrections

- QA found seven defects not covered by the original suites. A spinner scored 52 damage above a ramp,
  and drums and rams fired under empty cells. Weapon sweeps and damage now check occupied volumes;
  hazards require a live shape overlap and use its contact point.
- Recompute drive and steering limits from surviving cassettes. Identical surviving Cleats now reach
  7.249 m/s whether the removed drives were Sprints or Tugs. Cancel queued wheel forces before a mass
  change without cancelling external impulses. Calibrate moving masses at rest so damage during a stroke
  cannot leave a permanent balance error. Deformation still changes the center of mass and inertia.
- Preserve the raised flipper's world pose when it detaches. Park unpowered tools consistently with
  their stroke state. The lifter lowers under load. Adjusted campaign approach delays, not match rules.
- All 50 checks in `tests/live_geometry.gd` and all 22 isolated suites passed. The rendered run at
  1280×720 also verified hazard misses, subsequent hits and blade release on the software renderer.

## Phase 8 — Rendering, materials and visible damage

- Batched component geometry by moving group. Added mapped finishes, per-part wear, exposed wiring,
  localized smoke, dust, fire and arcs. High adds reflections, glow, grading, lighting and side stands.
  Low remains the default. Settings v2 reads older preferences without writing on load.
- After integrating the physics corrections, all 23 suites passed via `tests/run.sh`. The rendered
  `tests/rendering.gd` and `tests/live_geometry.gd` runs passed 129 and 10 checks respectively.
  Checked the settings menu, detached blade, reduced motion and matching wide views of intact,
  inverted and damaged robots in all three venues. Visual comparisons used controlled poses and hits.
- The rendering worktree benchmark at 1280×720 measured mean Low/High frame times of 41.77/88.96 ms
  in Foundry, 43.97/91.57 ms in Breakwater and 57.36/95.17 ms in Switchyard. High is slow on software.
  These are Xvfb and Mesa llvmpipe results, not native GPU measurements. Inputs were simulated.

### Physics follow-up — Flipper contact

- Independent QA confirmed all seven prior fixes, including release of the batched blade. It also found
  a separate false knockout: at 60 Hz, wait 60 ticks from local spawn, drive Kickstand for 42 ticks,
  brake for 100, release, wait 20 and flip. The padded targeting box launched an idle Slipstream across
  an 8 cm gap. Driving for 41 ticks against Split Shift scored through at least 26 cm of empty space.
- Query the actual rotating blade shape during extension and use the contact point for damage and leverage.
  Both misses now spend the charge without scoring, moving the rival or starting a count. The 46-tick
  approach against Split Shift still launches it once. Checked the misses headless and at 1280×720
  with software rendering, and inspected a successful launch in a local bout.
- All 60 live geometry checks and all 23 isolated suites passed, including the six-title career.
  The local launch drills now fire on contact. Campaign changes adjust only player input timing.
- Independent QA accepted the fix in `cffa9a2`. A fourth stationary miss, two real catches, a rapid
  approach and input-only recovery passed. After detachment, residual draw came from coasting wheels,
  not the flipper.

## Phase 9 — Workshop and customization

- Added four frame outlines, drive tuning, motor and armor choices, and cosmetic finishes. Blueprint v2
  accepts v1 designs. Tested legacy career plans, sponsor restrictions, invalid data and backup recovery.
- Added a crusher, clamp and grappler. In controlled contact tests, the crusher dealt 30 damage,
  the clamp held for 42 physics ticks and the grappler pulled a rival 0.305 m. All three also made
  contact under AI control. Release, broken mounts and power loss stopped pressure.
- Compared two saved Kickstand builds using the automatic road test. Changing from 3:1 to 5:1 increased
  measured acceleration from 10.42 to 15.31 m/s² and wall thrust from 232.26 to 387.16 N. The same 52 Wh
  battery lasted 671.77 and 548.82 seconds respectively. Both full runs were within 2% of prediction.
- All 26 isolated suites passed via `tests/run.sh`, including the unchanged six-title campaign and 60 live
  geometry checks. Inspected software renders at 1280×720 and 1024×768. A rendered articulation test
  exited with audio voices still pending. Allowed the mixer to drain after freeing the final bout;
  the focused headless rerun and all 62 rendered checks passed without a leak warning.

## Phase 10 — Combat, arenas and AI

- Rivals respond to repeated visible approaches and tool strokes. On the same simulation frame after
  two hammer swings, a fresh Press controller steered +0.238; the adapting rival steered −1.000 with
  unchanged hardware. Five new Pit school drills exercise the two track hazards and three jaw tools.
- Tested First blood and King against the CPU and locally, including draws, neutral damage and knockouts
  on the horn. All 48 venue and hazard combinations passed a short replay smoke test.
- Replayed an official qualifier twice. The $180 prize and $85 sponsor payment settled once. The two
  save files, damage and verdict stayed unchanged. A local pit knockout at 2.317 s remained a single
  series win after replay, scrubbing and slow motion. Checked the recording limit and debris expiry.
- Godot 4.8 import, startup and all 30 isolated suites passed on Linux. The six-title campaign ran without
  changes to its inputs. The integrated replay run passed 48 rendered checks at 1280×720 using Xvfb,
  Mesa llvmpipe, dummy audio and simulated controls.

## Phase 11 — Career simulation and management

- Added three independent careers with slot-scoped receipts and backups. Version 3 loads v1/v2
  careers and nested v1/v2 plans without rewriting on inspection. Tested damaged and newer copies,
  wrong slots, stale writers, blocked settlements, retries and interrupted registrations.
- Persisted simulated rival fixtures and legal refits. Added Ladder seasons, reputation invitations,
  two negotiated sponsorships, research, manufacturing, service upgrades, facilities and staff.
  Checked conflict handling, loaner recovery, isolated inventories and standings after reload.
- Godot 4.8 import, startup and all 35 isolated suites passed, including 237 checks in five new suites.
  Adjusted campaign drive timing for refitted rivals and checked scouted tactics, replies and speed.
  Won six championships, reloaded and won the returning qualifier in 37 bouts with real controls.
- The integrated office scene passed 64 rendered checks at 1280×720, including slot focus, contracts,
  upgrades, selection and interruption handling. Software rendering and simulated inputs only.

## Phase 12 — Audio and atmosphere

- Added spatial machinery and impacts, venue reflections, crowd reactions, synthesized ring calls,
  workshop ambience and adaptive music. Settings v3 reads v1 and v2 preferences. Tested the local
  WAV loader with disposable synthetic audio, including missing and malformed input.
- All 36 isolated suites passed after combining the career and audio changes, including the real
  six-title campaign. The integrated rendered audio suite passed 116 checks. Measured about 6 dB
  left/right separation, a 12 dB reduction on Quiet and a −1.5 dBFS stress peak.
- A supplementary exit check caught 14 ms of buffered sound after a burst of hits. Fixed simulation
  ticks do not measure elapsed audio time. A second probe measured the transition in mixer samples:
  after 133 ms, the next 380 ms were silent on pause, replay, forfeit, exit and return to the menus.
- These are software mixer captures, not a listening test. Original field recordings, speaker and
  headphone checks, and human assessment of announcer clarity remain open.

## Phase 13 — Desktop controls, localization and packaging

- Added keyboard and gamepad remapping, display confirmation, English and Spanish UI and ring calls.
  Settings v4 reads versions 1–3. Checked conflicting inputs, device isolation, cancellation, reset,
  window resizing, focus, replay and a localized official forfeit without changes to other profiles.
- All 38 isolated suites passed with pinned Nix and official Godot 4.8 on Linux x86-64. The integrated
  rendered controls and Spanish suites passed 56 and 108 checks at 1024×768 and 960×540 respectively.
  Xvfb, Mesa llvmpipe, dummy audio and injected inputs do not verify physical devices or fullscreen.
- Batched arena boxes by parent and material. Sampled draw calls fell in all six venue/preset pairs at
  1280×720. Frame times varied: low Switchyard improved from 62.39 to 51.74 ms per frame, but low
  Foundry rose from 34.62 to 52.26 ms. These are software observations, not a native speed claim.
- Built Linux x86-64, Windows x86-64 and universal macOS ZIPs with `tools/release.py`. Verified the
  archive checksums, executable formats and 178 resources per pack. The Linux package started in a
  sandbox without the editor, source tree, network or Nix store. A separate Xvfb package run exercised
  rebinding, Spanish, shared-keyboard play and a career reload.
- Open: native Windows and macOS launch, fullscreen transitions, real controllers, native GPU timings
  and listening tests. Windows is unsigned. macOS has only an ad-hoc signature, not notarization.
  See [desktop release checks](DESKTOP.md#native-smoke-and-manual-release-gates).

### Release QA — Desktop corrections

- Reproduced a remapped Cancel key truncating `anca` to `an`. Keep keyboard menu shortcuts out of
  active text fields. Verified team name, robot name and custom paint with Select on N and Cancel on C.
  Esc and controller navigation remain available. Checked all eight Spanish Supply categories and
  translated purchase and manufacturing messages.
- Restore the actual pre-change window mode, size and position instead of the saved preset. A real-time
  timeout under Xvfb restored 1024×768 after trying 960×540, without writing preferences.
- Audio tests now drain the previous mixer block and compare equal sample windows from onset. No
  silence window was trimmed. The 960×540 run measured 0.498–0.500 amplitude at half volume.
- All 38 isolated suites passed. Rendered desktop, Spanish and audio runs passed 66, 117 and 137
  checks respectively. The original desktop archives predate these fixes.

### Release QA — Simultaneous strikes and clearance

- In a Kickstand mirror match, drive both robots forward for 37 ticks after 60 idle ticks and fire
  both flippers together. P1 used to disable its blade before P2 could sample contact. Sample both
  sweeps before committing either impulse. Either input order now scores two real hits and one First
  blood draw with no series point. Each single trigger still wins for the correct player.
- A Twin post at C2 could place a saw or nozzle in the flipper's path. Validate full relative travel,
  not just the parked shape. Checked neighboring legal positions and repaired a prior-version slot.
  Blueprint v3 distinguishes new saves from repairable v1/v2 layouts. The career container stays at v3.
  Resuming a historical interrupted entry still forfeits once without enabling an invalid build.
- All 40 suites passed in the integrated tree and the clean export snapshot. New coverage includes 78
  contact checks and 69 clearance checks. Adjusted the campaign driver's approach to Line Punch by
  seven ticks for the Middleweight title; the 37-bout route still wins all six titles and resumes.
- Inspected the rendered trade and repair screens. Rebuilt and inspected all three desktop archives
  with both sets of corrections. The Linux sandbox launch passed; native hardware and OS checks above
  remain open.
