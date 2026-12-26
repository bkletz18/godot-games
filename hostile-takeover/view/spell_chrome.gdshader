shader_type spatial;
// The solid things of the spells: swords, shards, coins, rocks, mines, the coil, the magnet. One draw for each shape. They need no lamp: chrome mirrors a sky of ink and bone.
// custom: finish (0 chrome 1 ice 2 gold 3 burning rock 4 ghost), glow, gone (0 whole .. 1 dissolved), seed. UV.x of the mesh: 0 metal, 1 in the spell's own colour, 0.5 dark grip,
// 2 the skin of a wing (UV.y: 1 at its edge), 3 horn, 4 light, 5 riveted hull, 6 scales
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;
#include "height.gdshaderinc"
uniform float stretch = 1.555;
varying flat vec4 cu;
varying flat vec4 co;
varying vec3 own;

void vertex() {
	cu = INSTANCE_CUSTOM;
	co = COLOR;
	own = VERTEX;
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	w.y = w.y * stretch + land_h(MODEL_MATRIX[3].xz);
	VERTEX = (VIEW_MATRIX * w).xyz;
	vec3 n = mat3(MODEL_MATRIX) * NORMAL;
	NORMAL = (VIEW_MATRIX * vec4(length(n) > 0.0001 ? normalize(n) : vec3(0.0, 1.0, 0.0), 0.0)).xyz;
}

float hash2(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}
float vein(vec2 p, float w) { return smoothstep(w, 0.0, abs(vn(p) * 0.65 + vn(p * 2.3 + 4.1) * 0.35 - 0.5)); }

void fragment() {
	if (cu.z > 0.001 && dither4(FRAGCOORD.xy) < cu.z) discard;
	vec3 n = normalize(NORMAL);
	if (n.z < 0.0) n = -n;               // seen from behind: no need for the corners to be in order
	int finish = int(cu.x + 0.5);
	int part = int(UV.x * 2.0 + 0.5);
	vec2 on = own.xy + own.zz * vec2(0.71, 0.37);      // a place on the thing, for all that is drawn on it
	float grain = vn(on * vec2(34.0, 9.0) + cu.w);
	float rim = 1.0 - abs(n.z);
	float t = n.y * 0.42 + n.x * -0.2 + 0.5 + 0.16 * (vn(on * 4.0 + cu.w) - 0.5) + 0.05 * (grain - 0.5);
	float sky = 0.10 + 0.30 * smoothstep(0.0, 0.36, t) - 0.34 * smoothstep(0.40, 0.46, t) + 0.80 * smoothstep(0.56, 0.72, t) + 0.35 * smoothstep(0.86, 0.95, t);
	sky = max(sky, 0.03);
	vec3 rgb = vec3(0.96, 0.95, 0.91) * sky * (0.86 + 0.20 * grain);
	float worn = vein(on * vec2(4.0, 11.0) + cu.w * 3.0, 0.022);
	rgb *= 1.0 - 0.30 * worn;                              // scratches
	if (finish == 1) {                                     // ice: deep inside, with cracks that catch the light and a crust of frost
		float deep = smoothstep(0.1, 0.9, t);
		float crack = vein(on * 3.2 + n.xy * 0.5 + cu.w, 0.05);
		float crust = smoothstep(0.52, 0.80, vn(on * 13.0) * 0.55 + vn(on * 5.0 + 9.0) * 0.45) * (0.4 + 0.6 * t);
		rgb = mix(co.rgb * co.rgb * 0.20, co.rgb * 0.92, deep) + vec3(1.0) * smoothstep(0.80, 0.92, t) * 0.7;
		rgb = mix(rgb, vec3(0.90, 0.97, 1.0), crust * 0.55) + mix(co.rgb, vec3(1.0), 0.6) * crack * 0.55;
	} else if (finish == 2) {
		rgb = mix(vec3(0.16, 0.07, 0.01), vec3(1.0, 0.72, 0.20), min(1.0, sky * (0.85 + 0.25 * grain))) + vec3(1.0, 0.9, 0.6) * smoothstep(0.8, 1.1, sky) * 0.6;
		rgb *= 1.0 - 0.5 * worn;
	} else if (finish == 3) {
		float hot = max(vein(on * 3.1 + cu.w, 0.11), vein(own.yz * 2.7 - cu.w, 0.09)) * (0.75 + 0.25 * sin(TIME * 9.0 + own.x * 5.0));
		rgb = vec3(0.10, 0.085, 0.09) * (0.35 + sky * 1.4) * (0.6 + 0.8 * vn(on * 15.0)) + mix(co.rgb, vec3(1.0, 0.9, 0.6), hot * 0.45) * (hot * 1.7 + rim * rim * 1.1) * cu.y;
	} else if (finish == 4) {
		rgb = mix(rgb * 0.55 + co.rgb * 0.22, co.rgb * 1.5, rim * rim);
	}
	if (part == 2) {
		rgb = co.rgb * (0.25 + 0.95 * sky) * (0.75 + 0.35 * grain);
	} else if (part == 1) {
		rgb = (finish == 2 ? vec3(0.17, 0.085, 0.02) : vec3(0.09, 0.08, 0.085)) * (0.5 + 1.6 * sky) * (0.7 + 0.6 * grain);
	} else if (part == 4) {                                // the skin of a wing: light shines through it, veins run in it, its edge is in rags
		float edge = UV.y;
		float rag = vn(on * 5.5 + 3.0) * 0.6 + vn(on * 13.0) * 0.4;
		if (edge + (rag - 0.5) * 0.30 > 0.985) discard;
		float veins = max(vein(on * vec2(3.4, 1.0), 0.035), vein(on * vec2(6.0, 2.4) + 8.0, 0.04) * 0.6);
		float through = 0.30 + 0.55 * edge + 0.25 * (vn(on * 1.7 + TIME * 0.5) - 0.5);
		rgb = mix(co.rgb * co.rgb * 0.16, co.rgb * 0.80, clamp(through * (0.55 + 0.7 * smoothstep(0.2, 0.8, t)), 0.0, 1.0));
		rgb *= 1.0 - 0.50 * veins;
		rgb += mix(co.rgb, vec3(1.0), 0.65) * smoothstep(0.80, 0.98, edge + (rag - 0.5) * 0.30) * 0.8;
	} else if (part == 6) {                                // horn: dark at its root, rings round it, pale at its point
		float ring = 0.5 + 0.5 * sin(length(own) * 42.0 + 3.0 * vn(on * 3.0));
		rgb = mix(co.rgb * 0.16 + 0.05, mix(co.rgb, vec3(1.0, 0.99, 0.95), 0.72), smoothstep(0.02, 0.75, UV.y * 0.55 + t * 0.55)) * (0.72 + 0.28 * ring) + vec3(1.0) * smoothstep(0.84, 0.95, t) * 0.5;
	} else if (part == 8) {                                // light
		rgb = mix(co.rgb, vec3(1.0), 0.10 + 0.45 * n.z * n.z) * (1.05 + 0.25 * sin(TIME * 13.0 + cu.w * 2.0));
	} else if (part == 10) {                               // a hull: plates with rivets, some darker than others, soot and scratches
		vec2 m = own.xy * vec2(11.0, 5.5) + vec2(own.z * 9.0, 0.0);
		m.y = m.y * (0.7 + 0.8 * hash2(vec2(floor(m.x), 2.0))) + hash2(vec2(floor(m.x), 8.0));
		vec2 f = abs(fract(m) - 0.5);
		float seam = max(smoothstep(0.455, 0.485, f.x), smoothstep(0.475, 0.490, f.y));
		float rivet = smoothstep(0.07, 0.03, length(vec2(f.x - 0.38, (fract(m.y * 5.0) - 0.5) * 0.4)));
		float tone = hash2(floor(m) + 3.0);
		rgb = mix(vec3(0.10, 0.10, 0.115), vec3(0.62, 0.63, 0.66), clamp(sky * 0.95, 0.0, 1.0)) * (0.66 + 0.46 * tone) * (0.86 + 0.2 * grain);
		rgb = mix(rgb, rgb * 0.22, seam) + vec3(0.32) * rivet * sky;
		rgb *= 1.0 - 0.45 * smoothstep(0.45, 0.8, vn(on * vec2(9.0, 2.5) + 5.0));
	} else if (part == 12) {                               // scales that lie over each other, light between them, plates on the belly
		bool belly = own.z < -0.17 - 0.1 * own.x * own.x;
		float round_ = atan(own.x, own.z + 0.05) * 18.0 / 6.28318;
		vec2 m = belly ? vec2(0.5, -own.y * 6.5) : vec2(round_, -own.y * 6.4);
		float row = floor(m.y);
		m.x += belly ? 0.0 : 0.5 * mod(row, 2.0);
		vec2 f = vec2(fract(m.x) - 0.5, fract(m.y));
		float reach = belly ? f.y : f.y + 1.5 * f.x * f.x;      // 1 at the free edge of the scale
		float over = step(1.0, reach);                          // here the next row shows
		float tone = hash2(vec2(floor(m.x) + over * 5.0, row + over));
		float lift = belly ? f.y : clamp(reach - over, 0.0, 1.0);
		float bump = t + 0.30 * (lift - 0.45) + 0.16 * (tone - 0.5) - 0.35 * f.x * n.x;
		vec3 dark = co.rgb * co.rgb * co.rgb * 0.16 + vec3(0.010, 0.016, 0.035);
		rgb = mix(dark, belly ? mix(co.rgb, vec3(1.0), 0.45) * 0.75 : co.rgb * 0.80, smoothstep(0.25, 0.95, bump));
		rgb += mix(co.rgb, vec3(1.0), 0.6) * smoothstep(0.80, 0.98, lift) * (1.0 - over) * (0.15 + 0.5 * smoothstep(0.4, 0.9, t));
		float gap = smoothstep(0.16, 0.0, lift);
		float pulse = pow(0.5 + 0.5 * sin(TIME * 7.0 - cu.w * 0.55 + own.y * 2.0), 3.0);      // a light that runs down its body
		rgb = mix(rgb, co.rgb * (0.05 + 1.5 * pulse), gap * (belly ? 0.35 : 0.8));
	}
	if (finish != 3 && part != 8) {
		float lit = part == 12 || part == 4 || part == 6 ? 0.25 : 1.0;      // what is drawn finely is not washed out
		rgb += (finish == 0 || finish == 4 ? mix(co.rgb, vec3(1.0), 0.45) * (pow(rim, 2.5) + 0.12 * lit) : co.rgb * (pow(rim, 2.5) * 0.7 + 0.35 * lit)) * cu.y;
	}
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	rgb = pow(max(rgb, vec3(0.0)), vec3(1.55));      // Forward+ mixes light, not screen colours: the same numbers come out paler there
#endif
	ALBEDO = rgb;
}
