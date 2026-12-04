extends RefCounted

const NAMES := ["Dart", "Ballista", "Frost", "Mortar", "Storm", "Sunspire"]
const COST := [3, 6, 10, 16, 25, 40]
const POWER := [1, 6, 3, 11, 10, 42]
const REACH := [48, 90, 55, 68, 60, 77]
const FROST_DURATION := 1.7
const FROST_SLOW_FRACTION := 0.5
const MORTAR_FLIGHT := 0.85
const MORTAR_IMPACT := 0.54
const MORTAR_RADIUS := 50.0
const DART_CADENCE := [0.16, 0.13, 0.115, 0.095, 0.08]
const DART_POWER := [1,1,2,2,3]
const TRACER_EVERY := [0,0,5,4,3]
const MORTAR_SPACING := 0.5
const MORTAR_CYCLE := [2.4, 2.8, 3.2, 3.6, 4.0]
const FROST_RADII := [18.0, 23.0, 28.0, 33.0, 38.0]
const FROST_TIMES := [1.7, 1.9, 2.1, 2.3, 2.5]
const STORM_RELAY := [36.0, 39.0, 42.0, 45.0, 48.0]
const UPGRADE_RATIOS := [0.7, 1.15, 1.7, 2.4]
const RELOAD := [0.16, 0.98, 0.91, MORTAR_CYCLE[0], 1.11, 1.10]
const ROLE := ["Continuous rapid dart fire", "Bolts pierce aligned raiders", "Ice pulse slows a whole group", "Shells explode on landing", "Lightning chains between raiders", "Armor-piercing focus beam"]

static func mortar_bore_offset(rank: int, barrel: int) -> Vector2:
	if rank == 1:
		return Vector2(4, 0)
	return Vector2.RIGHT.rotated(-TAU * barrel / rank) * (5.0 + rank)

static func perk_text(kind: int, rank: int) -> String:
	var r := clampi(rank,1,5)
	match kind:
		0: return ["Automatic · 6.3 rounds/s","4 rounds spin up the barrel","Every 5th round · 2× tracer","Every 4th round · 2× tracer","Every 3rd round · 3× tracer"][r-1]
		1: return "Pierces up to %d foes" % (r+1)
		2: return "Ice pulse %d px · %.1f s slow" % [FROST_RADII[r-1], FROST_TIMES[r-1]]
		3: return "1 shell · 50 px blast" if r == 1 else "%d barrels · %.1f s apart" % [r,MORTAR_SPACING]
		4: return "%d jumps · %d px relay" % [r+2, STORM_RELAY[r-1]]
		5: return ["Armor-piercing laser","Focus · +3/hit, up to +9","Shield burn · +50% vs shields","Full focus · 40% prism split","Solar flare · +25% below ¼ HP"][r-1]
	return ""

# Construction radii in world pixels: only the tower bodies must clear each other, ranges may overlap.
const FOOTPRINT := [18.0, 18.0, 18.0, 18.0, 18.0, 18.0]
