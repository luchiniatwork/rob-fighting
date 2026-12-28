class_name SponsorBook
extends RefCounted

# Short stamps stay legible on the core. Save the sponsor key, not the mark.
const STAMPS := {
	"yard": "Y9", "jack": "JW", "relay": "LW", "depot": "DS", "rotor": "AX",
	"radio": "FM", "forge": "BF", "green": "GL", "tandem": "TS", "buzzer": "TV",
	"tow": "TC", "anchor": "AL", "peak": "PG", "keel": "KS",
}

# One backer from each exclusive category. National offers also travel to
# earlier divisions once the team's reputation clears the listed threshold.
const TECH := ["jack", "rotor", "forge", "tandem", "tow", "green", "keel"]
const NATIONAL := {"green": 8, "buzzer": 24, "anchor": 50, "keel": 90}

const OFFERS := {
	"yard": {"name": "Yard Nine", "type": "Local shop", "goal": "Finish the bout",
		"sign": 80, "fee": 55, "term": 3, "target": 3},
	"jack": {"name": "Jack Works", "type": "Equipment", "goal": "Field a Jack flipper",
		"sign": 130, "fee": 85, "term": 3, "target": 2, "part": "flipper"},
	"relay": {"name": "Live Wire", "type": "Broadcast", "goal": "Land 2 attacks",
		"sign": 220, "fee": 145, "term": 4, "target": 3, "attacks": 2},
	"depot": {"name": "Dock Supply", "type": "Local shop", "goal": "Finish the bout",
		"sign": 115, "fee": 70, "term": 4, "target": 4},
	"rotor": {"name": "Axis Tools", "type": "Equipment", "goal": "Field a drum spinner",
		"sign": 170, "fee": 105, "term": 3, "target": 3, "part": "vertical"},
	"radio": {"name": "Redline FM", "type": "Broadcast", "goal": "Land 3 attacks",
		"sign": 280, "fee": 190, "term": 3, "target": 2, "attacks": 3},
	"forge": {"name": "Bell Forge", "type": "Tool trial", "goal": "Land a hammer hit",
		"sign": 270, "fee": 165, "term": 3, "target": 2, "part": "hammer", "hit": true},
	"green": {"name": "Green Lamp", "type": "Insurance", "goal": "Lose no parts",
		"sign": 155, "fee": 210, "term": 4, "target": 2, "intact": true},
	"tandem": {"name": "Twin Spool", "type": "Tool trial", "goal": "Land hits on G1 and G2",
		"sign": 290, "fee": 280, "term": 3, "target": 2, "both": true},
	"buzzer": {"name": "Buzzer TV", "type": "Prize pool", "goal": "Win by knockout",
		"sign": 180, "fee": 230, "term": 3, "target": 2, "ko": true},
	"tow": {"name": "Tow & Co.", "type": "Equipment", "goal": "Field a Cradle lift",
		"sign": 180, "fee": 130, "term": 4, "target": 4, "part": "lifter"},
	"anchor": {"name": "Anchor Line", "type": "Control", "goal": "Control for 3 seconds",
		"sign": 240, "fee": 195, "term": 3, "target": 2, "control": 3},
	"peak": {"name": "Peak Gold", "type": "Prize pool", "goal": "Win the bout",
		"sign": 340, "fee": 235, "term": 3, "target": 3, "win": true},
	"keel": {"name": "Keel Steel", "type": "Endurance", "goal": "Win with no parts lost",
		"sign": 420, "fee": 365, "term": 3, "target": 2, "win": true, "intact": true},
}
