extends SceneTree

func _init():
	for item in ["horse", "mane"]:
		var data := FileAccess.open(OS.get_cmdline_user_args()[0].path_join(item), FileAccess.READ)
		var count := data.get_32()
		var num_indices := data.get_32()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = data.get_buffer(count * 12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = data.get_buffer(count * 12).to_vector3_array()
		arrays[Mesh.ARRAY_TEX_UV] = data.get_buffer(count * 8).to_vector2_array()
		if item == "mane":
			arrays[Mesh.ARRAY_TEX_UV2] = data.get_buffer(count * 8).to_vector2_array()
		arrays[Mesh.ARRAY_CUSTOM0] = data.get_buffer(count * 16).to_float32_array()
		arrays[Mesh.ARRAY_CUSTOM1] = data.get_buffer(count * 16).to_float32_array()
		arrays[Mesh.ARRAY_INDEX] = data.get_buffer(num_indices * 4).to_int32_array()
		var format := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, format)
		print(item, " vertices ", count, " faces ", num_indices / 3)
		if ResourceSaver.save(mesh, "res://assets/" + item + ".res", ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
	quit()
