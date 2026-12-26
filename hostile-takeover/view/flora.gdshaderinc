// Trees, rocks, ore, grass and relics: flora.gd, and with RELIC the single things of relic.gd. Black ink and silver like the heroes: broad dark faces, hard bright streaks where metal is polished, fine cut lines.
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "height.gdshaderinc"
#include "peek.gdshaderinc"
#include "chrome.gdshaderinc"

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float sway = 0.0;                      // metres its top moves in the wind
uniform float cut = 1.0;                       // how strongly fine lines are cut into it
uniform vec4 tone = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 tint = vec3(1.0);
uniform bool tall = false;                     // turns see-through where it stands in front of you
#ifdef RELIC
uniform vec4 violet = vec4(1.0, 1.0, 1.0, 0.0);  // what its violet light turns into, a = how much
uniform float bob = 0.0;                       // metres it floats up and down
instance uniform vec4 i_fx = vec4(0.0, 1.0, 0.0, 0.25);   // white flash, how much its light burns, dissolve. The same as on the pictures (sprite.gdshaderinc)
instance uniform vec4 i_edge = vec4(0.0);      // light along its outline: colour and strength
#endif
varying vec3 wp;
varying vec3 wn;
varying flat float foot_z;
varying vec3 own;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	foot_z = o.z;
	own = vec3(VERTEX.x - o.x, VERTEX.y, VERTEX.z - o.z) + fract(o.x * 0.37 + o.z * 0.71) * 7.0;      // the lines differ from one to the next
	if (sway > 0.0) {
		float k = VERTEX.y * VERTEX.y * sway;
		VERTEX.x += k * sin(TIME * 1.7 + o.z + o.x * 0.7);
		VERTEX.z += k * 0.5 * sin(TIME * 1.3 + o.x);
	}
#ifdef RELIC
	VERTEX.y += bob * sin(TIME * 0.6 + o.z * 1.7 + o.x);
#endif
	VERTEX.y += land_h(o.xz) + INSTANCE_CUSTOM.x;
	wp = VERTEX;
	wn = NORMAL;
}

#ifdef RELIC
// The light in a gate: threads that turn slowly inwards, dark between them, bright in the middle. at: -1..1 across the opening
vec3 swirl(vec2 at, vec3 col) {
	float d = length(at * vec2(0.9, 1.0));
	float turn = atan(at.y, at.x) / TAU;
	vec2 q = vec2(turn * 2.0 + d * 0.9 - TIME * 0.03, log(d + 0.08) * 0.35 + TIME * 0.05);
	vec3 a = textureLod(noise_tex, q, 0.5).rgb;                 // at a fixed fineness: where the angle jumps there would be a seam
	vec3 b = textureLod(noise_tex, q * vec2(2.0, 2.6) + a.rg * 0.14 + vec2(0.0, TIME * 0.04), 0.5).rgb;
	float thread = 1.0 - smoothstep(0.0, 0.055, abs(a.r - 0.5));
	float fine = 1.0 - smoothstep(0.0, 0.045, abs(b.g - 0.5));
	float eye = exp(-d * d * 7.0);
	vec3 c = col * (0.10 + 0.30 * smoothstep(0.35, 0.7, b.b)) + col * thread * 0.75 + mix(col, vec3(1.0), 0.45) * fine * (0.30 + thread * 0.6);
	return c + mix(col, vec3(1.0), 0.6) * eye * 0.9;
}
#endif

void fragment() {
	if (tall && !IN_SHADOW_PASS) {
		if (hides_player(SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy, foot_z)) discard;
		if (peek_n > 0 && peeked(vec3(0.0, 0.0, foot_z), -50.0, SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy)) discard;
	}
#ifdef RELIC
	if (i_fx.z > 0.0 && !IN_SHADOW_PASS) {
		if (texture(noise_tex, (wp.xy + wp.zz * vec2(0.4, 0.7)) * 0.35).g < 0.25 + i_fx.z * 0.5) discard;
	}
	float burn = UV.x;
	if (UV.x > 3.0) {
		ALBEDO = vec3(0.0);
		EMISSION = swirl((COLOR.rg - vec2(0.5, 0.45)) * 2.0, violet.a > 0.0 ? violet.rgb : vec3(0.50, 0.16, 1.0)) * 1.25 * i_fx.y;
		ROUGHNESS = 1.0;
		burn = -1.0;
	}
	if (burn >= 0.0) {
#endif
	vec3 nn = normalize(wn);
	vec3 c = COLOR.rgb;
	float metal = COLOR.a;
#ifdef RELIC
	if (UV.x > 0.0 && COLOR.b > COLOR.g * 1.25) c = mix(c, violet.rgb * COLOR.b, violet.a);
#endif
	vec3 w = abs(nn);
	vec2 uv = w.y > max(w.x, w.z) ? own.xz : (w.x > w.z ? own.zy : own.xy);
	vec3 big = texture(noise_tex, uv * 0.21).rgb;
	vec3 fine = texture(noise_tex, uv * 0.55 + big.rg * 0.10).rgb;
	float px = fwidth(uv.x) + fwidth(uv.y);
	float near = smoothstep(0.075, 0.025, px) * cut;          // lines finer than the screen can show are left away
	float d = abs(fine.r - 0.5);
	float groove = (1.0 - smoothstep(0.012, 0.030 + px * 0.25, d)) * near;      // a cut line, dark, with a silver lip beside it
	float lip = smoothstep(0.022, 0.034, d) * (1.0 - smoothstep(0.040, 0.062 + px * 0.25, d)) * near;
	c *= mix(0.72, 1.28, smoothstep(0.32, 0.68, fine.g)) * mix(0.85, 1.12, big.b);
	c *= 1.0 - groove * 0.6;
	vec3 bent = normalize(nn + (vec3(fine.r, big.g, fine.b) - 0.5) * mix(0.55, 0.35, metal));
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 back = reflect(-look, bent);
	float sky = night_sky(back);
	vec3 silver = mix(vec3(0.74, 0.76, 0.82), min(c * 3.2 + 0.08, vec3(1.0)), 0.45);
	c += lip * (0.05 + c * 1.4) * mix(0.6, 1.4, metal);
	c = mix(c, vec3(max(c.r, max(c.g, c.b))) * tone.rgb, tone.a);
	float open = UV.y;
	if (OUTPUT_IS_SRGB) c = pow(c, vec3(0.8));               // the simple renderer mixes light darker
	ALBEDO = c * (OUTPUT_IS_SRGB ? pow(tint, vec3(0.45)) : tint) * mix(0.45, 1.0, open);
	AO = mix(0.5, 1.0, open);
	float rim = pow(1.0 - clamp(dot(bent, look), 0.0, 1.0), 3.0) * smoothstep(0.1, -0.7, nn.x) * smoothstep(-0.2, 0.5, nn.y + 0.3);
	EMISSION = COLOR.rgb * UV.x * 1.6 + silver * sky * metal * (OUTPUT_IS_SRGB ? 0.85 : 0.62) * open * (1.0 - groove) + vec3(0.40, 0.50, 0.78) * rim * 0.75 * open + ALBEDO * (OUTPUT_IS_SRGB ? 0.35 : 0.10);
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
#ifdef RELIC
	vec3 lamp = COLOR.b > COLOR.g * 1.25 ? mix(COLOR.rgb, violet.rgb * COLOR.b, violet.a) : COLOR.rgb;      // only the Land's own light is recoloured, gold stays gold
	lamp *= mix(0.45, 1.15, smoothstep(0.3, 0.7, fine.g)) * mix(0.6, 1.0, clamp(open, 0.0, 1.0));      // clouded inside, darker towards the ground
	EMISSION += lamp * UV.x * 1.6 * i_fx.y - COLOR.rgb * UV.x * 1.6 + vec3(1.0, 0.97, 0.92) * i_fx.x * 0.7;
	if (UV.x > 0.0) ALBEDO *= 0.3;
	EMISSION += i_edge.rgb * i_edge.a * pow(1.0 - clamp(dot(nn, look), 0.0, 1.0), 2.2) * 0.9;
	}
#endif
}

void light() {
	float d = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	d = mix(d, floor(d * 5.0 + 0.6) / 5.0, 0.55);            // light falls in a few steps, as on the bodies
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
}
