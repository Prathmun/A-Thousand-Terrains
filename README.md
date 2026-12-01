# A Thousand Terrains

A small game about factions that expand by simple rules: a base with a control
radius, and autonomous minions that harvest, build and fight inside it.
Inspired by the loop of *A Thousand Cloys* by 3-50.

Early days: right now this is a bare Godot project with an empty main scene.

## Opening it

1. Install [Godot 4](https://godotengine.org/download) (the standard build, not .NET).
2. Clone this repo:
   ```
   git clone https://github.com/prathmun/a-thousand-terrains.git
   ```
3. In Godot's Project Manager, choose **Import**, pick the `project.godot` file
   in the cloned folder, then **Import & Edit**.
4. Press F5 to run. You'll see an empty window; that's expected for now.

The game renders at 320x180 and scales up by whole numbers, with nearest-neighbor
filtering, so 8x8 pixel art stays crisp.

## Credits

- Art base: [Micro Roguelike](https://kenney.nl/assets/micro-roguelike) by
  [Kenney](https://www.kenney.nl), CC0. Credit isn't required; we give it anyway.
  The full pack lives unchanged in `art/stock/kenney-micro-roguelike-1.2/`, with
  notes in `art/stock/CREDITS.md`.
