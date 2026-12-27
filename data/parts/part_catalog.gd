class_name PartCatalog
extends RefCounted
## The deck and arena use normalized metres; build mass uses the division's real kg.
## Part weights are thousandths of the division cap. Electrical ratings use the
## same reference pack across divisions, so the displayed runtime stays comparable.

const CAPS_KG := {
	"antweight": 0.15, "beetleweight": 1.5, "featherweight": 13.6,
	"lightweight": 30.0, "middleweight": 55.0, "heavyweight": 110.0,
}
# Effective kg at a full build in the shared 20 x 14 m arena. Compress
# the 733:1 real mass range; don't change part costs, real kg or power.
const ARENA_KG := {
	"antweight": 22.0, "beetleweight": 23.0, "featherweight": 24.0,
	"lightweight": 25.0, "middleweight": 26.5, "heavyweight": 28.5,
}
const GRID := Vector2i(6, 7)
const CELL := 0.27
const DECK_Y := -0.19
const HULL := Vector3(GRID.x * CELL, 0.52, GRID.y * CELL)

# Grid entries have a footprint in cells and height in metres. Socket-only
# entries have a plug and full size in metres. Socket offsets are from the
# parent's centre to the child's centre, expressed in the parent's local axes.
const PARTS := {
	"core": {"label": "Control core", "function": "control", "cells": Vector2i(2, 2),
		"height": 0.31, "weight": 120, "cost": 140, "armor": 30, "watts": 20},
	"rail": {"label": "Cross rail", "function": "structure", "cells": Vector2i(2, 1),
		"height": 0.18, "weight": 36, "cost": 24, "armor": 42},
	"brace": {"label": "Link block", "function": "structure", "cells": Vector2i.ONE,
		"height": 0.18, "weight": 17, "cost": 12, "armor": 30},
	"skin": {"label": "Alloy tile", "function": "armor", "cells": Vector2i.ONE,
		"height": 0.29, "weight": 30, "cost": 28, "armor": 66},
	"plate": {"label": "Steel flank", "function": "armor", "cells": Vector2i(1, 3),
		"height": 0.35, "weight": 84, "cost": 64, "armor": 110},
	"composite": {"label": "Carbon flank", "function": "armor", "cells": Vector2i(1, 3),
		"height": 0.29, "weight": 48, "cost": 128, "armor": 70},
	"bulkhead": {"label": "Blast shield", "function": "armor", "cells": Vector2i(2, 1),
		"height": 0.48, "weight": 108, "cost": 96, "armor": 160},
	"drive": {"label": "Grip drive", "function": "drive", "cells": Vector2i(1, 3),
		"height": 0.50, "weight": 92, "cost": 124, "armor": 46, "watts": 145,
		"thrust": 155, "speed": 8.0},
	"sprint": {"label": "Sprint drive", "function": "drive", "cells": Vector2i(1, 3),
		"height": 0.50, "weight": 74, "cost": 173, "armor": 34, "watts": 170,
		"thrust": 127, "speed": 10.5},
	"torque": {"label": "Tug drive", "function": "drive", "cells": Vector2i(1, 3),
		"height": 0.50, "weight": 118, "cost": 156, "armor": 57, "watts": 175,
		"thrust": 203, "speed": 6.4},
	"pack": {"label": "Power pack", "function": "power", "cells": Vector2i(2, 2),
		"height": 0.25, "weight": 146, "cost": 135, "armor": 28, "supply": 920, "wh": 52},
	"cell": {"label": "Mini pack", "function": "power", "cells": Vector2i(2, 1),
		"height": 0.20, "weight": 82, "cost": 98, "armor": 18, "supply": 400, "wh": 23},
	"wedge": {"label": "Plow wedge", "function": "weapon", "cells": Vector2i(4, 1),
		"height": 0.31, "weight": 97, "cost": 85, "armor": 105, "weapon": "wedge", "front": true},
	"flipper": {"label": "Jack flipper", "function": "weapon", "cells": Vector2i(4, 1),
		"height": 0.35, "weight": 164, "cost": 210, "armor": 78, "watts": 300,
		"weapon": "flipper", "front": true},
	"horizontal": {"label": "Bar spinner", "function": "weapon", "cells": Vector2i(4, 2),
		"height": 0.39, "weight": 217, "cost": 270, "armor": 52, "watts": 400,
		"weapon": "horizontal", "front": true, "rotor_z": -0.27},
	"vertical": {"label": "Drum spinner", "function": "weapon", "cells": Vector2i(2, 2),
		"height": 0.49, "weight": 185, "cost": 255, "armor": 58, "watts": 365,
		"weapon": "vertical", "front": true, "rotor_z": -0.26},
	"mount": {"label": "Arm base", "function": "mount", "cells": Vector2i(2, 1),
		"height": 0.48, "weight": 64, "cost": 75, "armor": 54,
		"sockets": {"pivot": {"accepts": ["arm", "tool", "striker"], "offset": Vector3(0, 0.29, -0.20)}}},
	"port": {"label": "Tool post", "function": "mount", "cells": Vector2i.ONE,
		"height": 0.44, "weight": 27, "cost": 45, "armor": 37,
		"sockets": {"tip": {"accepts": ["tool"], "offset": Vector3(0, 0.25, -0.20)}}},
	"fork": {"label": "Fork arm", "function": "arm", "plug": "arm", "size": Vector3(0.86, 0.15, 0.46),
		"weight": 58, "cost": 135, "armor": 44, "watts": 80,
		"sockets": {"left": {"accepts": ["tool"], "offset": Vector3(-0.27, 0, -0.35)},
			"right": {"accepts": ["tool"], "offset": Vector3(0.27, 0, -0.35)}}},
	"saw": {"label": "Disc saw", "function": "weapon", "plug": "tool", "size": Vector3(0.42, 0.15, 0.42),
		"weight": 52, "cost": 105, "armor": 32, "watts": 133, "weapon": "saw"},
	"flame": {"label": "Flame jet", "function": "weapon", "plug": "tool", "size": Vector3(0.17, 0.18, 0.40),
		"weight": 45, "cost": 114, "armor": 34, "watts": 125, "weapon": "flame"},
	"spar": {"label": "Box spar", "function": "structure", "cells": Vector2i(3, 1),
		"height": 0.14, "weight": 38, "cost": 52, "armor": 34},
	"flex": {"label": "Flex guard", "function": "armor", "cells": Vector2i(1, 2),
		"height": 0.25, "weight": 31, "cost": 82, "armor": 49},
	"cage": {"label": "Roll cage", "function": "armor", "cells": Vector2i(2, 1),
		"height": 0.60, "weight": 65, "cost": 112, "armor": 89},
	"cleat": {"label": "Cleat drive", "function": "drive", "cells": Vector2i(1, 2),
		"height": 0.50, "weight": 69, "cost": 154, "armor": 39, "watts": 110,
		"thrust": 134, "speed": 7.4},
	"pulse": {"label": "Pulse pack", "function": "power", "cells": Vector2i(2, 1),
		"height": 0.36, "weight": 107, "cost": 185, "armor": 22, "supply": 800, "wh": 26},
	"duplex": {"label": "Twin post", "function": "mount", "cells": Vector2i(2, 1),
		"height": 0.46, "weight": 49, "cost": 110, "armor": 39,
		"sockets": {"left": {"accepts": ["tool"], "offset": Vector3(-0.23, 0.27, -0.22)},
			"right": {"accepts": ["tool"], "offset": Vector3(0.23, 0.27, -0.22)}}},
	"hammer": {"label": "Drop hammer", "function": "weapon", "plug": "striker",
		"size": Vector3(0.38, 0.32, 0.26), "weight": 126, "cost": 258, "armor": 49,
		"watts": 320, "weapon": "hammer", "hint": "Arm base at edge · Tap to hit"},
	"lifter": {"label": "Cradle lift", "function": "weapon", "cells": Vector2i(4, 1),
		"height": 0.28, "weight": 122, "cost": 184, "armor": 92, "watts": 185,
		"weapon": "lifter", "front": true, "hint": "Hold to lift · Release to lower"},
	"fin": {"label": "Team fin", "function": "trim", "cells": Vector2i.ONE,
		"height": 0.52, "weight": 9, "cost": 18, "armor": 12},
}


static func footprint(definition: String, turns: int) -> Vector2i:
	var cells: Vector2i = PARTS[definition].get("cells", Vector2i.ZERO)
	return cells if turns % 2 == 0 else Vector2i(cells.y, cells.x)


static func center(cell: Vector2i, cells: Vector2i = Vector2i.ONE) -> Vector3:
	var offset := (Vector2(cell) + Vector2(cells - GRID) * 0.5) * CELL
	return Vector3(offset.x, DECK_Y, offset.y)


static func weight_text(kg: float) -> String:
	return "%.1f g" % (kg * 1000.0) if kg < 1.0 else "%.2f kg" % kg
