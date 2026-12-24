shader_type canvas_item;
// An old map, as remembered: one byte per tile, land in the low bits and who held it above.
render_mode unshaded;
uniform sampler2D snap : filter_nearest;
uniform vec2 size = vec2(192.0);
uniform vec3 land[8]; uniform vec3 who[8];
void fragment() {
	ivec2 T = ivec2(UV * size); int v = int(texelFetch(snap, T, 0).r * 255.0 + 0.5); int k = v >> 3; vec3 c = land[v & 7]; ivec2 P = ivec2(UV * size * 8.0);
	if (k > 0 && k != 4) { c = mix(c, who[k], 0.38); if (((P.x + P.y) & 7) < 2) c = mix(c, who[k], 0.4); }
	COLOR = vec4(c * (0.93 + 0.07 * float((P.y >> 1) & 1)), 1.0);
}
