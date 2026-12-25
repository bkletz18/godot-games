extends SceneTree
## Turns what bodies.py wrote into assets/bodies/<kind>.res: one mesh that also carries its moves. -- <full path of the raw folder>


func _initialize() -> void:
	var raw := OS.get_cmdline_user_args()[0]
	for file in DirAccess.get_files_at(raw):
		if not file.ends_with(".json"):
			continue
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(raw.path_join(file)))
		var f := FileAccess.open(raw.path_join(file.get_basename() + ".bin"), FileAccess.READ)
		var n := int(info.points)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(n * 4)      # which bones pull it
		a[Mesh.ARRAY_CUSTOM1] = f.get_buffer(n * 4)      # and how much
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(info.faces) * 12).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		var wide := int(info.bones) * 3
		m.set_meta("poses", Image.create_from_data(wide, int(info.rows), false, Image.FORMAT_RGBAF, f.get_buffer(wide * int(info.rows) * 16)))
		m.set_meta("info", info)
		print(info.kind, " ", error_string(ResourceSaver.save(m, "res://assets/bodies/%s.res" % info.kind, ResourceSaver.FLAG_COMPRESS)))
	quit()
