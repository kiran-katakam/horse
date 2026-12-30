extends SceneTree

func _initialize():
	for source in ["bay","bridle","groom"]:
		var f := FileAccess.open("../sculpt/build/" + source, FileAccess.READ)
		if f == null:
			push_error("Run the sculpture scripts first")
			quit(1)
			return
		var n := f.get_32()
		var indices := f.get_32()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = f.get_buffer(n*12).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = f.get_buffer(n*12).to_vector3_array()
		arrays[Mesh.ARRAY_COLOR] = f.get_buffer(n*16).to_color_array()
		arrays[Mesh.ARRAY_TEX_UV] = f.get_buffer(n*8).to_vector2_array()
		arrays[Mesh.ARRAY_TEX_UV2] = f.get_buffer(n*8).to_vector2_array()
		arrays[Mesh.ARRAY_BONES] = PackedInt32Array(Array(f.get_buffer(n*16).to_float32_array()))
		arrays[Mesh.ARRAY_WEIGHTS] = f.get_buffer(n*16).to_float32_array()
		arrays[Mesh.ARRAY_INDEX] = f.get_buffer(indices*4).to_int32_array()
		var asset := ArrayMesh.new()
		asset.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var status := ResourceSaver.save(asset,"res://art/"+source+".res",ResourceSaver.FLAG_COMPRESS)
		if status != OK:
			quit(status)
			return
		print("Baked ",source," (",n," vertices)")
	quit()
