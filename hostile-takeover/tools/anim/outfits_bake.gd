extends SceneTree
## The hero's outfits, in two steps around wear.py:
## (and the players' weapons, which arms.py writes the same way: assets/bodies/arm-<weapon>.res)
## -- out <file>: writes his body, for wear.py and foes.py to fit them on. -- in <raw folder>: turns what wear.py wrote into assets/bodies/hero-<class>.res

const Body := preload("res://view/body.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a[0] == "out":
		_out(a[1])
	else:
		_in(a[1])
	quit()


func _out(path: String) -> void:
	var m: ArrayMesh = load("res://assets/bodies/hero.res")
	var info: Dictionary = m.get_meta("info")
	var s := m.surface_get_arrays(0)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_32(int(info.points))
	f.store_32(int(info.bones))
	f.store_buffer((s[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
	f.store_buffer(s[Mesh.ARRAY_CUSTOM0])
	f.store_buffer(s[Mesh.ARRAY_CUSTOM1])
	f.store_buffer((s[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array())      # the rest is for foes.py
	f.store_buffer((s[Mesh.ARRAY_TEX_UV] as PackedVector2Array).to_byte_array())
	f.store_32((s[Mesh.ARRAY_INDEX] as PackedInt32Array).size())
	f.store_buffer((s[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array())
	var poses: Image = m.get_meta("poses")
	f.store_32(poses.get_height())
	f.store_buffer(poses.get_data())
	f.store_string(JSON.stringify({"clips": info.clips, "hand": info.hand}))


func _in(raw: String) -> void:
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
		var arm: bool = String(info.kind).begins_with("arm-")      # hangs in one hand: no bones
		if not arm:
			a[Mesh.ARRAY_CUSTOM0] = f.get_buffer(n * 4)
			a[Mesh.ARRAY_CUSTOM1] = f.get_buffer(n * 4)
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(info.faces) * 12).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, 0 if arm else Body.PULL)
		if not arm:
			m.set_meta("size", Vector3(info.size[0], info.size[1], info.size[2]))
		print(info.kind, " ", error_string(ResourceSaver.save(m, "res://assets/bodies/%s.res" % info.kind, ResourceSaver.FLAG_COMPRESS)))
