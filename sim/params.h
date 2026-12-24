// Every number the world runs on. Each can be changed without compiling: put
// "name = value" in tuning.txt next to the game (or pass --set name=value to the lab).
// Times are seconds, distances are tiles, rates are per second.
#pragma once
#define PARAMS(X) \
/* --- plants --- */ \
X(tree_rate,        0.0011f, "chance per second a free forest-floor tile grows a tree") \
X(tree_crowd,       4,       "trees among the 8 neighbours that stop another growing") \
X(tree_grow_s,      150,     "seconds from young pine to full pine") \
X(tree_creep,       0.0016f, "chance per second a grown tree deepens the roots beside it") \
X(berry_rate,       0.0008f, "chance per second a free meadow tile grows a berry bush") \
X(cactus_rate,      0.0006f, "chance per second a free rough sand tile grows a cactus") \
X(cactus_crack,     0.00022f,"chance per second cactus seed cracks a smooth tile no orb looks after") \
X(grass_grow,       0.004f,  "how fast grass roots spread toward moisture") \
X(root_decay,       0.0012f, "how fast untended roots sink back to what the moisture feeds") \
X(arid_heal,        0.00035f,"how fast living roots make dry ground hold water again") \
X(reed_rate,        0.00009f,"chance per second that rooted banks close over a shallow tile") \
X(leaf_fall,        0.0010f, "how fast rooted banks silt up the deep water they lean over") \
X(stump_s,          420,     "seconds a stump takes to rot") \
/* --- animals --- */ \
X(boar_rate,        0.0010f, "chance per second a wooded tile hides a new boar, if none is near") \
X(boar_room,        6,       "tiles a boar keeps to itself") \
X(rabbit_rate,      0.010f,  "chance per second a berry bush brings a rabbit") \
X(rabbit_hungry_s,  60,      "seconds between a rabbit's meals") \
X(rabbit_starve_s,  170,     "seconds without food that kill a rabbit") \
X(weed_rate,        0.0006f, "chance per second a deep water tile grows seaweed (shallows x3)") \
X(fish_rate,        0.00015f,"chance per second an open water tile brings a fish") \
X(fish_hungry_s,    30,      "seconds between a fish's meals") \
X(fish_starve_s,    75,      "seconds without food that kill a fish") \
X(corpse_s,         120,     "seconds a small corpse lasts") \
X(kelp_wall,        0.0030f, "how fast seaweed at the rim of an abyss builds its wall inward") \
X(silt,             0.08f,   "how much sea floor a sunken corpse builds up") \
/* --- orcs --- */ \
X(orc_trees,        25,      "trees within 8 tiles that call an orc clan") \
X(orc_spawn,        0.0018f,   "chance per check that such a spot does call one") \
X(orc_gap,          10,      "tiles a new clan keeps from others' land") \
X(orc_cost,         5,       "logs for an orc") \
X(orc_hp,           4,       "an orc's health") \
X(orc_flag_hp,      420,     "a main flag's health") \
X(orc_expand_cost,  50,      "logs for an expansion flag") \
X(orc_build_s,      50,      "orc-seconds of work to raise a building") \
X(boar_meals,       180,     "orc-seconds one carcass feeds") \
X(rabbit_meals,     45,      "orc-seconds one rabbit feeds") \
X(orc_starve_s,     90,      "seconds of an empty fire before orcs start dying") \
X(glyph_cut,        0.10f,   "roots cut from the ground by one inscription") \
X(orc_t2,           45,      "inscriptions for a clan's second banner") \
X(orc_t3,           120,     "inscriptions for a clan's golden banner") \
X(raid_every_s,     240,     "seconds between a clan's raids") \
X(raid_s,           110,     "seconds a raiding banner stays out") \
X(schism,           0.0025f, "chance per second a hungry golden clan breaks in two") \
X(sun_dry,          0.0030f, "moisture a sun symbol burns off per second") \
/* --- rune light --- */ \
X(rune_ink,         3,       "how much a clan must have lived through (war, growth or water) before its letters glow") \
X(rune_forget,      0.0035f, "share of a clan's memory of war, growth and water that fades per second") \
X(rune_shore,       0.07f,   "how fast a clan on a shore gathers memories of water") \
X(rune_fade,        0.0012f, "chance per second a glowing letter goes dark (much less on held land)") \
X(rune_lit,         95,      "light at which a colour counts as lit on a tile (one letter gives 90 on its own tile)") \
X(rune_grow,        0.0030f, "roots green light gives back per second (cyan gives twice as much)") \
X(rune_water,       0.012f,  "depth and flooding blue light pushes back per second") \
X(rune_burn,        0.35f,   "chance per second magenta light burns whatever is not an orc") \
X(rune_word,        6,       "tiles of white light a golden clan needs to speak the whole Word") \
X(rune_reach,       13,      "tiles the whole Word rewrites around it") \
/* --- orbholders --- */ \
X(orb_patch,        420,     "connected empty sand tiles that call an orb") \
X(orb_spawn,        0.05f,   "chance per check that such a patch does call one") \
X(orb_hp,           60,      "the orb's health") \
X(orb_trickle,      0.06f,   "momentum the orb makes by itself") \
X(orb_cost,         10,      "momentum for a new orbholder") \
X(orb_upkeep,       0.10f,   "momentum an orbholder needs per second") \
X(orb_accel,        0.55f,   "speed gained per second on smooth ground") \
X(orb_drag,         2.6f,    "speed lost per second on the roughest ground") \
X(orb_earn,         1.2f,    "momentum per tile/s gained on a run") \
X(orb_smooth,       0.13f,   "smoothness added by one smoothing task") \
X(orb_dry,          0.012f,  "dryness added by one smoothing task") \
X(orb_holder_hp,    12,      "an orbholder's health") \
X(orb_room,         24,      "smooth tiles each dancer needs") \
X(orb_t2,           260,     "smooth tiles for the first moon") \
X(orb_t3,           620,     "smooth tiles for the second moon and the boosters") \
X(orb_roll_s,       420,     "seconds a full orb waits on a floor that will not grow before it rolls away") \
X(orb_align,        1700,    "smooth tiles at which the three orbs align") \
/* --- vessels --- */ \
X(crab_call,        6,       "fish corpses within 9 tiles that call the Vessels") \
X(crab_digest_s,    55,      "seconds between a crab's meals") \
X(crab_starve_s,    600,     "seconds without a meal that kill a crab") \
X(coral_per_fish,   2,       "pieces of coral built from one fish") \
X(crab_per_coral,   12,      "pieces of coral that keep one crab") \
X(coral_wet,        0.0007f, "how fast old coral floods the land it touches (1 = a tile per second)") \
X(coral_rise,       0.0015f,  "how fast coral raises deep water beside it") \
X(coral_crumble,    0.0030f, "chance per second untended coral crumbles") \
X(coral_old_s,      700,     "age at which coral crowded by other coral starts to fill with sand") \
X(coral_islet,      0.0030f, "chance per second such coral becomes land") \
X(coral_fresh,      36,      "deep water (tiles / 4, within some 20 tiles) below which coral starts to bleach") \
X(coral_bleach,     0.0025f, "chance per second old coral dies where there is no deep water near") \
X(stale_fill,       0.0006f, "chance per second a rooted bank closes over a shallow with no deep water near") \
X(spring_rate,      0.000002f, "chance per second a grown tree in old forest opens a spring, where hardly any deep water is left near") \
X(spring_fresh,     10,      "deep water (tiles / 4, within some 20 tiles) below which roots reach for a spring") \
X(reef_weed,        0.010f,  "extra seaweed per coral per second") \
X(reef_fish,        0.0022f, "extra fish per coral per second") \
X(crab_molt_coral,  55,      "coral per great crab that can molt") \
X(crab_molt_s,      420,     "age at which a crab can molt") \
X(crab_molt_rate,   0.0016f, "chance per second a ripe reef molts a great crab") \
X(reef_divide,      130,     "coral at which a reef divides in two") \
X(reef_war_s,       700,     "seconds between a folded reef's wars on its hostile kin") \
X(fold_catch,       0.60f,   "share of its health at which a Dreamer can be folded in by a folded reef's crabs") \
X(fold_strain,      0.035f,  "chance per second a sleeper cracks one piece of the fold that holds it") \
X(fold_slip_s,      40,      "seconds a fold can gape before the sleeper is loose") \
X(fold_dream,       0.30f,   "coral per second a held Dreamer's sleep gives the reef") \
/* --- dreamers --- */ \
X(noise_fish,       0.012f,  "noise a fish makes in deep water per second") \
X(noise_crab,       0.050f,  "noise a crab makes in deep water per second") \
X(noise_coral,      0.012f,  "noise a piece of coral beside deep water makes per second") \
X(noise_orb,        0.20f,   "noise an orbholder makes crossing the abyss per second") \
X(noise_fade,       0.012f,  "share of the noise that fades per second") \
X(deep_swallow,     4,       "how much faster noise dies over open abyss than over a shore") \
X(noise_wake,       46,      "noise that wakes a Dreamer") \
X(dream_hp,         170,      "a young Dreamer's health") \
X(dream_wrath,      70,      "anger a Dreamer wakes with (x1 young, x1.4 old, x1.8 vast)") \
X(dream_bed,        8,       "tiles of water that close into abyss where a Dreamer sinks to sleep (plus 3 for each age)") \
X(dream_spend,      0.35f,   "anger a Dreamer spends per second while it deepens") \
X(dream_tire_s,     200,     "seconds awake after which killing no longer feeds a Dreamer's anger") \
X(dream_deepen,     1.0f,    "depth added at a Dreamer's centre per second of anger spent") \
X(dream_drown,      0.055f,  "how readily a Dreamer drowns land, next to deepening water") \
X(dream_anger_max,  90,      "a Dreamer's anger cap") \
X(dream_hush,       90,      "how deaf the deep goes after a Dreamer sleeps, per tier") \
X(dream_unhush,     0.0005f, "share of that deafness that fades per second") \
X(dream_fall_s,     1500,    "seconds of perfect stillness before a sleeper may die dreaming") \
X(lantern_s,        900,     "seconds of stillness before lantern beds take root in the abyss") \
X(lantern_rate,     0.0009f, "chance per second a still abyss tile grows a lantern") \
X(noise_lantern,    0.075f,  "how much each lantern troubles the sleepers under it per second") \
X(dream_rival,      22,      "tiles at which one waking Dreamer senses another; there can only be one") \
X(dream_lull,       900,     "abyss tiles at which the great stillness starts to lull the shore") \
/* --- kith --- */ \
X(kith_stumps,      5,       "stumps and corpses within 5 tiles that raise a ring") \
X(kith_warren,      0.6f,    "how much a rabbit's bones or a berry bush counts toward raising a ring on fallow meadow (a stump is 1)") \
X(kith_node_cost,   6,       "sap for a new ring") \
X(kith_cost,        6,       "sap for a new tender") \
X(kith_sap,         0.0028f, "sap a ring draws per second from each meadow tile around it") \
X(kith_tend,        0.0022f, "roots added per second inside the web") \
X(kith_above,       0.50f,   "how far above the moisture the web can lift roots") \
X(kith_t2,          10,      "rings for a web's second age") \
X(kith_t3,          24,      "rings for a web's third age") \
X(kith_fruit_s,     420,     "seconds between a great web's fruitings") \
X(blight_rate,      0.0000035f, "chance per second per ring, times the web's size, that blight starts") \
X(blight_spread,    0.018f,  "chance per second blight crosses a thread") \
X(blight_s,         45,      "seconds a blighted ring lives") \
/* --- ground --- */ \
X(moist_falloff,    8,       "tiles from water at which moisture halves") \
X(arid_factor,      0.85f,   "share of the moisture fully dry ground loses")
struct Params {
#define X(n, v, d) float n = v;
	PARAMS(X)
#undef X
};
