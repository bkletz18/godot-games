shader_type canvas_item;
// The map as the company's survey: ink on a torn sheet of paper, on black. The land comes in as one texel a cell, plots as one texel a plot.
// Everything is worked out once for each big pixel, the same size as the pixels of the frames and the paper of the menus, and the big pixels
// belong to the land, so they don't crawl while the map moves. The big map is paper, the small one in the corner is the same drawing on ink.

uniform sampler2D ground : filter_linear, repeat_disable;     // r soil, g rock, b water, a ore
uniform sampler2D ore : filter_nearest, repeat_disable;       // r which ore (1 to 4, 0 none), g the ramp climbs west to east, a ramp
uniform sampler2D high : filter_linear, repeat_disable;       // metres
uniform sampler2D plots : filter_nearest, repeat_disable;     // r whose (0 nobody, else colour + 1), g seen, b closed region, a the portal's plot
uniform sampler2D fog : filter_linear, repeat_disable;        // the same texture, soft
uniform vec4 owners[8] : source_color;
uniform vec4 tones[6] : source_color;                         // the sheet, from ink to its lightest
uniform vec4 ores[4] : source_color;
uniform vec4 c_soil : source_color;
uniform vec4 c_water : source_color;
uniform vec4 c_ramp : source_color;                           // the ways up
uniform vec4 c_void : source_color = vec4(0.03, 0.02, 0.023, 1.0);
uniform vec4 c_mist : source_color = vec4(0.09, 0.07, 0.075, 1.0);
uniform vec4 c_burn : source_color;                           // the torn edge of the sheet
uniform float flat_land = 0.7;                                // where open ground lies between the tones
uniform float own_dark = 0.0;                                 // company colours are mixed with this much ink
uniform vec2 land = vec2(288.0, 216.0);                       // cells
uniform float claim = 8.0;                                    // cells in a plot
uniform vec2 at = vec2(0.0);                                  // the cell in the top left corner
uniform vec2 span = vec2(288.0, 216.0);                       // cells across the picture
uniform vec2 px = vec2(800.0, 600.0);                         // its size on the screen
uniform float big = 2.0;                                      // screen pixels in a big one

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float cloud(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, p - i);
	return mix(mix(rnd(i), rnd(i + vec2(1.0, 0.0)), f.x), mix(rnd(i + vec2(0.0, 1.0)), rnd(i + vec2(1.0, 1.0)), f.x), f.y);
}

// 4 x 4 ordered dots, 0 to 1
float dots(ivec2 p) {
	int x = (p.x % 4 + 4) % 4;
	int y = (p.y % 4 + 4) % 4;
	int a = x ^ y;
	return (float(((a & 1) << 3) | ((y & 1) << 2) | (a & 2) | ((y & 2) >> 1)) + 0.5) / 16.0;
}

int who(ivec2 c) {
	if (c.x < 0 || c.y < 0 || c.x >= int(land.x / claim) || c.y >= int(land.y / claim)) {
		return 0;
	}
	vec4 t = texelFetch(plots, c, 0);
	return t.g > 0.5 ? int(t.r * 255.0 + 0.5) : 0;       // nobody knows who owns what they never saw
}

void fragment() {
	float q = span.x / px.x * big;                        // cells in a big pixel
	vec2 idx = floor((at + UV * span) / q + 0.001);
	ivec2 id = ivec2(idx);
	vec2 cell = (idx + 0.5) * q;
	vec2 uv = cell / land;
	float d = dots(id);
	bool small = q > 0.6;                                 // a cell is about a pixel: tints instead of strokes, or it is all noise
	vec4 g = texture(ground, uv);
	float grain = cloud(cell * 0.45) * 0.6 + cloud(cell * 1.4 + 7.0) * 0.4;

	// the sheet: stains, and light from the top left so that hills stand up
	float s = max(q, 0.8);
	float h = texture(high, uv).r;
	float dx = texture(high, (cell + vec2(s, 0.0)) / land).r - texture(high, (cell - vec2(s, 0.0)) / land).r;
	float dy = texture(high, (cell + vec2(0.0, s)) / land).r - texture(high, (cell - vec2(0.0, s)) / land).r;
	float lit = clamp((dx + dy) / (4.0 * s) * 0.5, -0.4, 0.3);
	float v = flat_land + (grain - 0.5) * (small ? 0.12 : 0.34) + lit + h * 0.012;
	// cliffs: a black mass with a pale upper edge, and strokes that run down from it
	float rock = g.g;
	float over = texture(ground, (cell - vec2(0.0, q)) / land).g;
	float foot = texture(ground, (cell - vec2(0.0, q * 2.0 + 0.7)) / land).g;
	if (small) {
		v = rock > 0.5 ? 0.0 : v;
	} else if (rock > 0.5) {
		v = 0.03 + 0.12 * grain + (over <= 0.5 ? 0.34 : 0.0) + ((id.x + id.y) % 4 == 0 ? 0.14 : 0.0);
	} else if (foot > 0.5 && id.x % 2 == 0) {
		v -= 0.34;
	}
	float t = clamp(v, 0.0, 0.999) * 5.0;
	int step_ = int(floor(t + (d - 0.5) * (small ? 0.0 : 0.8) + 0.5));
	vec3 c = tones[clamp(step_, 0, 5)].rgb;

	// soil: short furrows
	if (small) {
		c = mix(c, c_soil.rgb, rock <= 0.5 && g.r > 0.24 ? 0.45 : 0.0);
	} else if (rock <= 0.5 && g.r > 0.24 && ((id.y % 3 + 3) % 3 != 0 ? d < 0.42 : rnd(vec2(floor(idx.x / 3.0), idx.y)) < 0.8)) {
		c = c_soil.rgb;
	}
	// water: dark, with broken pale lines
	if (g.b > 0.5) {
		c = c_water.rgb;
		if ((id.y % 4 + 4) % 4 == 0 && rnd(vec2(floor((idx.x + idx.y) / 4.0), idx.y)) < 0.5) {
			c = mix(c, tones[5].rgb, 0.4);
		}
	} else if (g.b > 0.3) {
		c = tones[1].rgb;
	}
	// ore: each has its own colour and its own strokes, inside a line of ink
	if (g.a > 0.5) {
		int kind = int(texture(ore, uv).r * 255.0 + 0.5);
		if (kind == 0) {                                  // the soft edge reaches into the next cell: ask the neighbours
			for (int i = 0; i < 4 && kind == 0; i++) {
				vec2 o = i == 0 ? vec2(0.6, 0.0) : i == 1 ? vec2(-0.6, 0.0) : i == 2 ? vec2(0.0, 0.6) : vec2(0.0, -0.6);
				kind = int(texture(ore, (cell + o) / land).r * 255.0 + 0.5);
			}
		}
		c = ores[clamp(kind - 1, 0, 3)].rgb;
		bool pale = false;
		bool dark = false;
		if (kind == 1) {                                  // iron: lumps
			dark = cloud(idx * 0.45) > 0.58;
		} else if (kind == 2) {                           // coal: a few glints
			pale = rnd(idx) > 0.93;
		} else if (kind == 3) {                           // crystal: facets
			dark = ((id.x + id.y) % 5 + 5) % 5 == 0 || ((id.x - id.y * 2) % 7 + 7) % 7 == 0;
		} else {                                          // oil: ripples
			pale = (id.y % 3 + 3) % 3 == 0 && rnd(vec2(floor(idx.x / 4.0), idx.y)) < 0.6;
		}
		c = small ? c : dark ? c * 0.68 : pale ? mix(c, tones[5].rgb, 0.3) : c;
	} else if (g.a > 0.5 - min(q * 0.9, 0.3)) {
		c = tones[0].rgb;
	}
	// ramps: rungs across the way up
	if (texture(ore, uv).a > 0.5) {
		int along = texture(ore, uv).g > 0.5 ? id.x : id.y;
		int every = q > 0.45 ? 2 : 3;
		c = (along % every + every) % every == 0 ? tones[1].rgb : c_ramp.rgb;
	}

	// plots: a small cross at each corner, and dotted lines between them from close by
	ivec2 pi = ivec2(floor(cell / claim));
	vec2 near = cell - vec2(pi) * claim;                  // cells from the plot's top left corner
	bool left = near.x < q;
	bool top = near.y < q;
	vec2 arm = min(near, claim - near);
	if (g.a <= 0.5 && q < 0.75 && ((left && (arm.y < q * 3.0 || (q < 0.3 && id.y % 3 == 0))) || (top && (arm.x < q * 3.0 || (q < 0.3 && id.x % 3 == 0))))) {
		c = mix(c, tones[0].rgb, 0.6);
	}
	// whose land it is: a line in the company's colour, and dots that thin out away from it
	int me = who(pi);
	if (me > 0) {
		vec3 o = mix(owners[me - 1].rgb, tones[0].rgb, own_dark);
		float far = 99.0;
		if (who(pi + ivec2(-1, 0)) != me) { far = min(far, near.x); }
		if (who(pi + ivec2(0, -1)) != me) { far = min(far, near.y); }
		if (who(pi + ivec2(1, 0)) != me) { far = min(far, claim - near.x); }
		if (who(pi + ivec2(0, 1)) != me) { far = min(far, claim - near.y); }
		if (far < q) {
			c = o;
		} else if (far < q * 2.0) {
			c = tones[0].rgb;
		} else if (small) {
			c = mix(c, o, 0.22);
		} else if (d < max(0.5 - far / claim * 1.0, g.a > 0.5 ? 0.0 : 0.13)) {
			c = mix(c, o, 0.75);
		}
	}

	// what you have not seen: the sheet is torn off there, with a burnt edge. It also ends at the edge of the world
	vec4 k = texture(fog, uv);
	float puff = cloud(cell * 0.35) * 0.55 + cloud(cell * 1.1 + 9.0) * 0.45 - 0.5;
	vec2 rim = min(cell, land - cell) / claim;
	float there = min(min(k.g, 1.0 - k.b) + puff * 0.3, 0.5 + min(rim.x, rim.y) + puff * 0.12 - 0.06);
	float one = q / claim;                                // what a big pixel is on that scale
	if (there < 0.5) {
		c = c_void.rgb;
		bool inside = rim.x > 0.0 && rim.y > 0.0;
		if (inside && k.b > 0.5 && ((id.x + id.y) % 6 + 6) % 6 == 0 && d < 0.55) {
			c = c_mist.rgb;                               // closed regions: hatched out
		}
	} else if (there < 0.5 + min(one * 1.5, 0.12)) {
		c = c_burn.rgb;
	} else if (!small && there < 0.5 + one * 6.0 && d > (there - 0.5) / one / 6.0) {
		c = mix(c, c_burn.rgb, 0.75);
	}
	COLOR = vec4(c, 1.0);
}
