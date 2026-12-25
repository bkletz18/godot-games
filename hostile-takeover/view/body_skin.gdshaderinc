// How a true body looks: shared by bodies and by what they hold
#ifdef HELD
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
}

void fragment() {
	vec4 t = texture(skin, UV, -0.7);
	vec3 c = t.rgb;
	float hot = 0.0;
#ifndef HELD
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
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.5) * smoothstep(-0.1, 0.9, normalize(up).y - normalize(up).x * 0.5);
	ALBEDO = mix(c, c * i_tint.rgb * 1.6, i_tint.a);
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	EMISSION = t.rgb * hot * shine * i_fx.y + c * lift * vec3(0.85, 0.95, 1.25) + rim * mix(rim_col, i_tint.rgb, i_tint.a) * i_fx.w * (1.0 - i_fx.z)
		+ i_tint.rgb * i_tint.a * 0.10 + (vec3(1.0, 0.97, 0.92) * (0.05 + 0.75 * pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.5)) + c * 1.6) * i_fx.x + burn;
#ifndef HELD
	EMISSION *= mix(0.45, 1.0, smoothstep(0.0, 0.9, above));   // darker towards the ground it stands on
#endif
}
