extends RefCounted
## A compact marching order repeats across both lanes as the size of the wave grows.
# Kind, base health, movement speed, gate damage, display name, field-guide tactic.
const TYPES := {
	"s":["scout",10,39,1,"Scout","Standard raider"],
	"r":["runner",8,65,1,"Runner","Outruns slow guns"],
	"m":["swarm",5,49,1,"Broodling","Travels in dense clusters"],
	"e":["ember",13,51,1,"Ember wasp","Dashes below half health"],
	"a":["armored",22,33,2,"Ironback","Blocks 2 damage per hit"],
	"v":["shield",23,40,2,"Warden","Carries a 12-point shield"],
	"g":["glacier",32,33,2,"Glacier stag","Immune to frost slow"],
	"h":["healer",22,35,2,"Mender","Heals nearby allies for 3 HP every 1.8s"],
	"n":["nautilus",28,31,2,"Pearl nautilus","Regrows shield after 3s unhurt"],
	"t":["tank",74,24,4,"Siege ram","Costs 4 gate health"],
	"c":["carrier",50,29,3,"Brood carrier","Releases 2 young when killed"],
	"b":["boss",135,19,8,"Siege queen","Costs 8 gate health"],
	"k":["bastion",62,28,3,"Bastion crab","Three shell plates block hits. Bolts and beams pierce."],
	"f":["phasefox",48,56,2,"Phase fox","Flickers every 3s. Mortar blasts hit through it."],
	"p":["thornhide",78,29,3,"Thornhide","Speeds up with every hit, up to 50% faster."],
	"d":["rivetdrake",86,30,3,"Rivet drake","Plated above half HP. Use Mortar or Sunspire."],
	"l":["lanternmoth",59,41,3,"Lantern moth","Gives nearby allies 18 shield every 2.4s."],
	"w":["glasswyrm",73,46,3,"Glasswyrm","Each hit deals at most 12. Use rapid fire."],
	"u":["cinderheart",79,36,4,"Cinderheart","Revives once with 35% HP where it falls."],
	"y":["stormray",74,45,3,"Storm ray","Lightning charges its shield. Use another tower."],
	"i":["hourglass",92,30,4,"Hourglass scarab","Heals 8% every 4s. Frost stops its timer."],
	"x":["eclipse",109,32,5,"Eclipse beetle","Resists repeated damage from one weapon type."]
}
const ELITE_MARKS := "kfpdlwuyix"
const FIRST_ELITE_WAVE := 10
const OPENING := [
	"sSsS", "sRrSrS", "mMseMEmS", "aSmeARMa", "vGsvMArVgE",
	"hnmVaMHNrG", "tCavNHmrTegc", "tAvhmrHMMVgNTaHc"
]
const BRIEFS := [
	"Build beside the gate road so your first tower can cover the approaching scouts.",
	"Runners are joining the scouts. Frost buys firing time.",
	"Ember wasps surge when wounded. Mortars can thin the broodling packs.",
	"Ironbacks absorb light hits. A ballista bolt can pierce two raiders.",
	"Glacier stags shrug off slows. Wardens carry shields.",
	"Set a tower to Mender to pick off healers behind the front line.",
	"Brood carriers release young where they fall. Cover them with splash fire.",
	"A siege queen is marching. A breach costs eight gate health."
]
# Each four-unit block keeps the same mix of enemy health as formations rotate.
const LATE_MIXES := ["tCmeNvRaHgsM", "cMeTvnARsGHm", "mETcARnVgMhS", "eMctRnVaMhSg"]

static func wave_size(wave: int) -> int:
	# Phase in the extra formation over three waves as the east road opens.
	return 6 + (wave-1)*4 + clampi((wave-4)*2, 0, 6)

static func health(base_hp: int, wave: int) -> int:
	var late_wave := maxi(0, wave - 8)
	return ceili(base_hp * (1.0 + 0.075*(wave-1) + 0.005*late_wave*late_wave)) + wave-1

static func mix_for(wave: int) -> String:
	if wave <= OPENING.size():
		return OPENING[wave-1]
	var formation: String = LATE_MIXES[(wave-9) % LATE_MIXES.size()]
	if wave < FIRST_ELITE_WAVE:
		return formation
	# Each ten-raider group contains one veteran. Introduce the newest first
	# and rotate older veterans back in, keeping ordinary foes and queens relevant.
	var unlocked := mini(ELITE_MARKS.length(),1+(wave-FIRST_ELITE_WAVE)/2)
	var mixed := ""
	for group in mini(4,unlocked):
		var veteran := unlocked-1 if group == 0 else (wave+group-1) % (unlocked-1)
		var elite := ELITE_MARKS[veteran]
		for slot in 10:
			if slot == 3:
				mixed += elite if (group+wave)%2 == 0 else elite.to_upper()
			else:
				mixed += formation[(group*10+slot)%formation.length()]
	return mixed

static func mark_at(mix: String, index: int, wave: int, total: int) -> String:
	if wave % 8 == 0 and index == total / 2:
		return "B" if wave % 16 == 8 else "b"
	var mark := mix[index % mix.length()]
	if (index / mix.length()) % 2 == 1:
		return mark.to_upper() if mark == mark.to_lower() else mark.to_lower()
	return mark

static func brief(wave: int) -> String:
	if wave <= BRIEFS.size():
		return BRIEFS[wave-1]
	if wave % 8 == 0:
		return BRIEFS.back()
	var new_index := (wave-FIRST_ELITE_WAVE)/2
	if wave >= FIRST_ELITE_WAVE and wave % 2 == 0 and new_index < ELITE_MARKS.length():
		var foe: Array = TYPES[ELITE_MARKS[new_index]]
		return "%s enters the siege. %s" % [foe[4],foe[5]]
	return "Wave %d brings stronger raiders. Check Enemy intel for the marching order." % wave
