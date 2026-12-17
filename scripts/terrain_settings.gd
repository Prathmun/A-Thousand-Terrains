extends RefCounted
## Every terrain number lives here, so tuning means editing this one file.
## Values marked "starting guess" came from the milestone brief as placeholders.

# --- Map ---------------------------------------------------------------------
const MAP_SIZE := Vector2i(96, 96)          # tiles; change it here and nowhere else
const TILE := 8                             # screen pixels per tile

# --- Seed and playback -------------------------------------------------------
const SEED := 1                             # same seed, same map
const WATCH := true                         # true: play generation out on screen; false: finish instantly
const WATCH_UPDATES_PER_SECOND := 60.0      # generation updates per second while watching
const PLACEMENT_ROWS_PER_UPDATE := 4        # map rows placed per update during placement
const COLLAPSE_STEPS_PER_UPDATE := 32       # tiles chosen per update while the water collapses

# --- Desert placement: a wedge around the map centre -------------------------
# Each tile's angle around the centre is shifted by smooth noise (three layers,
# large to small), which bends the wedge borders.
const NOISE_SCALES := [48.0, 20.0, 8.0]     # tiles per noise feature, per layer
const NOISE_WEIGHTS := [0.6, 0.3, 0.1]      # weight of each layer (they sum to 1)
const ANGLE_WOBBLE_DEGREES := 35.0          # largest shift either way
const DESERT_WEDGE_DEGREES := 105.0         # one body

# --- Water: wave function collapse -------------------------------------------
# Every tile starts undecided. Repeatedly the most constrained tile (fewest
# pieces left) gets a piece, chosen by these weights, and its neighbours are
# narrowed to pieces whose edges agree with it. Shapes are in terrain_pieces.gd.
# A weight is per rotation of the piece (a straight has 2 rotations, a bend 4).
# Raise a river weight to see more of that piece, lower it to see fewer;
# 0 means the piece is never placed. Tuned for about a quarter of the map as
# water, and for calmer rivers: wide and straight pieces favoured, few forks and
# ends (fewer ends = longer rivers, but at about 0.1 or below water stops
# ending and can flood a whole seed). Land balances the total.
const PIECE_WEIGHTS := {
	"land": 400.0,
	"open water": 1.0,
	"river 1 straight": 1.0,                # one tile wide
	"river 1 bend": 0.5,
	"river 1 fork": 0.2,
	"river 1 end": 0.3,
	"river 2 straight": 3.0,                # two tiles wide
	"river 2 bend": 2.0,
	"river 2 fork": 0.3,
	"river 2 end": 0.3,
}

# --- Moisture ----------------------------------------------------------------
# moisture = 1 / (1 + (d / MOISTURE_FALLOFF)^2), d = distance to nearest water tile
const MOISTURE_FALLOFF := 8.0
const DESERT_MOISTURE_FACTOR := 0.15        # desert moisture is multiplied by this

# --- Roots -------------------------------------------------------------------
# Each update, an open-land tile that touches water, or touches open land whose
# roots have reached ROOTS_SPREAD_FRACTION of that tile's moisture, moves its
# roots ROOTS_GROWTH_RATE of the way toward its own moisture. Within
# ROOTS_SETTLE of its moisture it snaps to it and stops. When no tile changes in
# an update, generation is finished.
const ROOTS_GROWTH_RATE := 0.2
const ROOTS_SPREAD_FRACTION := 0.5
const ROOTS_SETTLE := 0.001

# --- Smoothness (set once) ---------------------------------------------------
const SMOOTHNESS_DESERT := 0.2              # dunes; starting guess
const SMOOTHNESS_OTHER := 0.5               # everything else; starting guess

# --- Derived tile types (starting guesses) -----------------------------------
enum Type { WATER, SAND, GRASS, FOREST_FLOOR }
const TYPE_NAMES := ["water", "sand", "grass", "forest floor"]
const WATER_ABOVE := 0.5                    # water above this is water
const SAND_BELOW := 0.2                     # otherwise roots below this is sand
const GRASS_BELOW := 0.6                    # below this is grass, above is forest floor


static func type_of(water: float, roots: float) -> int:
	if water > WATER_ABOVE:
		return Type.WATER
	if roots < SAND_BELOW:
		return Type.SAND
	if roots < GRASS_BELOW:
		return Type.GRASS
	return Type.FOREST_FLOOR


# --- Play (milestone 6): trees and orc bases ------------------------------------
# Once generation is done, play starts on the finished map. Orc behaviour
# (harvest, build, fight, spending) is milestone 3's, in world.gd, faction.gd,
# orc.gd and building.gd; these are only the milestone 6 numbers.
const TREE_SPAWN_SECONDS := 1.25            # one new tree on a free forest floor tile this often (milestone 3's rate)
const TREE_START := 0                       # trees already standing when play starts
# Prathmun: "In a region with at least 25 trees, an orc base will spawn
# somewhere where it has at least five trees within its radius. It's random
# within the space as long as it selects that."
const BASE_FIRST_TREES := 25                # trees a forest needs before its first base
const BASE_TREES_IN_RADIUS := 5             # trees within the new base's radius
# Prathmun: "If a forest has 50 trees and there's room to spawn a second orc
# base 10 or more tiles away from any other orc control. Another orc base gets
# spawned and so on. They are not allied."
const BASE_MORE_TREES := 50                 # trees a forest needs for each further base
const BASE_GAP_TILES := 10.0                # further bases: this far or more from any orc territory

# --- Drawing -----------------------------------------------------------------
const TYPE_COLORS := [Color("2b5d8c"), Color("d8c08a"), Color("5f9a3c"), Color("2e5a2a")]
const HEAT_COLORS := [Color("0b0d1a"), Color("8a2a4a"), Color("f0a030"), Color("fff6b0")]  # 0 -> 1
const UNDECIDED_COLORS := [Color("55565c"), Color("8a7c62")]  # not yet collapsed: open, desert
const STALL_COLOR := Color("ff2020")        # the tile where a collapse dead end happened

# --- Camera ------------------------------------------------------------------
const PAN_SPEED := 240.0                    # screen pixels per second at zoom 1
const ZOOM_STEP := 1.25                     # per scroll notch
const ZOOM_MIN := 0.125
const ZOOM_MAX := 4.0
const ZOOM_START := 0.25                    # whole 96x96 map fits the 192 px tall view
