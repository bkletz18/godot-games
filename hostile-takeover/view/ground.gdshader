shader_type spatial;
// The land: one mesh that follows the camera, lifted by the height map. Rock, soil, water, tyre tracks, plates, borders and building help all come from small pictures of the map.
render_mode world_vertex_coords;
#include "height.gdshaderinc"
#include "peek.gdshaderinc"

uniform sampler2D rock_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_h : filter_linear_mipmap, repeat_enable;      // how high each point of the picture above lies: 0 the bottom of a gap, 1 the top of a slab
uniform sampler2D soil_h : filter_linear_mipmap, repeat_enable;
uniform sampler2D plate_h : filter_linear_mipmap, repeat_enable;
uniform float deep = 0.68;                                      // metres from the top of the highest slab to the bottom of the deepest gap
uniform float ledge = 0.64;                                     // how much of that is the step from the beds up to the broad plates
uniform vec3 moon_from = vec3(-0.74, 0.62, 0.26);               // where the moonlight comes from
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D cells : filter_linear, repeat_disable;       // r soil, g water, b rock, a a ramp and the ground at its ends
uniform sampler2D pads : source_color, filter_nearest, repeat_disable;       // company colour, a: 0 bare, 0.5 field, 1 paved, 0.9 a floor indoors
uniform sampler2D claims : source_color, filter_nearest, repeat_disable;     // company colour, a = owned
uniform sampler2D help : filter_nearest, repeat_disable;        // r how good a spot is, g ore that wants a drill, b fertile soil in question
uniform sampler2D closed : filter_linear, repeat_disable;       // r 1 = a closed region or past the edge of the map, one point a claim with a border of one
uniform sampler2D wear : filter_linear, repeat_enable;          // r how often trucks have driven here: a window of wear_size metres that wraps around
uniform sampler2D calm_map : filter_linear, repeat_disable;       // r 1 = open floor, trodden flat: 0 at the foot of rocks and ore, where broken stone lies
uniform float wear_size = 128.0;
uniform vec2 wear_mid = vec2(0.0);
uniform float help_k = 0.0;
uniform vec2 map_cells = vec2(96.0, 72.0);
uniform float tile = 12.0;
uniform float build_k = 0.0;
uniform float anger = 0.0;                                      // 0..1
uniform float wake = 0.0;                                       // 0..1 a boss is awake: the cracks glow a little more, nothing else changes
uniform vec3 tint = vec3(1.0);                                  // what the stone of the land is dyed with
uniform int steps = 10;                                         // how often the line of sight is tried on its way down into the gaps, and how often the way to the moon (set by the quality, view/terrain.gd)
uniform int moon_steps = 5;
uniform bool crisp = true;                                       // hair cracks and glints (high and ultra)
uniform float stone = 1.0;                                      // 0 the blue stone of 5.2, 1 charcoal
const vec3 CHAR = vec3(0.98, 0.94, 0.92);                        // grey that stays grey under the cold moon
const vec3 CRACK = vec3(0.5, 0.1, 0.85);                        // violet: the Land shows only in the cracks
varying vec3 wp;
varying vec3 up;

void vertex() {
	VERTEX.y += land_h(VERTEX.xz);
	wp = VERTEX;
	up = land_n(VERTEX.xz);
	NORMAL = up;
}

vec4 owner(ivec2 c) {
	ivec2 n = textureSize(claims, 0);
	if (c.x < 0 || c.y < 0 || c.x >= n.x || c.y >= n.y) return vec4(0.0);
	return texelFetch(claims, c, 0);
}

float edge(vec4 me, ivec2 other, float d) {
	return distance(me, owner(other)) > 0.05 ? d : 99.0;
}

vec4 pad_at(ivec2 c) {
	ivec2 n = textureSize(pads, 0);
	if (c.x < 0 || c.y < 0 || c.x >= n.x || c.y >= n.y) return vec4(0.0);
	return texelFetch(pads, c, 0);
}

// 64 hard points a metre, each edge blended over one screen pixel
vec2 grid64(vec2 p, vec2 wide) {
	p *= 64.0;
	vec2 seam = floor(p + 0.5);
	return (seam + clamp((p - seam) / max(wide * 64.0, vec2(0.0001)), -0.5, 0.5)) / 64.0;
}

// Rises and hollows a few steps wide, in metres. Only light and material know of them; what stands on the land does not move.
const vec2 MOON = vec2(-0.943, 0.331);                          // where the moonlight comes from, on the map
const float FALL = 0.79;                                        // how far it drops on each metre
float form(vec2 at) {
	return textureLod(noise_tex, at * 0.013 + 0.11, 2.0).b * 5.0 + textureLod(noise_tex, at * 0.037 + 0.6, 2.0).g * 1.5;
}

// Broad plates of broken stone, metres across, that lie a step above the beds between them: 1 on a plate, 0 in a bed (tools/plates.py)
const float WIDE = 2.7;
float plate(vec2 q, float lod) {
	return textureLod(plate_h, vec2(q.x * 0.82 - q.y * 0.57, q.x * 0.57 + q.y * 0.82) / (tile * WIDE) + 0.17, floor(max(lod, 0.0))).r;
}

// The height of the ground at a place without the plates, 0..1. turned: how much of the turned copy of the stone lies here, soil: how much soil, sand: how high the dust has filled the gaps
float small(vec2 q, float turned, float soil, float sand, float lod) {
	float a = turned < 0.99 ? textureLod(rock_h, q / tile, lod).r : 0.0;
	float b = turned > 0.01 ? textureLod(rock_h, vec2(q.y, -q.x) / (tile * 1.31) + 0.3, lod).r : 0.0;
	float k = mix(a, b, turned);
	k = max(k, sand + (k - sand) * 0.07);
	return soil > 0.01 ? mix(k, textureLod(soil_h, q / tile, lod).r * 0.6 + 0.1, soil) : k;
}

// high: how much of the whole height the plates take here
float relief(vec2 q, float turned, float soil, float sand, float lod, float high) {
	float k = small(q, turned, soil, sand, lod);
	return high > 0.01 ? k * (1.0 - high) + plate(q, lod) * high : k;
}

void fragment() {
	if (peek_n > 0 && !IN_SHADOW_PASS && peeked(wp, 0.35, SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy)) discard;
	vec2 at = wp.xz;
	vec2 dx = dFdx(at);
	vec2 dy = dFdy(at);
	vec2 p = grid64(at, abs(dx) + abs(dy));
	vec2 big_p = (floor(at * 32.0) + 0.5) / 32.0;
	// look into the gaps: follow the line of sight down until it meets the stone
	vec4 m1 = texture(noise_tex, at * 0.035);
	float turned = smoothstep(0.46, 0.52, texture(noise_tex, at * 0.009 + 0.37).b);
	float soil_k = smoothstep(0.22, 0.3, texture(cells, (at * 0.5 + (m1.rg - 0.5) * 1.3) / map_cells).r);
	float calm = texture(calm_map, (at * 0.5 + (m1.gb - 0.5) * 3.0) / map_cells).r;
	calm = smoothstep(0.25, 0.75, calm + (m1.r - 0.5) * 0.35);
	float rise = form(at);
	float sand = mix(mix(0.12, 0.62, smoothstep(3.9, 2.6, rise + (m1.r - 0.5) * 0.9)), mix(0.70, 0.95, smoothstep(3.8, 2.7, rise + (m1.g - 0.5) * 2.0)), calm);
	float way = smoothstep(0.35, 0.75, texture(cells, (at * 0.5 + (m1.rb - 0.5) * 0.9) / map_cells).a);      // trodden: the slabs are worn down and pale ash fills the gaps, so a way up shows from afar
	calm = max(calm, way);
	sand = mix(sand, 0.93, way);
	float flat_k = pad_at(ivec2(floor(at * 0.5))).a > 0.25 ? 0.0 : 1.0;
	float water_k = smoothstep(0.3, 0.5, texture(cells, at * 0.5 / map_cells).g);
	flat_k *= 1.0 - water_k;
	float foot = max(length(dx), length(dy));                      // metres one screen pixel covers
	float lod = max(0.0, log2(foot * 1024.0 / tile));
	float depth = deep * flat_k * smoothstep(0.62, 0.85, normalize(up).y) * mix(1.0, 0.6, soil_k);
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float high = ledge * (1.0 - soil_k) * (1.0 - way);
	vec2 slide = -eye.xz / max(eye.y, 0.25) * depth;
	float hit = 1.0;
	float lit = 1.0;
	vec2 tilt = vec2(0.0);
	if (depth > 0.01) {
		at -= slide * 0.45;                                            // plates stand a little above the ground the rules know, beds lie a little below: nothing floats or sinks by more than a hand
		float each = 1.0 / float(steps);
		float t = 0.0;
		float was = 0.0;
		float under = 0.0;
		for (int i = 0; i <= steps; i++) {
			t = float(i) * each;
			under = relief(at + slide * t, turned, soil_k, sand, lod, high) - (1.0 - t);
			if (under >= 0.0) {
				if (i > 0) {                           // between the last two: once where a straight line would cross, once more from there
					float from = t - each;
					float mid = from + each * was / min(was - under, -0.0001);
					float there = relief(at + slide * mid, turned, soil_k, sand, lod, high) - (1.0 - mid);
					t = there >= 0.0 ? from + (mid - from) * was / min(was - there, -0.0001) : mid + (t - mid) * there / min(there - under, -0.0001);
				}
				break;
			}
			was = under;
		}
		at += slide * t;
		hit = 1.0 - t;
		p = grid64(at, abs(dx) + abs(dy));
		float e = max(0.016, foot * 0.75);
		float here = relief(at - vec2(e) * 0.5, turned, soil_k, sand, lod, high);
		tilt = vec2(relief(at + vec2(e, -e) * 0.5, turned, soil_k, sand, lod, high) - here, relief(at + vec2(-e, e) * 0.5, turned, soil_k, sand, lod, high) - here) * depth / e;
		vec2 to = moon_from.xz / max(moon_from.y, 0.2) * depth;      // a stone keeps the moon off what lies behind it
		float block = 0.0;
		for (int i = 1; i <= moon_steps; i++) {
			float k = float(i) / float(moon_steps);
			k *= k;
			if (hit + k > 1.02) break;
			block = max(block, (relief(at + to * k, turned, soil_k, sand, lod, high) - hit - k) * (1.3 - k) * 4.0);
		}
		lit = 1.0 - clamp(block, 0.0, 1.0);
	}
	float top = depth > 0.01 ? plate(at, lod) * (1.0 - soil_k) : 1.0;
	float own = depth > 0.01 ? clamp((hit - top * high) / (1.0 - high), 0.0, 1.0) : hit;      // the height among the small stones, whichever step they lie on
	vec2 cell = p * 0.5;
	vec4 n1 = texture(noise_tex, big_p * 0.035);
	vec4 n2 = texture(noise_tex, big_p * 0.009 + 0.37);
	vec4 d = texture(cells, (cell + (n1.rg - 0.5) * 1.3) / map_cells);
	float inside = step(0.0, min(min(p.x, p.y), min(map_cells.x * 2.0 - p.x, map_cells.y * 2.0 - p.y)));
	vec3 slope = normalize(up);
	float steep = smoothstep(0.90, 0.72, slope.y + (n1.b - 0.5) * 0.08);

	vec2 sx = dx;
	vec2 sy = dy;
	vec3 rock = textureGrad(rock_tex, p / tile, sx / tile, sy / tile).rgb;
	vec3 other = textureGrad(rock_tex, vec2(p.y, -p.x) / (tile * 1.31) + 0.3, vec2(dx.y, -dx.x) / (tile * 1.31), vec2(dy.y, -dy.x) / (tile * 1.31)).rgb;
	vec3 col = mix(rock, other, turned);
	col = mix(col, vec3(dot(col, vec3(0.33))), 0.3);
	float height = dot(col, vec3(0.6, 0.8, 0.6));
	float f0 = form(big_p);
	float speck = fract(sin(dot(floor(p * 32.0), vec2(12.99, 78.23))) * 43758.5);
	vec2 fall = (vec2(form(big_p + vec2(0.7, 0.0)), form(big_p + vec2(0.0, 0.7))) - f0) / 0.7;
	fall = floor(fall * 7.0 + 0.25 + speck * 0.5) / 7.0;      // light falls in steps with a ragged edge, as if drawn
	float shade = 0.0;                         // a rise keeps the moon off what lies behind it
	for (float k = 1.0; k < 4.0; k++) shade = max(shade, form(big_p + MOON * k * 0.9) - f0 - k * 0.9 * FALL * 0.45);
	shade = smoothstep(0.0, 0.5, shade);
	float dust = smoothstep(0.13, 0.02, own - sand) * mix(0.35, 1.0, smoothstep(0.32, 0.55, sand)) * flat_k;      // the wind fills the hollows: only bigger stones stick out
	float ripple = sin(dot(big_p, vec2(1.1, 4.6)) + n1.g * 26.0) * 0.5 + 0.5;
	ripple = floor(ripple * 3.0 + speck * 0.6) / 3.0;
	vec3 silt = mix(vec3(0.012, 0.014, 0.020), vec3(0.025, 0.028, 0.037), ripple * 0.7 + step(0.9, speck) * 0.7) * mix(0.8, 1.15, n2.r);
	if (OUTPUT_IS_SRGB) silt *= 2.6;           // the simple renderer mixes light darker
	silt = mix(silt, vec3(0.050, 0.048, 0.049) * mix(0.75, 1.2, n1.b) * mix(0.9, 1.1, speck), calm * 0.8);      // the open floor is pale ash, so dark figures stand out on it
	silt = mix(silt, col * 0.8, 0.42 - calm * 0.1);             // the gravel shows through
	col = mix(col * mix(0.7, 1.15, smoothstep(2.9, 3.9, f0)) * vec3(0.98, 1.0, 1.08), silt, dust);
	col = mix(col, dot(col, vec3(0.30, 0.45, 0.25)) * CHAR, stone);
	float rough = 0.62;
	// water lies in the low cracks and in wide shallow pools, never on a slope
	float pool = smoothstep(0.50, 0.60, n1.b * 0.5 + n2.g * 0.62 - height * 0.35);
	float wet = max(pool, 0.35 * smoothstep(0.35, 0.1, height)) * smoothstep(0.93, 0.985, slope.y);
	vec3 em = vec3(0.0);

	float vein = 1.0 - smoothstep(0.004, 0.018, abs(n1.g - 0.5));
	vein *= smoothstep(0.55, 0.75, n2.b + anger * 0.22) * step(0.06, height);
	float beat = 0.6 + 0.4 * sin(TIME * (1.2 + anger * 2.0) + n2.r * 20.0);
	em += vein * CRACK * (0.25 + anger * 0.55 + wake * 0.3) * beat;

	float soil = smoothstep(0.22, 0.3, d.r);
	float lip = smoothstep(0.14, 0.22, d.r) - soil;
	vec3 s = textureGrad(soil_tex, p / tile, dx / tile, dy / tile).rgb;
	float ember = smoothstep(0.35, 0.7, s.r - s.b) * smoothstep(0.55, 0.85, s.r) * smoothstep(0.50, 0.60, n1.b);      // in patches, not everywhere
	s = mix(s, vec3(0.080, 0.034, 0.022), 0.45 * smoothstep(3.7, 3.0, f0));
	col = mix(col * (1.0 - lip * 0.6), s * 0.55 * mix(0.6, 1.1, n1.r), soil);
	em += soil * ember * vec3(0.9, 0.28, 0.04) * 0.7;
	wet *= 1.0 - soil;
	vec2 bank = vec2(texture(cells, (at + vec2(0.5, 0.0)) * 0.5 / map_cells + (n1.rg - 0.5) * 1.3 / map_cells).r, texture(cells, (at + vec2(0.0, 0.5)) * 0.5 / map_cells + (n1.rg - 0.5) * 1.3 / map_cells).r) - d.r;
	wet *= 1.0 - dust * 0.85;
	fall -= bank * 1.6;                        // fields lie a little lower than the stone around them

	if (steep > 0.0) {                         // the side of a terrace: layered stone, drawn from the side so it isn't smeared
		vec2 uv = abs(slope.x) > abs(slope.z) ? wp.zy : wp.xy;
		vec3 face = texture(rock_tex, grid64(uv, fwidth(uv)) / tile * 1.3).rgb;
		float band = 0.62 + 0.38 * smoothstep(-0.3, 0.2, sin(wp.y * 5.5 + sin(wp.x * 0.7 + wp.z * 0.5) * 1.6));
		face = mix(face, dot(face, vec3(0.30, 0.45, 0.25)) * CHAR, stone);
		col = mix(col, face * 1.05 * band, steep);
		em *= 1.0 - steep;
		rough = mix(rough, 0.5, steep);
		height = mix(height, dot(face, vec3(0.66)), steep);
	}

	vec2 off = abs(at - wear_mid);
	if (max(off.x, off.y) < wear_size * 0.5 - 1.0) {                              // tyre tracks: pressed flat, a little wet
		float rut = texture(wear, p / wear_size).r * inside;
		rut = smoothstep(0.02, 0.75, rut) * (0.65 + 0.35 * step(0.45, fract((p.x + p.y) * 3.0)));
		col *= 1.0 - rut * 0.62;
		col += rut * vec3(0.030, 0.026, 0.024);
		em *= 1.0 - rut * 0.8;
		wet = max(wet, rut * 0.55);
	}

	// what companies laid down: steel plates and ploughed rows
	ivec2 pc = ivec2(floor(cell));
	vec4 pd = pad_at(pc);
	float trim = 0.0;
	if (pd.a > 0.25) {
		vec2 f2 = fract(cell) * 2.0;
		float e = 99.0;
		if (distance(pad_at(pc - ivec2(1, 0)), pd) > 0.05) e = min(e, f2.x);
		if (distance(pad_at(pc + ivec2(1, 0)), pd) > 0.05) e = min(e, 2.0 - f2.x);
		if (distance(pad_at(pc - ivec2(0, 1)), pd) > 0.05) e = min(e, f2.y);
		if (distance(pad_at(pc + ivec2(0, 1)), pd) > 0.05) e = min(e, 2.0 - f2.y);
		if (pd.a > 0.75) {
			vec2 t = abs(fract(p) - 0.5);
			float seam = step(0.47, max(t.x, t.y));
			float rivet = step(0.40, t.x) * step(0.40, t.y) * step(max(t.x, t.y), 0.45);
			float n = fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5);
			col = vec3(0.060, 0.068, 0.085) * (0.7 + 0.6 * n) * mix(0.75, 1.15, n1.r) * (1.0 - seam * 0.6) + rivet * 0.05;
			rough = 0.34 + 0.25 * n1.g;
			wet = max(smoothstep(0.52, 0.6, n1.b), 0.25);
			trim = step(0.08, e) * step(e, 0.2) * step(0.35, fract((p.x + p.y) * 0.75));
			if (pd.a < 0.95) {                     // indoors (5.17): dry floor plates a metre and a half wide in the colour of the room, bright enough to see who stands there
				vec2 big = abs(fract(p / 2.0) - 0.5);
				float gap = step(0.485, max(big.x, big.y));
				float bolt = step(0.43, big.x) * step(0.43, big.y) * step(max(big.x, big.y), 0.465);
				float m = fract(sin(dot(floor(p / 2.0), vec2(39.35, 11.14))) * 24634.6);
				float scuff = smoothstep(0.52, 0.66, n1.b + (speck - 0.5) * 0.12);
				col = pd.rgb * (0.8 + 0.3 * m) * mix(0.82, 1.12, n1.r) * (1.0 - scuff * 0.35) * (1.0 - gap * 0.7) + bolt * 0.06;
				col *= mix(0.55, 1.0, smoothstep(0.0, 0.7, e));      // darker along the walls
				rough = 0.7;
				wet = 0.0;
				trim = 0.0;
			}
		} else {
			float row = fract(p.y);
			float ridge = smoothstep(0.05, 0.4, row) * smoothstep(1.0, 0.65, row);
			col = s * mix(0.12, 0.6, ridge);
			em += ember * ridge * vec3(0.9, 0.3, 0.04) * 0.6;
			rough = 0.85;
			wet = 0.0;
			trim = step(0.04, e) * step(e, 0.1) * 0.6;
		}
	}
	col *= 1.0 - wet * 0.62;
	rough = mix(rough, 0.24, wet);
	col *= 1.0 - d.b * 0.45 * (1.0 - steep);

	float water = smoothstep(0.42, 0.5, d.g);
	float shore = smoothstep(0.3, 0.44, d.g) - water;
	float wave = 1.0;
	if (water > 0.0) {
		wave = texture(noise_tex, big_p * 0.05 + vec2(TIME * 0.012, TIME * 0.02)).r + texture(noise_tex, big_p * 0.09 - vec2(TIME * 0.02, 0.0)).g;
		col = mix(col, vec3(0.004, 0.012, 0.022), water);
		rough = mix(rough, 0.16, water);
		em = em * (1.0 - water) + water * (smoothstep(0.022, 0.0, abs(wave - 1.0)) * vec3(0.10, 0.17, 0.26) + (1.0 - smoothstep(0.5, 0.58, d.g)) * vec3(0.07, 0.12, 0.18) * (0.7 + 0.3 * sin(TIME + p.x)));
	}
	col *= 1.0 - shore * 0.6;

	vec2 cl = cell / 8.0;
	ivec2 ci = ivec2(floor(cl));
	vec2 f = fract(cl) * 16.0;
	vec4 me = owner(ci);
	if (me.a > 0.0) {
		float e8 = min(min(edge(me, ci - ivec2(1, 0), f.x), edge(me, ci + ivec2(1, 0), 16.0 - f.x)), min(edge(me, ci - ivec2(0, 1), f.y), edge(me, ci + ivec2(0, 1), 16.0 - f.y)));
		float dash = step(0.3, fract((p.x + p.y) * 0.4));
		float line = step(e8, 0.13) * dash + exp(-e8 * 2.4) * 0.07;
		em += me.rgb * (line * 0.7 + build_k * 0.016) * (1.0 - water * 0.6);
	}
	em += pd.rgb * trim * 0.45;

	if (build_k > 0.01) {
		vec2 g = 0.5 - abs(fract(cell) - 0.5);
		float grid = step(min(g.x, g.y), 0.02);
		vec2 g8 = min(f, 16.0 - f);
		float big = step(min(g8.x, g8.y), 0.09);
		ivec2 most = textureSize(cells, 0) - 1;
		vec4 raw = texelFetch(cells, clamp(pc, ivec2(0), most), 0);
		float hatch = step(0.55, fract((p.x + p.y) * 0.9));
		vec3 b = vec3(0.30, 0.45, 0.65) * (grid * 0.22 + big * 0.5);
		b += step(0.25, raw.r) * vec3(1.0, 0.42, 0.08) * (0.05 + 0.12 * hatch);
		b += step(0.5, raw.g) * vec3(0.05, 0.25, 0.5) * 0.3 * hatch;
		if (help_k > 0.01) {
			vec4 hp = texelFetch(help, clamp(pc, ivec2(0), most), 0);
			vec2 fc = fract(cell);
			if (hp.r > 0.02) {                    // good spots: brighter, denser stripes, and a plus on the best
				float k = hp.r;
				float stripe = step(1.0 - mix(0.16, 0.62, k), fract((p.x - p.y) * 1.25));
				vec2 c0 = abs(fc - 0.5);
				float plus = step(0.72, k) * max(step(c0.x, 0.035) * step(c0.y, 0.17), step(c0.y, 0.035) * step(c0.x, 0.17));
				vec3 hc = mix(vec3(0.10, 0.34, 0.42), vec3(0.22, 1.0, 0.55), smoothstep(0.1, 0.9, k));
				b = b * 0.4 + hc * ((0.05 + 0.30 * stripe) * mix(0.4, 1.0, k) + plus * 0.9);
			}
			if (hp.g > 0.02) {                    // the ore itself breathes
				float beat = 0.55 + 0.45 * sin(TIME * 4.0 + (p.x + p.y) * 0.35);
				float ring = step(0.40, max(abs(fc.x - 0.5), abs(fc.y - 0.5)));
				b += vec3(1.0, 0.78, 0.25) * hp.g * beat * (0.14 + 0.35 * ring);
			}
		}
		em += b * build_k * inside * 0.42;
		col *= 1.0 + build_k * 0.6;
	}
	float gone = smoothstep(0.45, 0.95, texture(closed, (cl + 1.0) / vec2(textureSize(closed, 0))).r + (n1.r - 0.5) * 0.25);      // land nobody may enter yet
	col *= 1.0 - gone * 0.85;
	em *= 1.0 - gone;
	wet *= 1.0 - gone;
	if (pd.a > 0.75) {                         // plates are laid level
		fall = vec2(0.0);
		shade = 0.0;
	}
	shade *= 1.0 - water;
	fall *= 1.0 - water;
	col *= 1.0 - shade * 0.55;
	if (depth > 0.01) {                        // dark in the gaps, and in the shadow of a stone
		float open = smoothstep(-0.05, 0.6, own + sand * 0.4) * mix(mix(0.62, 0.78, calm), mix(1.1, 1.62, calm), top);
		col *= mix(1.0, mix(0.30, 1.12, open), flat_k) * mix(0.42, 1.0, lit);
		col += col * smoothstep(0.62, 0.95, own) * 0.35 * (1.0 - soil_k);
		col += col * clamp(dot(-tilt, MOON) * 0.9 - 0.15, 0.0, 1.0) * lit * (1.0 - soil_k);      // broken edges that face the moon catch it
	}
	vec2 bite = vec2(0.0);
	if (crisp && pd.a < 0.25 && water < 0.5 && foot < 0.07) {      // as finely cut as whoever walks on it: hair cracks with a bright lip, grit that glints
		vec4 g1 = texture(noise_tex, at * 0.37 + n1.rg * 0.15);
		float dd = abs(g1.r - 0.5);
		float sharp = smoothstep(0.07, 0.03, foot) * (1.0 - steep) * (1.0 - dust * 0.55);
		float crack = (1.0 - smoothstep(0.008, 0.020 + foot * 0.3, dd)) * smoothstep(0.42, 0.55, n2.b + n1.r * 0.3 - 0.1) * sharp;
		float lipp = smoothstep(0.016, 0.024, dd) * (1.0 - smoothstep(0.028, 0.044 + foot * 0.3, dd)) * smoothstep(0.42, 0.55, n2.b + n1.r * 0.3 - 0.1) * sharp;
		col *= mix(1.0, mix(0.74, 1.30, smoothstep(0.34, 0.66, g1.g)), sharp) * (1.0 - crack * 0.65);
		col += (col * 1.1 + 0.010) * lipp * (1.0 - soil_k * 0.7);
		col += step(0.988, speck) * sharp * vec3(0.10, 0.10, 0.115) * (1.0 - soil_k);
		bite = (g1.rb - 0.5) * 0.7 * sharp;
	}
	col *= 1.0 + way * 0.55;
	ALBEDO = col * mix(0.60, 0.52, calm) * mix(OUTPUT_IS_SRGB ? pow(tint, vec3(0.4)) : tint, vec3(1.0), step(0.75, pd.a));
	if (OUTPUT_IS_SRGB) ALBEDO = ALBEDO * 1.35 + 0.012 * (1.0 - gone);           // its dark ends in black much sooner, and dark figures must not stand on black
	EMISSION = em;
	ROUGHNESS = max(rough, 0.42 * (1.0 - water));
	SPECULAR = mix(0.2, mix(0.10, 0.5, water), max(wet, water));
	float bump = mix(1.1, 0.35, wet);
	bump *= 1.0 - dust * 0.6;
	bump *= mix(1.0, 0.35, flat_k);
	vec3 nn = normalize(slope + vec3(bite.x, 0.0, bite.y) + vec3(-tilt.x, 0.0, -tilt.y) * 1.15 * (1.0 - steep) + vec3(-fall.x, 0.0, -fall.y) * 1.25 + vec3((n1.r - 0.5) * bump + (height - 0.3) * (1.0 - wet) * 0.6 * (1.0 - flat_k) + (wave - 1.0) * water * 0.5, 0.0, (n1.b - 0.5) * bump));
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
