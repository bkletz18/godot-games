shader_type canvas_item;
// The map as a drawing, sharp at any zoom. The land comes in as one texel a cell, plots as one texel a plot.
// The big map and the small one in the corner use it with different numbers.

uniform sampler2D ground : filter_linear, repeat_disable;     // r soil, g rock, b water, a ore
uniform sampler2D ore : filter_linear, repeat_disable;        // the ore's colour, black where there is none. a ramp
uniform sampler2D high : filter_linear, repeat_disable;       // metres
uniform sampler2D plots : filter_nearest, repeat_disable;     // r whose (0 nobody, else colour + 1), g seen, b closed region, a the portal's plot
uniform sampler2D fog : filter_linear, repeat_disable;        // the same texture, soft
uniform vec4 owners[8] : source_color;
uniform vec2 land = vec2(288.0, 216.0);                       // cells
uniform float claim = 8.0;                                    // cells in a plot
uniform vec2 at = vec2(0.0);                                  // the cell in the top left corner
uniform vec2 span = vec2(288.0, 216.0);                       // cells across the picture
uniform vec2 px = vec2(800.0, 600.0);                         // its size on the screen
uniform float corner = 0.0;                                   // round corners, in pixels
uniform float fade = 1.0;
uniform vec4 c_void : source_color = vec4(0.03, 0.035, 0.05, 1.0);
uniform vec4 c_land : source_color = vec4(0.2, 0.19, 0.16, 1.0);
uniform vec4 c_soil : source_color = vec4(0.3, 0.2, 0.12, 1.0);
uniform vec4 c_rock : source_color = vec4(0.3, 0.32, 0.36, 1.0);
uniform vec4 c_water : source_color = vec4(0.1, 0.24, 0.34, 1.0);
uniform vec4 c_fog : source_color = vec4(0.05, 0.06, 0.08, 1.0);
uniform vec4 c_mist : source_color = vec4(0.09, 0.09, 0.13, 1.0);

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - i);
	return mix(mix(rnd(i), rnd(i + vec2(1.0, 0.0)), f.x), mix(rnd(i + vec2(0.0, 1.0)), rnd(i + vec2(1.0, 1.0)), f.x), f.y);
}

int who(ivec2 c) {
	if (c.x < 0 || c.y < 0 || c.x >= int(land.x / claim) || c.y >= int(land.y / claim)) {
		return 0;
	}
	vec4 t = texelFetch(plots, c, 0);
	return t.g > 0.5 ? int(t.r * 255.0 + 0.5) : 0;       // nobody knows who owns what they never saw
}

void fragment() {
	vec2 cell = at + UV * span;
	float one = span.x / px.x;                            // cells in a pixel
	vec2 uv = cell / land;
	float soft = clamp(one * 1.2, 0.08, 0.5);
	vec4 g = texture(ground, uv);
	// light from the top left, so hills stand up
	float h = texture(high, uv).r;
	float step_ = max(one, 0.7);
	float dx = texture(high, (cell + vec2(step_, 0.0)) / land).r - texture(high, (cell - vec2(step_, 0.0)) / land).r;
	float dy = texture(high, (cell + vec2(0.0, step_)) / land).r - texture(high, (cell - vec2(0.0, step_)) / land).r;
	float lit = clamp((dx + dy) / (4.0 * step_) * 0.62, -0.5, 0.5);
	float grain = cloud(cell * 0.9) * 0.6 + cloud(cell * 3.1) * 0.4;
	vec3 c = c_land.rgb * (0.88 + 0.24 * grain) * (1.0 + h * 0.055);
	c = mix(c, c_soil.rgb * (0.85 + 0.3 * grain), smoothstep(0.24 - soft * 0.4, 0.24 + soft * 0.4, g.r));
	c *= 1.0 + lit;
	float rock = smoothstep(0.5 - soft, 0.5 + soft, g.g);
	float rim = smoothstep(0.5 - soft, 0.5 + soft, texture(ground, (cell + vec2(0.0, -0.45)) / land).g);
	c = mix(c, c_rock.rgb * (0.7 + 0.4 * grain + 0.25 * (rock - rim)) * (1.0 + lit * 0.7), rock);
	float wet = smoothstep(0.5 - soft, 0.5 + soft, g.b);
	float shore = smoothstep(0.3 - soft, 0.3 + soft, g.b) - wet;
	c = mix(c * (1.0 - 0.35 * shore), c_water.rgb * (0.92 + 0.16 * cloud(cell * vec2(0.5, 1.6))), wet);
	float dig = smoothstep(0.5 - soft, 0.5 + soft, g.a);
	float edge = smoothstep(0.22 - soft, 0.22 + soft, g.a) - dig;
	vec3 oc = texture(ore, uv).rgb / max(g.a, 0.05);
	float speck = cloud(cell * 2.3 + 40.0);
	c = mix(c * (1.0 - 0.45 * max(edge, 0.0)), oc * (0.68 + 0.32 * step(0.55, speck)), dig * 0.92);
	// ramps: pale, with bars across the slope like steps on a plan
	float ramp = smoothstep(0.5 - soft, 0.5 + soft, texture(ore, uv).a);
	vec2 run = abs(dx) > abs(dy) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	float bar = mix(1.0, step(0.38, fract(dot(cell, run) / max(1.0, one * 4.0))), 0.45);
	c = mix(c, vec3(0.80, 0.70, 0.50) * bar, ramp * 0.9);
	// whose land it is
	vec2 pc = cell / claim;
	ivec2 pi = ivec2(floor(pc));
	vec2 f = (pc - floor(pc)) * claim / one;              // pixels from the plot's top left corner
	float wide = claim / one;
	int me = who(pi);
	float line = one > 0.75 ? 1.0 : 2.0;
	if (me > 0) {
		vec3 oc2 = owners[me - 1].rgb;
		c = mix(c, oc2 * (0.35 + 0.65 * dot(c, vec3(0.6))) + oc2 * 0.12, 0.42 - 0.24 * dig);
		bool b = (f.x < line && who(pi + ivec2(-1, 0)) != me) || (f.y < line && who(pi + ivec2(0, -1)) != me)
			|| (f.x > wide - line && who(pi + ivec2(1, 0)) != me) || (f.y > wide - line && who(pi + ivec2(0, 1)) != me);
		if (b) {
			c = oc2;
		}
	}
	float grid = (1.0 - smoothstep(0.12, 0.3, one)) * (min(f.x, f.y) < 1.0 ? 1.0 : 0.0);
	c = mix(c, vec3(0.0), grid * 0.35);
	// what you have not seen, and what is closed
	vec4 k = texture(fog, uv);
	float puff = cloud(cell * 0.21) * 0.55 + cloud(cell * 0.62 + 9.0) * 0.3 + grain * 0.15;
	float hid = 1.0 - smoothstep(0.38, 0.62, k.g + (puff - 0.5) * 0.35);
	c = mix(c, c_fog.rgb * (0.75 + 0.5 * puff + lit * 0.35), hid * 0.985);
	float shut = smoothstep(0.35, 0.65, k.b + (puff - 0.5) * 0.5);
	c = mix(c, c_mist.rgb * (0.55 + 0.9 * puff), shut);
	if (cell.x < 0.0 || cell.y < 0.0 || cell.x > land.x || cell.y > land.y) {
		vec2 o = max(max(-cell, cell - land), vec2(0.0)) / one;
		c = max(o.x, o.y) < 2.0 ? c_mist.rgb * 2.2 : c_void.rgb;
	}
	float a = fade;
	if (corner > 0.0) {
		vec2 q = abs(UV * px - px * 0.5) - px * 0.5 + corner;
		a *= clamp(corner + 0.5 - length(max(q, vec2(0.0))) - min(max(q.x, q.y), 0.0), 0.0, 1.0);
	}
	COLOR = vec4(c, a);
}
