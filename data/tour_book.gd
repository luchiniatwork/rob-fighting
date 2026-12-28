class_name TourBook
extends RefCounted
## Ordered by promotion. A returning team keeps its ID and weapon specialty;
## the tour builds fresh hardware to pass each division's inspection.

const CLASSES := {
	"antweight": {
		"circuit": "Wireworks Cup", "kit": "flipper", "rules": "Any legal build",
		"venue": FoundryArena.Venue.FOUNDRY, "packs": 1, "purse": 180, "grant": 900,
		"roster": ["zip", "clamp", "tilt", "etch"],
		"sponsors": ["yard", "jack", "relay"],
	},
	"beetleweight": {
		"circuit": "Rivet Series", "kit": "drum", "rules": "2 carbon flanks, 2 packs and a powered weapon",
		"venue": FoundryArena.Venue.FOUNDRY, "packs": 2, "fit": {"composite": 2}, "purse": 255, "grant": 0,
		"roster": ["latch", "shear", "twin", "gale"],
		"sponsors": ["depot", "rotor", "radio"],
	},
	"featherweight": {
		"circuit": "Sliprail Open", "kit": "hammer", "rules": "2 Cleat drives, Pulse pack and a powered weapon",
		"venue": FoundryArena.Venue.BREAKWATER, "packs": 1, "fit": {"cleat": 2, "pulse": 1},
		"purse": 310, "grant": 500,
		"roster": ["etch", "hoist", "morse", "needle", "shear"],
		"sponsors": ["forge", "green", "relay"],
	},
	"lightweight": {
		"circuit": "Signal Nationals", "kit": "duet", "rules": "Powered weapons on both groups and 2 packs, one Pulse",
		"venue": FoundryArena.Venue.SWITCHYARD, "drums": true, "packs": 2, "fit": {"pulse": 1},
		"purse": 365, "grant": 650,
		"roster": ["hoist", "torch", "twin", "chisel", "morse"],
		"sponsors": ["tandem", "buzzer", "jack"],
	},
	"middleweight": {
		"circuit": "Dry Dock Pro", "kit": "saw", "rules": "2 Tug drives, Roll cage and a powered weapon",
		"venue": FoundryArena.Venue.BREAKWATER, "rams": true, "packs": 1, "fit": {"torque": 2, "cage": 1},
		"purse": 420, "grant": 750,
		"roster": ["morse", "ballast", "gale", "punch", "torch"],
		"sponsors": ["tow", "anchor", "rotor"],
	},
	"heavyweight": {
		"circuit": "World Championship", "kit": "lifter", "rules": "2 drives per side, 2 packs and a powered weapon",
		"venue": FoundryArena.Venue.SWITCHYARD, "rams": true, "drums": true, "packs": 2,
		"purse": 510, "grant": 0,
		"roster": ["ballast", "crown", "punch", "arc", "twin"],
		"sponsors": ["peak", "keel", "radio"],
	},
}
# Same-footprint alternatives for a major overhaul. A division can mandate a
# component or a machine may lack power/headroom; keep the old part if so.
const REFITS := {"drive": "flux", "plate": "carbon_heavy", "cell": "pulse"}


# Season invitation. A single extra official date, independent of the cup.
const EVENTS := {
	"ring": {"name": "Crown the Ring", "rep": 8, "purse": 310, "venue": FoundryArena.Venue.BREAKWATER,
		"objective": CombatMatch.Objective.KING, "gates": true,
		"rule": "Moving gates. Hold the centre alone for 5 seconds."},
	"edge": {"name": "Edge Sprint", "rep": 16, "purse": 390, "venue": FoundryArena.Venue.SWITCHYARD,
		"objective": CombatMatch.Objective.FIRST_DAMAGE, "pits": true,
		"rule": "Open pits. Deal the first damage; a trade draws."},
}

const RIVALS := {
	"zip": {"reply": RivalRead.Reply.CUT_RIGHT, "name": "Zipline", "kit": "wedge", "scout": "Sprint wedge. Time the lift as it closes. It cannot self-right."},
	"clamp": {"reply": RivalRead.Reply.BRACE, "name": "Lockjaw", "kit": "plow", "scout": "Slow tug drives win shoving matches. Outrun them and turn in from behind."},
	"tilt": {"reply": RivalRead.Reply.GIVE_GROUND, "name": "Tilt Shift", "kit": "flipper", "scout": "Wait for the jack to miss, then attack during its reload."},
	"etch": {"reply": RivalRead.Reply.CUT_LEFT, "name": "Etch Lab", "kit": "drum", "scout": "The drum launches on contact. Dodge the narrow nose and cut inside."},
	"latch": {"reply": RivalRead.Reply.CUT_LEFT, "name": "Latchkey", "kit": "flick", "scout": "Sprint flipper. Bait a charge, brake and turn into the exposed drives."},
	"shear": {"reply": RivalRead.Reply.GIVE_GROUND, "name": "Cold Shear", "kit": "bar", "scout": "Wide bar spinner. Rush before spin-up or strike from the rear."},
	"twin": {"reply": RivalRead.Reply.BRACE, "name": "Double Cut", "kit": "saw", "scout": "Twin saws and a flame jet. Break contact before heat builds up."},
	"gale": {"reply": RivalRead.Reply.CUT_RIGHT, "name": "Gale Force", "kit": "turbine", "scout": "Drum spinner. Keep moving across its nose and go for a wheel."},
	"hoist": {"reply": RivalRead.Reply.CUT_RIGHT, "name": "Hoist Club", "kit": "lifter", "tactic": ArenaDriver.Tactic.FLANK,
		"scout": "Circles to lift a weak wheel. Back away as the cradle rises, then rush the bare nose."},
	"morse": {"reply": RivalRead.Reply.GIVE_GROUND, "name": "Morse Mill", "kit": "hammer", "tactic": ArenaDriver.Tactic.CYCLE,
		"scout": "One overhead blow, then reverse. Chase during the reset and hit the pivot."},
	"needle": {"reply": RivalRead.Reply.CUT_LEFT, "name": "Needle Park", "kit": "saw", "tactic": ArenaDriver.Tactic.FLANK,
		"scout": "Flanks with twin saws. Present your armored side and turn away from the flame."},
	"torch": {"reply": RivalRead.Reply.BRACE, "name": "Torch Song", "kit": "duet", "tactic": ArenaDriver.Tactic.COUNTER,
		"scout": "Waits with a saw and jet on one post. Bait the flame, then break that post."},
	"chisel": {"reply": RivalRead.Reply.CUT_RIGHT, "name": "Cold Chisel", "kit": "bar", "tactic": ArenaDriver.Tactic.CYCLE,
		"scout": "Withdraws after a bar hit. Stick close to interrupt the next spin-up."},
	"ballast": {"reply": RivalRead.Reply.BRACE, "name": "Ballast", "kit": "lifter", "tactic": ArenaDriver.Tactic.PRESS,
		"scout": "Drives straight through with the lift held high. Pivot past it before it can pin you."},
	"punch": {"reply": RivalRead.Reply.CUT_LEFT, "name": "Line Punch", "kit": "hammer", "tactic": ArenaDriver.Tactic.FLANK,
		"scout": "Aims the hammer at a weak drive. Turn in and ram while the head is up."},
	"crown": {"reply": RivalRead.Reply.CUT_RIGHT, "name": "Crown Gear", "kit": "bar", "tactic": ArenaDriver.Tactic.COUNTER,
		"scout": "Brakes to build bar speed. Make it miss and close while it turns."},
	"arc": {"reply": RivalRead.Reply.GIVE_GROUND, "name": "Arc Light", "kit": "drum", "tactic": ArenaDriver.Tactic.CYCLE,
		"scout": "Drum hit, retreat, repeat. Dodge off centre and follow it back to the rail."},
}
