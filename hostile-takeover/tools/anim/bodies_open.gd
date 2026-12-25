extends SceneTree
## The other way round from bodies_bake.gd: writes assets/bodies/<kind>.res out as <raw folder>/<kind>.bin and .json, so keyed.py can add moves to a body
## whose model is not at hand. godot --headless --path . -s res://tools/anim/bodies_open.gd -- <kind> <full path of the raw folder>


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var m: ArrayMesh = load("res://assets/bodies/%s.res" % a[0])
	var s := m.surface_get_arrays(0)
	var f := FileAccess.open(a[1].path_join(a[0] + ".bin"), FileAccess.WRITE)
	f.store_buffer((s[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
	f.store_buffer((s[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array())
	f.store_buffer((s[Mesh.ARRAY_TEX_UV] as PackedVector2Array).to_byte_array())
	f.store_buffer(s[Mesh.ARRAY_CUSTOM0])
	f.store_buffer(s[Mesh.ARRAY_CUSTOM1])
	f.store_buffer((s[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
	f.store_buffer((m.get_meta("poses") as Image).get_data())
	FileAccess.open(a[1].path_join(a[0] + ".json"), FileAccess.WRITE).store_string(JSON.stringify(m.get_meta("info")))
	quit()
