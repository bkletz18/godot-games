shader_type spatial;
// The floor of the Rift: a broken plate of dark glass hanging over a storm. Everything beyond its edge is empty sky, far below.
render_mode world_vertex_coords, shadows_disabled;

uniform sampler2D ground_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D plan : filter_linear, repeat_disable;       // r solid ground, g metres to the ground north of here / 8, b rocks standing on it
uniform vec4 area = vec4(40.0, 136.0, 112.0, 96.0);           // what the plan covers: x, z, width, depth in metres
uniform vec2 mid = vec2(96.0, 184.0);
uniform vec3 glow : source_color = vec3(0.2, 0.95, 0.85);     // light in the cracks and along the edge
uniform vec3 deep : source_color = vec3(0.01, 0.03, 0.06);    // the sky far below
uniform vec3 storm : source_color = vec3(0.05, 0.3, 0.4);     // and its clouds
uniform vec3 plate : source_color = vec3(0.8, 0.95, 1.0);     // the colour of the ground itself
uniform float power = 0.0;                                    // 0..1: the way on is open, everything brightens
uniform float tile = 8.0;
varying vec3 wp;

void vertex() { wp = VERTEX; }

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

vec3 below(vec2 p, vec2 slant) {
	vec2 far = p + slant * 46.0 - mid;
	float d = length(far) + 4.0;
	float turn = atan(far.y, far.x) / 6.28318;
	float lane = log(d) * 0.55;
	float n = texture(noise_tex, vec2(turn * 2.0 + lane - TIME * 0.006, lane * 0.7 - TIME * 0.012)).r;
	float m = texture(noise_tex, (p + slant * 26.0) * 0.006 + vec2(TIME * 0.0022, 0.0)).g;
	float cloud = smoothstep(0.42, 0.78, n * 0.62 + m * 0.5);
	float eye = exp(-d * 0.055);
	vec3 c = deep + storm * (cloud * 0.55 + eye * 0.6) * (0.75 + 0.5 * power);
	c += glow * pow(eye, 3.0) * (0.5 + 0.8 * power);
	float vein = smoothstep(0.012, 0.0, abs(m - 0.52)) * cloud;                    // lightning crawling through the clouds
	c += glow * vein * 0.5 * step(0.55, fract(TIME * 0.31 + floor(n * 9.0) * 0.37));
	for (int i = 0; i < 2; i++) {                                                  // stars, or dust, at two depths
		vec2 q = (p + slant * (i == 0 ? 9.0 : 20.0)) * (i == 0 ? 1.1 : 1.7);
		vec2 g = floor(q);
		float s = hash(g + float(i) * 17.0);
		vec2 o = abs(fract(q) - 0.2 - 0.6 * vec2(fract(s * 91.0), fract(s * 37.0)));
		c += mix(glow, vec3(1.0), 0.5) * step(0.955, s) * step(max(o.x, o.y), 0.045) * (0.5 + 0.5 * sin(TIME * 1.5 + s * 90.0));
	}
	return c;
}

void fragment() {
	vec2 p = (floor(wp.xz * 32.0) + 0.5) / 32.0;
	vec4 n1 = texture(noise_tex, p * 0.045);
	vec4 n2 = texture(noise_tex, p * 0.011 + 0.21);
	vec2 bent = p + (n1.rg - 0.5) * 1.5;
	vec4 d = texture(plan, (bent - area.xy) / area.zw);
	float solid = d.r + (n1.b - 0.5) * 0.10;
	const float EDGE = 0.17;
	vec3 look = normalize(wp - CAMERA_POSITION_WORLD);
	vec2 slant = look.xz / max(-look.y, 0.05);
	vec3 col = vec3(0.0);
	vec3 em = vec3(0.0);
	float rough = 0.42;
	vec3 nn = vec3(0.0, 1.0, 0.0);
	if (solid > EDGE) {
		vec3 g = texture(ground_tex, p / tile).rgb;
		float hi = max(g.r, max(g.g, g.b));
		float hot = smoothstep(0.24, 0.5, hi - min(g.r, min(g.g, g.b))) * smoothstep(0.3, 0.7, hi);
		float height = dot(g, vec3(0.45));
		col = height * plate * mix(0.75, 1.6, smoothstep(0.3, 0.7, n2.r)) * (1.0 - hot);
		float pulse = 0.55 + 0.45 * sin(TIME * 1.1 - length(p - mid) * 0.35 + n2.g * 6.0);
		float busy = smoothstep(0.42, 0.62, n2.b + power * 0.2);
		em += glow * hot * (0.10 + 0.65 * busy * pulse) * (1.0 + power * 1.2);
		float glassy = smoothstep(0.5, 0.62, n2.g);                                // clear patches: the storm shows through
		em += below(p, slant) * glassy * 0.30 * (1.0 - smoothstep(0.1, 0.35, height));
		rough = mix(0.6, 0.42, glassy);
		col *= 1.0 - d.b * 0.6;
		float lip = solid - EDGE;
		em += glow * (smoothstep(0.045, 0.0, lip) * 0.9 + smoothstep(0.34, 0.0, lip) * 0.10) * (0.7 + 0.3 * pulse);
		col = mix(col, col * 0.45, smoothstep(0.25, 0.05, lip));
		nn = normalize(vec3((n1.r - 0.5) * 0.9, 1.0, (n1.b - 0.5) * 0.9));
	} else {
		em = below(p, slant);
		float down = d.g * 8.0;                                                    // the broken side of the plate, facing us
		float drop = 1.9 + 3.4 * n1.r * n2.r + 1.6 * step(0.5, texture(noise_tex, vec2(p.x * 0.13, 0.5)).r);
		if (down < drop && d.g < 0.98) {
			vec3 r = dot(texture(ground_tex, vec2(p.x, p.y * 1.4 + 3.0) / tile).rgb, vec3(0.45)) * plate;
			float k = 1.0 - down / drop;
			float ribs = 0.6 + 0.6 * texture(noise_tex, vec2(p.x * 0.16, p.y * 0.02)).g;
			float whole = smoothstep(0.0, 0.22, k + (n1.b - 0.5) * 0.3);          // crumbles away at the bottom
			col = r * ribs * whole;
			em = mix(em, r * ribs * (0.10 + 0.5 * k) + glow * 0.10 * k * k + storm * (1.0 - k) * 0.35, whole);
			nn = normalize(vec3((n1.r - 0.5) * 0.8, 0.25, 1.0));
			rough = 0.6;
		}
	}
	ALBEDO = col;
	EMISSION = em;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
