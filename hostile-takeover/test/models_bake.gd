extends SceneTree
## Builds every 3D building with its baked light and saves it in assets/models/. Run after any change to model_shapes.gd, model_kit.gd or the atlas:
## godot --headless --path . -s res://test/models_bake.gd -- [kind ...]

func _init() -> void:
	var only := OS.get_cmdline_user_args()
	for kind: String in BuildModels.KINDS:
		if not only.is_empty() and kind not in only:
			continue
		var line := kind.rpad(11)
		for level in BuildModels.MOST.get(kind, 2) + 1:
			var t := Time.get_ticks_msec()
			var m: ArrayMesh = BuildModels.Shapes.build(kind, level)
			var air := m.surface_get_array_len(1) / 3 if m.get_surface_count() > 1 else 0
			ResourceSaver.save(m, "res://assets/models/%s_%d.res" % [kind, level], ResourceSaver.FLAG_COMPRESS)
			var box := AABB()
			for v: Vector3 in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				box = box.expand(v)
			line += "  %d: %d+%d tris, %.1f x %.1f, %.1f high, %d ms |" % [level, m.surface_get_array_index_len(0) / 3, air, box.size.x, box.size.z, box.end.y, Time.get_ticks_msec() - t]
		print(line)
	quit()
