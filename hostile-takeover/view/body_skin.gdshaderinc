// How a true body looks: shared by bodies and by what they hold
#ifdef FLAT
uniform sampler2D skin : source_color, filter_nearest_mipmap;
#else
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;      // the see-through part is what glows
#endif
uniform float bright = 1.0;
uniform float shine = 0.0;                                   // how hard the glowing parts glow
uniform float lift = 0.09;                                   // a little light of its own
uniform vec4 company = vec4(0.0);                            // what the teal parts turn into, a = how much
uniform vec3 rim_col = vec3(0.40, 0.52, 0.76);
uniform bool tall = false;                                   // turns see-through where it stands in front of you
varying vec3 up;
#ifndef FLAT
// Pixel art: a body is painted in squares that face the camera and move with it, as large as the points of the trees and ore beside it.
uniform float points = 34.0;                                 // squares a metre, 0 = smooth
varying flat vec3 stand;                                     // where it stands, seen from the camera
#endif

void vertex() {
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float foot_z;
	float high;
	rest = v;
	place(v, n, CUSTOM0, CUSTOM1, MODEL_MATRIX, VIEW_MATRIX, 0.0, foot_z, high);
	base_z = foot_z;
	above = high;
	VERTEX = v;
	NORMAL = n;
	up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
#ifndef FLAT
	stand = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].x, MODEL_MATRIX[3].y + land_h(MODEL_MATRIX[3].xz + i_foot), MODEL_MATRIX[3].z, 1.0)).xyz;
#endif
}

void fragment() {
	vec4 t = texture(skin, UV, -0.7);
#ifndef FLAT
	vec2 grid = (VERTEX.xy / VERTEX.z * stand.z - stand.xy) * points;
	vec2 one = vec2(dFdx(grid.x), dFdy(grid.y));             // squares a screen point covers
	float square = points > 0.0 ? smoothstep(1.0, 0.75, abs(one.x)) : 0.0;      // smooth where a square would be smaller than a point of the screen
	if (square > 0.0) {
		vec2 go = (floor(grid) + 0.5 - grid) / one;          // screen points from here to the middle of the square
		vec2 ux = dFdx(UV);
		vec2 uy = dFdy(UV);
		float wide = max(length(ux), length(uy)) / abs(one.x);
		vec2 to = ux * go.x + uy * go.y;
		if (length(to) < 0.02) {                             // not across the edge of a surface that is seen from the side
			float lod = max(0.0, log2(wide * float(textureSize(skin, 0).x)) - 1.2);
			vec4 s = textureLod(skin, UV + to, lod);
			vec3 round_it = textureLod(skin, UV + to, lod + 2.5).rgb;
			if (s.a > 0.9) s.rgb = min(s.rgb, round_it * 2.0 + 0.02);      // no lone bright specks
			s.rgb = max(s.rgb + (s.rgb - round_it) * 0.7, s.rgb * 0.4);      // each square a little further from its neighbours, or cracks and seams melt away
			t = mix(t, s, square);
			vec3 bend = dFdx(NORMAL) * go.x + dFdy(NORMAL) * go.y;
			if (dot(bend, bend) < 0.12) NORMAL = normalize(NORMAL + bend * square);
		}
		float l = pow(max(max(t.r, max(t.g, t.b)), 0.0005), 0.4545);      // few shades, as if from a palette
		t.rgb *= mix(1.0, pow((floor(l * 16.0) + 0.5) / 16.0 / l, 2.2), 0.5 * square * step(0.04, l));
	}
#endif
	vec3 c = t.rgb;
	float hot = 0.0;
#ifndef FLAT
	hot = clamp((1.0 - t.a) / 0.88, 0.0, 1.0);
	c = mix(vec3(dot(c, vec3(0.33))), c, 0.9);
#endif
	if (!IN_SHADOW_PASS && tall) {
		if (hides_player(SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy, base_z)) discard;
		if (peek_n > 0 && peeked(vec3(0.0, 0.0, base_z), -50.0, SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy)) discard;
	}
	vec3 burn = vec3(0.0);
	if (i_fx.z > 0.0) {                                        // it crumbles in small cubes
		float h = spot(floor(rest * 14.0));
		if (h < i_fx.z) discard;
		burn = (i_edge.a > 0.0 ? i_edge.rgb : vec3(0.6, 0.25, 1.0)) * 1.3 * smoothstep(0.18, 0.0, h - i_fx.z);
	}
	if (company.a > 0.0) c = mix(c, max(c.g, c.b) * company.rgb * 1.25, company.a * smoothstep(0.02, 0.10, min(c.g, c.b) - c.r));
	c *= bright;
	float much = i_tone.a;
	float front = 0.0;
	if (much >= 2.0) {                                         // plates growing over it from the feet up: 2 + how far (0..100) + the amount
		float far = floor(much - 2.0) / 100.0;
		much = fract(much);
		vec3 g = rest * 2.2;
		vec3 cell = floor(g);
		float near = 9.0;
		vec3 mine = cell;
		for (int z = -1; z <= 1; z++) for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			vec3 o = cell + vec3(float(x), float(y), float(z));
			float d = distance(g, o + vec3(spot(o), spot(o + 7.0), spot(o + 13.0)));
			if (d < near) { near = d; mine = o; }
		}
		float turn = clamp((mine.y / 2.2 + 3.5) / 7.0, 0.0, 1.0) * 0.8 + spot(mine + 3.0) * 0.2;
		front = far < 1.0 ? smoothstep(0.10, 0.0, far - turn) * step(turn, far) : 0.0;      // each plate is bright as it sets
		much *= step(turn, far);
	}
	if (much > 0.0) {
		float lum = max(c.r, max(c.g, c.b));
		c = mix(c, (lum * 1.6 + 0.02) * i_tone.rgb, much) + i_tone.rgb * front * 0.5;
	}
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0) * smoothstep(-0.3, 0.8, normalize(up).y - normalize(up).x * 0.5);
	ALBEDO = mix(c, c * i_tint.rgb * 1.6, i_tint.a);
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	EMISSION = t.rgb * hot * shine * i_fx.y + c * lift * vec3(0.85, 0.95, 1.25) + rim * mix(rim_col, i_tint.rgb, i_tint.a) * i_fx.w * (1.0 - i_fx.z)
		+ i_edge.rgb * min(i_edge.a, 1.0) * pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0) * 0.32 * (1.0 - i_fx.z)      // whose side it is on, along its edge
		+ i_tint.rgb * i_tint.a * 0.10 + (vec3(1.0, 0.97, 0.92) * (0.05 + 0.75 * pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.5)) + c * 1.6) * i_fx.x + burn;
#ifndef HELD
	EMISSION *= mix(0.70, 1.0, smoothstep(0.0, 0.9, above));   // darker towards the ground it stands on
#endif
}

#ifndef FLAT
void light() {
	float d = max(dot(NORMAL, LIGHT), 0.0);
	if (points > 0.0) d = mix(d, floor(d * 4.0 + 0.6) / 4.0, 0.7);      // light falls in a few steps, as if drawn
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
}
#endif
