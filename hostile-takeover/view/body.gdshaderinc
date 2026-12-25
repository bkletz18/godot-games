// A true body. The bones are moved here, on the graphics card: `poses` has a row for each moment of each move and three points for each bone.
// Heights are in "picture metres" like those of the cards beside it, and the land's height is added here too.
#include "height.gdshaderinc"
#include "peek.gdshaderinc"
uniform float stretch = 1.555;
#ifndef HELD
uniform sampler2D poses : filter_nearest, repeat_disable;
#endif
instance uniform vec4 i_fx = vec4(0.0, 1.0, 0.0, 0.25);      // white flash, glow of bright parts, dissolve, rim light
instance uniform vec4 i_tint = vec4(1.0, 1.0, 1.0, 0.0);     // colour and how much of it
instance uniform vec4 i_edge = vec4(0.0);                    // a thin glowing outline: colour and strength
instance uniform vec4 i_tone = vec4(1.0, 1.0, 1.0, 0.0);     // recoloured by brightness, a = how much: the Warden's hardened skin
instance uniform vec4 i_pose = vec4(0.0);                    // two rows of `poses`, how far between them, and how much of i_was is still in it
instance uniform vec4 i_was = vec4(0.0);                     // the same for the move before
instance uniform vec2 i_foot = vec2(0.0);                    // from this thing to the feet it belongs to: for what is held in a hand
varying vec3 rest;                                           // where this point is on the resting body
varying float base_z;
varying float above;                                         // metres above the ground it stands on

#ifndef HELD
mat4 bone(int row, int b) {
	return mat4(texelFetch(poses, ivec2(b * 3, row), 0), texelFetch(poses, ivec2(b * 3 + 1, row), 0), texelFetch(poses, ivec2(b * 3 + 2, row), 0), vec4(0.0, 0.0, 0.0, 1.0));
}

mat4 moved(vec4 pose, vec4 which, vec4 pull) {
	mat4 m = mat4(0.0);
	for (int i = 0; i < 4; i++) {
		if (pull[i] <= 0.0) continue;
		int b = int(which[i] * 255.0 + 0.5);
		m += (bone(int(pose.x + 0.5), b) * (1.0 - pose.z) + bone(int(pose.y + 0.5), b) * pose.z) * pull[i];
	}
	return m;
}
#endif

void place(inout vec3 v, inout vec3 n, vec4 which, vec4 pull, mat4 model, mat4 look, float grow, out float foot_z, out float high) {
#ifndef HELD
	pull /= dot(pull, vec4(1.0));
	mat4 m = moved(i_pose, which, pull);
	if (i_pose.w > 0.001) m = m * (1.0 - i_pose.w) + moved(i_was, which, pull) * i_pose.w;
	v = (vec4(v, 1.0) * m).xyz;                                // the rows of each bone are the columns here
	v.y = max(v.y, 0.0);
	n = (vec4(n, 0.0) * m).xyz;
#endif
	vec3 o = model[3].xyz + vec3(i_foot.x, 0.0, i_foot.y);
	foot_z = o.z;
	v = (model * vec4(v, 1.0)).xyz;
	n = mat3(model) * (n / vec3(dot(model[0].xyz, model[0].xyz), dot(model[1].xyz, model[1].xyz), dot(model[2].xyz, model[2].xyz)));
	n = normalize(n / vec3(1.0, stretch, 1.0));
	high = v.y * stretch;
	v.y = high + land_h(o.xz);
	v += n * grow;
	v = (look * vec4(v, 1.0)).xyz;
	n = normalize(mat3(look) * n);
}

float spot(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
