shader_type spatial;
// Every 3D building, one draw each. The pictures come from one atlas; UV counts texels on the face and CUSTOM0 says which tile to repeat.
// See model_kit.gd for the vertex data.
render_mode specular_disabled;

uniform sampler2D atlas : source_color, filter_nearest_mipmap, repeat_disable;
uniform sampler2D glow : source_color, filter_nearest_mipmap, repeat_disable;   // a: 1 plain, 0.5 company paint
uniform bool fine = false;                             // the buildings out on the land: four points a texel, cut lines and polished metal (tools/works_tiles.py)
uniform sampler2D cut : filter_linear_mipmap_anisotropic, repeat_disable;      // which way each point leans, blue = how much it is polished metal
uniform sampler2D fine_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D fine_glow : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 atlas_size = vec2(1024.0, 512.0);
uniform float dim = 1.0;                               // a woken boss takes the lamps' light away
uniform float lift = 0.10;                             // a little light of its own, so it stays readable in the dark like the cards do
instance uniform vec4 i_fx : instance_index(0) = vec4(0.0, 1.0, 0.0, 0.0);     // white flash, how lit the lamps are, damage 0..1, seconds it has been running
instance uniform vec4 i_color : source_color, instance_index(1) = vec4(0.18, 0.95, 0.84, 1.0);
instance uniform vec4 i_tint : instance_index(2) = vec4(1.0, 1.0, 1.0, 0.0);   // the ghost while placing: colour and how much of it
instance uniform vec4 i_edge : instance_index(3) = vec4(0.0);                  // glowing edges: colour and strength
instance uniform float i_aim : instance_index(4) = 1.57;                       // a gun's direction on the map, radians
varying flat vec4 tile;
varying vec3 wp;
varying vec3 wn;
varying flat float flick;

#include "height.gdshaderinc"
#include "chrome.gdshaderinc"

vec2 turned(vec2 v, float a) { return vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a)); }

void vertex() {
	tile = CUSTOM0;
	float kind = floor(CUSTOM1.w);
	float t = i_fx.w * fract(CUSTOM1.w) * 8.0;
	vec3 p = CUSTOM1.xyz;
	flick = 0.0;
	if (kind == 1.0) {
		VERTEX.xz = p.xz + turned(VERTEX.xz - p.xz, t * TAU);
		NORMAL.xz = turned(NORMAL.xz, t * TAU);
	} else if (kind == 2.0) {
		float s = 1.4;                                 // heights are stretched, so the wheel turns in its own round space
		vec3 ax = normalize(vec3(NORMAL.x, 0.0, NORMAL.z));     // only for flat upright wheels: they turn about the way they face
		vec3 sx = vec3(ax.z, 0.0, -ax.x);
		vec3 d = VERTEX - p;
		vec2 q = turned(vec2(dot(d, sx), d.y / s), t * TAU);
		VERTEX = p + ax * dot(d, ax) + sx * q.x + vec3(0.0, q.y * s, 0.0);
	} else if (kind == 3.0) {
		UV.x -= t * tile.z;
	} else if (kind == 4.0) {
		VERTEX.xz = p.xz + turned(VERTEX.xz - p.xz, i_aim);
		NORMAL.xz = turned(NORMAL.xz, i_aim);
	} else if (kind == 5.0) {
		UV.y -= t * tile.w;
	} else if (kind == 6.0) {
		float up = VERTEX.y - p.y;
		VERTEX.x += sin(TIME * 9.0 + up * 3.0) * 0.07 * up;
		VERTEX.y = p.y + up * (0.86 + 0.14 * sin(TIME * 13.0) + 0.08 * sin(TIME * 31.0)) * mix(0.35, 1.0, clamp(i_fx.y, 0.0, 1.0));
	} else if (kind == 7.0) {
		VERTEX.y += sin(t * TAU) * 0.12;
	} else if (kind == 8.0) {
		float out_x = length(VERTEX.xz - p.xz);            // metres from the pole
		float wind = TIME * 5.2 + MODEL_MATRIX[3].x;
		float much = smoothstep(0.1, 1.0, out_x) * (0.75 + 0.25 * sin(TIME * 0.7));
		VERTEX.z += sin(wind - out_x * 5.5) * 0.17 * much;
		VERTEX.y += (sin(wind * 0.8 - out_x * 4.5) * 0.09 - 0.05) * much;
		NORMAL = normalize(NORMAL + vec3(cos(wind - out_x * 5.5) * 0.7 * much, 0.0, 0.0));
		VERTEX.xy = p.xy + turned(VERTEX.xy - p.xy, -(0.10 * smoothstep(0.2, 0.4, i_fx.z) + 0.42 * smoothstep(0.55, 0.85, i_fx.z)));
	} else if (kind == 9.0) {
		float a = 0.16 * sin(TIME * 1.9 + MODEL_MATRIX[3].x) + 0.07 * sin(TIME * 3.1);
		VERTEX.xy = p.xy + turned(VERTEX.xy - p.xy, a);
	} else if (kind == 10.0) {
		float from = fract(CUSTOM1.w);
		float k = smoothstep(from, from + 0.22, i_fx.z);
		float up = VERTEX.y - p.y;
		float slack = 0.02 * sin(TIME * 2.3 + VERTEX.x * 2.0) * step(0.6, up) * up;      // the cloth breathes in the wind
		VERTEX.y = p.y + up * (1.0 - 0.52 * k) + slack;
		VERTEX.x += up * 0.42 * k;
	} else if (kind == 11.0) {
		VERTEX += p * i_aim;
	}
	if (i_fx.z > 0.45) flick = step(0.62, fract(sin(floor(TIME * 11.0) * 12.9898 + MODEL_MATRIX[3].x) * 43758.5453)) * smoothstep(0.45, 0.9, i_fx.z);
	VERTEX.y += land_h(MODEL_MATRIX[3].xz);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	if (!IN_SHADOW_PASS && hides_player(SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy, wp.z)) discard;
	vec2 q = clamp(mod(UV, tile.zw), vec2(fine ? 0.35 : 0.01), tile.zw - (fine ? 0.35 : 0.01));
	vec2 at = (tile.xy + q) / atlas_size;
	vec2 dx = dFdx(UV) / atlas_size;
	vec2 dy = dFdy(UV) / atlas_size;
	vec4 c = fine ? textureGrad(fine_atlas, at, dx, dy) : textureGrad(atlas, at, dx, dy);
	if (c.a < 0.5) discard;
	vec4 g = fine ? textureGrad(fine_glow, at, dx, dy) : textureGrad(glow, at, dx, dy);
	vec3 nn = normalize(wn);
	float metal = 0.0;
	if (fine) {
		vec3 lean = textureGrad(cut, at, dx, dy).rgb;
		metal = lean.b;
		vec3 px = dFdx(wp);
		vec3 py = dFdy(wp);
		vec2 ux = dFdx(UV);
		vec2 uy = dFdy(UV);
		float way = ux.x * uy.y - uy.x * ux.y;
		vec3 along = (px * uy.y - py * ux.y) * sign(way);
		vec3 down = (py * ux.x - px * uy.x) * sign(way);
		if (abs(way) > 1e-9) nn = normalize(nn + (normalize(along) * (lean.r - 0.5) + normalize(down) * (lean.g - 0.5)) * 2.2);
	}
	float paint = clamp((1.0 - g.a) * 2.0, 0.0, 1.0);
	float lum = max(c.r, max(c.g, c.b));
	c.rgb = mix(c.rgb, lum * mix(i_color.rgb, vec3(1.0), 0.08), paint);
	g.rgb = mix(g.rgb, g.rgb * i_color.rgb, paint);
	// a light line along the upper edges and a dark one below, one texel wide, as in the pictures
	float line = 0.0;
	if (UV2.x > 0.5) {
		vec2 e = min(UV, UV2 - UV);
		float w = max(fine ? 0.6 : 1.0, fwidth(UV.y));
		if (wn.y > 0.5) line = step(min(e.x, e.y), w);
		else {
			line = step(UV.y, w) * 0.8 + step(e.x, w) * step(w, UV.y) * 0.35;
			c.rgb *= 1.0 - 0.6 * step(UV2.y - UV.y, w) - 0.35 * step(w, UV.y) * step(UV.y, w * 2.5);
		}
	}
	c.rgb += line * (vec3(0.085, 0.095, 0.12) + c.rgb * 0.5) * (1.0 - smoothstep(0.2, 0.6, max(g.r, g.g))) * mix(0.5, 1.0, COLOR.a);
	float key = 0.80 + 0.42 * max(nn.y, 0.0) - 0.26 * nn.x * (1.0 - abs(nn.y));    // the light in the pictures: from above and the left
	g.rgb *= mix(0.55, 1.25, smoothstep(0.55, 1.15, key));
	float open = mix(0.30, 1.0, COLOR.a);
	float dead = i_fx.z;
	if (dead > 0.12) {                                  // soot in patches, and embers in the worst of it
		vec2 b = floor(wp.xz * 5.0 + wp.y * 3.1);
		float n = hash(floor(wp.xy * 2.3 + wp.z)) * 0.5 + hash(b) * 0.5;
		float burnt = smoothstep(1.0 - dead * 0.85, 1.05 - dead * 0.6, n);
		c.rgb *= mix(1.0, 0.18, burnt);
		g.rgb *= 1.0 - burnt * 0.8;
		g.rgb += vec3(1.0, 0.25, 0.03) * step(0.93, hash(floor(UV) + tile.xy)) * burnt * smoothstep(0.55, 0.9, dead) * (0.6 + 0.4 * sin(TIME * 5.0 + n * 40.0));
	}
	float lit = i_fx.y * (1.0 - flick * 0.85);
	g.rgb *= mix(dim, 1.0, paint);                    // company paint keeps its glow
	ALBEDO = mix(c.rgb, c.rgb * i_tint.rgb * 1.6, i_tint.a) * key * open;
	AO = mix(0.45, 1.0, COLOR.a);
	EMISSION = g.rgb * mix(0.05, 1.45, clamp(lit, 0.0, 1.0)) * max(1.0, lit) + c.rgb * COLOR.rgb * 2.5 * lit * dim + ALBEDO * lift
		+ vec3(1.0, 0.97, 0.92) * i_fx.x * 0.6 + i_tint.rgb * i_tint.a * 0.10 + i_edge.rgb * i_edge.a * line * 1.6;
	if (fine) {
		vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float still = 1.0 - clamp(max(g.r, max(g.g, g.b)) * 2.0, 0.0, 1.0);
		EMISSION += (c.rgb * 1.6 + 0.10) * night_sky(reflect(-look, nn)) * metal * metal * open * still * (1.0 - i_tint.a) * 0.9;
		NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	}
	ROUGHNESS = 1.0;
}

void light() {
	if (fine) DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.10 + 0.90 * clamp(dot(NORMAL, LIGHT), 0.0, 1.0)) / PI;
	else DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.25 + 0.75 * clamp(dot(NORMAL, LIGHT) * 0.6 + 0.4, 0.0, 1.0)) / PI;
}
