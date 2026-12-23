extends SceneTree
## Brings the land's small models in from the look's model scripts:
##   godot --headless --path . -s tools/LandModels.gd -- <folder of .msh files>
## Each is thinned to the budget and saved with levels of detail.

const WANT := {"bush": 0, "dry": 0, "tuft": 0, "flowers": 0, "cactus0": 900, "cactus1": 900,
	"rock0": 700, "rock1": 700, "rock2": 700, "rock3": 700,
	"rock_red0": 700, "rock_red1": 700, "rock_red2": 700, "rock_red3": 700}

func _init() -> void:
	var from: String = OS.get_cmdline_user_args()[0]
	for name: String in WANT:
		var f := FileAccess.open("%s/%s.msh" % [from, name], FileAccess.READ)
		var head: Array = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
		var out := ImporterMesh.new()
		var mats: Array = []
		for h in head:
			var c := int(h[1])
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = f.get_buffer(c * 12).to_vector3_array()
			a[Mesh.ARRAY_NORMAL] = f.get_buffer(c * 12).to_vector3_array()
			a[Mesh.ARRAY_TEX_UV] = f.get_buffer(c * 8).to_vector2_array()
			var cf := f.get_buffer(c * 12).to_float32_array()
			var cc := PackedColorArray()
			for i in c:
				cc.append(Color(cf[i * 3], cf[i * 3 + 1], cf[i * 3 + 2]))
			a[Mesh.ARRAY_COLOR] = cc
			a[Mesh.ARRAY_INDEX] = f.get_buffer(int(h[2]) * 4).to_int32_array()
			var st := SurfaceTool.new()
			st.create_from_arrays(a)
			st.generate_tangents()
			a = st.commit_to_arrays()
			var most := int(WANT[name])
			if most > 0:
				# The finest level inside the budget becomes the model itself.
				var trial := ImporterMesh.new()
				trial.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
				trial.generate_lods(60.0, 60.0, [])
				for k in trial.get_surface_lod_count(0):
					var idx := trial.get_surface_lod_indices(0, k)
					if idx.size() / 3 <= most * 1.6:
						a[Mesh.ARRAY_INDEX] = idx
						break
			out.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
			mats.append(String(h[0]))
		if int(WANT[name]) > 0:
			out.generate_lods(60.0, 60.0, [])
		var mesh := out.get_mesh()
		mesh.set_meta("materials", mats)
		ResourceSaver.save(mesh, "res://assets/models/look3/land/%s.res" % name, ResourceSaver.FLAG_COMPRESS)
		print(name, " ", mesh.surface_get_array_index_len(0) / 3, " triangles, ", mesh.get_aabb().size)
	quit()
