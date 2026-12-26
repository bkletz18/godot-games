shader_type spatial;
// The land as the lights see it: only its shape. The land's own shader can cut holes (peek), and a shader with holes runs in full
// for every point of the shadow picture: that was two fifths of the graphics card's time (view/terrain.gd).
render_mode world_vertex_coords;
#include "height.gdshaderinc"

void vertex() {
	VERTEX.y += land_h(VERTEX.xz);
}
