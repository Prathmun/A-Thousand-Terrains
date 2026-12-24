# A Thousand Terrains

A small game about factions that expand by simple rules: a base with a control
radius, and autonomous minions that harvest, build and fight inside it.
Inspired by the loop of *A Thousand Cloys* by 3-50.

Early days: right now this is a bare Godot project with an empty main scene.

## Opening it

1. Install [Godot 4](https://godotengine.org/download) (the standard build, not .NET).
2. Clone this repo:
   ```
   git clone https://github.com/Prathmun/A-Thousand-Terrains.git
   ```
3. In Godot's Project Manager, choose **Import**, pick the `project.godot` file
   in the cloned folder, then **Import & Edit**.
4. Press F5 to run. You'll see an empty window; that's expected for now.

The game renders at 320x180 and scales up by whole numbers, with nearest-neighbor
filtering, so 8x8 pixel art stays crisp.

## Playtest build 1 (branch `playtest-1`)

Built from the notes in `docs/playtest-notes.md`, on top of the ecology build below.

- **Click any creature** for a card: what it is doing, its health, whose it is, and a Follow button.
  Rest the pointer on anything for a short tooltip.
- **Deeds** (`T`): an icon over a unit says what it is doing. Every people uses the same icons,
  motions and colours: red harm, yellow gathering, orange building, white writing, green growing,
  blue water, violet stillness. A square opening in the colour means it is done.
- **Rune light:** a clan's letters glow with what it has lived through (red war, green growth,
  blue water), and overlapping light adds. What each colour does is in `sim/runes.inl`.
- **Dreamers** wake rarely and leave a bed of new abyss where they sink.
- **Vessels** can fold a ring of coral around a Dreamer and hold it asleep. The ring needs tending.
  Reefs that split in anger go to war. Coral crowded by other coral silts up into land, and coral with
  no deep water near bleaches grey and dies, so Vessels need the deep that Dreamers make.
- **Springs:** old forest opens a pond where hardly any deep water is left near it.
- **Violet motes** over the abyss show how long nothing has stirred there.
- `tools/try.sh name minutes seeds` runs many worlds and tells what the big peoples did.

## The ecology build (branch `overnight/ecology`)

The whole game in one simulation: five peoples, each with a geometry, on one map that only
living things can change. Leave it running, come back, and ask how it got like this.

- **Open** `project.godot` in Godot 4.7 and press F5 (Windows only: the simulation is `bin/terrains.dll`).
- **Click** any ground to read how it came to be. Drag the graph to see older maps. `R` replays all of it.
- **Tune** without compiling: put `name = value` lines in `tuning.txt` beside the game. Every name,
  its default and what it does is in `sim/params.h`.
- **Rebuild** the simulation after editing `sim/`: `sim/build.ps1` (needs Visual Studio C++).

| Folder | What is in it |
|---|---|
| `sim/` | Every rule, one file per people (`orcs`, `orbs`, `waters`, `kith`, `ground`), plus drawing and the Godot bridge |
| `scripts/ecology/`, `shaders/` | The view: camera, HUD, ground shader |
| `tools/lab_run.py` | Runs many worlds at once without graphics and tabulates who lived and died |
| `tools/attractors.py` | Maps the states those worlds fall into, and the cycles between them |
| `tools/make_atlas.py` | Draws the sprite sheet |
| `docs/meadow-people.md` | The Kith, the meadow faction |

The milestone scenes below still run: open `terrain.tscn` and press F6.

## Milestone 9: crab people

- Five fish corpses in one body of water call three crab people, who use the
  corpses up. There can be any number of colonies.
- They swim to the nearest shore beside deep water and build a reef of coral from
  fish bones: corpses they fetch, or fish they eat.
- All coral grows along one space-filling curve that folds across the whole map.
  Coral makes the water around it shallow, and each reef makes extra seaweed and fish.
- Crabs eat only fish the reef can't keep, and strays: fish born at their reef
  that got away into deep water. Digesting takes time, so a big reef outgrows them.
- Fish keep off coral unless crowded or very hungry. Hungry fish that sense no
  seaweed tend toward deep water.
- Crabs and coral both start bone white and turn pink with age.
- Nothing kills crabs yet, so after about 20 minutes reefs fill most of the water
  they can reach.

Every number is in the Crab people section of `scripts/terrain_settings.gd`. The
sprites come from `tools/make_crab_art.py`.

![Milestone 9](docs/screenshots/milestone-9-crab-people.png)

## Milestone 8: seaweed and fish

- Water next to land is shallow and drawn lighter; the rest is deep.
- Seaweed grows on any water, three times as readily in the shallows.
- Fish spawn on a timer wherever a 2x2 block of water is open. There is no cap.
- A fish gets hungry after 30 s and swims to seaweed it can sense. After 60 s
  without a meal it starves, paling as it goes.
- A dead fish decays through three stages over two minutes: just died, rotting, bones.
- The readout shows fish, fish starved and seaweed.

Every number is in the Water life section of `scripts/terrain_settings.gd`. The
sprites come from `tools/make_water_art.py`.

![Milestone 8](docs/screenshots/milestone-8-water-life.png)

## Milestone 7b: orbholders earn their speed

- The orb is 4x4 tiles: a core with two crossed rings and a particle circling
  each, hovering and bobbing. Parts are separate images (`tools/make_orb_art.py`)
  so they can become visuals for upgrades.
- It spawns at the deepest point of its sand patch. Tiles touching water no
  longer count toward the patch. It arrives with a disc of smooth ground.
- Launching earns nothing: momentum comes from speed gained after launch.
- Upkeep the orb can't pay adds up as debt. Each time it reaches 10, one
  orbholder dies.
- The orb makes a very slow trickle of momentum, so even an empty one sends out
  a lone orbholder now and then.
- Smoothed ground turns gray and dries out for good; roots shrink with it.
- Orcs treat orbholders and the orb as enemies, by the rules they use for rival orcs.

![Milestone 7b](docs/screenshots/milestone-7b-smoothing.png)

## Milestone 7: speed controls and the first orbholders

- **+ / -** step the speed through 1x, 2x and 4x; the readout shows it.
- Orcs now have a clear background.
- Cacti grow on unsmoothed desert, one every 1.5 s, with 2 health bars and
  thorns that deal 1 damage back to whatever hits them.
- At play start, before anything grows, the biggest connected patch of empty
  sand (no roots, water or anything standing) gets an orb on its central tile
  if it has at least 1,000 tiles. One orb per desert. The orb floats, stores
  momentum up to a limit, pays each orbholder's upkeep, and turns stored
  momentum into new orbholders.
- Orbholders spiral out from the orb. Perfectly smooth ground speeds them up
  without limit; rougher ground slows them to a stop. Running into something
  stops them and deals 1 damage (they pass through each other and their own
  things). Aggro bends the spiral toward cacti, orcs and orc buildings from
  further away than toward trees.
- On stopping they earn momentum from the run's top speed, do 1 to 3 tasks
  (slam something next to them, or spend momentum smoothing the ground), then
  carry the rest home. If one dies, its momentum drops; drops vanish after a minute.
- Smoothness changes live; the smoothness view (H) shows it.

Every number is a starting guess in the Cacti and Orbholders sections of
`scripts/terrain_settings.gd`.

![Milestone 7](docs/screenshots/milestone-7-smoothness.png)

## Milestone 6: orcs emerge from the forest

Generation runs as before; when it finishes, play starts on the finished map.
There is no player flag yet, so every faction is shown and there is no fog.

- Trees grow only on forest floor, one every 1.25 s on a free tile (cut tiles
  free up and can grow again). A forest is a connected patch of forest floor.
- A forest with 25 trees and no base of its own gets one, on a random free spot
  in that forest with at least 5 trees within the base's radius.
- A forest with 50 trees gets another base wherever there is such a spot 10 or
  more tiles from any orc territory, and so on. Every base is its own faction,
  in its own colour; none are allied.
- Orcs harvest, build, expand and fight exactly as in milestone 3. Water blocks
  orcs, logs, trees and buildings.
- H now also reaches a forests view: each forest tinted, with its tree count.
- The readout shows bases, orcs, trees and updates per second.

All the new numbers are in the Play section of `scripts/terrain_settings.gd`.
`--time-scale=N` speeds play up; `--play-seconds=N` prints a summary and quits.

![Milestone 6](docs/screenshots/milestone-6-bases.png)

## Milestone 5: wave function collapse water

Water is no longer a wedge. Every tile starts undecided; the most constrained
tile (fewest pieces left) gets a piece, and its neighbours are narrowed to pieces
whose edges agree, until every tile is decided. Pieces are land, open water, and
rivers one or two tiles wide (straight, bend, fork, end); each declares which
edges are water, so rivers connect up and run into larger water
(`scripts/terrain_pieces.gd`). Piece weights sit with the other numbers in
`scripts/terrain_settings.gd` (`PIECE_WEIGHTS`). The desert wedge is placed first
and the collapse runs over it, so rivers cross the desert. Small water patches are
kept. Undecided tiles show grey (dusty grey inside the desert) while you watch.

The readout shows the water share. If the collapse reaches a dead end (a tile
where no piece fits), generation stops, the readout says STALLED with the tile,
and that tile is marked red; nothing retries.

![Milestone 5](docs/screenshots/milestone-5-types.png)

## Milestone 4: generated terrain

The main scene (`terrain.tscn`) shows only the generated map. The orc, flag and
tree code from milestones 1-3 is still in the repo (`main.tscn`), just not loaded.

- Pan: WASD, arrow keys, or drag with the mouse. Zoom: scroll wheel.
- H cycles the view: tile types, then heat maps of water, roots, smoothness, moisture.
- Space finishes generation now. R regenerates the same seed. N picks a new seed.
- The readout shows generation updates per second and how long generation took.

Every terrain number (map size, seed, watch or instant, desert wedge, noise, piece
weights, moisture, roots, smoothness, type thresholds) is in `scripts/terrain_settings.gd`.
Command-line overrides after `--`: `--seed=N`, `--instant`, `--watch`.
Headless check that a seed always gives the same map:
`godot --headless --path . --script res://tools/terrain_check.gd -- --seed=1 --seed=2`

![Milestone 4](docs/screenshots/milestone-4-types.png)

## Credits

- Art base: [Micro Roguelike](https://kenney.nl/assets/micro-roguelike) by
  [Kenney](https://www.kenney.nl), CC0. Credit isn't required; we give it anyway.
  The full pack lives unchanged in `art/stock/kenney-micro-roguelike-1.2/`, with
  notes in `art/stock/CREDITS.md`.
