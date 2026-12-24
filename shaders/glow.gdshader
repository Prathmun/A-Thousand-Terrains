shader_type canvas_item;
// The same as sprites.gdshader, but adds light. One instance per sprite: colour carries the colony's colour and the opacity, custom data
// where the sprite sits in the atlas. Width below zero means: paint it all in that colour.
render_mode unshaded, blend_add;
varying flat vec4 rect; varying flat vec4 tone;
void vertex() { rect = INSTANCE_CUSTOM; tone = COLOR; }
void fragment() {
	vec2 wh = abs(rect.zw); vec4 p = texelFetch(TEXTURE, ivec2(floor(rect.xy + clamp(UV * wh, vec2(0.0), wh - 0.01))), 0); if (p.a < 0.02) discard;
	if (rect.z < 0.0) p.rgb *= tone.rgb;
	else if (distance(p.rgb, vec3(0.0, 0.898, 1.0)) < 0.02) p.rgb = tone.rgb;
	else if (distance(p.rgb, vec3(0.039, 0.561, 0.702)) < 0.02) p.rgb = tone.rgb * 0.62;
	if (tone.a >= 1.5) p.rgb = mix(p.rgb, vec3(1.0), 0.7); else p.a *= tone.a;
	COLOR = p;
}
