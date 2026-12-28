# Rob Fighting | game design

**Build the hit you want to land.** Run a small team, design a machine, then drive it yourself.
The same trade-off should be visible at the sponsor desk, on the grid, and at the first collision.
This is an original PC robot sport with fictional teams, branding, venues, and equipment.
See the [implementation plan](#implementation-plan) for proposed changes after Phase 6.

## One week in the pits

1. **Manage.** Check standings, scout the next opponent, and choose contracts. Reserve money for repairs.
2. **Build.** Buy, fit, rotate, or replace parts. Check weight, power, center of mass, exposed parts, and weapon sweep. Test without spending money or wearing parts.
3. **Fight.** Drive and operate weapons in real time. Use the opponent's geometry, arena, and damage against them.
4. **Debrief.** Inspect failed parts, judge ballots, prize money, sponsor progress, reputation, and standing. Repair or redesign before the next event.

For example, a motor deal might fund a second saw. To make weight, the player removes side armor.
A rival attacks that flank. Losing one drive motor now costs the player both steering authority and repair money.
The next build is a decision, not a compulsory upgrade.

## Competition and contracts

| Division | Proposed cap | Stage |
| --- | ---: | --- |
| Antweight | 150 g | Hobbyist |
| Beetleweight | 1.5 kg | Amateur |
| Featherweight | 13.6 kg | Regional |
| Lightweight | 30 kg | National |
| Middleweight | 55 kg | Professional |
| Heavyweight | 110 kg | World championship |

Caps are tuning targets. Keep units explicit. Normalize arena scale for playable, stable physics across divisions.
A qualifier leads to league fixtures, playoffs, and a title fight. Win the title to unlock the next class.
Keep earlier machines and events accessible. A new class warrants a fresh design, not an invisible multiplier on a saved robot.
Rival teams retain names, builds, records, and distinct tactics. The heavyweight title is the career goal.
Off-camera fixtures compare the two assembled machines, matchup, tactics and recent form. Store the
ratings and result before refitting the loser. A later redesign or reload must not reroll past results.
League and Ladder seasons alternate. A separate invitation for each division and season can award
money and reputation but never promotion. Bind settlement to one slot, entry and live bout.

One technical and one publicity sponsor can pay on the same date. Show obligations, exclusivity,
duration, and renewal thresholds **before** acceptance. Track progress per official bout.
An equipment deal checks the actual entry. An entertainment deal rewards aggression. A local shop rewards attendance.
Offer a choice of terms, allow contracts to expire, and explain renewal or loss. A loaner event must
let a bankrupt team recover without erasing its record. The headquarters links news, workshop, inventory/market,
sponsors, calendar, standings, scouting, and retired robots/trophies.

## Workshop: one grid, many weapons

Use a single deck of grid cells with rotated footprints and different part heights. Do not stack arbitrary blocks.
Fit structure, armor, drive, power, electronics, mechanisms, tools, and cosmetics. Preview mass, cost, balance,
handling, power draw, endurance, and build errors. Save designs independently from part wear and ownership.

**The grid locates the base; sockets locate the payload.** A root can carry a tool directly or support an arm.
An arm can expose multiple named sockets. Two arms can share a trigger or operate independently.
For example, a forked arm carries two saws, while a separate nozzle uses the secondary trigger.
The parent moves the attachments. A broken arm disables its children. The attachment graph must be acyclic.
Persist each instance's identity, parent, socket, orientation, and control group. Check compatible sockets,
occupancy, reach/clearance, combined mass, power, and division rules. Show why a rejected part does not fit.
Include every child in the build totals exactly once. Avoid a special-purpose “double saw robot” code path.

| Tool | Player decision |
| --- | --- |
| Wedge / lifter | Get under a rival, trade direct damage for control |
| Flipper | Time a short impulse and save a charge to self-right |
| Horizontal / vertical spinner | Protect the spin-up window; choose side impacts or launches |
| Saw on arm | Aim at thin armor, maintain contact, protect the pivot |
| Flame projector | Use a short-range heat cone, manage cooldown and limited in-game fuel |
| Hammer / crusher | Commit to an aimed strike or a sustained hold |
| Clamp / grappler | Pinch between opposing jaws or pull an opponent closer |

Blueprint v3 keeps the outline, drive tuning and finish fields from v2. A v1 design defaults to an
open frame, stock gearing and team paint. Outlines restrict placement but add no invisible material.
Check clearance throughout the relative travel of ramps, links and socket tools. A v1 or v2 build that
fails only the new stroke check stays editable but cannot compete until repaired. Never rewrite it on
inspection. Only tooth contact can apply jaw pressure during a fight.
Gears and tyres adjust installed drives. Replacement motors and armor require actual stock in Career.

Flame is a game effect with range, exposure, heat, and recovery rules. Show its effective zone.
Testing offers targets, handling practice, and live opposition without career consequences.

## Arena and decisions

Use an elevated shared camera that keeps both bots readable. Drive with throttle and steering.
Provide weapon groups and a utility action. Support keyboard and controller, with separate local device ownership.
AI issues the same commands. Vary approach, alignment, positioning, attack timing, recovery, and target selection,
not hidden force bonuses. Two distinct approaches or visible tool strokes in eight seconds can trigger
a short, signaled counter. Never read the other player's input or change the rival's physical abilities.

Pits remove both visible floor and wheel support. A chassis falling into a pit loses; an overhanging
tool or an airborne crossing does not. Moving gates push by contact. Gates, rams and drums are neutral.

Use momentum, traction, torque, rotational inertia, clearance, contact direction, stored weapon energy,
and armor coverage. A corner hit should spin a robot differently from a central hit. Avoid a single health bar.
Damage at the contact point should first affect covering armor. A missing wheel changes handling; a dead motor
weakens one side; a damaged weapon spins up slowly or stops. Power, control, and self-righting can fail.
Show the cause and consequence: a sharp impact sound, directional sparks, torn panels, scattering debris,
changed silhouettes, then a readable part report. Keep feedback proportional to the hit. Support reduced motion.

Standard bouts last 180 seconds. Count out a robot after 10 seconds without controlled mobility.
Do not confuse an idle player with a disabled machine. Define simultaneous knockouts and out-of-bounds recovery.
A knockout ends the fight without judging. If time expires, **three judges each choose one robot**:

- A damage specialist values disabled systems and meaningful armor breaches.
- An aggression specialist values deliberate approaches and committed attacks.
- A control specialist values positioning, pins, flips, and forced movement.

All three see the same match facts but apply different priorities. Publish a reason and a vote per judge.
Use secondary preferences to break ties, then a documented neutral fallback for exact ties.
Two votes win. Show split (2–1) and unanimous (3–0) verdicts. Never pool all points into one winner.

## Free Mode

Sandbox unlocks all parts, unlimited funds, optional weight restrictions, instant restoration, and repeated testing.
Exhibitions select builds, AI difficulty, venue, hazards, and rules. Local versus supports two controllers or
keyboard plus controller, independent robot selection, and single, best-of-three, or best-of-five matches.
Copy a blueprint into a bout. Free Mode must never alter career inventory, standings, contracts, or cash.
First blood and King are optional objectives, independent of series length. Resolve knockouts before
objectives, and objectives before the horn. A simultaneous knockout or first-damage trade is a draw.

Keep the last 1,080 physics samples in memory for instant replay. Playback draws recorded transforms,
damage and incidents without running the simulation. Seeking must not emit another result or payment.

## Presentation

Stylized industrial sport: exposed mechanisms, readable metal and polymer surfaces, bold team markings,
functional arena lighting, sparks, debris, and visible damage. Prioritize readable motion over photorealism.
Label critical state with text or shape as well as color. Keep menus legible, focus visible, and controls discoverable.

### Current rendering choices for the shared camera

Use the GL Compatibility renderer. Check the widest camera view and an overturned machine before
adding detail. Keep workshop and showcase supports in their own views.

| Technique | Decision |
| --- | --- |
| Detailed geometry | Model working parts, teeth, treads and pivots. Show the underside of each module, not a rectangle representing the collision hull. |
| PBR textures | Pack normal, roughness and wear data into a shared texture. Apply damage independently per module. Keep rubber matte and paint legible. |
| Planar reflections | No mirrored floor pass. High approximates arena lights and the moving opponent in metal reflections. |
| Emissive bloom | High adds restrained additive glow to the arena. Keep lamps distinct from sparks and team markings. |
| Volumetric smoke | Use short, localized smoke sprites rather than Forward+ volumetric fog. Steady hides transient emissions but retains scars and exposed wiring. |
| Color grading | High adjusts 3D contrast and venue saturation. Do not grade the HUD or menus. |
| Interior mapping | No windows or facades need simulated rooms. Expose the real modules when armor comes off. |

### Sound

Drive noise follows load and ground travel. Tool loops follow spin and combustion. Use separate
pneumatic, impact, scrape and break sounds. A hard landing is audible even when it causes no damage.
Keep generated samples shared, playback local to the bout, and feedback independent of scoring.
Spatial effects follow the physical source. Each venue adds different early reflections. Keep speech
and impact sounds clear over the crowd and adaptive music. Replays stay silent. Workshop ambience
stops during practice. Use the [local sample bank](../audio/README.md) for optional original recordings.

## Implementation plan

The [roadmap](../ROADMAP.md) distinguishes integrated features from proposals and tracks exit checks.
Start with the physical robot: the workshop, damage effects, AI and career all need to agree on what a part does.

### 7 — Make the simulated robot match the build

1. **Check for invisible corners.** Drive a sparse build past a narrow obstacle. Repeat with the corner
   filled. Compare contact points, trajectories and the visible footprint. Only legacy test fixtures
   without layouts retain the rectangular collider and four fixed tire supports.
2. **Build the collision shapes.** Use the same part IDs, transforms and footprints as `RobotAssembly`.
   Keep one compound `RigidBody3D`, not one joint per component. Reserve the overall bounds for framing
   and broad checks. Test rotated parts, gaps, moving tools and the underside of an overturned robot.
3. **Move traction to the installed wheels.** Apply suspension, grip and drive forces at actual contacts.
   Compare a symmetric build, an offset drive and a missing wheel. Recheck steering, braking and recovery
   before tuning class-specific mass, inertia and motor response. Keep the arena scale stable.
4. **Make damage change contact.** Remove a detached module's shape and account for its mass once.
   Update balance and attached tools together. Limit loose bodies and clean them up on restart. Start with
   discrete dented and bent states that change clearance; do not require a continuous deformation solver.
5. **Connect power to work.** The workshop currently estimates endurance at full draw. Integrate actual
   motor and tool demand over time in Wh. Account for stalls, release and depletion. Compare predicted
   and measured endurance under steady load, then repeat with intermittent attacks and a damaged pack.

Use the same assembly in practice, AI, local and official bouts. Add regression cases to the isolated test
runner and replay the six-division campaign before treating the new physics as the baseline.

### 8–10 — Render, build and fight with the same parts

- **8 · Rendering.** Start with one robot and one venue. Match detailed meshes to the new collision shapes
  and derive dents, exposed wiring and wear from part condition. Compare material maps, lighting, dynamic
  reflections, restrained bloom and grading at fixed camera positions. Keep a GL Compatibility preset.
  Test localized smoke before considering Forward+ volumetrics. A mirrored floor and interior mapping
  remain unnecessary. Scale back effects and spectators before sacrificing visibility or control response.
- **9 · Workshop.** Extend the single-layer grid and named sockets rather than adding a second builder.
  Store mechanical choices and cosmetics separately in versioned blueprints. Validate mass, power and the
  full travel of clamps and articulated tools. Paint and decals must not change physics. Compare gearing,
  armor and wheel choices against repeatable acceleration, turning, stall and endurance trials.
- **10 · Combat.** Adapt rival tactics using observable actions and the same commands available to humans.
  Define hazard knockouts separately from accidental escapes. Use drills to test each new hazard and tool.
  Replay recorded poses and events at normal or slow speed without running damage, judging or payouts again.

### 11–14 — Extend the career and prepare for release

- **11 · Career.** Isolate saves and backups by career slot before adding new state. Replace the current
  rotation of rival wins with results based on the entrants. Persist results and rival designs so a reload
  cannot reroll the standings. Use reputation to unlock offers and events. Show conflicting terms before
  signing multiple sponsors. Price research, manufacturing, staff and facilities against a viable loaner
  recovery path. Keep each official settlement idempotent across retries and save migrations.
- **12 · Audio.** Use the existing actuator, impact and landing events to trigger original recordings and
  synthesized layers. Separate mix controls by source. Test whether players can hear critical failures over
  spatial reflections, the crowd, commentary and music. Preserve quiet and mute settings across modes.
- **13 · Release.** Store physical controls by stable action ID, not device ID or translated label.
  Keep emergency navigation available and revert unconfirmed display changes. Test remapping, controller
  ownership, translated menus and focus at supported sizes. Follow the [desktop guide](DESKTOP.md)
  to verify standalone packages on each OS. Record native GPU frame times separately from software
  rendering and headless simulation. Archive inspection alone is not a successful launch.
- **14 · Optional online play.** Keep this outside the offline release criteria. If approved, start in Free
  Mode. Test how to resolve conflicting simulation results, validate builds and handle disconnects before
  choosing a networking model. Do not let remote match data modify a career.
