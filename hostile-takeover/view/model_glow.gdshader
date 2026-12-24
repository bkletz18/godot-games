shader_type spatial;
// Light in the air around a building's lamps: halos, cones down the walls, patches on flat things. Stepped like pixel art.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "height.gdshaderinc"
uniform float dim = 1.0;                  // a woken boss takes the lamps' light away
instance uniform vec4 i_fx : instance_index(0) = vec4(0.0, 1.0, 0.0, 0.0);
instance uniform vec4 i_tint : instance_index(2) = vec4(1.0, 1.0, 1.0, 0.0);
varying flat float kind;
varying flat float side;
varying float wz;
varying vec2 at;

void vertex() {
	kind = floor(CUSTOM0.x);
	side = 1.4;
	at = UV;
	if (kind == 2.0) {
		float r = fract(CUSTOM0.x) * 10.0;
		side = r * 2.0;
		vec2 o = (UV - 0.5) * 2.0 * r;
		VERTEX += vec3(o.x, 0.0, 0.0) + vec3(0.0, -0.643, 0.766) * o.y * 1.05;      // it faces the camera, which never turns
		VERTEX += normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz) * (0.2 + r * 0.75);      // and stands a little in front
	}
	if (kind == 4.0) {                                     // a dome's outline: the oval that the camera sees
		float high = floor(UV.y * 0.5) / 20.0 * 1.4;
		at.y = mod(UV.y, 2.0);
		float r = fract(CUSTOM0.x) * 10.0;
		side = r * 2.0;
		vec2 o = (at - 0.5) * 2.2 * vec2(r, length(vec2(high * 0.643, r * 0.766)));
		VERTEX += vec3(o.x, 0.0, 0.0) + vec3(0.0, -0.643, 0.766) * o.y;
	}
	VERTEX.y += land_h(MODEL_MATRIX[3].xz);
	wz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).z;
}

void fragment() {
	if (hides_player(SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy, wz)) discard;
	vec2 u = clamp((floor(at * side * 24.0) + 0.5) / (side * 24.0), 0.0, 1.0);      // with MSAA it can lie just outside, and the root of less than nothing is a blinding dot
	float k;
	if (kind == 1.0) {
		float w = abs(u.x - 0.5) * 2.0 / mix(0.32, 1.0, sqrt(u.y));
		k = smoothstep(1.0, 0.25, w) * pow(1.0 - u.y, 1.5);
	} else if (kind == 2.0) {
		float d = length(u - 0.5) * 2.0;
		k = pow(max(1.0 - d, 0.0), 2.4) * 0.45 + pow(max(1.0 - d * 2.2, 0.0), 2.0) * 0.5;
	} else if (kind == 4.0) {
		float d = length(u - 0.5) * 2.2;
		k = (smoothstep(0.90, 0.985, d) * step(d, 1.0) + 0.10 * smoothstep(0.5, 1.0, d) * step(d, 1.0) + smoothstep(1.1, 1.0, d) * step(1.0, d) * 0.35) * smoothstep(0.56, 0.42, u.y);
	} else {
		k = pow(max(1.0 - length(u - 0.5) * 2.0, 0.0), 1.5);
	}
	float broken = i_fx.z > 0.45 ? step(0.62, fract(sin(floor(TIME * 11.0) * 12.9898) * 43758.5453)) * i_fx.z : 0.0;
	ALBEDO = COLOR.rgb * COLOR.a * k * i_fx.y * (1.0 - broken) * (1.0 - i_tint.a * 0.7) * dim;
}
