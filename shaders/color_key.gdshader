shader_type canvas_item;
// The pine and log art ships with an opaque #222323 background (the radius
// ground colour). Treat that colour as transparent so sprites sit cleanly on
// any ground, over orcs, and in the HUD.
uniform vec3 key_color = vec3(0.1333, 0.1373, 0.1373);

void fragment() {
	// COLOR already holds texture * modulate; key on the raw texture only.
	if (distance(texture(TEXTURE, UV).rgb, key_color) < 0.01) {
		discard;
	}
}
