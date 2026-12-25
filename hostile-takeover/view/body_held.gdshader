shader_type spatial;
// What a true body holds in its hand: the picture of a weapon without a mesh of its own, given thickness (view/held.gd)
#define HELD
#define FLAT
render_mode cull_disabled, skip_vertex_transform;
#include "body.gdshaderinc"
#include "body_skin.gdshaderinc"
