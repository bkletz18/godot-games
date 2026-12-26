shader_type canvas_item;
// The map: dark land in soft relief with thin height lines, each ore a calm patch of its own colour, and black where you have not been.
// The land comes in as one texel a cell, plots as one texel a plot. Every edge is as sharp as the screen at any zoom, and nothing is dithered.
// The big map and the small one in the corner are the same drawing in two strengths (UiSkin.SHEET).

uniform sampler2D ground : filter_linear, repeat_disable;     // r soil, g rock, b water, a ore
uniform sampler2D ore : filter_nearest, repeat_disable;       // r which ore (1 to 4, 0 none), g the ramp climbs west to east, a ramp
uniform sampler2D high : filter_linear, repeat_disable;       // metres
uniform sampler2D plots : filter_nearest, repeat_disable;     // r whose (0 nobody, else colour + 1), g seen, b closed region, a the portal's plot
uniform sampler2D fog : filter_linear, repeat_disable;        // the same texture, soft
uniform vec4 owners[8] : source_color;
uniform vec4 tones[6] : source_color;                         // the land, from its darkest to its lightest
uniform vec4 ores[4] : source_color;
uniform vec4 c_soil : source_color;
uniform vec4 c_water : source_color;
uniform vec4 c_ramp : source_color;                           // the ways up
uniform vec4 c_void : source_color = vec4(0.024, 0.024, 0.028, 1.0);
uniform vec4 c_mist : source_color = vec4(0.07, 0.07, 0.08, 1.0);
uniform vec4 c_burn : source_color;                           // the rim of what you know
uniform float flat_land = 0.7;                                // where open ground lies between the tones
uniform float own_dark = 0.0;                                 // company colours are mixed with this much dark
uniform vec2 land = vec2(288.0, 216.0);                       // cells
uniform float claim = 8.0;                                    // cells in a plot
uniform vec2 at = vec2(0.0);                                  // the cell in the top left corner
uniform vec2 span = vec2(288.0, 216.0);                       // cells across the picture
uniform vec2 px = vec2(800.0, 600.0);                         // its size on the screen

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

// 1 on a line at 0, w screen pixels wide, where far is in cells and q is the cells in a pixel
float hair(float far, float w, float q) {
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + 1.0, abs(far) / q);
}

int ore_at(vec2 cell) {
	return int(texture(ore, cell / land).r * 255.0 + 0.5);
}

vec3 tone(float v) {
	float t = clamp(v, 0.0, 1.0) * 5.0;
	int i = int(min(floor(t), 4.0));
	return mix(tones[i].rgb, tones[i + 1].rgb, t - float(i));
}

void fragment() {
	float q = span.x / px.x;                              // cells in a pixel of the screen
	vec2 cell = at + UV * span;
	vec2 uv = cell / land;
	float close = 1.0 - smoothstep(0.25, 0.6, q);         // fine lines only show from close by
	vec4 g = texture(ground, uv);
	float grain = cloud(cell * 0.35) * 0.6 + cloud(cell * 1.1 + 7.0) * 0.4;

	// relief: light from the top left
	float s = max(q, 0.9);
	float h = texture(high, uv).r;
	float dx = texture(high, (cell + vec2(s, 0.0)) / land).r - texture(high, (cell - vec2(s, 0.0)) / land).r;
	float dy = texture(high, (cell + vec2(0.0, s)) / land).r - texture(high, (cell - vec2(0.0, s)) / land).r;
	float lit = clamp((dx + dy) / (4.0 * s) * 0.6, -0.4, 0.4);
	vec3 c = tone(flat_land + (grain - 0.5) * 0.14 + lit + h * 0.012);
	c = mix(c, c_soil.rgb, smoothstep(0.16, 0.34, g.r) * 0.5);
	// a height line every 2 m
	float slope = length(vec2(dx, dy)) / (2.0 * s);
	float level = abs(fract(h * 0.5 + 0.5) - 0.5) * 2.0;
	if (slope > 0.02) {
		c = mix(c, tones[5].rgb, hair(level / slope, 1.0, q) * 0.35 * close);
	}
	// cliffs: a dark mass with a thin lit edge
	float rock = g.g;
	float soft = clamp(q * 0.9, 0.06, 0.45);
	c = mix(c, tones[0].rgb, smoothstep(0.5 - soft, 0.5 + soft, rock));
	c = mix(c, tones[5].rgb, (1.0 - smoothstep(soft, soft * 2.0, abs(rock - 0.5))) * 0.5 * close);
	// water
	c = mix(c, c_water.rgb, smoothstep(0.5 - soft, 0.5 + soft, g.b));
	c = mix(c, tones[5].rgb, (1.0 - smoothstep(soft, soft * 2.0, abs(g.b - 0.5))) * 0.6 * close);
	// ore
	if (g.a > 0.02) {
		int kind = ore_at(cell);
		for (int i = 0; i < 8 && kind == 0; i++) {        // the soft edge reaches into the next cell: ask the neighbours
			kind = ore_at(cell + vec2(cos(float(i) * 0.7854), sin(float(i) * 0.7854)) * 0.9);
		}
		vec3 o = ores[clamp(kind - 1, 0, 3)].rgb;
		c = mix(c, o * (0.82 + 0.3 * grain), smoothstep(0.5 - soft, 0.5 + soft, g.a) * (kind == 0 ? 0.0 : 0.92));
		c = mix(c, mix(o, vec3(0.9, 0.87, 0.8), 0.4), (1.0 - smoothstep(soft, soft * 2.0, abs(g.a - 0.5))) * (kind == 0 ? 0.0 : 0.75));
	}
	// ramps: pale rungs across the way up
	vec4 way = texture(ore, uv);
	if (way.a > 0.5) {
		float rung = abs(fract(way.g > 0.5 ? cell.x : cell.y) - 0.5);
		c = mix(mix(c, c_ramp.rgb, 0.45), c_ramp.rgb, hair(rung, 1.5, q) * close);
	}

	// plots: hairlines between them from close by
	ivec2 pi = ivec2(floor(cell / claim));
	vec2 near = cell - vec2(pi) * claim;                  // cells from the plot's top left corner
	vec2 arm = min(near, claim - near);
	c = mix(c, tones[5].rgb, hair(min(arm.x, arm.y), 0.5, q) * 0.3 * close);
	// whose land it is: a line in the company's colour round a light wash of it
	int me = who(pi);
	if (me > 0) {
		vec3 o = mix(owners[me - 1].rgb, tones[0].rgb, own_dark);
		float far = 99.0;
		if (who(pi + ivec2(-1, 0)) != me) { far = min(far, near.x); }
		if (who(pi + ivec2(0, -1)) != me) { far = min(far, near.y); }
		if (who(pi + ivec2(1, 0)) != me) { far = min(far, claim - near.x); }
		if (who(pi + ivec2(0, 1)) != me) { far = min(far, claim - near.y); }
		c = mix(c, o, 0.12 + 0.16 * exp(-far * 0.8));
		c = mix(c, o, hair(far, 2.5, q));
	}

	// what you have not seen fades to black, and so does the edge of the world
	vec4 k = texture(fog, uv);
	float puff = cloud(cell * 0.3) * 0.6 + cloud(cell * 0.9 + 9.0) * 0.4 - 0.5;
	vec2 rim = min(cell, land - cell) / claim;
	float there = min(min(k.g, 1.0 - k.b) + puff * 0.22, 0.45 + min(rim.x, rim.y) + puff * 0.1);
	vec3 none = c_void.rgb;
	if (k.b > 0.5 && rim.x > 0.0 && rim.y > 0.0) {        // closed regions: thin slanted lines
		float w = max(q * 9.0, 0.4);
		none = mix(none, c_mist.rgb, hair(abs(fract((cell.x + cell.y) / w) - 0.5) * w * 0.7071, 1.0, q));
	}
	c = mix(c, c_burn.rgb, (1.0 - smoothstep(0.0, 0.1, abs(there - 0.5))) * 0.35);
	COLOR = vec4(mix(none, c, smoothstep(0.36, 0.6, there)), 1.0);
}
