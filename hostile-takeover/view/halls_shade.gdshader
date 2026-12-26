shader_type spatial;
// The cathedral on the land as the moon sees it: only its shape. halls.gdshader has holes, and a shader with holes runs in full for every point of the shadow picture
#include "height.gdshaderinc"
uniform vec2 foot = vec2(0.0);

void vertex() {
	VERTEX.y += land_h(foot);
}
