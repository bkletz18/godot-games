shader_type spatial;
// A real body: lit and shadowed by the same lamps as the land, with a little light of its own so it never sinks into the dark. See view/body.gd
render_mode cull_disabled, skip_vertex_transform;
#include "body.gdshaderinc"
#include "body_skin.gdshaderinc"
