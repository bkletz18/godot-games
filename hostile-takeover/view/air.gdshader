shader_type spatial;
// Glowing things that hang in the air, one draw for all: beams, bubbles, flashes, bullets, cuts and the wires between fence posts.
// custom: kind, p, seed, extra. Kinds under 10 stand upright like sprites (0 beam 1 bubble 2 glow 3 burning rock 4 hard shell), the rest are lines from one end of the card to the other.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;
#include "height.gdshaderinc"
uniform float stretch = 1.555;
varying flat vec4 cu;
varying flat vec4 co;
varying flat float ln;

void vertex() {
	cu = INSTANCE_CUSTOM;
	co = COLOR;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 x = MODEL_MATRIX[0].xyz;
	vec3 y = MODEL_MATRIX[1].xyz;
	vec2 q = UV - 0.5;
	vec3 vp;
	if (cu.x < 9.5) {
		vec3 at = o + x * q.x - y * q.y;
		at.y = at.y * stretch + land_h(o.xz);
		vp = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	} else {
		vec3 a = o - x * 0.5;
		vec3 b = o + x * 0.5;
		a.y = a.y * stretch + land_h(a.xz);
		b.y = b.y * stretch + land_h(b.xz);
		vec3 va = (VIEW_MATRIX * vec4(a, 1.0)).xyz;
		vec3 vb = (VIEW_MATRIX * vec4(b, 1.0)).xyz;
		vec2 dir = vb.xy - va.xy;
		dir = length(dir) > 0.001 ? normalize(dir) : vec2(1.0, 0.0);
		vp = mix(va, vb, UV.x);
		vp.xy += vec2(-dir.y, dir.x) * q.y * length(y);
	}
	ln = length(x);
	VERTEX = vp;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float noise(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	int kind = int(cu.x + 0.5);
	float p = cu.y;
	vec3 rgb = vec3(0.0);
	float a = 0.0;
	if (kind == 0) {                       // beam
		float up = 1.0 - UV.y;
		float k = pow(max(0.0, 1.0 - abs(q.x)), 1.6) * pow(clamp(1.0 - up, 0.0, 1.0), 1.3);
		k += smoothstep(0.16, 0.0, abs(q.x)) * pow(clamp(1.0 - up, 0.0, 1.0), 2.0) * 0.9;
		k *= 0.8 + 0.2 * step(0.5, fract(up * 9.0 - TIME * 0.8 + cu.z));
		rgb = co.rgb * k;
	} else if (kind == 1) {                // bubble
		float d = length(q);
		float on = smoothstep(1.0, 0.97, d);
		vec2 h = floor(q * vec2(7.0, 8.0) + vec2(0.0, TIME * 0.6));
		float cell = step(0.72, noise(h)) * 0.16;
		float k = on * (pow(d, 5.0) * 0.9 + 0.06 + cell * d) + on * smoothstep(0.5, 0.0, length(q - vec2(-0.4, -0.45))) * 0.12;
		k *= p < 0.3 ? 0.55 + 0.45 * step(0.5, fract(TIME * 6.0)) : 1.0;      // stutters when nearly spent
		rgb = co.rgb * k;
		a = k * 0.25;
	} else if (kind == 2) {                // round glow
		float k = max(0.0, 1.0 - length(q));
		rgb = mix(co.rgb, vec3(1.0), k * k * 0.8) * k * k * 1.6;
	} else if (kind == 3) {                // falling rock on fire
		float d = length(q + 0.12 * vec2(noise(floor(q * 5.0)), noise(floor(q * 5.0) + 3.0)));
		float k = smoothstep(0.8, 0.6, d);
		float hot = step(0.55, noise(floor(q * 6.0) + floor(TIME * 9.0)));
		rgb = mix(vec3(0.16, 0.05, 0.03), co.rgb * 1.6, max(hot, smoothstep(0.35, 0.8, d))) * k + co.rgb * max(0.0, 1.0 - length(q)) * 0.7;
		a = k;
	} else if (kind == 4) {                // a hard shell of plates round a body: thin seams that fade towards the middle. p: how far it has grown up from the ground
		vec2 g = (floor(q * 72.0) + 0.5) / 72.0;
		float d = length(g);
		float up = 1.0 - UV.y;
		float on = step(d, 1.0) * step(up, p * 1.04);
		vec2 c = vec2(g.x * 1.25 + g.y, g.x * 1.25 - g.y) * 2.7;      // scales, set on their points
		vec2 f = abs(fract(c) - 0.5);
		float id = noise(floor(c) + cu.z);
		float seam = step(0.455, max(f.x, f.y));
		float rim = smoothstep(0.45, 1.0, d);
		float edge = step(0.955, d);
		float front = smoothstep(0.08, 0.0, p * 1.04 - up) * step(p, 0.99);
		float plate = step(0.72, id) * rim * rim * (0.6 + 0.4 * sin(TIME * 1.6 + id * 40.0));
		float k = on * (seam * rim * rim * rim * 0.5 + edge * 0.55 + plate * 0.07 + front * 0.8);
		rgb = mix(co.rgb, vec3(1.0), edge * 0.2 + front * 0.5) * k;
		a = 0.0;
	} else if (kind == 16) {               // a root over the ground with his light running down it. seed: metres from where the whole root starts
		float m = cu.z + UV.x * ln;
		float y = q.y - 0.36 * sin(m * 1.1) - 0.13 * sin(m * 3.7 + 1.0);
		float thick = 0.24 + 0.07 * sin(m * 5.0) + 0.05 * sin(m * 13.0);
		float wood = step(abs(y), thick);
		float skin = wood * step(thick - 0.09, abs(y));
		float vein = step(abs(y + 0.05 * sin(m * 8.0)), 0.06);
		float run = smoothstep(0.75, 1.0, fract(m * 0.09 + TIME * 0.7));
		float bark = 0.7 + 0.3 * step(0.5, noise(floor(vec2(m * 6.0, y * 9.0))));
		vec3 brown = vec3(0.030, 0.019, 0.015) * bark * (1.0 - 0.75 * skin) * (0.6 + 0.4 * step(y, 0.0));
		rgb = brown * wood * (1.0 - vein) + co.rgb * co.rgb * vein * (0.45 + 1.3 * run) * p;
		rgb += co.rgb * pow(max(0.0, 1.0 - abs(y) * 1.4), 2.0) * 0.07 * p * (0.4 + run) * (1.0 - wood);
		a = wood;
	} else if (kind == 10) {               // fence wire. p: 1 powered, 0 dead. extra: just shocked something
		float run = fract(UV.x * ln * 0.25 - TIME * (0.9 + cu.z) + cu.z * 7.0);
		float flick = 0.62 + 0.38 * step(0.12, noise(vec2(floor(TIME * 14.0), cu.z * 91.0)));
		float wob = p * 0.22 * sin(UV.x * ln * 9.0 + TIME * 23.0 + cu.z * 40.0) * (noise(vec2(floor(TIME * 20.0), floor(UV.x * ln * 3.0))) - 0.3);
		float core = smoothstep(0.20, 0.06, abs(q.y + wob));
		float glow = pow(max(0.0, 1.0 - abs(q.y)), 2.5) * 0.35;
		float on = p * flick;
		rgb = mix(vec3(0.10, 0.11, 0.14) * core, (mix(co.rgb, vec3(1.0), 0.45 + 0.5 * smoothstep(0.88, 1.0, run)) * core + co.rgb * glow) * (0.8 + smoothstep(0.88, 1.0, run)), on);
		a = core * mix(0.9, 0.35, p);
	} else if (kind == 11) {               // bullet with its trail, head at the far end
		float w = mix(0.25, 1.0, UV.x);
		float k = smoothstep(w, 0.0, abs(q.y)) * pow(max(UV.x, 0.0), 2.2) * smoothstep(1.0, 0.94, UV.x);
		rgb = mix(co.rgb, vec3(1.0), smoothstep(0.7, 1.0, UV.x) * 0.8) * k * 1.8;
	} else if (kind == 12) {               // a cut that opens and closes
		float w = sin(UV.x * PI) * (1.0 - p);
		float k = smoothstep(w, w * 0.25, abs(q.y)) * step(0.02, w) * step(abs(q.x), mix(0.35, 1.02, smoothstep(0.0, 0.25, p)));
		rgb = mix(co.rgb, vec3(1.0), smoothstep(w * 0.6, 0.0, abs(q.y))) * k * 1.8;
		a = k * 0.3;
	} else if (kind == 15) {               // a chain, link after link. extra: how taut, 0 hangs loose
		float n = UV.x * ln * 2.6;
		float sag = (1.0 - cu.w) * 0.25 * sin(UV.x * 3.14159);
		float y = q.y * 1.0 + sag;
		float f = fract(n) * 2.0 - 1.0;
		bool flat_link = mod(floor(n), 2.0) < 0.5;
		float o = flat_link ? length(vec2(f * 0.8, y * 1.25)) : abs(y) * 3.4 + max(0.0, abs(f) - 0.85) * 6.0;
		float on = flat_link ? step(o, 0.85) * step(0.42, o) : step(o, 0.8);
		float ink = step(length(vec2(f * 0.7, y)), 1.0);
		float sh = 0.55 + 0.6 * smoothstep(0.5, -0.6, y);
		rgb = mix(vec3(0.30, 0.31, 0.36) * sh, co.rgb * 1.05, p * (0.35 + 0.65 * step(0.0, -y))) * on;
		a = max(on, ink * 0.55 * step(abs(y), 0.9));
	} else if (kind == 14) {               // a stone spike, root to tip: shoots up, stands, sinks
		float up = min(1.0, p * 9.0) * (1.0 - smoothstep(0.75, 1.0, p));
		float w = (1.0 - UV.x / max(up, 0.01)) * 0.9;
		float on = step(abs(q.y), w) * step(UV.x, up);
		float side = q.y < 0.1 * sin(UV.x * 20.0) ? 1.0 : 0.45;
		rgb = co.rgb * on * (0.35 + 0.8 * UV.x) * side + vec3(1.0, 0.6, 0.25) * on * smoothstep(0.35, 0.0, UV.x) * (1.0 - p);
		a = on;
	} else if (kind == 17) {               // a sheet of paper, written on and sealed. p: how much red wax
		vec2 g = floor(vec2(UV.x, UV.y) * vec2(16.0, 12.0));
		float ink = step(0.5, mod(g.y, 2.0)) * step(1.5, g.x) * step(g.x, 9.0 + 4.0 * noise(vec2(g.y, cu.z))) * step(1.5, g.y) * step(g.y, 9.5);
		float seal = step(length((UV - vec2(0.8, 0.72)) * vec2(1.0, 0.75)), 0.15) * step(0.01, p);
		float hem = step(0.93, max(abs(q.x), abs(q.y)));
		rgb = mix(co.rgb * (0.62 - 0.5 * ink * 0.7), vec3(0.34, 0.012, 0.02), seal) * (1.0 - 0.45 * hem);
		a = 1.0;
	} else if (kind == 18) {               // a rod of metal, bone or ice, a at its root. p: how pointed it is at b
		float w = 1.0 - p * UV.x;
		float on = step(abs(q.y), w);
		float skin = step(w - 0.28, abs(q.y));
		float shine = smoothstep(0.35, 0.0, abs(q.y + 0.25 * w));
		rgb = co.rgb * (0.28 + 0.75 * shine) * (1.0 - 0.85 * skin) * on;
		a = on;
	} else if (kind == 19) {               // a clock's face. p: the hand, 0..1 round
		float d = length(q);
		float on = smoothstep(1.0, 0.97, d);
		float turn = fract(atan(q.x, -q.y) / 6.28318 + 1.0);
		float rim = step(0.84, d);
		float tick = step(0.66, d) * step(abs(fract(turn * 12.0 + 0.5) - 0.5), 0.09);
		float hand = step(abs(fract(turn - p + 0.5) - 0.5) * d * 6.28, 0.09) * step(d, 0.72);
		rgb = (mix(vec3(0.03, 0.025, 0.02), co.rgb, max(rim, tick)) + vec3(1.0, 0.92, 0.75) * hand * 0.9) * on;
		a = on * 0.8;
	} else {                               // rail beam
		float k = smoothstep(1.0 - p, 0.0, abs(q.y)) * (1.0 - p);
		float spiral = smoothstep(0.25, 0.0, abs(q.y - 0.7 * sin(UV.x * ln * 3.0 + p * 6.0))) * (1.0 - p) * 0.7;
		rgb = mix(co.rgb, vec3(1.0), k * k) * (k * 1.6 + spiral);
	}
	ALBEDO = rgb * co.a;
	ALPHA = a * co.a;
}
