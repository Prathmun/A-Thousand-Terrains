extends Node2D
## Debug view: the tree count of each forest, written over the forest's middle.
## Lives on a CanvasLayer so the text stays readable at any zoom; shown only in
## the forests view. Forests that can never hold a base's 25 trees and have
## no trees are left unlabelled.

const S := preload("res://scripts/terrain_settings.gd")

var world = null                            # the forest world, while playing


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _draw() -> void:
	if world == null or not is_instance_valid(world):
		return
	var font := ThemeDB.fallback_font
	var xf := get_viewport().get_canvas_transform()
	var fo = world.forests
	for k in fo.count():
		var n: int = world.forest_trees[k]
		if n == 0 and fo.tiles[k].size() < S.BASE_FIRST_TREES:
			continue
		var p: Vector2 = xf * (Vector2(fo.label_tile[k] * S.TILE) + Vector2(S.TILE, S.TILE) * 0.5)
		var text := str(n)
		var size := 8
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		draw_rect(Rect2(p + Vector2(-w / 2.0 - 1, -size + 1), Vector2(w + 2, size + 1)), Color(0, 0, 0, 0.7))
		draw_string(font, p + Vector2(-w / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)
