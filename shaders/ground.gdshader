shader_type canvas_item;
// The land, drawn pixel by pixel from the numbers the simulation keeps for each tile.
render_mode unshaded;
uniform sampler2D a_tex : filter_nearest;      // depth, roots, smooth, arid
uniform sampler2D b_tex : filter_nearest;      // letter, flood, coral age, flags
uniform sampler2D c_tex : filter_nearest;      // owner colour, owner number
uniform sampler2D d_tex : filter_nearest;      // letter light red, green, blue; stillness of the deep
uniform sampler2D grooves : filter_nearest, repeat_enable;
uniform vec2 size = vec2(192.0);
uniform float t = 0.0;
uniform float peoples = 0.0;
uniform float simple = 0.0;
uniform int glyphs[15];

float h(ivec2 p) { uint n = uint(p.x) * 1597334677u ^ uint(p.y) * 3812015801u; n = (n ^ (n >> 15u)) * 2246822519u; n ^= n >> 13u; return float(n & 65535u) / 65535.0; }
float bay(ivec2 p) { int x = p.x & 3, y = p.y & 3; int v = ((x ^ y) & 1) * 8 + (y & 1) * 4 + (((x ^ y) >> 1) & 1) * 2 + ((y >> 1) & 1); return (float(v) + 0.5) / 16.0; }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); ivec2 I = ivec2(i); return mix(mix(h(I), h(I + ivec2(1, 0)), f.x), mix(h(I + ivec2(0, 1)), h(I + ivec2(1, 1)), f.x), f.y); }
ivec2 tl(vec2 p) { return ivec2(clamp(floor(p / 8.0), vec2(0.0), size - 1.0)); }
vec4 soft(vec2 p) { vec2 q = p / 8.0 - 0.5, i = floor(q), f = q - i; ivec2 I = ivec2(i), m = ivec2(size) - 1; return mix(mix(texelFetch(a_tex, clamp(I, ivec2(0), m), 0), texelFetch(a_tex, clamp(I + ivec2(1, 0), ivec2(0), m), 0), f.x), mix(texelFetch(a_tex, clamp(I + ivec2(0, 1), ivec2(0), m), 0), texelFetch(a_tex, clamp(I + ivec2(1, 1), ivec2(0), m), 0), f.x), f.y); }
vec4 lamp(vec2 p) { vec2 q = p / 8.0 - 0.5, i = floor(q), f = q - i; ivec2 I = ivec2(i), m = ivec2(size) - 1; return mix(mix(texelFetch(d_tex, clamp(I, ivec2(0), m), 0), texelFetch(d_tex, clamp(I + ivec2(1, 0), ivec2(0), m), 0), f.x), mix(texelFetch(d_tex, clamp(I + ivec2(0, 1), ivec2(0), m), 0), texelFetch(d_tex, clamp(I + ivec2(1, 1), ivec2(0), m), 0), f.x), f.y); }
bool is_wet(vec2 p) { return texelFetch(a_tex, tl(p), 0).r * 6.375 >= 0.5; }

void fragment() {
	vec2 px = floor(UV * size * 8.0) + 0.5; ivec2 P = ivec2(px);
	vec2 wob = vec2(vn(px * 0.21) - 0.5, vn(px * 0.21 + 40.0) - 0.5) * 5.0 + vec2(h(P) - 0.5, h(P + 77) - 0.5) * 1.4;
	vec2 q = px + wob; ivec2 T = tl(px), J = tl(q); vec4 a = texelFetch(a_tex, J, 0), s = soft(px), b = texelFetch(b_tex, T, 0), c = texelFetch(c_tex, T, 0); float d = a.r * 6.375, by = bay(P); vec3 col, letter = vec3(0.0); float r0 = h(P), r3 = h(P / 3 + 9), n1 = vn(px * 0.06);
	int flags = int(b.a * 255.0 + 0.5), kind = (flags >> 1) & 7;
	if (d >= 0.5) {
		float D = max(0.6, mix(d, s.r * 6.375, 0.75)) + (by - 0.5) * 0.7;
		col = D < 1.3 ? vec3(0.322, 0.576, 0.776) : D < 2.0 ? vec3(0.271, 0.514, 0.722) : D < 2.8 ? vec3(0.208, 0.431, 0.624) : D < 3.7 ? vec3(0.169, 0.365, 0.549) : D < 4.5 ? vec3(0.133, 0.255, 0.42) : D < 5.3 ? vec3(0.118, 0.13, 0.30) : vec3(0.075, 0.063, 0.16);
		float w = sin(px.y * 0.55 + sin(px.x * 0.07 + t * 0.35) * 2.6 + n1 * 14.0 + t * 0.5);
		if (w > 0.93 && vn(vec2(px.x * 0.09 + t * 0.2, px.y * 0.4)) > 0.55) col += vec3(0.05, 0.07, 0.08) * clamp(5.0 - D, 0.25, 1.0) * 1.3;
		float st = lamp(px).a; if (D > 4.4 && st > 0.03 && h(P / 2 + int(floor(t * 0.4)) * 31) > 1.0 - 0.006 * st * st - 0.0004) col = mix(vec3(0.36, 0.2, 0.66), vec3(0.79, 0.66, 1.0), st);   // violet motes: how long nothing has stirred here
		float f = 2.0 + sin(t * 0.8 + n1 * 20.0) * 0.8; bool shore = false; for (int k = 0; k < 4; k++) { vec2 o = k == 0 ? vec2(f, 0) : k == 1 ? vec2(-f, 0) : k == 2 ? vec2(0, f) : vec2(0, -f); if (!is_wet(q + o)) shore = true; }
		if (shore) col = mix(col, vec3(0.80, 0.91, 0.98), d < 3.0 ? 0.62 : 0.25);
	} else {
		float R = clamp(mix(a.g, s.g, 0.7), 0.0, 1.0) + (by - 0.5) * 0.10 + (n1 - 0.5) * 0.10; float sm = a.b;
		vec3 sand = vec3(0.847, 0.753, 0.541); float rip = sin((px.y + sin(px.x * 0.13 + n1 * 6.0) * 2.2 + n1 * 22.0) * 0.85); sand -= rip > 0.72 ? 0.055 : 0.0; sand += rip < -0.86 ? 0.03 : 0.0; if (r0 > 0.992) sand -= 0.12; sand = mix(sand * vec3(0.90, 0.92, 0.88), sand, clamp(a.a * 1.5, 0.0, 1.0));
		vec3 grass = mix(vec3(0.49, 0.62, 0.27), vec3(0.373, 0.604, 0.235), clamp((R - 0.2) * 5.0, 0.0, 1.0)); if (r3 > 0.78 && (P.y & 1) == 0) grass *= 0.88; if (r3 < 0.13 && r0 > 0.45) grass *= 1.13;
		vec3 wood = vec3(0.18, 0.353, 0.165); if (r3 > 0.75) wood *= 0.86; if (r3 < 0.12 && r0 > 0.5) wood = vec3(0.24, 0.44, 0.2); if (r0 > 0.994) wood = vec3(0.42, 0.33, 0.2);
		col = R < 0.19 ? sand : R < 0.60 ? grass : wood;
		if (sm > 0.55 && R < 0.62) {              // polished: the dunes are gone and the sky shows in it
			float k = clamp((sm - 0.55) * 2.6, 0.0, 1.0); vec3 pol = vec3(0.604, 0.604, 0.62); float sh = sin((px.x + px.y * 0.8) * 0.045 + n1 * 5.0 + t * 0.25); if (sh > 0.90) pol += 0.10; else if (sh > 0.80) pol += 0.05; if ((P.x % 24 == 0 || P.y % 24 == 0) && r0 > 0.8) pol -= 0.03; if (sm > 0.97) pol += vec3(0.02, 0.02, 0.06); if (k > by) col = pol; }
		if (b.g > 0.02 && vn(px * 0.30) < b.g * 1.05) col = mix(vec3(0.271, 0.514, 0.722), col, 0.25);
		else if (is_wet(q + vec2(0.0, -1.6)) || is_wet(q + vec2(1.6, 0.0)) || is_wet(q + vec2(-1.6, 0.0))) col *= 0.80;
		int mk = int(b.r * 255.0 + 0.5), m = mk & 15, inkc = mk >> 4; if (m > 0) { ivec2 g = ivec2(P.x & 7, P.y & 7) - ivec2(2, 1); col = mix(col, vec3(0.50, 0.36, 0.25), 0.30); if (g.x >= 0 && g.x < 3 && g.y >= 0 && g.y < 5 && ((glyphs[(m - 1) % 15] >> (g.y * 3 + g.x)) & 1) == 1) { col = kind == 1 ? vec3(0.13, 0.08, 0.07) : vec3(0.25, 0.17, 0.13); if (inkc > 0) letter = vec3(float(inkc & 1), float((inkc >> 1) & 1), float((inkc >> 2) & 1)); } }
		if ((flags & 1) == 1) { float tw = h(P + 300); if (tw > 0.988) col = tw > 0.9965 ? vec3(1.0, 0.18, 0.53) : tw > 0.993 ? vec3(1.0, 0.54, 0.12) : vec3(1.0, 0.91, 0.63); else col = mix(col, vec3(0.62, 0.66, 0.24), 0.10); }
	}
	int age = int(texelFetch(b_tex, J, 0).b * 255.0 + 0.5);
	if (age > 0) {
		int fl = int(texelFetch(b_tex, J, 0).a * 255.0 + 0.5); float g = texture(grooves, px / 64.0).r; vec3 bone = vec3(0.91, 0.90, 1.0), pink = vec3(1.0, 0.18, 0.53); float k = clamp(float(age) / 210.0, 0.0, 1.0); vec3 hi = mix(bone, pink, k * 0.85), lo = mix(vec3(0.54, 0.56, 0.77), vec3(0.70, 0.07, 0.42), k);
		if ((fl & 64) != 0) { hi = mix(hi, vec3(1.0, 0.23, 0.23), 0.6); lo = mix(lo, vec3(0.5, 0.05, 0.1), 0.6); } if ((fl & 32) != 0) { hi = vec3(0.60, 0.62, 0.70); lo = vec3(0.36, 0.38, 0.50); }
		bool rim = false; for (int k2 = 0; k2 < 4; k2++) { vec2 o = k2 == 0 ? vec2(1.3, 0) : k2 == 1 ? vec2(-1.3, 0) : k2 == 2 ? vec2(0, 1.3) : vec2(0, -1.3); if (texelFetch(b_tex, tl(q + o), 0).b == 0.0) rim = true; } col = rim ? lo * 0.7 : g > 0.5 ? hi : lo; }
	vec3 L = lamp(px).rgb; float lm = max(L.r, max(L.g, L.b));   // the letters' light: the ground goes dim, then the colours add
	if (lm > 0.06) { float pulse = 0.88 + 0.12 * sin(t * 1.6 + n1 * 9.0 + px.x * 0.02); vec3 q3 = floor(clamp(L * pulse, 0.0, 1.0) * 5.0 + by) / 5.0; col = col * (1.0 - 0.55 * max(q3.r, max(q3.g, q3.b))) + q3 * vec3(0.62, 0.50, 0.70) + vec3(0.0, 0.10, 0.10) * q3.b; }
	if (letter != vec3(0.0)) col = mix(letter * vec3(1.0, 0.95, 1.0) + vec3(0.0, 0.25, 0.0) * letter.b, vec3(1.0), 0.35 + 0.15 * sin(t * 2.2 + float(T.x * 3 + T.y)));
	if (c.a > 0.0) {                               // borders
		if (kind != 4) { bool edge = false; for (int k = 0; k < 4; k++) { vec2 o = k == 0 ? vec2(1.0, 0) : k == 1 ? vec2(-1.0, 0) : k == 2 ? vec2(0, 1.0) : vec2(0, -1.0); if (texelFetch(c_tex, tl(px + o), 0).a != c.a) edge = true; } if (edge && ((P.x + P.y) & 3) != 3) col = mix(col, c.rgb, 0.62 + 0.3 * peoples); }
		col = mix(col, c.rgb, peoples * 0.46); }
	else col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))) * 0.8, peoples * 0.6);
	COLOR = vec4(col, 1.0);
}
