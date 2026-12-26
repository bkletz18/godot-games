shader_type spatial;
// The shadow of what flora.gd makes: only its place. Nothing is cut out here, so the graphics card need not look at a single point of it.
render_mode world_vertex_coords, cull_disabled, unshaded;
#include "height.gdshaderinc"

void vertex() {
	VERTEX.y += land_h(MODEL_MATRIX[3].xz) + INSTANCE_CUSTOM.x;
}
