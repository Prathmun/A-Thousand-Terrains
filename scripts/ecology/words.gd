# The names of things, and how the game explains what happened to a piece of ground.
class_name EcoWords
const KIND := ["", "Orcs", "Orbholders", "Vessels", "Dreamer", "Kith"]
const KIND_RGB := [Color("8a8fc4"), Color("39ff7a"), Color("9b5cff"), Color("ff2e88"), Color("4a4e8c"), Color("ff8a1f")]
const LAND := ["abyss", "deep water", "shallows", "sand", "polished ground", "meadow", "forest"]
const LAND_RGB := [Color("17132c"), Color("2b5d8c"), Color("4583b8"), Color("d8c08a"), Color("9a9a9e"), Color("5f9a3c"), Color("2e5a2a")]
const TIER := ["", ["", "one banner", "second banner", "golden banner"], ["", "one orb", "one moon", "two moons"], ["", "reef", "molting reef", "folded reef"], ["", "young", "old", "vast"], ["", "web", "old web", "great web"]]
const PATH := ["", ["", "Reavers", "Sun-scribes", "Hunt-lords"], ["", "Close dance", "Wide dance", "Still-riders"], ["", "River-makers", "Deep reef", "Kelp-herds"], ["", "Drowner", "Hollow", ""], ["", "Grove-tenders", "Thorn-knit", "Marsh-knit"]]
const BELIEF := ["", "The world was written, and can be rewritten.", "The world is three orbs aligned. Smooth its road.", "The world is division. Fold it finer.", "The deep should be unbroken and still.", "Everything was alone, until one root touched another."]
const POLICY := ["Gather", "Grow", "Fight", "Sacred work", "Range", "Heavy units"]
const THING := ["", "a tree", "a cactus", "berries", "a stump", "seaweed", "coral", "a mushroom ring", "a building", "a lantern bed"]

static func span(s: float) -> String:
	var m := int(s / 60.0)
	if m < 1: return "%ds" % int(s)
	return "%dm" % m if m < 60 else "%dh %02dm" % [m / 60, m % 60]

static func cause(from: int, to: int, kind: int, name: String) -> String:
	var who := name if name != "" else "no one"
	var wet_from := from <= 2; var wet_to := to <= 2
	if kind == 0 or name == "": 
		if wet_from and not wet_to: return "roots closed over the water"
		if to > from and to >= 5: return "it grew, untended"
		return "it changed with no one there"
	match kind:
		1:
			if wet_from and not wet_to: return "dried by a sun symbol of " + who
			return "cut back under the letters of " + who
		2:
			if to == 4: return "danced smooth by " + who
			return "the floor of " + who + " broke up" if from == 4 else "scoured by " + who
		3:
			if wet_to and not wet_from: return "flooded by the coral and crabs of " + who
			return "built up by the reef of " + who
		4:
			if not wet_to and wet_from: return who + " died here and rose as land"
			return "drowned by " + who if not wet_from else ("deepened by " + who if to < from else "silted up where " + who + " fell")
		5:
			if wet_from and not wet_to: return "knit closed by the threads of " + who
			return "grown up inside the web of " + who if to > from else "died back in the web of " + who
	return "changed by " + who

static func title(c: Dictionary) -> String:
	var k := int(c.kind); var s: String = TIER[k][clampi(int(c.tier), 1, 3)]; var p: String = PATH[k][clampi(int(c.path), 0, 3)]
	return KIND[k] + " · " + s + (" · " + p if p != "" else "")
