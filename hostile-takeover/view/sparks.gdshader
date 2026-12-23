shader_type spatial;
// Every spark, puff and ember in one draw. The instance transform holds start, speed and life; this works out the rest, so flying costs no script time.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;
#include "height.gdshaderinc"
uniform float now = 0.0;
uniform float stretch = 1.555;
varying vec4 c;
varying flat float kind;
varying float left;

void vertex() {
	vec3 vel = MODEL_MATRIX[0].xyz;
	vec3 t = MODEL_MATRIX[1].xyz;      // born, life, size
	vec3 o = MODEL_MATRIX[2].xyz;      // gravity, drag, kind (0 square spark, 1 smoke, 2 streak, 3 star, 4 paper, 5 coin)
	vec3 pos = MODEL_MATRIX[3].xyz;
	float age = now - t.x;
	float k = age / max(t.y, 0.001);
	float alive = step(0.0, age) * step(k, 1.0);
	float dr = max(o.y, 0.001);
	vec3 at = pos + vel * (1.0 - exp(-dr * age)) / dr - vec3(0.0, 0.5 * o.x * age * age, 0.0);
	vec3 v = vel * exp(-dr * age) - vec3(0.0, o.x * age, 0.0);
	if (o.x > 0.0) at.y = max(at.y, 0.05);
	at.y = at.y * stretch + land_h(pos.xz);
	v.y *= stretch;
	kind = o.z;
	left = 1.0 - k;
	c = COLOR;
	float s = t.z * alive;
	vec2 q = UV - 0.5;
	vec3 vp = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	if (o.z > 1.5 && o.z < 2.5) {
		vec2 dir = (VIEW_MATRIX * vec4(v, 0.0)).xy;
		float sp = length(dir);
		dir = sp > 0.01 ? dir / sp : vec2(1.0, 0.0);
		vp.xy += dir * q.x * (s + sp * 0.05 * alive) + vec2(-dir.y, dir.x) * q.y * s * left;
	} else if (o.z > 3.5) {
		float a = (now + pos.x * 3.7) * (o.z > 4.5 ? 15.0 : 5.0 + 3.0 * fract(pos.z * 7.3)) ;      // it tumbles
		vec2 w = o.z > 4.5 ? vec2(cos(a), 1.0) : vec2(cos(a), 1.3 * (0.55 + 0.45 * sin(a * 0.7)));
		float lean = o.z > 4.5 ? 0.0 : 0.5 * sin(a * 0.4);
		vec2 r = q * w * s * smoothstep(0.0, 0.12, left);
		vp.xy += vec2(r.x * cos(lean) - r.y * sin(lean), r.x * sin(lean) + r.y * cos(lean));
		c.rgb *= 0.55 + 0.45 * abs(cos(a));
	} else {
		s *= o.z > 2.5 ? sin(clamp(k, 0.0, 1.0) * PI) : (o.z > 0.5 ? 0.5 + 1.3 * k : mix(1.0, left, 0.8));
		vp.xy += q * s;
	}
	VERTEX = vp;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	if (kind > 4.5) {                        // coin
		float d = length(q);
		if (d > 1.0) discard;
		ALBEDO = c.rgb * (d > 0.72 ? 0.55 : 1.2);
		ALPHA = 1.0;
	} else if (kind > 3.5) {                 // a page with lines of small print
		float line = step(abs(q.x), 0.72) * step(abs(q.y), 0.8) * step(0.5, fract(q.y * 3.0));
		ALBEDO = c.rgb * (1.0 - line * 0.55);
		ALPHA = 1.0;
	} else if (kind > 2.5) {
		float k = max(0.0, 0.06 / (abs(q.x) + 0.03) - 0.07) * (1.0 - abs(q.y)) + max(0.0, 0.06 / (abs(q.y) + 0.03) - 0.07) * (1.0 - abs(q.x));
		ALBEDO = c.rgb * min(k, 1.5) * c.a;
		ALPHA = 0.0;
	} else if (kind > 0.5 && kind < 1.5) {
		vec2 z = floor((q + 1.0) * 7.0) / 7.0 - 0.93;
		float k = smoothstep(1.0, 0.2, length(z)) * c.a * smoothstep(0.0, 0.5, left);
		ALBEDO = c.rgb * k;
		ALPHA = k;
	} else {
		float k = smoothstep(0.0, 0.35, left);
		ALBEDO = c.rgb * 1.4 * k * c.a;
		ALPHA = k * c.a * 0.5;
	}
}
