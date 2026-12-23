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

# --- Speed (milestone 7) ---------------------------------------------------------
const SPEEDS := [1.0, 2.0, 4.0]             # + and - step through these

# --- Cacti (milestone 7) ---------------------------------------------------------
# Grow on unsmoothed desert: free desert land whose smoothness is still at
# SMOOTHNESS_DESERT or below. Every number below is a starting guess.
const CACTUS_SPAWN_SECONDS := 1.5           # one new cactus this often ("a little slower than trees")
const CACTUS_BARS := 2
const CACTUS_HEALTH_PER_BAR := 2            # guess (trees have 3)
const CACTUS_RESISTANCE := 0                # guess (trees have 1)
const CACTUS_THORNS := 1                    # damage back to whatever hits it

# --- Orbholders (milestone 7) ----------------------------------------------------
# All starting guesses, to tune by feel. Distances in tiles, times in seconds.
# The orb: at play start, before anything grows, a connected patch of at least
# ORB_PATCH_TILES empty sand tiles (no roots, nothing standing, not water and not
# touching water) that touches the desert gets an orb at its deepest point, the
# spot farthest from the patch's edge. One orb per desert.
const ORB_PATCH_TILES := 1000               # "about 1,000"
const ORB_SIZE := Vector2i(4, 4)            # tiles; it floats, so it blocks nothing
# Launching earns nothing, so the first runs need some smooth ground to speed up
# on: the orb arrives with this much perfectly smooth ground around its centre.
const ORB_SMOOTH_RADIUS := 9.0              # guess; at 6 the first runs earn less than upkeep
const ORB_HEALTH := 20
const ORB_CAPACITY := 100.0                 # momentum the orb can hold; deliveries beyond this are lost
const ORB_START_MOMENTUM := 0.0
const ORB_START_ORBHOLDERS := 3
# The orb makes a little momentum by itself, so even an empty one sends out a lone
# orbholder now and then, in case the desert has opened up.
const ORB_TRICKLE := 0.05                   # momentum per second; guess (an empty orb spawns one every 200 s)
const ORBHOLDER_COST := 10.0                # momentum for each new orbholder
const ORBHOLDER_UPKEEP := 0.15              # momentum per orbholder per second, taken from the orb
# Upkeep the orb can't pay adds up as debt, paid back before anything else.
# Each time it reaches this, one orbholder dies and that much debt is cleared.
const ORBHOLDER_DEBT_LIMIT := ORBHOLDER_COST
const ORBHOLDER_HEALTH := 12                # was 6, which the thorns wore through in about a minute
# Running: launched from the orb along an outward spiral.
const SPIRAL_GAP := 3.0                     # tiles between turns of the spiral
const LAUNCH_SPEED := 3.0                   # tiles per second when leaving the orb
const SMOOTH_ACCEL := 0.5                   # tiles/s^2 gained on perfectly smooth ground (no top speed)
const ROUGH_DRAG := 3.0                     # tiles/s^2 lost at smoothness 0; scales with (1 - smoothness)
const HIT_DAMAGE := 1                       # dealt to whatever a running orbholder runs into
# Aggro bends the spiral toward things to destroy in range: cacti, orcs and
# orc buildings ("hated") from further away than anything else (trees).
const AGGRO_RANGE_HATED := 6.0
const AGGRO_RANGE_OTHER := 2.0
const AGGRO_PULL := 1.5                     # how hard the target bends the path (1 = as much as the spiral)
# After stopping: 1 to 3 tasks, then home.
const TASKS_MIN := 1
const TASKS_MAX := 3
const TASK_SECONDS := 0.6
const SLAM_DAMAGE := 2                      # a task slam (orcs also hit for 2)
const SMOOTH_COST := 1.0                    # momentum spent per smoothing task
const SMOOTH_STEP := 0.2                    # smoothness added per task to each tile in reach
const SMOOTH_RADIUS := 1.5
const SMOOTH_DRYING := 0.05                 # moisture lost per task by each tile in reach; it stays lost
const MOMENTUM_PER_SPEED := 1.0             # momentum earned per tile/s gained above LAUNCH_SPEED
const WALK_SPEED := 2.0                     # tiles per second walking home
const REST_SECONDS := 1.0                   # at the orb before the next run
const DROP_SECONDS := 60.0                  # dropped momentum vanishes after this

# --- Water life (milestone 8) ----------------------------------------------------
# Water this close to land (diagonals count) is shallow; the rest is deep. At 1
# about a fifth of the water is deep; at 3 almost none is.
const SHALLOW_TILES := 1
const SEAWEED_SPAWN_SECONDS := 1.0          # one new seaweed this often; guess
const SEAWEED_SHALLOW_WEIGHT := 3.0         # a shallow tile is this many times as likely to get it; guess
const FISH_SPAWN_SECONDS := 4.0             # one new fish this often, with no cap; guess
const FISH_HUNGRY_SECONDS := 30.0           # eats one seaweed this often
const FISH_STARVE_SECONDS := 60.0           # dies this long after its last meal
const FISH_SENSE := 8                       # tiles of swimming a hungry fish can sense seaweed from; guess
const FISH_SPEED := 2.0                     # tiles per second; guess
# A hungry fish that senses no seaweed tends toward deep water: this share of its
# swims go that way, the rest wander. 0 is pure wandering.
const FISH_DEEP_DRIFT := 0.6                # guess
const FISH_PAUSE_MAX := 1.5                 # longest rest between swims when not hungry; guess
const FISH_STARVING_TINT := Color(0.6, 0.6, 0.7)
const CORPSE_STAGE_SECONDS := 40.0          # each of the three stages: just died, rotting, bones

# --- Crab people (milestone 9) ---------------------------------------------------
# Arrival: this many fish corpses in one body of water call this many crabs, who
# use the corpses up. Corpses a crab is already fetching don't count.
const CRAB_CALL_CORPSES := 5
const CRAB_ARRIVALS := 3
# They settle on the nearest shore beside deep water. If a reef is already within
# this many tiles of it they join that reef instead of starting one.
const REEF_JOIN_TILES := 20                 # guess
const CRAB_SPEED := 2.5                     # tiles per second; a little faster than a fish; guess
const CRAB_RANGE := 24                      # tiles from home it will go for a corpse; guess
const CRAB_HUNT_RANGE := 24                 # tiles from home it will go after a stray; guess
const CRAB_DIGEST_SECONDS := 20.0           # between meals, the limit on culling; guess
const CRAB_CHASE_SECONDS := 15.0            # gives up on a fish after this; guess
const CRAB_WORK_SECONDS := 1.0              # to pick up bones or place coral; guess
const CRAB_STAGE_SECONDS := 90.0            # each of the first four ages, bone to pink; guess
# The reef.
const CORAL_PER_FISH_BONES := 3             # tiles of coral built from one fish; guess
const REEF_SPAN := 20                       # tiles from home it can spread; guess
const REEF_REACH := 2                       # water this close to coral belongs to the reef; guess
const REEF_SEAWEED_PER_SECOND := 0.012      # extra seaweed from each tile of coral; guess
const REEF_FISH_PER_SECOND := 0.003         # extra fish from each tile of coral; guess
const REEF_MIN_FISH := 2                    # fish the crabs always leave at the reef; guess
const CORAL_PER_FISH := 3                   # tiles of coral that keep one fish; more fish are surplus; guess
const CORAL_STAGE_SECONDS := 120.0          # bone, then turning, then pink; guess
# Coral puts fish off: they only cross it when crowded or this long without food.
const FISH_BOLD_SECONDS := 45.0             # guess
const FISH_CROWD := 4                       # other fish within FISH_CROWD_TILES; guess
const FISH_CROWD_TILES := 2

# --- Drawing -----------------------------------------------------------------
const TYPE_COLORS := [Color("2b5d8c"), Color("d8c08a"), Color("5f9a3c"), Color("2e5a2a")]
const SHALLOW_COLOR := Color("4583b8")      # water near land; deep water keeps the water colour
const SMOOTHED_COLOR := Color("9a9a9e")     # ground blends to this gray as it is smoothed
const HEAT_COLORS := [Color("0b0d1a"), Color("8a2a4a"), Color("f0a030"), Color("fff6b0")]  # 0 -> 1
const UNDECIDED_COLORS := [Color("55565c"), Color("8a7c62")]  # not yet collapsed: open, desert
const STALL_COLOR := Color("ff2020")        # the tile where a collapse dead end happened

# --- Camera ------------------------------------------------------------------
const PAN_SPEED := 240.0                    # screen pixels per second at zoom 1
const ZOOM_STEP := 1.25                     # per scroll notch
const ZOOM_MIN := 0.125
const ZOOM_MAX := 4.0
const ZOOM_START := 0.25                    # whole 96x96 map fits the 192 px tall view
