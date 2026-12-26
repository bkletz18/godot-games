shader_type spatial;
// The ground of the town: dark stone with gold laid in, a garden round it, two red pools. Beyond the edge there is nothing: town_sky.gdshader shows through.
render_mode world_vertex_coords;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 mid = vec2(400.0, 472.0);
uniform vec2 wide = vec2(26.0, 18.0);         // half the size of the pavement: Town.WIDE
uniform vec2 spots[7];                        // where the paths lead: the people and the gate, metres from the middle
uniform vec3 white : source_color = vec3(0.29, 0.28, 0.285);
uniform vec3 grey : source_color = vec3(0.165, 0.16, 0.172);
uniform vec3 path : source_color = vec3(0.36, 0.32, 0.29);
uniform vec3 gold : source_color = vec3(0.62, 0.42, 0.17);
uniform vec3 bone : source_color = vec3(0.66, 0.61, 0.54);
uniform vec3 lawn : source_color = vec3(0.070, 0.105, 0.080);
varying vec3 wp;

void vertex() { wp = VERTEX; }

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// 1 on the border of the pavement, more outside. The rules use the same shape: Town.ground
float paved(vec2 q) { q = abs(q) / wide; return pow(pow(q.x, 3.0) + pow(q.y, 3.0), 0.3333); }

// 1 on the edge of the island. The same as edge() in town_shapes.gd
float land(vec2 q) { q.y *= q.y < 0.0 ? 0.90 : 1.14; return paved(q) / 1.2; }

float line(float d, float w) { return step(abs(d), w); }

// A star with four long points, r long: over 0 inside
float star4(vec2 q, float r, float thin) { q = abs(q) / r; return 1.0 - pow(q.x, thin) - pow(q.y, thin); }

void fragment() {
	vec2 p = (floor(wp.xz * 32.0) + 0.5) / 32.0;
	vec2 q = p - mid;
	if (land(q) > 1.0) discard;
	vec4 n1 = texture(noise_tex, p * 0.045);
	vec4 n2 = texture(noise_tex, p * 0.013 + 0.37);
	float s = paved(q);
	float r = length(q);
	vec3 col;
	vec3 em = vec3(0.0);
	vec3 nn = vec3(0.0, 1.0, 0.0);
	float rough = 0.34;
	float metal = 0.0;
	float vein = smoothstep(0.035, 0.0, abs(texture(noise_tex, p * 0.11 + n1.rg * 0.15).r - 0.5)) * 0.16;
	vec2 basin = vec2(abs(q.x) - 28.4, q.y - 3.8) / vec2(1.75, 4.3);
	float pool = pow(pow(abs(basin.x), 2.6) + pow(abs(basin.y), 2.6), 1.0 / 2.6);
	if (s < 1.03) {
		vec2 at;                                                                  // which stone, and where on it
		vec2 size;
		float trim = 0.0;
		if (r < 8.6) {                                                            // rings round the monument
			float ring = floor(r / 1.05);
			float n = max(8.0, floor(6.28318 * (ring + 0.5) * 1.05 / 1.5 / 4.0) * 4.0);
			float turn = (atan(q.y, q.x) / 6.28318 + 0.5) * n + ring * 0.5;
			at = vec2(turn, r / 1.05);
			size = vec2(6.28318 * r / n, 1.05);
			float a = atan(q.y, q.x);                                             // a sun of sixteen rays
			float ray = abs(fract(a / 6.28318 * 16.0) - 0.5) * 2.0;
			float star = step(r, mix(7.4, 4.2, ray)) * step(3.0, r);
			trim = line(r - 8.5, 0.07) + line(r - 7.9, 0.035);
			col = mix(white, vec3(0.115, 0.007, 0.011), star);
			trim += star * step(mix(7.4, 4.2, ray) - 0.16, r);
		} else {
			at = q / 1.9;
			size = vec2(1.9);
			col = mix(white, grey, 0.55 * mod(floor(at.x) + floor(at.y), 2.0));
		}
		float cut = step(abs(fract((p.y + n1.g * 3.0 + n2.r * 5.0) * 4.0) - 0.5), 0.10) * step(0.5, n1.b);      // fine engraved lines
		col *= 1.0 + 0.16 * cut;
		vec2 id = floor(at);
		vec2 f = fract(at) * size;
		float seam = min(min(f.x, size.x - f.x), min(f.y, size.y - f.y));
		float h = hash(id);
		float way = 0.0;                                                          // a warm carpet of stone to everybody
		float rim = 0.0;
		if (r >= 8.6) for (int i = 0; i < 7; i++) {
			vec2 d = spots[i];
			float t = clamp(dot(q, d) / dot(d, d), 0.0, 1.0);
			float off = length(q - d * t);
			way = max(way, step(off, 1.5));
			rim = max(rim, line(off - 1.5, 0.05));
		}
		trim += rim * step(way, 0.5) + rim * way * 0.0;
		// drawn on the floor as on a poster: thin circles, lines through the middle, stars where they meet
		float ink = 0.0;
		if (s < 0.95 && r > 8.6) {
			float a = atan(q.y, q.x);
			ink = line(r - 12.2, 0.035) + line(r - 12.55, 0.02) + line(r - 16.4, 0.03);
			ink += line(r - 12.38, 0.09) * step(abs(fract(a / 6.28318 * 96.0) - 0.5), 0.10);
			ink += min(line(q.x, 0.03) + line(q.y, 0.03) + line(abs(q.x) - abs(q.y), 0.035), 1.0) * step(r, 16.4);
			for (int i = 0; i < 8; i++) {
				float t = float(i) * 0.785398;
				vec2 o = q - vec2(cos(t), sin(t)) * 12.38;
				float ring = length(o);
				ink = ring < 1.25 ? 0.0 : ink;
				ink += line(ring - 1.22, 0.035) + line(ring - 0.62, 0.02) + step(0.0, star4(o, i % 2 == 0 ? 1.12 : 0.8, 0.52));
			}
			vec2 o = vec2(abs(q.x) - 19.4, q.y - 1.0);                              // and one large sign to either side
			float ring = length(o);
			ink += line(ring - 2.7, 0.04) + line(ring - 2.5, 0.02) + line(ring - 1.6, 0.025) + step(0.0, star4(o, 2.4, 0.5)) + (line(o.x, 0.02) + line(o.y, 0.02)) * step(ring, 3.4);
		}
		ink = clamp(ink, 0.0, 1.0) * step(way, 0.5) * step(0.32, n1.b * 0.6 + n2.g * 0.4 + 0.16);       // worn away in places
		col = mix(col, path * (0.93 + 0.1 * h), way * 0.8);
		col *= (0.92 + 0.10 * h) * (1.0 + vein * 1.6) * mix(0.90, 1.04, n2.r);
		float crack = step(abs(texture(noise_tex, p * 0.07 + h * 3.0).g - 0.5), 0.007) * step(0.80, fract(h * 13.0));     // some stones have broken
		col *= 1.0 - 0.65 * crack;
		float chip = step(seam, 0.07) * step(0.86, hash(floor(p * 9.0)));
		col *= seam < 0.035 ? 0.55 : (seam < 0.065 ? 1.18 : 1.0);
		col *= 1.0 - 0.4 * chip;
		if (r >= 8.6 && way < 0.5 && fract(h * 31.0) > 0.90) {                      // a stone with a star in it
			vec2 o = f - size * 0.5;
			float m = max(abs(o.x), abs(o.y));
			ink = max(ink, step(0.0, star4(o, 0.62, 0.55)) + line(m - 0.74, 0.02));
			ink = max(ink, line(length(o) - 0.42, 0.018));
		}
		if (way > 0.5) {                                                          // the way to each of them is laid like a carpet
			float k = hash(floor(p * 16.0));
			col *= 0.86 + 0.22 * k;
			ink = 0.0;
		}
		col = mix(col, bone * (0.75 + 0.4 * n1.g), clamp(ink, 0.0, 1.0));
		float wet = smoothstep(0.60, 0.66, n2.b * 0.62 + n1.r * 0.38) * (1.0 - chip);   // it has rained
		col *= mix(1.0, 0.50, wet);
		rough = mix(0.42 + 0.2 * h, 0.07, wet);
		nn = normalize(vec3((h - 0.5) * 0.03, 1.0, (fract(h * 7.0) - 0.5) * 0.03));
		if (s > 0.955) {                                                          // the border
			col = white * 1.35 * (1.0 - vein);
			trim = line(s - 0.963, 0.0032) + line(s - 1.024, 0.004);
			float k = (atan(q.y, q.x) / 6.28318) * 132.0;
			vec2 m = vec2(fract(k) - 0.5, (s - 0.993) * 22.0);
			trim += line(abs(m.x) + abs(m.y) - 0.36, 0.05);
		}
		trim = clamp(trim, 0.0, 1.0);
		col = mix(col, gold * (0.8 + 0.4 * n1.g), trim);
		metal = trim * 0.5;
	} else if (pool < 1.0) {
		vec2 flow = vec2(TIME * 0.02, TIME * 0.013);
		float w = 1.0 - abs(texture(noise_tex, p * 0.16 + flow).r + texture(noise_tex, p * 0.21 - flow.yx).g - 1.0) * 7.0;
		w = floor(clamp(w, 0.0, 1.0) * 4.0) / 4.0;
		col = mix(vec3(0.05, 0.0, 0.005), vec3(0.38, 0.015, 0.02), clamp(1.1 - pool + n1.r * 0.3, 0.0, 1.0));
		col = mix(col, vec3(1.0, 0.42, 0.32), w * 0.45);
		em = col * 0.35 + vec3(0.7, 0.4, 0.35) * step(0.996, hash(floor(p * 6.0) + floor(TIME * 2.0)));
		rough = 0.12;
	} else if (pool < 1.22) {
		col = white * 1.6 * (1.0 - vein);
		col = mix(col, gold, step(pool, 1.05));
		col *= pool > 1.18 ? 0.75 : 1.0;
	} else {                                                                      // lawn, clipped in bands, with beds of flowers
		float blade = hash(floor(p * 16.0));
		col = lawn * (0.72 + 0.5 * blade) * (0.8 + 0.4 * n1.r);
		vec2 g = floor(p * 5.5);
		float bed = smoothstep(0.50, 0.60, n1.g * 0.55 + n2.b * 0.45);
		float leaf = step(1.0 - mix(0.03, 0.55, bed), hash(g)) * step(length(fract(p * 5.5) - 0.5), 0.36);
		col = mix(col, mix(vec3(0.36, 0.02, 0.03), vec3(0.60, 0.05, 0.05), hash(g + 9.0)) * (0.75 + 0.35 * blade), leaf);
		col *= mix(0.6, 1.0, smoothstep(1.03, 1.045, s));
		rough = 0.95;
	}
	ALBEDO = col;
	EMISSION = em;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = rough < 0.2 ? 0.75 : 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
}
