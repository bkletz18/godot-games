shader_type spatial;
// The solid things of the spells: swords, shards, coins, rocks, mines, the coil, the magnet. One draw for each shape. They need no lamp: chrome mirrors a sky of ink and bone.
// custom: finish (0 chrome 1 ice 2 gold 3 burning rock 4 ghost), glow, gone (0 whole .. 1 dissolved), seed. UV.x of the mesh: 0 metal, 1 in the spell's own colour, 0.5 dark grip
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

void fragment() {
	if (cu.z > 0.001 && dither4(FRAGCOORD.xy) < cu.z) discard;
	vec3 n = normalize(NORMAL);
	if (n.z < 0.0) n = -n;               // seen from behind: no need for the corners to be in order
	int finish = int(cu.x + 0.5);
	float rim = 1.0 - abs(n.z);
	float t = n.y * 0.42 + n.x * -0.2 + 0.5 + 0.1 * sin(own.y * 17.0 + own.x * 9.0 + own.z * 7.0 + cu.w);
	float sky = 0.10 + 0.30 * smoothstep(0.0, 0.36, t) - 0.34 * smoothstep(0.40, 0.46, t) + 0.80 * smoothstep(0.56, 0.72, t) + 0.35 * smoothstep(0.86, 0.95, t);
	sky = max(sky, 0.03);
	vec3 rgb = vec3(0.96, 0.95, 0.91) * sky;
	if (finish == 1) {
		float deep = smoothstep(0.1, 0.9, t);
		rgb = mix(co.rgb * co.rgb * 0.28, co.rgb, deep) + vec3(1.0) * smoothstep(0.78, 0.9, t) * 0.7;
	} else if (finish == 2) {
		rgb = mix(vec3(0.16, 0.07, 0.01), vec3(1.0, 0.72, 0.20), min(1.0, sky)) + vec3(1.0, 0.9, 0.6) * smoothstep(0.8, 1.1, sky) * 0.6;
	} else if (finish == 3) {
		float w1 = sin(own.x * 8.0 + 2.2 * sin(own.y * 6.0 + cu.w) + own.z * 3.0);
		float w2 = sin(own.y * 9.0 + 2.0 * sin(own.z * 7.0 + cu.w) - own.x * 4.0);
		float hot = max(smoothstep(0.24, 0.06, abs(w1)), smoothstep(0.20, 0.05, abs(w2))) * (0.75 + 0.25 * sin(TIME * 9.0 + own.x * 5.0));
		rgb = vec3(0.10, 0.085, 0.09) * (0.35 + sky * 1.4) + co.rgb * (hot * 1.7 + rim * rim * 1.1) * cu.y;
	} else if (finish == 4) {
		rgb = mix(rgb * 0.55 + co.rgb * 0.22, co.rgb * 1.5, rim * rim);
	}
	if (UV.x > 0.75) rgb = co.rgb * (0.25 + 0.95 * sky);
	else if (UV.x > 0.25) rgb = vec3(0.09, 0.08, 0.085) * (0.5 + 1.6 * sky);
	if (finish != 3) rgb += (finish == 0 || finish == 4 ? mix(co.rgb, vec3(1.0), 0.45) * (pow(rim, 2.5) + 0.12) : co.rgb * (pow(rim, 2.5) * 0.7 + 0.35)) * cu.y;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	rgb = pow(max(rgb, vec3(0.0)), vec3(1.55));      // Forward+ mixes light, not screen colours: the same numbers come out paler there
#endif
	ALBEDO = rgb;
}
