# The names of things, and how the game explains what happened to a piece of ground.
class_name EcoWords
const KIND := ["", "Orcs", "Orbholders", "Vessels", "Dreamer", "Kith"]
const KIND_RGB := [Color("8a8fc4"), Color("39ff7a"), Color("9b5cff"), Color("ff2e88"), Color("4a4e8c"), Color("ff8a1f")]
const LAND := ["abyss", "deep water", "shallows", "sand", "polished ground", "meadow", "forest"]
const LAND_RGB := [Color("17132c"), Color("2b5d8c"), Color("4583b8"), Color("d8c08a"), Color("9a9a9e"), Color("5f9a3c"), Color("2e5a2a")]
const TIER := ["", ["", "one banner", "second banner", "golden banner"], ["", "one orb", "one moon", "two moons"], ["", "reef", "molting reef", "folded reef", "dreaming reef"], ["", "young", "old", "vast"], ["", "web", "old web", "great web"]]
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
	var k := int(c.kind); var s: String = TIER[k][clampi(int(c.tier), 1, TIER[k].size() - 1)]; var p: String = PATH[k][clampi(int(c.path), 0, 3)]
	return KIND[k] + " · " + s + (" · " + p if p != "" else "")

# --- what units are, and what they are doing ------------------------------------------------
const UNIT := ["", "Orc", "War banner", "Boar", "Rabbit", "Fish", "Vessel", "Great crab", "Dreamer", "Orbholder", "Tender", "Old Cap"]
const HUE := ["dark", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]
const HUE_RGB := [Color("8a8fc4"), Color("ff5a5a"), Color("5aff7a"), Color("ffe03a"), Color("6a9bff"), Color("ff6ae8"), Color("6affff"), Color("ffffff")]
const HUE_DOES := ["", "Red light, war: orcs strike harder in it.", "Green light, growth: the cut ground grows back.", "Yellow light, war and growth: orcs mend here, and are born cheaply under it.", "Blue light, water: floods and deep water are pushed back.", "Magenta light, war and water: it burns everything that is not an orc.", "Cyan light, growth and water: roots climb past what the ground could feed.", "White light, the whole Word: a golden clan with enough of it can write the land again."]
const BUILD := ["", "Orc flag", "Expansion flag", "Supply hut", "Food camp", "Sun symbol"]
const CARRY := ["", "a log", "a boar", "a rabbit", "a fish", "", "", "", "", "a spark"]

static func doing(u: Dictionary) -> String:
	var k := int(u.k); var d := int(u.do); var g: String = u.goal
	match k:
		1: return ["Looking for something to do", "Fighting", "Felling a tree", "Going to pick something up", "Carrying %s home" % (CARRY[int(u.carry)] if int(u.carry) else "nothing"), "Building", "Cutting a letter into the ground", "Hunting", "", "", "", "", "", "Asleep", "Marching behind the banner"][mini(d, 14)]
		2: return ("Holding ground in a fight" if d == 1 else "Marching") + (" on " + g if g != "" and g != "the wild" else " through the wild")
		3: return "Fighting for room" if d == 1 else "Rooting about"
		4: return "Hungry, and looking for berries" if d == 15 else "Grazing"
		5: return "Hungry, and searching for seaweed" if d == 15 else "Drifting"
		6: return {1: "Fighting", 3: "Fetching bones to build with", 5: "Folding coral into the line", 7: "Culling the shoal", 14: "Swimming to war against " + g, 16: "Mending the fold around the sleeper"}.get(d, "Tending the reef")
		7: return {11: "Digging a river inland", 14: "Swimming for the shore"}.get(d, "Lying down to die")
		8:
			if g != "": return "Held asleep inside the fold of " + g
			return "Killing what stirs" if d == 1 else "Awake, and deepening the water"
		9: return {1: "Swerving to strike something rough", 9: "Smoothing the ground", 10: "Dancing the spiral, %.0f tiles a second" % float(u.spd), 4: "Bringing momentum home"}.get(d, "Resting at the orb")
		10: return {1: "Breathing out spores", 8: "Carrying a new ring to its place", 16: "Going to sow berries"}.get(d, "Walking the web")
		11: return "Going to where the web is hurt" if d == 1 else "Standing guard"
	return ""
static func condition(u: Dictionary) -> String:
	var s := "%s old." % span(u.age) if int(u.k) != 8 else ""
	if int(u.mhp) > 1: s += " Health %d of %d." % [u.hp, u.mhp]
	if float(u.starve) > 0 and float(u.food) > float(u.starve) * 0.5: s += " It will starve in %s." % span(maxf(0, u.starve - u.food))
	match int(u.k):
		8: s += " " + ("Its dreams feed the reef." if u.goal != "" else "Its anger is %s." % ["nearly spent", "simmering", "high", "boundless"][clampi(int(float(u.anger) * 4), 0, 3)])
		6: if int(u.carry): s += " It carries %d %s of coral." % [u.carry, "piece" if int(u.carry) == 1 else "pieces"]
		9: if float(u.val) >= 1: s += " It carries %d momentum." % int(u.val)
	return s.strip_edges()

# --- flavour: a last line for cards and tooltips --------------------------------------------
# The four older creation stories are Prathmun's, from the design doc; these lines lean on them.
const F_UNIT := ["",
	["Glory was the first word ever set on an orc's head. This one is still trying to read it.", "It knew its job from the beginning: shape the world.", "Strength holds the world together. Symbols tell it why."],
	["Where the flag goes, that is orc country. Ask anyone still standing."],
	["Nobody wrote the boar. The orcs find this suspicious.", "It has one opinion, and it is about the space around it."],
	["The meadow, thinking quickly.", "Eats the meadow, feeds the meadow."],
	["In the Vessels' story, this one was given blissful ignorance.", "It has never asked who keeps the seaweed."],
	["A predator that was split into a steward.", "It sees itself as a room, and the sea as furniture.", "One more division, and the world will be finished. One more after that."],
	["Grown too large for the sea to hold, it goes to divide the land.", "Behind it, a river. It will not see where the river goes."],
	["Always there, below. Only sometimes awake.", "It remembers when there was one water.", "It would like you to stop."],
	["It has never once touched the ground. It would be rude.", "Somewhere there is a perfectly round thought, and it is nearly there.", "It could forgive almost anything but a cactus."],
	["It carries a thread from what is here to what could be.", "Two is a line. It is looking for the third."],
	["Old enough to have been several separate mushrooms.", "It guards the knots, not the rope."]]
const F_BUILD := ["", "The clan is the flag. The orcs are how it moves.", "The world is mud until somebody writes on it.", "Orcs sleep in heaps. This is where the heap goes.", "Meat, fire, and an argument about whose boar it was.", "The word of the Radiant Father stiffens even the wettest spine."]
const F_THING := ["", ["It was here first, and says so in rings.", "Leave enough of them alone and somebody will plant a flag."], ["The ground orb's one blemish that fights back."], ["Small red reasons for rabbits."], ["Something will be along to connect it."], ["Fish are what seaweed does when it has the time."], ["One line, folded until there is no sea left to fold.", "It starts as bone. It turns pink from being lived in."], ["Everything was alone, until one root touched another."], [""], ["Light, where there should be none. Something below turns over."]]
const F_LAND := ["The deep should be unbroken and still.", "Deep enough to be troubled by what swims in it.", "Here the land was split with water, and neither has forgiven it.", "The orb's own skin, waiting to be smoothed.", "One endless plane, or the start of one.", "What a forest leaves when it is read aloud.", "Left alone, a forest always turns into somebody."]
const F_HUE := ["", "The first letter any orc learns.", "Even the cutters want something left to cut.", "A full belly and a sharp axe.", "The sea can read too, a little.", "Do not stand where these two words meet.", "Nobody meant to write this. It grew.", "Heat, and joy, and power. Then: mud."]
const F_KIND := ["", ["Grackow wrote the sun first, and the first orc last.", "Cover the world in Glory. Leave no margins."], ["Sky orb, earth orb, the orb beneath. They were in line once.", "Roundness above all else."], ["First there was nothing, and then something: that was the first division.", "The Dreamers have a different story, but what do they know."], ["It rises when it cannot sleep, and it sleeps when nothing is left to wake it.", "It does not hate you. You are noise."], ["The world is not a thing but the knots between things.", "Cut the thread and there are two peoples, both of them grieving."]]
const F_TIER := {"3.4": "They have put a second sea inside the first, and must never stop closing the door.", "1.3": "One more word and the page is full.", "2.3": "Two moons. The sky is almost lined up.", "5.3": "Everything it touches is itself, including the blight.", "4.3": "There was one of these before there was a shore."}
static func pick(a, n: int) -> String: return a[absi(n) % a.size()] if a is Array else a
static func flavor_colony(c: Dictionary) -> String: return F_TIER.get("%d.%d" % [c.kind, c.tier], pick(F_KIND[int(c.kind)], int(c.id)))
static func flavor_unit(u: Dictionary) -> String:
	if int(u.k) == 8 and u.goal != "": return "It dreams of one water. The coral grows toward the dream."
	return pick(F_UNIT[int(u.k)], int(u.uid))
static func flavor_tile(i: Dictionary) -> String:
	if int(i.build): return F_BUILD[int(i.build)]
	if int(i.hue): return F_HUE[int(i.hue)]
	if int(i.thing): return pick(F_THING[int(i.thing)], int(i.x) * 7 + int(i.y))
	if int(i.mark): return "Whoever wrote it had nothing to say yet."
	return F_LAND[int(i.land)]
static func tile_name(i: Dictionary) -> String:
	if int(i.build): return BUILD[int(i.build)] + ("" if i.built else ", being built")
	if int(i.thing) and int(i.thing) != 8: return THING[int(i.thing)].trim_prefix("a ").capitalize()
	return LAND[int(i.land)].capitalize()
