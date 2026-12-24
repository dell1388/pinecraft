extends Node

## Loads on the real land: the same drive over rough ground with the load loose
## in the bed and strapped down, and how hard the ride knocks it about.
##   godot --headless --path . --fixed-fps 60 scenes/handling_probe.tscn
## With `-- --shots=<folder>` (and a window) it takes pictures of the straps and
## of the outline a held log shows instead.

var world: World

func _ready() -> void:
	var shots := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
	world = load("res://scenes/world.tscn").instantiate()
	world.autosave = false
	world.staged_load = shots == ""
	world.show_menu = false
	add_child(world)
	if shots == "":
		await world.finished_loading
	await _frames(5)
	if shots != "":
		await _shots(shots)
	else:
		var bad := false
		for start: Vector2 in [Vector2(0, 60), Vector2(120, 160), Vector2(-150, 120)]:
			for tied in [false, true]:
				bad = await _drive(start, tied) or bad
		print("HANDLING PROBE: ", "FAIL" if bad else "PASS")
	get_tree().quit()

func _frames(n: int) -> void:
	for i in n:
		get_tree().paused = false
		await get_tree().physics_frame

func _truck(id: StringName, at: Vector2) -> Hauler:
	var truck := Hauler.new()
	truck.setup(world.manager, 0, id)
	truck.terrain = world.terrain
	world.add_child(truck)
	truck.global_position = Vector3(at.x, world.terrain.height_at(at.x, at.y) + truck.spawn_height(), at.y)
	world.hauler = truck
	world.player.global_position = truck.global_position + Vector3(3, 0.5, 0)
	await _frames(90)
	for i in 6:
		truck.load_item(&"wood_pine", Solid.cylinder(0.17, 0.15, 2.6))
		await _frames(8)
	await _frames(90)
	return truck

func _drive(start: Vector2, tied: bool) -> bool:
	var truck := await _truck(&"hauler", start)
	if tied:
		truck.straps.fasten()
	world.drive(truck)
	await _frames(90)
	var from := truck.global_position
	var had := truck.cargo_count()
	var most := 0.0
	var lean := 0.0
	var spells := 0
	var was_loose := false
	var top := 0.0
	Input.action_press("move_forward")
	for f in 60 * 25:
		await get_tree().physics_frame
		most = maxf(most, absf(truck.straps._shake.dot(truck.global_transform.basis.y)))
		lean = maxf(lean, rad_to_deg(acos(clampf(truck.global_transform.basis.y.y, -1, 1))))
		top = maxf(top, truck.linear_velocity.length())
		var loose := truck.fixed_count() < truck.cargo_count()
		if loose and not was_loose:
			spells += 1
		was_loose = loose
	Input.action_release("move_forward")
	print("from %s %s: %.0f m, top %.0f m/s, hardest knock %.1f m/s2, lean %.0f deg, shaken loose %d times, %d of %d logs left" % [start,
		"strapped" if tied else "loose   ", truck.global_position.distance_to(from), top, most, lean, spells, truck.cargo_count(), had])
	world._toggle_vehicle(world.player)
	var lost := had - truck.cargo_count()
	truck.straps.let_go()
	truck.release_load()
	truck.queue_free()
	world.hauler = null
	await _frames(5)
	return tied and (lost > 0 or spells > 0)

func _shots(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	world.hud.visible = false
	var at := Vector2(6, 34)
	var truck := await _truck(&"hauler", at)
	truck.straps.fasten()
	await _frames(60)
	await _shot(folder + "/straps_flatbed.png", truck, Vector3(4.6, 2.9, 4.6), Vector3(0, 0.7, 1.4))
	await _shot(folder + "/straps_close.png", truck, Vector3(-2.6, 2.4, 3.4), Vector3(-0.3, 0.9, 1.4))
	truck.straps.undo()
	truck.queue_free()
	await _frames(5)
	var trailer := await _truck(&"log_trailer", at)
	for i in 8:
		trailer.load_item(&"wood_pine", Solid.cylinder(0.24, 0.2, 6.0))
		await _frames(10)
	await _frames(60)
	trailer.straps.fasten()
	await _frames(60)
	await _shot(folder + "/straps_log_trailer.png", trailer, Vector3(6.5, 3.6, 8.0), Vector3(0, 0.6, 0.5))
	trailer.straps.undo()
	var p := world.player
	p._hold_for_tests = true
	p.global_position = trailer.global_transform * Vector3(2.8, -0.9, 1.8)
	var it := world.manager.spawn(&"wood_oak", trailer.global_transform * Transform3D(LooseItem.lying_basis(0.35), Vector3(0.5, 2.5, 1.8)),
		0, Vector3.ZERO, Solid.cylinder(0.15, 0.13, 2.6), true)
	var over := trailer.global_transform * Vector3(0.45, 2.3, 1.8)
	p.set_third_person(false)
	await _frames(20)
	var to := over - p.eye()
	p.rotation.y = atan2(-to.x, -to.z)
	p.camera.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	it.teleport(Transform3D(LooseItem.lying_basis(trailer.global_rotation.y + 0.35), over))
	p._grab_drag_item(it, it.global_position)
	p._drag_distance = p.eye().distance_to(over)
	await _frames(25)
	print("spot ", p.snap_spot)
	p.avatar.visible = false
	await _shot(folder + "/outline.png", trailer, Vector3(5.2, 4.4, 6.2), Vector3(0.1, 1.2, 1.4))

func _shot(path: String, truck: Hauler, from: Vector3, to: Vector3) -> void:
	var cam := Camera3D.new()
	cam.fov = 50.0
	add_child(cam)
	cam.global_position = truck.global_transform * from
	cam.look_at(truck.global_transform * to)
	cam.current = true
	# A window out of sight loses the focus, and the game pauses itself for that.
	for i in 12:
		if get_tree().paused:
			world.pause_menu.visible = false
			get_tree().paused = false
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("shot ", path)
	cam.queue_free()
