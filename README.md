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
