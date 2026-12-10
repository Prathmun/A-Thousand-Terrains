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

## Milestone 4: generated terrain

The main scene (`terrain.tscn`) shows only the generated map. The orc, flag and
tree code from milestones 1-3 is still in the repo (`main.tscn`), just not loaded.

- Pan: WASD, arrow keys, or drag with the mouse. Zoom: scroll wheel.
- H cycles the view: tile types, then heat maps of water, roots, smoothness, moisture.
- Space finishes generation now. R regenerates the same seed. N picks a new seed.
- The readout shows generation updates per second and how long generation took.

Every terrain number (map size, seed, watch or instant, wedge sizes, noise,
moisture, roots, smoothness, type thresholds) is in `scripts/terrain_settings.gd`.
Command-line overrides after `--`: `--seed=N`, `--instant`, `--watch`.
Headless check that a seed always gives the same map:
`godot --headless --path . --script res://tools/terrain_check.gd -- --seed=1 --seed=2`

![Milestone 4](docs/screenshots/milestone-4-types.png)

## Credits

- Art base: [Micro Roguelike](https://kenney.nl/assets/micro-roguelike) by
  [Kenney](https://www.kenney.nl), CC0. Credit isn't required; we give it anyway.
  The full pack lives unchanged in `art/stock/kenney-micro-roguelike-1.2/`, with
  notes in `art/stock/CREDITS.md`.
