shader_type spatial;
// A weapon in a true body's hand: a mesh of its own, painted and lit like the body that holds it (view/held.gd)
#define HELD
render_mode cull_disabled, skip_vertex_transform;
#include "body.gdshaderinc"
#include "body_skin.gdshaderinc"
