shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// What moves about in a room of the ore depot for the eye alone (view/halls.gd _life). 0: rats along the walls, 1: bats in circles under the vault, 2: embers
uniform int what = 0;
uniform vec4 room = vec4(0.0);         // x, z, width, depth
uniform vec3 tone : source_color = vec3(0.9, 0.3, 0.3);
uniform float lit = 1.0;
uniform vec2 me = vec2(0.0);
varying float heat;

vec2 rim(float u) {                    // once round the room, 0.7 m from its walls
	vec2 size = room.zw - 1.4;
	float far = fract(u) * 2.0 * (size.x + size.y);
	vec2 p = far < size.x ? vec2(far, 0.0) : far < size.x + size.y ? vec2(size.x, far - size.x) : far < 2.0 * size.x + size.y ? vec2(2.0 * size.x + size.y - far, size.y)
		: vec2(0.0, 2.0 * (size.x + size.y) - far);
	return room.xy + 0.7 + p;
}

void vertex() {
	vec4 id = INSTANCE_CUSTOM;
	vec3 v = VERTEX;
	heat = 1.0;
	if (what == 0) {
		float long_ = 2.0 * (room.z + room.w);
		float run = TIME * (0.5 + id.y) * 2.4;        // it stops now and then and sits
		run += 2.2 * sin(TIME * (0.6 + id.z)) ;
		float way = id.z > 0.5 ? 1.0 : -1.0;
		float u = id.x + way * run / long_;
		vec2 p = rim(u);
		vec2 q = rim(u + way * 0.3 / long_) - p;
		float a = atan(q.y, q.x);
		v.z += sin(TIME * 14.0 + UV.x * 4.0) * 0.12 * UV.x;
		v.y += abs(sin(TIME * 16.0 + id.x * 9.0)) * 0.03;
		v = vec3(cos(a) * v.x - sin(a) * v.z, v.y, sin(a) * v.x + cos(a) * v.z) * (0.9 + 0.5 * id.y);
		VERTEX = v + vec3(p.x, 0.03, p.y);
	} else if (what == 1) {
		float t = TIME * (0.45 + 0.3 * id.y) * (id.z > 0.5 ? 1.0 : -1.0) + id.x * 40.0;
		vec2 c = room.xy + room.zw * (0.25 + 0.5 * vec2(id.y, id.z));
		vec2 r = min(room.zw * 0.24, vec2(9.0)) * (0.6 + 0.4 * sin(t * 0.37));
		vec2 p = c + vec2(cos(t), sin(t * 1.3)) * r;
		vec2 q = vec2(-sin(t), 1.3 * cos(t * 1.3)) * r * (id.z > 0.5 ? 1.0 : -1.0);
		float a = atan(q.y, q.x);
		v.y += UV.x * 0.55 * sin(TIME * 17.0 + id.x * 20.0);
		v.z *= 1.0 - 0.35 * UV.x * abs(cos(TIME * 17.0 + id.x * 20.0));
		VERTEX = vec3(cos(a) * v.x - sin(a) * v.z, v.y, sin(a) * v.x + cos(a) * v.z) * 1.15 + vec3(p.x, 6.0 + 1.4 * sin(t * 2.1), p.y);
	} else {
		float t = fract(TIME * (0.16 + 0.14 * id.y) + id.x);
		heat = (1.0 - t) * 1.6;
		v *= 1.0 - 0.6 * t;
		VERTEX = v + vec3((id.y - 0.5) * 0.9 + sin(t * 9.0 + id.z * 9.0) * 0.5 * t, t * 4.2, (id.z - 0.5) * 0.7);
	}
}

void fragment() {
	ALBEDO = (what == 2 ? tone * heat * 1.4 : mix(vec3(0.035, 0.03, 0.045), tone * 0.12, 0.4)) * lit;
}
