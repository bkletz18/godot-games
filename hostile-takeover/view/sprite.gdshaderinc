// Upright pixel sprites. y is stretched so a sprite looks full height from the tilted camera while depth sorting stays that of a standing card.
// In shadow passes the card is as tall as the thing really is and turns to face the light, so a person throws the shadow of a person whatever side the light is on.
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "height.gdshaderinc"
#include "peek.gdshaderinc"

#ifdef HERO
// Hundreds of small pictures packed into one: each texel is a place in a palette, so four looks share one texture
uniform sampler2D tex : filter_nearest, repeat_disable;
uniform sampler2D pal : filter_nearest, repeat_disable;
uniform vec2 frame = vec2(240.0, 192.0);        // pixels of a whole picture
#define FRAME frame
uniform float lamp = 0.12;                    // how much bright parts glow: a shirt and a tie are not lamps, a creature's cracks are
instance uniform vec4 i_box = vec4(0.0);      // the part of the whole picture that was kept, in its pixels: x, y, w, h
instance uniform vec2 i_at = vec2(0.0);       // where that part lies in tex
#else
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
#endif
uniform bool dip = false;                      // what hangs below the ground is laid on top of it instead of being cut off
uniform float stretch = 1.555;
uniform float sway = 0.0;
uniform float bob = 0.0;                       // metres it floats up and down
uniform vec4 tone = vec4(1.0, 1.0, 1.0, 0.0);  // recolours the whole picture by brightness, a = how much
uniform bool tall = false;                     // turns see-through where it stands in front of you
uniform vec3 rim_col : source_color = vec3(0.62, 0.76, 1.0);
uniform float lift = 0.0;                      // a little light of its own, so fighters never sink into the dark
uniform vec4 violet = vec4(1.0, 1.0, 1.0, 0.0);  // what the violet parts of the picture (a portal's light) turn into, a = how much
instance uniform vec4 i_fx = vec4(0.0, 1.0, 0.0, 0.25);   // white flash, glow of bright parts, dissolve, rim light
instance uniform vec4 i_tint = vec4(1.0, 1.0, 1.0, 0.0);  // colour and how much of it
instance uniform float i_flip = 1.0;
instance uniform vec4 i_edge = vec4(0.0);                 // a thin glowing outline: colour and strength
instance uniform vec4 i_tone = vec4(1.0, 1.0, 1.0, 0.0);  // this one picture recoloured by brightness, a = how much: the Warden's hardened skin
#ifdef WHEELS
uniform vec4 wheel_a;                                     // where the wheels are in the picture, in its pixels: middle and half size
uniform vec4 wheel_b;
instance uniform float i_roll = 0.0;                      // how far they have turned, in rounds
#endif
instance uniform vec2 i_foot = vec2(0.0);                 // from this card's origin to the feet it belongs to: for what is held in a hand
varying float base_z;
varying float above;                           // 0 at the feet .. 1 a third of the way up
varying vec3 real;                             // where this point is without the stretch: what light and shadow go by

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz + vec3(i_foot.x, 0.0, i_foot.y);
	base_z = o.z;
	VERTEX.x += sway * (1.0 - UV.y) * sin(TIME * 1.7 + o.z + o.x * 0.7);
	VERTEX.y += bob * sin(TIME * 0.6 + o.z * 1.7 + o.x);
	float ground = land_h(o.xz) + INSTANCE_CUSTOM.x;       // custom.x: metres of rock under its feet
	real = VERTEX + vec3(0.0, ground, 0.0);
	above = VERTEX.y / (length(MODEL_MATRIX[1].xyz) * 0.3);
	if (IN_SHADOW_PASS) {
		vec3 ray = PROJECTION_MATRIX[3][3] > 0.5 ? -INV_VIEW_MATRIX[2].xyz : normalize(vec3(o.x, ground + 1.0, o.z) - INV_VIEW_MATRIX[3].xyz);
		vec2 across = vec2(-ray.z, ray.x);
		across = length(across) > 0.05 ? normalize(across) : vec2(1.0, 0.0);
		float side = VERTEX.x - o.x;
		VERTEX = vec3(o.x + across.x * side, real.y, o.z + across.y * side) + ray * 0.45;      // a step away from the light, so a card never darkens itself
	} else {
		VERTEX.y = VERTEX.y * stretch + ground;
		if (dip && VERTEX.y < ground + 0.03) {               // slide along the line of sight: the same place on the screen, but above ground
			vec3 ray = VERTEX - INV_VIEW_MATRIX[3].xyz;
			VERTEX -= ray * ((VERTEX.y - ground - 0.03) / ray.y);
		}
	}
}

#ifdef HERO
float place(ivec2 p) {
	ivec2 q = p - ivec2(i_box.xy);
	return any(lessThan(q, ivec2(0))) || any(greaterThanEqual(q, ivec2(i_box.zw))) ? 0.0 : floor(texelFetch(tex, ivec2(i_at) + q, 0).r * 255.0 + 0.5);
}

vec4 ink(ivec2 p) {
	return texelFetch(pal, ivec2(int(place(p)), 0), 0);
}
#endif

// Hard pixels, but each edge between two of them is blended over exactly one screen pixel: crisp at any size, and nothing crawls when the camera moves
vec4 crisp(vec2 uv, vec2 dx, vec2 dy) {
#ifdef HERO
	vec2 p = uv * FRAME;
	vec2 wide = max((abs(dx) + abs(dy)) * FRAME, vec2(0.0001));
	vec2 seam = floor(p + 0.5);
	vec2 q = seam + clamp((p - seam) / wide, -0.5, 0.5) - 0.5;
	ivec2 i = ivec2(floor(q));
	vec2 f = q - floor(q);
	vec4 a = ink(i) * (1.0 - f.x) * (1.0 - f.y) + ink(i + ivec2(1, 0)) * f.x * (1.0 - f.y) + ink(i + ivec2(0, 1)) * (1.0 - f.x) * f.y + ink(i + ivec2(1, 1)) * f.x * f.y;
	return vec4(a.rgb / max(a.a, 0.001), a.a);
#else
	vec2 size = vec2(textureSize(tex, 0));
	vec2 p = uv * size;
	vec2 wide = max((abs(dx) + abs(dy)) * size, vec2(0.0001));
	vec2 seam = floor(p + 0.5);
	return textureGrad(tex, (seam + clamp((p - seam) / wide, -0.5, 0.5)) / size, dx, dy);
#endif
}

#ifdef WHEELS
// Spokes and treads are painted as light and dark over the tyre, so nothing of the picture itself is moved
float rolled(vec2 p, vec4 w) {
	vec2 q = (floor(p) + 0.5 - w.xy) / w.zw;
	float d = length(q);
	if (d > 1.0 || q.y < -0.6) return 1.0;                // the mudguard hides the top
	float a = atan(q.y, q.x) / TAU - i_roll;
	if (d > 0.76) return mix(0.55, 1.9, step(0.5, fract(a * 11.0)));
	if (d > 0.26 && d < 0.62) return mix(0.6, 1.8, step(0.62, fract(a * 5.0)));
	return 1.0;
}
#endif

float solid(vec2 uv) {
#ifdef HERO
	return min(1.0, place(ivec2(floor(uv * FRAME))));
#else
	return textureLod(tex, uv, 0.0).a;
#endif
}

void fragment() {
	vec2 uv = vec2(i_flip < 0.0 ? 1.0 - UV.x : UV.x, UV.y);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec4 c = crisp(uv, dx, dy);
	#ifdef HERO
	vec2 px = 1.0 / FRAME;
#else
	vec2 px = 1.0 / vec2(textureSize(tex, 0));
#endif
	bool line = false;
#ifdef WHEELS
	c.rgb *= rolled(uv / px, wheel_a) * rolled(uv / px, wheel_b);
#endif
	if (IN_SHADOW_PASS) {
		if (c.a < 0.5) discard;
	} else {
		if (tall && hides_player(SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy, base_z)) discard;
		if (tall && peek_n > 0 && peeked(vec3(0.0, real.y, base_z), -50.0, SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy)) discard;
		if (c.a < 0.5) {
			if (i_edge.a <= 0.01 || i_fx.z > 0.0) discard;
			vec2 o = max(px * 1.1, (abs(dx) + abs(dy)) * 1.15);
			float near = max(max(solid(uv + vec2(o.x, 0.0)), solid(uv - vec2(o.x, 0.0))), max(solid(uv + vec2(0.0, o.y)), solid(uv - vec2(0.0, o.y))));
			if (near < 0.5) discard;
			line = true;
		}
	}
	if (i_fx.z > 0.0) {
		vec2 b = floor(uv / px / 3.0);
		float h = fract(sin(dot(b, vec2(12.9898, 78.233))) * 43758.5453);
		if (h < i_fx.z) discard;
		c.rgb = mix(c.rgb, (i_edge.a > 0.0 ? i_edge.rgb : vec3(0.6, 0.25, 1.0)) * 1.3, smoothstep(0.18, 0.0, h - i_fx.z));
	}
	if (violet.a > 0.0 && c.b > c.g * 1.2 && c.r > c.g * 1.05) c.rgb = mix(c.rgb, c.b * 1.15 * mix(violet.rgb, vec3(1.0), smoothstep(0.55, 1.0, c.g)), violet.a);
	if (tone.a > 0.0 && !(c.b > c.g * 1.6 && c.r > c.g * 1.2)) c.rgb = mix(c.rgb, max(c.r, max(c.g, c.b)) * mix(tone.rgb, vec3(1.0), smoothstep(0.75, 1.0, max(c.r, max(c.g, c.b))) * 0.5), tone.a);
	float much = i_tone.a;
	float front = 0.0;
	if (much >= 2.0) {                                    // plates growing over it from the feet up: 2 + how far (0..100) + the amount
		float far = floor(much - 2.0) / 100.0;
		much = fract(much);
		vec2 g = vec2(uv.x, uv.y) / px / 13.0;
		vec2 cell = floor(g);
		float near = 9.0;
		vec2 mine = cell;
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			vec2 o = cell + vec2(float(x), float(y));
			vec2 s = o + fract(sin(vec2(dot(o, vec2(127.1, 311.7)), dot(o, vec2(269.5, 183.3)))) * 43758.5453);
			float d = distance(g, s);
			if (d < near) { near = d; mine = o; }
		}
		float turn = (1.0 - (mine.y + 0.5) * 13.0 * px.y) * 0.8 + fract(sin(dot(mine, vec2(12.9898, 78.233))) * 43758.5453) * 0.2;
		front = far < 1.0 ? smoothstep(0.10, 0.0, far - turn) * step(turn, far) : 0.0;      // each plate is bright as it sets
		much *= step(turn, far);
	}
	if (much > 0.0) {
		float lum = max(c.r, max(c.g, c.b));
		c.rgb = mix(c.rgb, lum * mix(i_tone.rgb, vec3(1.0), smoothstep(0.7, 1.0, lum) * 0.6) * 1.15 + i_tone.rgb * front * 0.5, much);
	}
#ifdef HERO
	c.rgb = c.rgb / (1.0 + max(0.0, max(c.r, max(c.g, c.b)) - 0.35) * 1.6);      // a white shirt is cloth, not a lamp
#endif
	float rim = 1.0 - solid(uv + vec2(-i_flip * px.x, -px.y) * 1.5);
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	float hot = smoothstep(0.32, 0.6, hi - lo) * smoothstep(0.42, 0.8, hi) + smoothstep(0.62, 0.9, lo) * 0.8;
#ifdef HERO
	hot *= lamp;
#endif
	ALBEDO = mix(c.rgb, c.rgb * i_tint.rgb * 1.6, i_tint.a);
	EMISSION = c.rgb * hot * 1.5 * i_fx.y + rim * mix(rim_col, i_tint.rgb, i_tint.a) * i_fx.w + c.rgb * lift + i_tint.rgb * i_tint.a * 0.12 + vec3(1.0, 0.97, 0.92) * i_fx.x;
#ifdef HERO
	float dirt = mix(0.38, 1.0, smoothstep(0.0, 1.0, above));      // darker towards the ground it stands on
	ALBEDO *= dirt;
	EMISSION *= mix(dirt, 1.0, clamp(i_fx.x, 0.0, 1.0));
#endif
	if (line) {
		ALBEDO = vec3(0.0);
		float side = 1.0;
#ifdef HERO
		if (i_edge.a < 0.7) {                                          // a player's own colour: light from the upper left, not a line all round
			vec2 o = max(px * 1.1, (abs(dx) + abs(dy)) * 1.15);
			float lit_side = max(solid(uv + vec2(o.x * i_flip, 0.0)), solid(uv + vec2(0.0, o.y)));
			side = mix(0.12, 1.0, lit_side) * smoothstep(-0.1, 1.2, above);
		}
#endif
		EMISSION = i_edge.rgb * i_edge.a * side;
	}
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4((UV.x - 0.5) * 1.5, 0.55, 0.8, 0.0)).xyz);      // rounded, like a pillar
	LIGHT_VERTEX = (VIEW_MATRIX * vec4(real, 1.0)).xyz;
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float k = 0.4 + 0.6 * clamp(d * 0.5 + 0.5, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? k * 1.25 : k * k * 1.35) / PI;
}
