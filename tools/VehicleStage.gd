extends Node3D
## Pictures of a vehicle on its own wheels, for checking models (not part of
## the game): godot --path . scenes/vehicle_stage.tscn -- --id=pickup --out=/tmp/x
## Add --crane for its crane at rest, working and stretched right out.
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
	# Drawn only when a picture is taken: a hidden window is let draw about
	# once a second, and the vehicle has to settle first.
	RenderingServer.render_loop_enabled = false
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.make_current()
	for id in String(args["id"]).split(","):
		await _show(id)
	get_tree().quit()

var _cam: Camera3D

func _show(id: String) -> void:
	var cam := _cam
	cam.fov = 40
	var v := Hauler.new()
	v.vehicle_id = StringName(id)
	v.position.y = 1.0
	add_child(v)
	for i in 90:
		await get_tree().physics_frame
	if args.has("arch"):
		await _arches(v, id)
		v.queue_free()
		return
	var d := maxf(v.body_size.z, 3.0) * 1.55
	var at := v.global_position + Vector3(0, 0.25, 0)
	var views := {"front": Vector3(-0.75, 0.32, -0.9), "back": Vector3(0.8, 0.45, 0.9), "side": Vector3(-1.25, 0.12, 0.0), "top": Vector3(0.3, 1.1, 0.35)}
	for name: String in views:
		cam.look_at_from_position(at + views[name] * d, at)
		await _snap(id, name)
	if args.has("crane") and v.rig != null and v.rig.has_crane():
		var rig := v.rig
		rig.set_outriggers(true)
		for i in 60:
			await get_tree().physics_frame
		rig.set_physics_process(false)
		rig.set_process(false)
		var short := rig.boom_min
		var far := rig.boom_max
		for shot: Array in [["rest", rig.rest_slew, rig.rest_luff, short, 1.2], ["work", 0.9, 0.55, lerpf(short, far, 0.25), 3.0], ["far", 0.5, 0.75, far, 4.0], ["close", 0.9, 0.9, short, 2.5]]:
			rig.joints = {"slew": shot[1], "luff": shot[2], "ext": shot[3], "line": shot[4], "rot": 0.0}
			for i in 40:
				rig._draw()
			var focus := v.global_transform * (rig.head_offset + Vector3(sin(shot[1]) * cos(shot[2]), sin(shot[2]), cos(shot[1]) * cos(shot[2])) * float(shot[3]) * 0.45)
			cam.look_at_from_position(focus + Vector3(-1.0, 0.35, 0.75).normalized() * (6.0 + float(shot[3]) * 1.25), focus)
			await _snap(id, "crane_" + String(shot[0]))
	cam.fov = 80
	var eye := AssetLook.mark(String(v.vehicle_id), "eye", Vector3(0, 1, 0))
	cam.global_transform = v.global_transform * Transform3D(Basis(Vector3.RIGHT, -0.18), eye)
	await _snap(id, "seat")
	v.queue_free()
	await get_tree().process_frame

func _snap(id: String, name: String) -> void:
	await get_tree().process_frame
	for i in 3:
		RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [args["out"], id, name])
	print("saved ", id, " ", name)

## --arch: the wheels in their arches from the side, as they stand and pressed
## up by each of the given metres (--arch=0,0.1,0.2).
func _arches(v: Hauler, id: String) -> void:
	v.freeze = true
	_cam.fov = 24
	for press in String(args["arch"]).split(","):
		for i in v.wheel_bodies.size():
			var w := v.wheel_bodies[i]
			w.freeze = true
			w.global_position = v.global_transform * (v._anchors[i] + Vector3(0, float(press), 0))
		await get_tree().process_frame
		await get_tree().process_frame
		var d := maxf(v.body_size.z, 2.0) * 1.9 + 2.0
		_cam.global_position = v.global_transform * Vector3(-d, 0.5, -d * 0.22)
		_cam.look_at(v.global_transform * Vector3(0, 0.0, 0))
		RenderingServer.render_loop_enabled = true
		RenderingServer.force_draw()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [args["out"], id, press])
		RenderingServer.render_loop_enabled = false
