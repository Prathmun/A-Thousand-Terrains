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

# --- Placement: wedges around the map centre ---------------------------------
# Each tile's angle around the centre is shifted by smooth noise (three layers,
# large to small), which bends the wedge borders.
const NOISE_SCALES := [48.0, 20.0, 8.0]     # tiles per noise feature, per layer
const NOISE_WEIGHTS := [0.6, 0.3, 0.1]      # weight of each layer (they sum to 1)
const ANGLE_WOBBLE_DEGREES := 35.0          # largest shift either way
const WATER_WEDGE_DEGREES := 90.0           # about a quarter of the map
const DESERT_WEDGE_DEGREES := 105.0         # one body
const MIN_WATER_PATCH := 12                 # water patches smaller than this become open land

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


# --- Drawing -----------------------------------------------------------------
const TYPE_COLORS := [Color("2b5d8c"), Color("d8c08a"), Color("5f9a3c"), Color("2e5a2a")]
const HEAT_COLORS := [Color("0b0d1a"), Color("8a2a4a"), Color("f0a030"), Color("fff6b0")]  # 0 -> 1

# --- Camera ------------------------------------------------------------------
const PAN_SPEED := 240.0                    # screen pixels per second at zoom 1
const ZOOM_STEP := 1.25                     # per scroll notch
const ZOOM_MIN := 0.125
const ZOOM_MAX := 4.0
const ZOOM_START := 0.25                    # whole 96x96 map fits the 192 px tall view
