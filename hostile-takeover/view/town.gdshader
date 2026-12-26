shader_type spatial;
// The ground of the town: a paved square on an island of earth, hanging over a sunset that never ends. Everything beyond its edge is sky, far below.
render_mode world_vertex_coords, shadows_disabled;

uniform sampler2D ground_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 mid = vec2(400.0, 472.0);
uniform vec2 wide = vec2(26.0, 18.0);         // half the size of the pavement: Town.WIDE
uniform vec2 spots[7];                        // where the paths lead: the people and the gate, metres from the middle
uniform vec3 deep : source_color = vec3(0.10, 0.05, 0.12);
uniform vec3 cloud : source_color = vec3(0.85, 0.40, 0.42);
uniform vec3 sun : source_color = vec3(1.0, 0.72, 0.42);
uniform vec3 stone : source_color = vec3(0.40, 0.36, 0.40);
uniform vec3 path : source_color = vec3(0.66, 0.55, 0.46);
uniform vec3 earth : source_color = vec3(0.30, 0.23, 0.20);
varying vec3 wp;

void vertex() { wp = VERTEX; }

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// 1 on the border of the pavement, more outside. The rules use the same shape: Town.ground
float paved(vec2 q) { q = abs(q) / wide; return pow(pow(q.x, 3.0) + pow(q.y, 3.0), 0.3333); }

// The island: wider than the pavement, and longest at the back, where the houses stand
float land(vec2 q, float ragged) {
	q.y *= q.y < 0.0 ? 0.80 : 1.14;
	return paved(q) / 1.36 + ragged * 0.10;
}

vec3 below(vec2 p, vec2 slant) {
	vec2 q = p + slant * 40.0 - mid;
	float a = texture(noise_tex, q * vec2(0.0045, 0.010) + vec2(TIME * 0.0016, 0.0)).r;
	float b = texture(noise_tex, q * vec2(0.013, 0.027) - vec2(TIME * 0.0030, 0.0)).g;
	float c = smoothstep(0.34, 0.78, a * 0.65 + b * 0.45);
	float glow = exp(-length(q * vec2(0.55, 1.0) - vec2(6.0, -4.0)) * 0.030);
	vec3 col = mix(deep, cloud * 0.55, c * (0.35 + 0.65 * glow));
	col += sun * pow(glow, 2.2) * 0.35 * (0.4 + 0.6 * c);
	vec2 t = (p + slant * 26.0) * 0.55 + vec2(TIME * 0.10, TIME * 0.05);          // pink slips, drifting down there
	vec2 g = floor(t);
	vec2 o = abs(fract(t) - 0.25 - 0.5 * vec2(hash(g + 3.0), hash(g + 7.0)));
	float turn = abs(sin(TIME * (0.6 + hash(g)) + hash(g) * 40.0));
	col += vec3(1.0, 0.62, 0.66) * step(0.93, hash(g)) * step(o.x, 0.07 * turn) * step(o.y, 0.05) * 0.55;
	return col;
}

void fragment() {
	vec2 p = (floor(wp.xz * 32.0) + 0.5) / 32.0;
	vec2 q = p - mid;
	vec4 n1 = texture(noise_tex, p * 0.045);
	vec4 n2 = texture(noise_tex, p * 0.013 + 0.37);
	float ragged = (n1.r - 0.5) * 1.3 + (n2.g - 0.5);
	vec3 look = normalize(wp - CAMERA_POSITION_WORLD);
	vec2 slant = look.xz / max(-look.y, 0.05);
	vec3 col = vec3(0.0);
	vec3 em = vec3(0.0);
	vec3 nn = vec3(0.0, 1.0, 0.0);
	float rough = 0.85;
	float isle = land(q, ragged);
	if (isle < 1.0) {
		float s = paved(q);
		float grain = dot(texture(ground_tex, p / 8.0).rgb, vec3(0.45));
		if (s < 1.03) {
			float r = length(q);
			vec2 at;                                                              // which stone, and where on it
			vec2 size;
			if (r < 6.4) {                                                        // rings round the monument
				float ring = floor(r / 0.8);
				float n = max(6.0, floor(6.28318 * (ring + 0.5) * 0.8 / 1.1));
				float turn = (atan(q.y, q.x) / 6.28318 + 0.5) * n + ring * 0.5;
				at = vec2(turn, r / 0.8);
				size = vec2(6.28318 * r / n, 0.8);
			} else {
				float row = floor(q.y / 0.9);
				at = vec2(q.x / 1.3 + 0.5 * mod(row, 2.0), q.y / 0.9);
				size = vec2(1.3, 0.9);
			}
			vec2 id = floor(at);
			vec2 f = fract(at) * size;
			float seam = min(min(f.x, size.x - f.x), min(f.y, size.y - f.y));
			float h = hash(id);
			float way = 0.0;                                                      // worn pale where everybody walks
			for (int i = 0; i < 7; i++) {
				vec2 d = spots[i];
				float t = clamp(dot(q, d) / dot(d, d), 0.0, 1.0);
				way = max(way, smoothstep(2.6, 1.3, length(q - d * t) + (n1.b - 0.5) * 1.6));
			}
			col = mix(stone, path, way * 0.75) * (0.72 + 0.34 * h) * (0.55 + 0.75 * grain);
			col *= mix(0.80, 1.12, smoothstep(0.3, 0.7, n2.r));
			float crack = step(0.90, hash(id + 31.0)) * smoothstep(0.05, 0.0, abs(f.x - f.y * 0.8 + (n1.g - 0.5) * 0.5));
			col *= 1.0 - 0.5 * crack;
			col *= seam < 0.045 ? 0.42 : 1.0;
			col *= (r < 6.4 && r > 6.18) ? 0.5 : 1.0;
			nn = normalize(vec3((h - 0.5) * 0.18 + (n1.r - 0.5) * 0.3, 1.0, (fract(h * 7.0) - 0.5) * 0.18 + (n1.b - 0.5) * 0.3));
			if (s > 0.985) {                                                       // the kerb
				float k = floor((atan(q.y, q.x)) * 22.0);
				col = path * (0.8 + 0.3 * hash(vec2(k, 4.0))) * (0.6 + 0.6 * grain);
				col *= fract(atan(q.y, q.x) * 22.0) < 0.06 ? 0.45 : 1.0;
			}
		} else {                                                                  // soil with dry grass and fallen leaves
			float tuft = smoothstep(0.50, 0.66, n1.g * 0.6 + n2.b * 0.5);
			col = mix(earth, vec3(0.34, 0.33, 0.20), tuft) * (0.55 + 0.9 * grain) * (0.8 + 0.4 * n1.r);
			vec2 g = floor(p * 5.0);
			float leaf = step(0.955, hash(g)) * step(length(fract(p * 5.0) - 0.5), 0.30);
			col = mix(col, mix(vec3(0.62, 0.30, 0.18), vec3(0.66, 0.44, 0.40), hash(g + 9.0)), leaf * 0.8);
			col *= 1.0 - 0.45 * smoothstep(1.10, 1.03, s);
			nn = normalize(vec3((n1.r - 0.5) * 0.9, 1.0, (n1.b - 0.5) * 0.9));
		}
		float lip = 1.0 - isle;
		col *= mix(0.45, 1.0, smoothstep(0.0, 0.05, lip));
		em += sun * smoothstep(0.018, 0.0, lip) * 0.22;
	} else {
		em = below(p, slant);
		float down = 9.0;                                                         // metres to the ground north of here: the side of the island, facing us
		for (int i = 1; i <= 14; i++) {
			float d = float(i) * 0.45;
			if (land(q - vec2(0.0, d), ragged) < 1.0) { down = d - 0.45; break; }
		}
		float drop = 3.0 + 3.6 * n2.r + 1.4 * step(0.5, texture(noise_tex, vec2(p.x * 0.13, 0.5)).r);
		if (down < drop) {
			float k = 1.0 - down / drop;
			float ribs = 0.5 + 0.7 * texture(noise_tex, vec2(p.x * 0.14, p.y * 0.03)).g;
			float g = dot(texture(ground_tex, vec2(p.x, p.y * 1.3 + 3.0) / 8.0).rgb, vec3(0.45));
			vec3 r = mix(earth * 1.2, stone * 0.8, step(0.55, texture(noise_tex, p * vec2(0.06, 0.20)).b)) * (0.5 + 0.9 * g) * ribs;
			float whole = smoothstep(0.0, 0.25, k + (n1.b - 0.5) * 0.35);
			col = r * whole * 0.8;
			em = mix(em, r * (0.10 + 0.25 * k) + cloud * (1.0 - k) * 0.12, whole);
			nn = normalize(vec3((n1.r - 0.5) * 0.8, 0.25, 1.0));
		}
	}
	ALBEDO = col;
	EMISSION = em;
	ROUGHNESS = rough;
	SPECULAR = 0.25;
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
