shader_type spatial;
// What a true body holds in its hand: the picture of the weapon, given thickness (view/held.gd)
#define HELD
render_mode cull_disabled, skip_vertex_transform;
#include "body.gdshaderinc"
#include "body_skin.gdshaderinc"
