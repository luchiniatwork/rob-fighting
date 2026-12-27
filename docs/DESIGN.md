# Rob Fighting | game design

**Build the hit you want to land.** Run a small team, design a machine, then drive it yourself.
The same trade-off should be visible at the sponsor desk, on the grid, and at the first collision.
This is an original PC robot sport with fictional teams, branding, venues, and equipment.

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

Sponsors offer signing cash, appearance fees, bonuses, discounts, or parts. Show obligations, exclusivity,
duration, and renewal thresholds **before** acceptance. Track progress per official bout.
An equipment deal checks the actual entry. An entertainment deal rewards aggression. A local shop rewards attendance.
Offer a choice of terms, allow contracts to expire, and explain renewal or loss. A loaner or exhibition must always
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

Flame is a game effect with range, exposure, heat, and recovery rules. Show its effective zone.
Testing offers targets, handling practice, and live opposition without career consequences.

## Arena and decisions

Use an elevated shared camera that keeps both bots readable. Drive with throttle and steering.
Provide weapon groups and a utility action. Support keyboard and controller, with separate local device ownership.
AI issues the same commands. Vary approach, alignment, positioning, attack timing, recovery, and target selection,
not hidden force bonuses. Start on a flat floor. Add configurable hazards such as pits, moving barriers,
floor spikes, drums, push-out areas, and uneven ground.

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

## Presentation

Stylized industrial sport: exposed mechanisms, readable metal and polymer surfaces, bold team markings,
functional arena lighting, sparks, debris, and visible damage. Prioritize readable motion over photorealism.
Label critical state with text or shape as well as color. Keep menus legible, focus visible, and controls discoverable.

### Rendering choices for the shared camera

Use the GL Compatibility renderer. Check the widest camera view and an overturned machine before
adding detail. Keep workshop and showcase supports in their own views.

| Technique | Decision |
| --- | --- |
| Detailed geometry | Model working parts, teeth, treads and pivots. Show the underside of each module, not a rectangle representing the collision hull. |
| PBR textures | Use a shared brushed roughness map on exposed robot metals. Keep rubber matte and paint legible. The three arena decks use albedo artwork, not full material map sets. |
| Planar reflections | Omit the mirrored scene pass. The matte, marked floor needs contact shadows, not a second image of the fighters. |
| Emissive bloom | Lamps and strips emit; there is no bloom pass. Keep small indicators distinct from sparks and team markings. |
| Volumetric smoke | Omit it. The flame cone shows reach, and sparks and debris show contact without lingering over the fight. Godot's volumetric fog requires Forward+. |
| Color grading | Use venue palettes and lighting, not a global color correction or LUT. Keep team colors consistent across venues. |
| Interior mapping | No windows or facades need simulated rooms. Expose the real modules when armor comes off. |

### Sound

Drive noise follows load and ground travel. Tool loops follow spin and combustion. Use separate
pneumatic, impact, scrape and break sounds. A hard landing is audible even when it causes no damage.
Keep generated samples shared, playback local to the bout, and feedback independent of scoring.
