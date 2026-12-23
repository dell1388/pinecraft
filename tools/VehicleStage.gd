extends Node3D
## Pictures of a vehicle on its own wheels, for checking models (not part of
## the game): godot --path . scenes/vehicle_stage.tscn -- --id=pickup --out=/tmp/x
## Add --debug-collisions before the scene to see the colliders over it.

var args := {"id": "pickup", "out": "user://stage"}

func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.6, 0.7, 0.8))
	for a in OS.get_cmdline_user_args():
		var kv := String(a).trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, 38, 0)
	sun.light_color = Color(1.0, 0.86, 0.66)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	add_child(sun)
	var ground := StaticBody3D.new()
	ground.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	cs.shape = box
	ground.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.42, 0.40, 0.28)
	bm.material = gm
	mi.mesh = bm
	ground.add_child(mi)
	ground.position.y = -0.5
	add_child(ground)
	var v := Hauler.new()
	v.vehicle_id = StringName(args["id"])
	v.position.y = 1.0
	add_child(v)
	var cam := Camera3D.new()
	cam.fov = 40
	add_child(cam)
	cam.make_current()
	for i in 150:
		await get_tree().physics_frame
	var d := maxf(v.body_size.z, 3.0) * 1.55
	var at := v.global_position + Vector3(0, 0.25, 0)
	var views := {"front": Vector3(-0.75, 0.32, -0.9), "back": Vector3(0.8, 0.45, 0.9), "side": Vector3(-1.25, 0.12, 0.0), "top": Vector3(0.3, 1.1, 0.35)}
	for name: String in views:
		cam.look_at_from_position(at + views[name] * d, at)
		await _snap(name)
	cam.fov = 80
	var eye := AssetLook.mark(String(v.vehicle_id), "eye", Vector3(0, 1, 0))
	cam.global_transform = v.global_transform * Transform3D(Basis(Vector3.RIGHT, -0.18), eye)
	await _snap("seat")
	get_tree().quit()

func _snap(name: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [args["out"], args["id"], name])
	print("saved ", name)
