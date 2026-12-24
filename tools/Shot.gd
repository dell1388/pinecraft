extends Node
## Screenshot harness (not part of the game): boots the world with no menu,
## runs a scenario named by --shot=<name>, saves PNGs to user://shots.

var world: World
var args := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := String(a).trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("map"):
		WorldMap.forced = WorldMap.valid(args["map"])
	world = load("res://scenes/world.tscn").instantiate()
	world.show_menu = false
	world.autosave = false
	add_child(world)
	for i in 30:
		await get_tree().process_frame
	# Hidden away, it must not wait on a screen that never asks for a frame.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var shot: String = args.get("shot", "home")
	await call("shot_" + shot)
	get_tree().quit()

func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	img.save_png("user://shots/%s.png" % name)
	print("saved ", name)

func look(from: Vector3, at: Vector3) -> void:
	var cam := world.player.camera
	cam.top_level = true
	cam.global_transform = Transform3D(Basis(), from).looking_at(at, Vector3.UP)
	world.hud.visible = args.has("hud")
	for i in 20:
		await get_tree().process_frame

func shot_home() -> void:
	await look(Vector3(0, 60, 90), Vector3(0, 0, 0))
	await snap("home")

func _cam_state() -> String:
	var c := world.player.camera
	return "pos=%s rot=%s" % [c.global_position.snapped(Vector3.ONE * 0.01), c.global_rotation.snapped(Vector3.ONE * 0.001)]

func _mouse(button: int, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(ev)

func _motion(rel: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.relative = rel
	ev.position = get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(ev)

func shot_dragcam() -> void:
	var p := world.player
	p.global_position = world.plot.global_position + Vector3(0, 1, 8)
	for i in 5:
		await get_tree().physics_frame
	Settings.set_value(&"unlimited_money", true, false)
	world.build_system.set_active(true)
	var node := world.plot.place(GameData.building(&"conveyor"), Vector2i(0, 0), 0, false)
	var idx := world.plot.placed.size() - 1
	world.build_system.select_building(idx)
	await get_tree().process_frame
	var bs := world.build_system
	var h: Dictionary = bs._gizmo.handles[0]
	var cam := p.camera
	cam.global_transform = Transform3D(Basis(), cam.global_position).looking_at(h.point, Vector3.UP)
	await get_tree().process_frame
	print("handle pick=", bs._gizmo.pick(cam, bs._centre()), " ", _cam_state())
	_mouse(MOUSE_BUTTON_LEFT, true)
	await get_tree().process_frame
	print("dragging=", not bs._drag.is_empty(), " ", _cam_state())
	for i in 10:
		_motion(Vector2(12, 0))
		await get_tree().process_frame
		print("  drag ", i, " ", _cam_state(), " cell=", world.plot.placed[idx].cell)
	_mouse(MOUSE_BUTTON_LEFT, false)
	for i in 6:
		await get_tree().process_frame
		print("  after ", i, " ", _cam_state())
	_motion(Vector2(1, 0))
	await get_tree().process_frame
	print("  after small motion ", _cam_state())

func shot_roads() -> void:
	var t: Terrain = world.terrain
	var found: Array = []
	for road in t.road_paths:
		var path: Array = road.path
		if path.size() < 3:
			continue
		var span := t._path_length(path)
		var along := 10.0
		while along < span - 10.0:
			var a := t._point_along(path, along - 8.0)
			var p := t._point_along(path, along)
			var b := t._point_along(path, along + 8.0)
			var d1 := Vector2(p.x - a.x, p.z - a.z).normalized()
			var d2 := Vector2(b.x - p.x, b.z - p.z).normalized()
			var turn := absf(d1.angle_to(d2))
			var relief := 0.0
			for k in 8:
				var ang := TAU * k / 8.0
				relief = maxf(relief, absf(t.height_at(p.x + cos(ang) * 20.0, p.z + sin(ang) * 20.0) - t.height_at(p.x, p.z)))
			if turn > 0.6 and relief > 6.0:
				found.append({"p": p, "turn": turn, "relief": relief, "back": t._point_along(path, maxf(0.0, along - 22.0))})
				along += 60.0
			along += 3.0
	found.sort_custom(func(x, y): return x.turn * x.relief > y.turn * y.relief)
	print("sharp steep turns: ", found.size())
	for i in mini(4, found.size()):
		var f: Dictionary = found[i]
		var p: Vector3 = f.p
		p.y = t.height_at(p.x, p.z)
		print("turn %d at %s angle %.2f relief %.1f" % [i, p, f.turn, f.relief])
		await look(p + Vector3(18, 22, 18), p)
		await snap("road_%d" % i)
		var back: Vector3 = f.back
		back.y = t.height_at(back.x, back.z) + 2.5
		await look(back, p + Vector3(0, 1.0, 0))
		await snap("road_%d_low" % i)

func shot_plot() -> void:
	Settings.set_value(&"unlimited_money", true, false)
	while world.plot.try_expand():
		pass
	await look(Vector3(70, 45, 70), Vector3(0, 0, 0))
	await snap("plot_corner")
	await look(Vector3(0, 90, 1), Vector3(0, 0, 0))
	await snap("plot_top")

func shot_forest() -> void:
	var c: Vector3 = world.starter_forest
	print("starter forest at ", c)
	await look(c + Vector3(40, 35, 40), c)
	await snap("starter_forest")
	await look(Vector3(0, 380, 200), Vector3(0, 0, -150))
	await snap("groves")

func shot_store() -> void:
	var s: Store = world.store
	var door := s.global_transform * Vector3(0, 1.6, s.extents.z * 0.5 + 5.0)
	await look(door + Vector3(3, 0.5, 0), s.global_transform * Vector3(0, 0.2, s.extents.z * 0.5))
	await snap("store_door")
	# The gear bay.
	await look(s.global_transform * Vector3(0, 3.0, 2.0), s.global_transform * Vector3(0, 0.5, -s.extents.z * 0.5))
	await snap("store_inside")
	# The vehicle dealer and the machine works, from inside.
	for pair in [[world.dealer_store, "dealer_inside"], [world.works_store, "works_inside"]]:
		var shop: Store = pair[0]
		if shop == null:
			continue
		for i in 90:
			await get_tree().process_frame
		await look(shop.global_transform * Vector3(0, 3.0, 3.0), shop.global_transform * Vector3(0, 0.8, -shop.extents.z * 0.5))
		await snap(pair[1])

func shot_build() -> void:
	var p := world.player
	p.global_position = world.plot.global_position + Vector3(0, 1, 6)
	Settings.set_value(&"unlimited_money", true, false)
	for i in 5:
		await get_tree().physics_frame
	for x in 3:
		world.plot.place(GameData.building(&"conveyor_open"), Vector2i(x * 4, -8), Vector3i.ZERO, false)
	world.plot.place(GameData.building(&"conveyor"), Vector2i(-12, -8), Vector3i.ZERO, false)
	world.build_system.set_active(true)
	world.hud.visible = true
	await get_tree().process_frame
	var cam := p.camera
	cam.global_transform = Transform3D(Basis(), world.plot.global_position + Vector3(1, 4.5, 4)).looking_at(world.plot.global_position + Vector3(0.5, 0, -1), Vector3.UP)
	for i in 10:
		await get_tree().process_frame
	await snap("build_empty")
	world.build_system.toggle_menu()
	for i in 10:
		await get_tree().process_frame
	await snap("build_menu")
	world.hud.close_build_menu()
	world.build_system.choose(GameData.building(&"sander"))
	for i in 10:
		await get_tree().process_frame
	await snap("build_ghost")

func shot_loader() -> void:
	var p := world.player
	var at := world.plot.global_position + Vector3(0, 0, 30)
	at.y = world.terrain.height_at(at.x, at.z)
	var v := Hauler.new()
	v.setup(world.manager, 0, &"loader")
	world.add_child(v)
	v.global_position = at + Vector3(0, v.spawn_height(), 0)
	for i in 30:
		await get_tree().physics_frame
	print(v.loader.swap_attachment())
	for i in 10:
		await get_tree().physics_frame
	await look(at + Vector3(-6, 3.5, -7), at + Vector3(0, 1, -1.5))
	await snap("loader_grapple")
	# A log on the tines, clamped, and the arms up.
	var l := v.loader
	l.tilt = 0.15
	for i in 10:
		await get_tree().physics_frame
	world.manager.spawn(&"wood_pine", Transform3D(LooseItem.lying_basis(PI * 0.5), l.bucket.global_transform * Vector3(0, 0.35, -l.depth * 0.6)), 0, Vector3.ZERO, Solid.cylinder(0.24, 0.22, 3.4))
	for i in 50:
		await get_tree().physics_frame
	print("fleet at ", l.set_locked(true))
	for i in 150:
		l.drive(1.0, 0.0, 1.0 / 60.0)
		await get_tree().physics_frame
	await look(at + Vector3(-5, 2.6, -6.5), at + Vector3(0, 1.5, -3.0))
	await snap("loader_grapple_log")
	await look(at + Vector3(3.6, 3.4, -7.4), at + Vector3(0, 1.7, -3.6))
	await snap("loader_grapple_front")
	l.set_locked(false)
	v.queue_free()
	v = Hauler.new()
	v.setup(world.manager, 0, &"loader")
	world.add_child(v)
	at += Vector3(9, 0, 0)
	at.y = world.terrain.height_at(at.x, at.z)
	v.global_position = at + Vector3(0, v.spawn_height(), 0)
	for i in 30:
		await get_tree().physics_frame
	v.loader.set_locked(true)
	for i in 60:
		await get_tree().physics_frame
	await look(at + Vector3(-4.5, 2.8, -6.5), at + Vector3(0, 1, -2.5))
	await snap("loader_bucket")

func shot_fell() -> void:
	var trees: Array = world.trees()
	var best: ChoppableTree = null
	for t in trees:
		if t.foliage_style == &"ball" or t.foliage_style == &"cone":
			if best == null or t.global_position.distance_to(world.plot.global_position) < best.global_position.distance_to(world.plot.global_position):
				best = t
	var at := best.global_position
	best.fell(at + Vector3(0, 0, 3))
	for i in 180:
		await get_tree().physics_frame
	await look(at + Vector3(8, 5, 8), at + Vector3(0, 0.5, -3))
	await snap("felled")

func shot_pause() -> void:
	world.pause_game()
	for i in 10:
		await get_tree().process_frame
	await snap("pause")
	world.pause_menu._show_slots()
	for i in 10:
		await get_tree().process_frame
	await snap("pause_slots")
	world.pause_menu._show_page("Settings", SettingsPanel.new())
	for i in 10:
		await get_tree().process_frame
	await snap("settings_controls")

func shot_drive() -> void:
	var at := world.plot.global_position + Vector3(0, 0, 60)
	at.y = world.terrain.height_at(at.x, at.z)
	var v := Hauler.new()
	v.setup(world.manager, 0, &"crane_truck")
	world.add_child(v)
	v.global_position = at + Vector3(0, v.spawn_height(), 0)
	for i in 30:
		await get_tree().physics_frame
	world.drive(v)
	world.hud.visible = true
	Settings.set_value(&"manual_gearbox", true, false)
	for i in 30:
		await get_tree().process_frame
	await snap("drive_manual")
	v.rig.set_operating(true)
	for i in 60:
		await get_tree().physics_frame
	await snap("crane_banner")

## The mobile crane: on the road with its boom laid forward, then set up with
## the boom run out and up.
func shot_mobilecrane() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var at := world.plot.global_position + Vector3(0, 0, 60)
	at.y = world.terrain.height_at(at.x, at.z)
	var v := Hauler.new()
	v.setup(world.manager, 0, &"crane_truck")
	world.add_child(v)
	v.global_position = at + Vector3(0, v.spawn_height(), 0)
	for i in 90:
		await get_tree().physics_frame
	var f := v.global_transform
	var eye := f * Vector3(-9.0, 3.5, -10.0)
	world.player.global_position = eye
	await look(eye, f * Vector3(0, 1.2, 0))
	await snap("mcrane_road")
	eye = f * Vector3(9.0, 2.5, 6.0)
	await look(eye, f * Vector3(0, 1.5, 0))
	await snap("mcrane_back")
	v.rig.set_operating(true)
	v.rig.target = v.rig.clamp_target(Vector3(-12.0, 14.0, 16.0))
	for i in 400:
		await get_tree().physics_frame
	eye = f * Vector3(-26.0, 8.0, -18.0)
	world.player.global_position = eye
	await look(eye, f * Vector3(-4, 8, 6))
	await snap("mcrane_up")

## Each truck with a crane lifting a log, whole and close on the grapple.
func shot_cranelog() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	for id in String(args.get("ids", "crane_truck,log_truck,hauler")).split(","):
		var at := world.plot.global_position + Vector3(-24 + 24 * ["crane_truck", "log_truck", "hauler"].find(id), 0, 60)
		at.y = world.terrain.height_at(at.x, at.z)
		var v := Hauler.new()
		v.setup(world.manager, 0, StringName(id))
		world.add_child(v)
		v.global_position = at + Vector3(0, v.spawn_height(), 0)
		for i in 60:
			await get_tree().physics_frame
		var rig := v.rig
		rig.set_operating(true)
		var f := v.global_transform
		var beside := f * Vector3(-5.0, 0.0, 3.5)
		beside.y = world.terrain.height_at(beside.x, beside.z) + 0.3
		var trunk := world.manager.spawn(&"wood_pine", Transform3D(LooseItem.lying_basis(0.4), beside), 0, Vector3.ZERO, Solid.cylinder(0.2, 0.18, 2.4))
		for i in 40:
			await get_tree().physics_frame
		var over := f.affine_inverse() * trunk.global_position
		rig.target = rig.clamp_target(over + Vector3(0, 2.6, 0))
		for i in 300:
			await get_tree().physics_frame
		rig.claw()
		for i in 700:
			await get_tree().physics_frame
			if rig.claw_state == &"":
				break
		print("fleet at %s holds the log: %s" % [id, rig.held == trunk])
		if DisplayServer.get_name() == "headless":
			print("  jaws %s, log %s, claw '%s' %s" % [rig.jaw_world(), trunk.global_position, rig.claw_state, rig.claw_said])
			continue
		var eye := f * Vector3(-13.0, 3.5, 11.0)
		world.player.global_position = eye
		await look(eye, f * Vector3(-1.5, 2.2, 1.5))
		await snap("cranelog_%s" % id)
		eye = trunk.global_position + f.basis * Vector3(-2.6, 0.7, 2.0)
		await look(eye, trunk.global_position + Vector3(0, 0.3, 0))
		await snap("cranelog_%s_close" % id)

## The carton pictures for everything at the vehicle dealer, one file each.
func shot_boxart() -> void:
	var shop: Store = world.dealer_store
	var left := 0
	for slot in shop.slots:
		var product := {"box": slot.box, "kind": String(slot.kind), "target": slot.target,
			"tier": slot.tier, "level": slot.level, "color": Color(0.8, 0.5, 0.2)}
		left += 1
		var id := String(slot.target)
		shop._art.request(product, func(tex: Texture2D):
			tex.get_image().save_png(OS.get_user_data_dir() + "/shots/box_%s.png" % id)
			left -= 1)
	for i in 1200:
		if left <= 0:
			break
		await get_tree().process_frame
	print("box art done, %d left" % left)

func shot_menu() -> void:
	world.show_main_menu()
	for i in 20:
		await get_tree().process_frame
	await snap("main_menu")
	world.main_menu._open_page("Controls", KeyGuide.sheet())
	for i in 10:
		await get_tree().process_frame
	await snap("main_controls")
	WorldMap.chosen = WorldMap.OSTARS
	world.main_menu._on_new_game()
	for i in 10:
		await get_tree().process_frame
	await snap("main_new_game")

func shot_axe() -> void:
	var p := world.player
	PlayerState.give_tool(&"steel_axe", false)
	p.select_slot(PlayerState.hotbar.find(&"steel_axe"))
	world.hud.visible = false
	for i in 20:
		await get_tree().process_frame
	await snap("axe")

func shot_minimap() -> void:
	var p := world.player
	p.rotation.y = 0.8
	Settings.set_value(&"minimap_rotate", true, false)
	Settings.set_value(&"minimap_zoom", 2, false)
	world.hud.visible = true
	for i in 30:
		await get_tree().process_frame
	await snap("minimap")

## The lumberjack in third person, in one pose after another.
func _pose_cam(p: Player, side: float = 1.0, dist: float = 2.6) -> void:
	var at := p.global_position + Vector3(0, 0.95, 0)
	var f := -p.global_transform.basis.z
	var r := p.global_transform.basis.x
	var cam := p.camera
	cam.top_level = true
	cam.global_transform = Transform3D(Basis(), at + f * dist + r * dist * 0.55 * side + Vector3(0, 0.35, 0)).looking_at(at, Vector3.UP)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

## Plays a gesture and waits until it is `share` of the way through.
func _gesture_at(p: Player, kind: StringName, share: float) -> void:
	# Slowed right down, so a slow frame here does not skip the moment.
	p.avatar.play(kind)
	Engine.time_scale = clampf(p.avatar._g_len * 0.4, 0.12, 1.0)
	while p.avatar._gesture == kind and p.avatar._g_t < p.avatar._g_len * share:
		await get_tree().process_frame
	for i in 3:
		await get_tree().process_frame
	Engine.time_scale = 1.0

func _stand(p: Player) -> Vector3:
	world.hud.visible = false
	var at := world.plot.global_position + Vector3(4, 0, 10)
	at.y = world.terrain.height_at(at.x, at.z) + 0.2
	p.global_position = at
	p.third_person = true
	for i in 30:
		await get_tree().physics_frame
	return at

func shot_avatar() -> void:
	var p := world.player
	await _stand(p)
	_pose_cam(p)
	await _frames(10)
	await snap("av_idle")
	await _gesture_at(p, &"stroke", 0.5)
	await snap("av_stroke")
	await _gesture_at(p, &"stretch", 0.5)
	await snap("av_stretch")
	await _gesture_at(p, &"scratch", 0.5)
	await snap("av_scratch")
	PlayerState.give_tool(&"steel_axe", false)
	p.select_slot(PlayerState.hotbar.find(&"steel_axe"))
	await _frames(20)
	await snap("av_tool")
	await _gesture_at(p, &"swing", 0.36)
	await snap("av_swing_up")
	await _gesture_at(p, &"swing", 0.6)
	await snap("av_swing_down")
	p.select_slot(p.selected_slot)
	await _frames(20)
	await _gesture_at(p, &"pick_up", 0.5)
	await snap("av_pick_up")
	await _gesture_at(p, &"throw", 0.34)
	await snap("av_throw")
	await _gesture_at(p, &"use", 0.5)
	await snap("av_use")
	await _gesture_at(p, &"drop", 0.5)
	await snap("av_drop")
	Input.action_press("move_forward")
	for i in 40:
		await get_tree().physics_frame
		_pose_cam(p)
	await snap("av_walk")
	Input.action_release("move_forward")
	p.velocity.y = p.jump_velocity
	for i in 16:
		await get_tree().physics_frame
		_pose_cam(p)
	await snap("av_jump")

func shot_avatar_drive() -> void:
	var p := world.player
	var at := await _stand(p)
	world.build_system.set_active(true)
	await _frames(10)
	_pose_cam(p, -1.0, 3.0)
	await _frames(2)
	await snap("av_build")
	await _gesture_at(p, &"place", 0.3)
	await snap("av_place")
	world.build_system.set_active(false)
	await _frames(5)
	var v := Hauler.new()
	v.setup(world.manager, 0, StringName(args.get("vehicle", "quad")))
	world.add_child(v)
	v.global_position = at + Vector3(6, v.spawn_height(), 0)
	for i in 40:
		await get_tree().physics_frame
	world.drive(v)
	for i in 20:
		await get_tree().physics_frame
	var vb := v.global_transform.basis
	var cam := p.camera
	cam.top_level = true
	Input.action_press("move_right")
	await _frames(30)
	vb = v.global_transform.basis
	p.rotation.y += PI * 0.5
	p.camera.rotation.x = -0.15
	await _frames(10)
	cam.global_transform = Transform3D(Basis(), v.global_position - vb.x * 3.2 + Vector3(0, 0.9, 0) + vb.z * 0.3).looking_at(v.global_position + Vector3(0, 0.6, 0), Vector3.UP)
	await _frames(3)
	await snap("av_drive")
	Input.action_release("move_right")
	vb = v.global_transform.basis
	cam.global_transform = Transform3D(Basis(), v.global_position - vb.z * 3.5 + Vector3(0, 1.5, 0)).looking_at(v.global_position + Vector3(0, 0.6, 0), Vector3.UP)
	await _frames(3)
	await snap("av_drive_front")

func shot_views() -> void:
	var p := world.player
	await _stand(p)
	world.hud.visible = true
	p.camera.top_level = false
	p.camera.rotation.x = -0.15
	p.set_third_person(true)
	PlayerState.give_tool(&"steel_axe", false)
	p.select_slot(PlayerState.hotbar.find(&"steel_axe"))
	await _frames(30)
	await snap("view_third")
	p.set_third_person(false)
	p.camera.rotation.x = -0.9
	await _frames(30)
	await snap("view_first_down")
	Settings.set_value(&"third_person", false)

## How other co-op players look: the lumberjack in their colour, named.
func shot_coop() -> void:
	var p := world.player
	var at := await _stand(p)
	var names := ["Dell", "Sam"]
	for i in 2:
		var a := Avatar.new()
		a.setup(names[i], Avatar.color_for(i + 2))
		world.add_child(a)
		a.global_position = at + Vector3(-1.2 + 2.4 * i, 0, -4.0)
		a.rotation.y = PI
		a.apply_state({"pitch": 0.0, "veh": -1, "tool": "steel_axe" if i == 0 else "", "held": 0, "build": false}, null)
	for i in 30:
		await get_tree().physics_frame
	var cam := p.camera
	cam.top_level = true
	cam.global_transform = Transform3D(Basis(), at + Vector3(0, 1.8, 0.5)).looking_at(at + Vector3(0, 1.1, -4.0), Vector3.UP)
	await _frames(5)
	await snap("coop")

func shot_aerial() -> void:
	Settings.set_value(&"moving_sun", false, false)
	await look(Vector3(40, 170, 220), Vector3(-30, 0, -40))
	await snap("aerial")

func shot_ground() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var c: Vector3 = world.starter_forest
	await look(c + Vector3(50, 8, 55), c)
	await snap("ground")

func shot_junction() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var j := World.ring_point(0.0)
	await look(Vector3(j.x + 40, world.terrain.height_at(j.x + 40, j.z - 30) + 9, j.z - 30), Vector3(j.x, world.terrain.height_at(j.x, j.z), j.z))
	await snap("junction")

func shot_eagle() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var site: Vector3 = world.terrain.found_sites["Eagle's Rest"]
	var from := site + Vector3(-70, 25, 60)
	await look(from, site)
	await snap("eagle")

func shot_storeroad() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var s := World.STORE_POSITION
	await look(Vector3(s.x - 60, world.terrain.height_at(s.x - 60, s.z - 60) + 18, s.z - 60), Vector3(s.x, world.terrain.height_at(s.x, s.z), s.z))
	await snap("storeroad")

## The biggest cavern, from the mouth of one of its tunnels, and that mouth
## seen from inside the cavern.
func shot_cavern() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var net: CaveNetwork = world.network
	var best := 0
	for i in net.rooms.size():
		if net.rooms[i].links.size() > 0 and maxf(net.rooms[i].rx, net.rooms[i].rz) > maxf(net.rooms[best].rx, net.rooms[best].rz):
			best = i
	var room: Dictionary = net.rooms[best]
	var end := net._tube_end(room.links[0], best)
	var o: Vector3 = end.origin
	var out_dir: Vector3 = end.out
	var c: Vector3 = room.centre
	world.player.global_position = o + out_dir * 8.0
	# A floodlight on the camera, so the rock can be seen at all.
	var lamp := OmniLight3D.new()
	lamp.omni_range = 400.0
	lamp.light_energy = 3.0
	lamp.omni_attenuation = 0.4
	world.player.camera.add_child(lamp)
	await look(o + out_dir * 14.0 + Vector3(0, 2.5, 0), Vector3(c.x, float(room.floor) + 6.0, c.z))
	await snap("cavern")
	var toward := Vector3(c.x - o.x, 0, c.z - o.z).normalized()
	var floor_y := float(room.floor)
	var eye := Vector3(o.x, floor_y + 9.0, o.z) + toward * 32.0
	world.player.global_position = eye
	await look(eye, Vector3(o.x, floor_y + 4.0, o.z))
	await snap("cavemouth")
	var low := Vector3(o.x, floor_y + 1.4, o.z) + out_dir * 5.0
	await look(low, Vector3(o.x, floor_y, o.z) - out_dir * 4.0)
	await snap("caveseam")

## Every cave mouth, from out in front and a little above.
func shot_mouths() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var t: Terrain = world.terrain
	var only := int(args.get("n", "-1"))
	for i in t.caves.size():
		if only >= 0 and i != only:
			continue
		var c: Dictionary = t.caves[i]
		var e: Vector3 = c.entrance
		var d: Vector3 = c.dir
		var side := Vector3(-d.z, 0, d.x)
		var far := float(args.get("far", "26"))
		var eye := e - d * far + side * far * 0.6
		eye.y = maxf(t.height_at(eye.x, eye.z), e.y) + far * 0.25 + 1.5
		world.player.global_position = eye
		await look(eye, e + d * 6.0)
		print("mouth ", i, " ", c.name, " at ", e, " dir ", d)
		await snap("mouth_%d" % i)

## Inside each entrance hall, looking in from the end of the way down.
func shot_halls() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var t: Terrain = world.terrain
	var lamp := OmniLight3D.new()
	lamp.omni_range = 120.0
	lamp.light_energy = 2.0
	world.player.camera.add_child(lamp)
	var only := int(args.get("n", "-1"))
	for i in t.caves.size():
		if only >= 0 and i != only:
			continue
		var c: Dictionary = t.caves[i]
		var e: Vector3 = c.entrance
		var d: Vector3 = c.dir
		var z_end := Cave.SHAFT_LENGTH + Cave.TUNNEL_LENGTH
		var floor_y := float(c.ground) - Cave.CHAMBER_DROP
		var eye := e + d * (z_end - 4.0)
		eye.y = floor_y + 2.5
		world.player.global_position = eye
		await look(eye, eye + d * 20.0 + Vector3(0, 1.5, 0))
		await snap("hall_%d" % i)

## Down the way in of one cave, a frame every few metres.
func shot_walkin() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var t: Terrain = world.terrain
	var c: Dictionary = t.caves[int(args.get("n", "0"))]
	var e: Vector3 = c.entrance
	var d: Vector3 = c.dir
	var z := 0.0
	var k := 0
	while z < Cave.SHAFT_LENGTH + Cave.TUNNEL_LENGTH + 10.0:
		var eye := e + d * z + Vector3(0, Cave.floor_at(z) + 1.7, 0)
		world.player.global_position = eye
		await look(eye, eye + d * 10.0 + Vector3(0, Cave.floor_at(z + 10.0) - Cave.floor_at(z), 0))
		await snap("walk_%d" % k)
		z += 8.0
		k += 1

## From just outside each door, looking in along the way in.
func shot_doors() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var t: Terrain = world.terrain
	var only := int(args.get("n", "-1"))
	var back := float(args.get("back", "3"))
	for i in t.caves.size():
		if only >= 0 and i != only:
			continue
		var c: Dictionary = t.caves[i]
		var e: Vector3 = c.entrance
		var d: Vector3 = c.dir
		var eye := e - d * back + Vector3(0, 1.7, 0)
		world.player.global_position = eye
		await look(eye, eye + d * 20.0 - Vector3(0, 2.0, 0))
		await snap("door_%d" % i)

## Where each road ends at a place: the last stretch, from behind and above.
func shot_roadends() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var t: Terrain = world.terrain
	var i := 0
	for rp in t.road_paths:
		if String(rp.style) != "dirt":
			continue
		var path: Array = rp.path
		var end: Vector3 = path[path.size() - 1]
		var back: Vector3 = t._point_along(path, maxf(0.0, t._path_length(path) - 40.0))
		var eye := back + Vector3(0, 0, 0)
		eye.y = t.height_at(back.x, back.z) + 9.0
		end.y = t.height_at(end.x, end.z) + 1.0
		world.player.global_position = eye
		await look(eye, end)
		print("roadend ", i, " at ", end)
		await snap("roadend_%d" % i)
		i += 1

## Each place with a drive or spur, from back along its road.
func shot_places() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var t: Terrain = world.terrain
	var i := 0
	for place in t.road_ends:
		var end: Vector3 = t.road_ends[place]
		var road_path: Array = []
		for rp in t.road_paths:
			var path: Array = rp.path
			if (path[path.size() - 1] as Vector3).distance_to(end) < 0.5:
				road_path = path
		if road_path.is_empty():
			continue
		var span := t._path_length(road_path)
		var back: Vector3 = t._point_along(road_path, maxf(0.0, span - 30.0))
		var dir := Vector3(end.x - back.x, 0, end.z - back.z).normalized()
		var eye := back - dir * 6.0 + Vector3(0, 0, 0)
		eye.y = t.height_at(eye.x, eye.z) + 7.0
		var at := end + dir * 10.0
		at.y = t.height_at(at.x, at.z) + 2.0
		world.player.global_position = eye
		await look(eye, at)
		print("place ", i, " ", place)
		await snap("place_%d" % i)
		i += 1

func shot_yardtop() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var d: Vector3 = world.depot.global_position
	var eye := d + Vector3(-12, 70, 0.01)
	world.player.global_position = eye
	await look(eye, d + Vector3(-12, 0, 0))
	await snap("yardtop")

func shot_depot() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var d: Vector3 = world.depot.global_position
	for k in 4:
		var a := TAU * float(k) / 4.0 + 0.4
		var eye := d + Vector3(cos(a), 0, sin(a)) * 30.0
		eye.y = world.terrain.height_at(eye.x, eye.z) + 5.0
		world.player.global_position = eye
		await look(eye, d)
		await snap("depot_%d" % k)

func shot_machinecfg() -> void:
	var m := world.plot.place(GameData.building(&"sawmill"), Vector2i(0, 0), 0, false) as InlineMachine
	await get_tree().process_frame
	m.set_setting(&"width_cm", 15)
	world.hud.visible = true
	world.hud.machine_config.open(m)
	for i in 10:
		await get_tree().process_frame
	await snap("machinecfg")

func shot_padpanel() -> void:
	var pad := world.plot.place(GameData.building(&"pad_loader"), Vector2i(0, 0), 0, false) as VehiclePad
	await get_tree().process_frame
	pad.paint = VehiclePad.PAINTS[6][1]
	world.hud.visible = true
	world.hud.pad_panel.open(pad)
	for i in 10:
		await get_tree().process_frame
	await snap("padpanel")

## The vehicles on their own pads, from above.
func shot_pads() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	world.plot.clear_buildings()
	var x := -20
	for id in ["vehicle_pad", "pad_pickup", "pad_dump_truck", "pad_low_loader", "pad_loader", "pad_log_trailer"]:
		var pad := world.plot.place(GameData.building(StringName(id)), Vector2i(x, -8) * Plot.SUB, 0, false) as VehiclePad
		x += 6
		await get_tree().process_frame
		pad.spawn()
	for i in 90:
		await get_tree().physics_frame
	var at := world.plot.global_position
	world.player.global_position = at + Vector3(-3, 1, 14)
	await look(at + Vector3(-3, 17, 15), at + Vector3(-3, 0, -3))
	await snap("pads")

func shot_ladder() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var truck := Hauler.new()
	truck.setup(world.manager, 0, &"hauler")
	truck.terrain = world.terrain
	world.add_child(truck)
	var at := Vector3(20, 0, 30)
	truck.global_position = Vector3(at.x, world.terrain.height_at(at.x, at.z) + truck.spawn_height(), at.z)
	for i in 90:
		await get_tree().physics_frame
	await look(truck.global_position + Vector3(-7, 3, 4), truck.global_position + Vector3(0, 1, -1))
	await snap("ladder")

func shot_bike() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var bike := Hauler.new()
	bike.setup(world.manager, 0, &"dirtbike")
	bike.terrain = world.terrain
	world.add_child(bike)
	var at := Vector3(20, 0, 30)
	bike.global_position = Vector3(at.x, world.terrain.height_at(at.x, at.z) + bike.spawn_height(), at.z)
	for i in 90:
		await get_tree().physics_frame
	await look(bike.global_position + Vector3(-3, 1.5, 1.5), bike.global_position)
	await snap("bike")

## One of each of the main species, photographed where it grows.
func shot_trees() -> void:
	await _tree_shots(["Pine", "Oak", "Birch", "Maple", "Palm", "Ironwood"])

func shot_ebony() -> void:
	Settings.set_value(&"moving_sun", false, false)
	# Far off, it sleeps as a note until someone comes near: go to one first.
	for field in world.tree_fields:
		if String(field.species[0].name) != "Ebony":
			continue
		for key in field._tiles:
			for d in field._tiles[key]:
				world.player.global_position = field.to_global(d.position) + Vector3(0, 2, 0)
				break
			break
		for key in field.alive:
			world.player.global_position = (key as Node3D).global_position + Vector3(0, 2, 0)
			break
	for i in 900:
		if world.trees().any(func(t): return t.species == "Ebony"):
			break
		await get_tree().physics_frame
	await _tree_shots(["Ebony"])

## A belt, a ramp and a belt at the ramp's top, with pieces riding up it:
## frames from the side as they cross each join.
func shot_rampline() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var plot: Plot = world.plot
	var S := Plot.SUB
	var base := Vector2i(4 * S, 0)
	var a := plot.place(GameData.building(&"conveyor"), base + Vector2i(0, 4 * S), 0, false)
	plot.place(GameData.building(&"conveyor_ramp"), base, 0, false)
	plot.place(GameData.building(&"conveyor"), base + Vector2i(0, -4 * S), 0, false, 2.0)
	var start: Vector3 = a.global_transform * Vector3(0, 0.6, 1.5)
	var mid: Vector3 = a.global_transform * Vector3(0, 1.0, -4.0)
	world.player.global_position = mid + Vector3(14, 0, 0)
	await look(mid + Vector3(12, 4.0, 3.0), mid)
	print("line from ", start, " mid ", mid)
	var kinds := [[&"ore_iron", Solid.chunk(0.02)], [&"lumber_pine", Solid.box(Vector3(0.3, 0.1, 1.2))],
		[&"gem_ruby", Solid.chunk(0.004)], [&"ore_copper", Solid.chunk(0.1)]]
	for i in 16:
		var k: Array = kinds[i % kinds.size()]
		world.manager.spawn(k[0], Transform3D(Basis(), start), 0, Vector3.ZERO, k[1])
		await _frames(20)
		if i % 2 == 1:
			await snap("rampline_%02d" % i)
			for it in world.manager.free_items():
				if it.global_position.distance_to(mid) < 12.0:
					print("  ", it.item_id, " ", it.global_position, " vis ", it.visible, " in tree ", it.is_visible_in_tree())

func _tree_shots(want: Array) -> void:
	world.hud.visible = false
	for i in 60:
		await get_tree().physics_frame
	var cam := world.player.camera
	cam.top_level = true
	for species in want:
		var best: ChoppableTree = null
		for t in world.trees():
			if t.species == species and t.standing() and (best == null or t.trunk_height > best.trunk_height):
				best = t
		if best == null:
			print("no ", species)
			continue
		var at := best.global_position
		var h := best.trunk_height
		var back := Vector3(0.6, 0, 1).normalized() * (h * 1.5 + (1.5 if h < 4.0 else 6.0))
		var eye := at + back
		eye.y = maxf(world.terrain.height_at(eye.x, eye.z) + 1.7, at.y + 1.7)
		world.player.global_position = at + back * 0.5
		for i in 20:
			await get_tree().physics_frame
		cam.global_transform = Transform3D(Basis(), eye).looking_at(at + Vector3(0, h * 0.55, 0), Vector3.UP)
		await _frames(10)
		await snap("tree_" + species.to_lower())

func shot_perflog() -> void:
	world.hud.show_debug = true
	for i in 200:
		await get_tree().process_frame
	await snap("perflog")

## Straight down over the quarry and the road past it.
func shot_quarrytop() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var c := World.QUARRY_CENTRE + Vector3(80, 0, 0)
	c.y = world.terrain.height_at(c.x, c.z)
	world.player.global_position = c + Vector3(0, 250, 0)
	for i in 60:
		await get_tree().process_frame
	await look(c + Vector3(0, 420, 1), c)
	await snap("quarry_top")
	var j := World.quarry_gate()
	j.y = world.terrain.height_at(j.x, j.z)
	await look(j + Vector3(40, 25, 40), j)
	await snap("quarry_junction")

## The quarry pit from above its rim, and from its floor looking up the haul road.
func shot_quarry() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var c := World.QUARRY_CENTRE
	c.y = world.terrain.height_at(c.x, c.z)
	world.player.global_position = c + Vector3(0, 40, 0)
	for i in 60:
		await get_tree().process_frame
	await look(c + Vector3(-60, 75, 130), c)
	await snap("quarry_above")
	await look(c + Vector3(0, 3, 0), c + Vector3(40, 18, 60))
	await snap("quarry_floor")

## Hollow Isle: the road over the stepping stone, and the gorge into the
## Hidden Valley.
func shot_hollow() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var t: Terrain = world.terrain
	var v := Vector3(-1470, 0, 1480)
	v.y = t.height_at(v.x, v.z)
	world.player.global_position = v + Vector3(0, 30, 0)
	for i in 90:
		await get_tree().process_frame
	await look(Vector3(-1100, 180, 1150), Vector3(-1350, 0, 1350))
	await snap("hollow_approach")
	await look(v + Vector3(140, 60, -140), v)
	await snap("hollow_valley")

## A line-up of ore and gem chunks in the ground, for judging their looks.
func shot_ores() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var ids := []
	for id in GameData.items:
		if String(id).begins_with("gem_") or String(id).begins_with("ore_"):
			ids.append(id)
	var base := Vector3(-24, World.PLOT_GROUND + 0.05, -20)
	for i in ids.size():
		var rock := OreRock.new()
		rock.manager = world.manager
		rock.ore_item = ids[i]
		rock.seed_form(1000 + i)
		rock.embed = 0.25
		rock.volume = 0.9
		rock.position = base + Vector3(float(i % 7) * 3.4, 0, float(i / 7) * 4.0)
		world.add_child(rock)
	world.player.global_position = base + Vector3(10, 0, 22)
	await _frames(30)
	await look(base + Vector3(10.2, 9.0, 20.0), base + Vector3(10.2, 0, 5.5))
	await snap("ores")

func shot_filter() -> void:
	Settings.set_value(&"moving_sun", false, false)
	Economy.from_dict({"money": 90000, "day": 1})
	var f := world.plot.place(GameData.building(&"filter"), Vector2i(-40, -40), Vector3i.ZERO, false, 1.5) as Filter
	f.set_rules([{"type": "wood", "stage": "plank", "let": true},
		{"type": "ore", "sub": "iron", "size": "over", "m3": 0.4, "let": false}], false)
	await _frames(20)
	var at := f.global_position
	await look(at + Vector3(3, 3.5, 3.5), at + Vector3(0, 1.4, 0))
	await snap("filter_belt")
	world.hud.visible = true
	world.hud.filter_panel.open(f)
	await _frames(10)
	await snap("filter_panel")

## The utility trailer and the mower trailer, gates up and down.
func shot_trailers() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var base := Vector3(-12, World.PLOT_GROUND + 0.1, -12)
	var made: Array = []
	for i in 2:
		var t := Hauler.new()
		t.setup(world.manager, 0, &"trailer" if i == 0 else &"mower_trailer")
		world.add_child(t)
		t.global_position = base + Vector3(float(i) * 5.0, t.spawn_height(), 0)
		made.append(t)
	await _frames(60)
	await look(base + Vector3(-3.5, 3.2, 7.5), base + Vector3(2.5, 0.6, 0))
	await snap("trailers_shut")
	for t in made:
		t.set_ramps(true)
	await _frames(20)
	await snap("trailers_open")

## A black opal as it lies in the ground, half buried and fully out.
func shot_opal() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var base := Vector3(-12, World.PLOT_GROUND + 0.05, -12)
	var ids := [&"gem_obsidian", &"gem_black_opal", &"gem_black_opal"]
	var embeds := [0.3, 0.3, 0.7]
	for i in ids.size():
		var rock := OreRock.new()
		rock.manager = world.manager
		rock.ore_item = ids[i]
		rock.seed_form(77 + i)
		rock.embed = embeds[i]
		rock.volume = 0.5
		rock.position = base + Vector3(float(i) * 2.2, 0, 0)
		world.add_child(rock)
	world.player.global_position = base + Vector3(2.2, 0, 8)
	await _frames(30)
	await look(base + Vector3(2.2, 1.6, 3.6), base + Vector3(2.2, 0.2, 0))
	await snap("opal")

## Where a tunnel meets an Abyss cavern: the join that did not fit (tunnel 50
## into cavern 57), from inside the cavern.
func shot_join() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var net: CaveNetwork = world.network
	var end := net._tube_end(50, 57)
	var o: Vector3 = end.origin
	var out_dir: Vector3 = end.out
	var lamp := OmniLight3D.new()
	lamp.omni_range = 200.0
	lamp.light_energy = 3.0
	lamp.omni_attenuation = 0.4
	world.player.camera.add_child(lamp)
	var eye := o - out_dir * 16.0 + Vector3(0, 4.0, 0)
	world.player.global_position = eye
	await look(eye, o + Vector3(0, 3.0, 0))
	await snap("join")

## Every tunnel mouth into an Abyss cavern, from in the tunnel and from the
## cavern: for hunting joins that do not meet.
func shot_abyssjoins() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var net: CaveNetwork = world.network
	var lamp := OmniLight3D.new()
	lamp.omni_range = 120.0
	lamp.light_energy = 2.5
	lamp.omni_attenuation = 0.5
	world.player.camera.add_child(lamp)
	var n := 0
	for ti in net.tunnels.size():
		var t: Dictionary = net.tunnels[ti]
		for ri in [int(t.a), int(t.b)]:
			if int(net.rooms[ri].kind) != CaveNetwork.Kind.ABYSS and int(net.rooms[int(t.a)].kind) != CaveNetwork.Kind.ABYSS \
					and int(net.rooms[int(t.b)].kind) != CaveNetwork.Kind.ABYSS:
				continue
			var e := net._tube_end(ti, ri)
			var o: Vector3 = e.origin
			var out: Vector3 = e.out
			var r := float(t.get("ra", t.radius)) if ri == int(t.a) else float(t.get("rb", t.radius))
			var floor_y := o.y - r * CaveNetwork.FLOOR_CUT
			var inside := o + out * 12.0
			inside.y = floor_y + 2.0
			world.player.global_position = inside
			await look(inside, Vector3(o.x, floor_y + 2.0, o.z) - out * 6.0)
			await snap("aj_%d_%d_in" % [ti, ri])
			var room_side := o - out * 14.0
			room_side.y = floor_y + 3.0
			world.player.global_position = room_side
			await look(room_side, Vector3(o.x, floor_y + 2.0, o.z))
			await snap("aj_%d_%d_out" % [ti, ri])
			n += 1
	print("ABYSS JOINS ", n)

## From partway down each cave's way in, looking on into its first cavern.
func shot_entryviews() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var lamp := OmniLight3D.new()
	lamp.omni_range = 120.0
	lamp.light_energy = 2.5
	lamp.omni_attenuation = 0.5
	world.player.camera.add_child(lamp)
	for i in world.caves.size():
		var cave: Cave = world.caves[i]
		var z := Cave.SHAFT_LENGTH + Cave.TUNNEL_LENGTH - 8.0
		var eye := cave.to_global(Vector3(0, Cave.floor_at(z) + 1.8, z))
		var at := cave.to_global(Vector3(0, -Cave.CHAMBER_DROP + 1.5, z + 20.0))
		world.player.global_position = eye
		await look(eye, at)
		await snap("ev_%02d" % i)

## From inside the tunnel, looking into the cavern, at the joins listed.
func shot_joinsin() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var net: CaveNetwork = world.network
	var lamp := OmniLight3D.new()
	lamp.omni_range = 120.0
	lamp.light_energy = 2.5
	lamp.omni_attenuation = 0.5
	world.player.camera.add_child(lamp)
	for pair in [[48, 54], [49, 55], [50, 57], [51, 59], [55, 61], [46, 52], [48, 56], [52, 60], [10, 25], [16, 36], [53, 60]]:
		var e := net._tube_end(pair[0], pair[1])
		var o: Vector3 = e.origin
		var out: Vector3 = e.out
		var t: Dictionary = net.tunnels[pair[0]]
		var r := float(t.get("ra", t.radius)) if pair[1] == int(t.a) else float(t.get("rb", t.radius))
		var fy := o.y - r * CaveNetwork.FLOOR_CUT
		var eye := o + out * 10.0
		eye.y = fy + 1.8
		world.player.global_position = eye
		await look(eye, Vector3(o.x, fy + 1.8, o.z) - out * 8.0)
		await snap("ji_%d_%d" % pair)

## One chunk of every ore in the ground, with a mined piece of it in front.
func shot_ore_looks() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var ores := ["ore_iron", "ore_copper", "ore_gold", "ore_silver", "ore_cobalt", "ore_sunstone", "ore_tin",
		"ore_zinc", "ore_magnetite", "ore_nickel", "ore_bismuth", "ore_tungsten", "ore_platinum", "ore_starmetal"]
	var base := world.plot.global_position + Vector3(-16, 0, 26)
	for i in ores.size():
		var at := base + Vector3(float(i % 7) * 4.5, 0, float(i / 7) * 6.0)
		at.y = world.terrain.height_at(at.x, at.z)
		var rock := OreRock.new()
		rock.manager = world.manager
		rock.ore_item = StringName(ores[i])
		rock.seed_form(100 + i)
		rock.embed = 0.35
		rock.volume = 1.6
		world.add_child(rock)
		rock.global_position = at
		var piece := world.manager.spawn(StringName(ores[i]), Transform3D(Basis(), at + Vector3(0, 0.6, 2.2)), 0, Vector3.ZERO, Solid.chunk(0.45))
		if piece != null:
			piece.freeze = true
	for i in 30:
		await get_tree().physics_frame
	var mid := base + Vector3(13.5, 0, 3)
	mid.y = world.terrain.height_at(mid.x, mid.z)
	await look(mid + Vector3(0, 9, 17), mid + Vector3(0, 0.5, 0))
	await snap("ores_all")
	var near := base + Vector3(0, 0, 0)
	near.y = world.terrain.height_at(near.x, near.z)
	await look(near + Vector3(5, 3.2, 6), near + Vector3(4.5, 0.6, 0.8))
	await snap("ores_close")
	near = base + Vector3(0, 0, 6)
	near.y = world.terrain.height_at(near.x, near.z)
	await look(near + Vector3(9, 3.2, 6), near + Vector3(9, 0.6, 0.8))
	await snap("ores_close2")

## The friends' list: a player blown up by TNT, ore going up, a player on a
## crane, and the crusher.
func shot_slop() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var p: Player = world.player
	var base := world.plot.global_position + Vector3(-14, 0, 24)
	base.y = world.terrain.height_at(base.x, base.z)
	# TNT among ore, the camera well back.
	for i in 3:
		var rock := OreRock.new()
		rock.manager = world.manager
		rock.ore_item = [&"ore_iron", &"ore_copper", &"ore_platinum"][i]
		rock.seed_form(300 + i)
		rock.embed = 0.35
		rock.volume = 1.2
		world.add_child(rock)
		var at := base + Vector3(float(i - 1) * 2.6, 0, 0)
		at.y = world.terrain.height_at(at.x, at.z)
		rock.global_position = at
	p.global_position = base + Vector3(0, 0, 30)
	await _frames(20)
	var stick := world.manager.spawn(&"tnt_stick", Transform3D(Basis(), base + Vector3(0, 0.8, 1.2)), 0)
	await _frames(20)
	await look(base + Vector3(6, 4, 10), base + Vector3(0, 0.8, 0))
	await snap("slop_tnt_lit")
	Blast.light(stick, world.manager, 0.05)
	await _frames(12)
	await snap("slop_tnt_boom")
	await _frames(60)
	await snap("slop_tnt_after")
	# The player blown sky high.
	var cam := p.camera
	cam.top_level = false
	p.global_position = base + Vector3(10, 0.2, 6)
	await _frames(30)
	var stick2 := world.manager.spawn(&"tnt_stick", Transform3D(Basis(), p.global_position + Vector3(0.8, 0.3, 0.5)), 0)
	Blast.light(stick2, world.manager, 0.05)
	await _frames(24)
	await snap("slop_launched")
	for i in 60 * 10:
		await get_tree().physics_frame
		if not p.knocked():
			break
	# Hanging from a crane.
	var truck := Hauler.new()
	truck.setup(world.manager, 0, &"crane_truck")
	world.add_child(truck)
	var tpos := base + Vector3(-12, 0, 12)
	tpos.y = world.terrain.height_at(tpos.x, tpos.z) + truck.spawn_height()
	truck.global_position = tpos
	await _frames(60)
	truck.rig.set_operating(true)
	var frame := truck.global_transform
	p.global_position = frame * Vector3(3.6, 0.0, 1.0)
	await _frames(20)
	truck.rig._take_player(p)
	truck.rig.target = truck.rig.clamp_target(truck.rig.target + Vector3(0, 2.5, 0))
	for i in 150:
		await get_tree().physics_frame
	await _frames(10)
	await snap("slop_crane")
	truck.rig.drop()
	for i in 60 * 12:
		await get_tree().physics_frame
		if not p.knocked():
			break

## A blast close up, for judging the fireball.
func shot_blastfx() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var at := world.plot.global_position + Vector3(-10, 0, 20)
	at.y = world.terrain.height_at(at.x, at.z) + 0.3
	world.player.global_position = at + Vector3(0, 0, 40)
	await look(at + Vector3(0, 2.5, 7), at + Vector3(0, 1, 0))
	Blast._effects(get_tree().current_scene, at)
	for k in [2, 6, 14, 40]:
		await _frames(k)
		await snap("blast_%d" % k)

## A player going through the crusher, and what comes out.
func shot_crush() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var p: Player = world.player
	var base := world.plot.global_position + Vector3(-14, 0, 24)
	base.y = world.terrain.height_at(base.x, base.z)
	# Into the crusher.
	var m := InlineMachine.new()
	m.setup_machine(world.manager, PlayerState.def_at_tier(&"crusher", 1), 0)
	var mpos := base + Vector3(14, 0, 16)
	mpos.y = world.terrain.height_at(mpos.x, mpos.z) + 0.05
	m.position = mpos
	world.add_child(m)
	await _frames(20)
	# The wheels from above, before.
	await look(m.global_transform * Vector3(0.6, 4.2, 2.2), m.global_transform * Vector3(0, 1.4, 0))
	await snap("crusher_wheels")
	p.global_position = m.global_transform * Vector3(0, InlineMachine.DECK_THICKNESS + m.canopy_height() + InlineMachine.HOPPER_DEPTH + 0.8, 0)
	# Halfway drawn in: the blood.
	for i in 60 * 3:
		await get_tree().physics_frame
		if p.grinding() and p._grind_t > 1.4:
			break
	await look(m.global_transform * Vector3(1.4, 3.6, 3.0), m.global_transform * Vector3(0, 1.6, 0))
	await snap("crusher_grinding")

## The TNT on the hardware store's shelf.
func shot_tntshelf() -> void:
	var s: Store = world.store
	for i in 120:
		await get_tree().process_frame
	for slot in s.slots:
		if slot.target == &"tnt_stick" and slot.item != null:
			var at: Vector3 = (slot.item as Node3D).global_position
			var out: Vector3 = (slot.item as Node3D).global_transform.basis.z
			await look(at + out * 2.2 + Vector3(0.6, 0.6, 0), at)
			await snap("tnt_shelf")
			await look(at + out * 5.5 + Vector3(2.0, 1.2, 0), at)
			await snap("tnt_shelf_wide")
			return
	print("no TNT on the shelf")

## The ragdoll: a big knock filmed from a fixed camera, frame by frame, then
## him dangling from a crane.
func shot_ragdoll() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var p: Player = world.player
	var base := world.plot.global_position + Vector3(-10, 0, 22)
	base.y = world.terrain.height_at(base.x, base.z)
	p.global_position = base + Vector3(0, 0.2, 0)
	p.rotation.y = 0.0
	await _frames(40)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = base + Vector3(9.0, 3.2, 7.5)
	cam.look_at(base + Vector3(3.5, 1.4, 0), Vector3.UP)
	cam.current = true
	await _frames(5)
	await snap("rd_0")
	p.knock(Vector3(11, 12, -2))
	var marks := [6, 14, 24, 36, 55, 90]
	var n := 0
	var follow := p.global_position
	for i in 600:
		await get_tree().process_frame
		if p.knocked():
			follow = follow.lerp(p.tumble.global_position, 0.25)
		cam.global_position = follow + Vector3(4.5, 1.8, 4.0)
		cam.look_at(follow + Vector3(0, 0.3, 0), Vector3.UP)
		if n < marks.size() and i == marks[n]:
			await snap("rd_%d" % (n + 1))
			n += 1
		if n >= marks.size() and not p.knocked():
			break
	for i in 90:
		await get_tree().process_frame
	await snap("rd_up")
	# Dangling from a crane, arms and legs hanging.
	var truck := Hauler.new()
	truck.setup(world.manager, 0, &"crane_truck")
	world.add_child(truck)
	var tpos := base + Vector3(-10, 0, 10)
	tpos.y = world.terrain.height_at(tpos.x, tpos.z) + truck.spawn_height()
	truck.global_position = tpos
	await _frames(60)
	truck.rig.set_operating(true)
	var frame := truck.global_transform
	p.global_position = frame * Vector3(3.6, 0.0, 1.0)
	await _frames(20)
	truck.rig._take_player(p)
	truck.rig.target = truck.rig.clamp_target(truck.rig.target + Vector3(0, 2.2, 0))
	for i in 150:
		await get_tree().physics_frame
	var hang := p.tumble.global_position
	cam.global_position = hang + Vector3(3.5, 0.6, 3.5)
	cam.look_at(hang + Vector3(0, -0.4, 0), Vector3.UP)
	await _frames(10)
	await snap("rd_crane")

## Walking and sprinting from the side, close, to see the knees and elbows.
func shot_gait() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var p: Player = world.player
	var base := world.plot.global_position + Vector3(-10, 0, 22)
	base.y = world.terrain.height_at(base.x, base.z)
	p.global_position = base + Vector3(0, 0.2, 0)
	p.rotation.y = PI * 0.5          # walking along -x
	await _frames(30)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.current = true
	Input.action_press("move_forward")
	for i in 70:
		await get_tree().physics_frame
		cam.global_position = p.global_position + Vector3(0, 1.0, 3.2)
		cam.look_at(p.global_position + Vector3(0, 0.75, 0), Vector3.UP)
		if i in [40, 47, 54, 61]:
			await snap("gait_walk_%d" % i)
	Input.action_press("sprint")
	for i in 70:
		await get_tree().physics_frame
		cam.global_position = p.global_position + Vector3(0, 1.0, 3.2)
		cam.look_at(p.global_position + Vector3(0, 0.75, 0), Vector3.UP)
		if i in [40, 45, 50, 55]:
			await snap("gait_run_%d" % i)
	Input.action_release("sprint")
	Input.action_release("move_forward")

## A line of TNT going up one after another.
func shot_chain() -> void:
	Settings.set_value(&"moving_sun", false, false)
	world.hud.visible = false
	var base := world.plot.global_position + Vector3(-14, 0, 24)
	base.y = world.terrain.height_at(base.x, base.z)
	world.player.global_position = base + Vector3(0, 0, 40)
	var sticks: Array = []
	for i in 6:
		var at := base + Vector3(float(i) * 3.5, 0.6, 0)
		at.y = world.terrain.height_at(at.x, at.z) + 0.3
		sticks.append(world.manager.spawn(&"tnt_stick", Transform3D(Basis(), at), 0))
	await _frames(30)
	await look(base + Vector3(9, 6, 16), base + Vector3(9, 0.5, 0))
	Blast.light(sticks[0], world.manager, 0.05)
	for k in 6:
		await get_tree().create_timer(0.12).timeout
		await snap("chain_%d" % k)

# --- Ostars (run with --map=ostars) --------------------------------------------------

## The whole map from above (the journal's map image), and the country from a
## few places on it.
func shot_ostars() -> void:
	var img: Image = world.terrain.map_image(2)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	img.save_png("user://shots/ostars_map.png")
	print("saved ostars_map")
	if world.forester != null:
		print("forest: ", world.forester.census(), " stands ", world.forester.stands.size())
	var views := [
		["ostars_home", Vector3(40, 45, 140), Vector3(0, 0, 0)],
		["ostars_sylvenwood", Vector3(-380, 90, -60), Vector3(-700, 10, -260)],
		["ostars_orodruin", Vector3(-620, 140, -700), Vector3(-1080, 150, -980)],
		["ostars_spine", Vector3(300, 70, 60), Vector3(700, 30, 520)],
		["ostars_tundra", Vector3(700, 90, -1450), Vector3(900, 10, -1850)],
		["ostars_arch", Vector3(-1250, 60, -250), Vector3(-1640, 10, -380)],
		["ostars_teeth", Vector3(900, 110, 1100), Vector3(1400, 80, 1550)],
		["ostars_bogs", Vector3(1150, 45, 550), Vector3(1450, 0, 760)],
		["ostars_kael", Vector3(180, 110, 1250), Vector3(180, 0, 1450)],
		["ostars_whispering", Vector3(-1700, 70, -150), Vector3(-1940, 10, -360)],
		["ostars_in_sylvenwood", Vector3(-640, 6, -200), Vector3(-760, 8, -300)],
		["ostars_in_whispering", Vector3(-1900, 6, -300), Vector3(-2000, 10, -420)],
		["ostars_on_spine", Vector3(430, 42, 190), Vector3(800, 38, 640)],
		["ostars_in_bog", Vector3(1400, 5, 700), Vector3(1520, 3, 820)],
		["ostars_home_ground", Vector3(0, 4, 40), Vector3(-100, 6, -160)],
	]
	var only: String = args.get("view", "")
	for v in views:
		if only != "" and not String(v[0]).contains(only):
			continue
		var from: Vector3 = v[1]
		var at: Vector3 = v[2]
		# Stand the player below the camera so the forest round it wakes up.
		world.player.global_position = world.terrain.place(Vector3(from.x, 0, from.z), 1.0)
		for i in 40:
			await get_tree().process_frame
		await look(from + Vector3(0, world.terrain.height_at(from.x, from.z), 0), at)
		for i in 30:
			await get_tree().process_frame
		await snap(v[0])

## The look of the land: meadow and woods at eye level, the woods from a
## way off, and from up high. Run with --map=ostars or isles; --view=<part of a
## name> for one.
func shot_scenery() -> void:
	Settings.set_value(&"moving_sun", false, false)
	var home_wood: Vector3 = world.starter_forest if world.starter_forest != Vector3.INF else Vector3(80, 0, 80)
	var views := [
		["scenery_meadow", Vector3(10, 1.7, 60), Vector3(-20, 1.0, -40)],
		["scenery_wood_edge", home_wood + Vector3(26, 1.7, 26), home_wood],
		["scenery_far_woods", Vector3(-380, 30, -60), Vector3(-700, 10, -260)],
		["scenery_mid_woods", home_wood + Vector3(230, 14, 60), home_wood],
		["scenery_far_close", Vector3(-380, 3, -60), Vector3(-700, 10, -260)],
		["scenery_high", Vector3(60, 60, 160), Vector3(-40, 0, 0)],
		["scenery_close", Vector3(4, 1.2, 30), Vector3(2, 0.2, 24)],
	]
	var only: String = args.get("view", "")
	for v in views:
		if only != "" and not String(v[0]).contains(only):
			continue
		var from: Vector3 = v[1]
		var at: Vector3 = v[2]
		world.player.global_position = world.terrain.place(Vector3(from.x, 0, from.z), 1.0)
		for i in 60:
			await get_tree().process_frame
		var ground := world.terrain.height_at(from.x, from.z)
		await look(from + Vector3(0, ground, 0), Vector3(at.x, world.terrain.height_at(at.x, at.z) + at.y, at.z))
		for i in 30:
			await get_tree().process_frame
		await snap(v[0])

## How many trees are built (not stand-ins) round a few spots: the cost of a
## forest. Run with and without --map=ostars.
func shot_treecount() -> void:
	var spots := [Vector3(0, 0, 0), Vector3(-700, 0, -260), Vector3(-1940, 0, -360), Vector3(1200, 0, -700),
		Vector3(120, 0, 120), world.starter_forest if world.starter_forest != Vector3.INF else Vector3.ZERO]
	for at in spots:
		world.player.global_position = world.terrain.place(at, 1.0)
		for i in 10:
			await get_tree().process_frame
		var built := world.trees().size()
		var near := 0
		for e in world.census():
			var p: Vector3 = e.pos
			if String(e.what).begins_with("wood_") and Vector2(p.x - at.x, p.z - at.z).length() < 120.0:
				near += 1
		print("at %s: %d trees built, %d standing within 120 m, fps %d" % [at, built, near, Engine.get_frames_per_second()])

## Ostars' traders and shops (run with --map=ostars): each place from the
## front, an order carried out to the bay, and Old Bjorn's tree felled.
func shot_traders() -> void:
	Economy.add_money(5000)
	for tp in world.trade_posts:
		var front := tp.global_transform * Vector3(4.0, 9.0, 30.0)
		world.player.global_position = tp.global_transform * Vector3(0, 1.0, 14.0)
		for i in 30:
			await get_tree().process_frame
		await look(front, tp.global_transform * Vector3(2.0, 1.5, 0.0))
		for i in 20:
			await get_tree().process_frame
		await snap("place_%s" % String(TradePost.Kind.keys()[tp.kind]).to_lower())
	# Close up on each trader.
	for tp in world.trade_posts:
		var k := tp.keeper
		world.player.global_position = k.global_transform * Vector3(0, 1.0, -5.0)
		for i in 40:
			await get_tree().process_frame
		await look(k.global_transform * Vector3(1.6, 1.7, -3.2), k.global_transform * Vector3(0, 1.0, 0))
		await snap("trader_%s" % String(TradePost.Kind.keys()[tp.kind]).to_lower())
	# An order at Bjorn's, carried out to the bay floor.
	var lumber: TradePost = world.trade_posts[0]
	print("order: ", lumber.counter.order(&"lumber_pine", 6))
	world.player.global_position = lumber.global_transform * Vector3(15.0, 1.0, 14.0)
	await look(lumber.global_transform * Vector3(6.0, 6.0, 16.0), lumber.global_transform * Vector3(14.0, 0.5, 0.0))
	var t := 0.0
	while lumber.queued() > 0 and t < 60.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		if int(t * 10.0) % 40 == 0:
			pass
	for i in 60:
		await get_tree().process_frame
	await snap("order_delivered")
	var in_bay := 0
	for item in world.manager.owned_items():
		var local := lumber.to_local(item.global_position) - TradePost.BAY_CENTRE
		if absf(local.x) < 4.0 and absf(local.z) < 6.0:
			in_bay += 1
	print("delivered to the bay: %d (queue %d, took %.0f s)" % [in_bay, lumber.queued(), t])
	# Fell Bjorn's tree.
	if lumber.tree != null:
		world.player.global_position = lumber.global_transform * Vector3(-10.0, 1.0, 4.0)
		lumber.tree.fell(world.player.global_position)
		for i in 30:
			await get_tree().process_frame
		await look(lumber.keeper.global_transform * Vector3(2.5, 2.0, -4.0), lumber.keeper.global_transform * Vector3(0, 1.3, 0))
		await snap("bjorn_angry")
		print("bjorn: ", lumber.keeper.state, " says '", lumber.keeper.saying(), "'")

## The isles' yard hand and the trading posts' traders.
## All five people in a row on the plot, close to, from the front and the side.
func shot_people() -> void:
	var p := world.player
	await _stand(p)
	_pose_cam(p)
	var at := p.global_position
	var roles := [NpcFigure.Role.LUMBERMAN, NpcFigure.Role.MINER, NpcFigure.Role.HELPER, NpcFigure.Role.GRANNY]
	for i in roles.size():
		var f := NpcFigure.new(roles[i], "x")
		f.stationary = true
		world.add_child(f)
		f.global_transform = p.global_transform.translated_local(Vector3((1.15 if i > 1 else 1.05) * [-2.0, -1.0, 1.0, 2.1][i], 0, 0))
	await _frames(60)
	var b := p.global_transform.basis
	await look(at + b * Vector3(0.3, 1.5, -4.2), at + b * Vector3(0, 0.95, 0))
	await snap("people")
	await look(at + b * Vector3(-0.35, 1.62, -1.15), at + b * Vector3(0, 1.5, 0))
	await snap("people_face")
	await look(at + b * Vector3(2.0, 1.4, 3.2), at + b * Vector3(0, 0.95, 0))
	await snap("people_back")

func shot_yardkeep() -> void:
	var k: NpcFigure = world.depot.npc
	world.player.global_position = k.global_transform * Vector3(0, 1.0, -4.0)
	for i in 40:
		await get_tree().process_frame
	await look(k.global_transform * Vector3(1.4, 1.6, -3.4), k.global_transform * Vector3(0, 0.9, 0))
	await snap("yardkeep")
	var n := 0
	for o in world.outposts:
		if o.yard == null or o.yard.npc == null:
			continue
		var t: NpcFigure = o.yard.npc
		world.player.global_position = t.global_transform * Vector3(0, 1.0, -5.0)
		for i in 40:
			await get_tree().process_frame
		await look(t.global_transform * Vector3(1.6, 1.8, -3.8), t.global_transform * Vector3(0, 0.9, 0))
		await snap("outpost_trader_%d" % n)
		print("outpost ", o.place_name, ": ", t.display_name)
		n += 1

## Each species' built tree (far version, leaves only) against its stand-in:
## crown width and height, so the two can be matched. Prints, no pictures.
func shot_standin_sizes() -> void:
	world.player.global_position = world.terrain.place(world.starter_forest, 1.0)
	for i in 30:
		await get_tree().process_frame
	var seen: Dictionary = {}
	for tree in world.trees():
		if not tree.has_meta("entry") or not tree.is_merged():
			continue
		var kind: Dictionary = tree.get_meta("entry")
		var name := String(kind.get("name", "?"))
		if seen.has(name):
			continue
		seen[name] = true
		var far: MeshInstance3D = tree._merged.get_node_or_null("MergedFar")
		var mesh: Mesh = far.mesh if far != null else tree._merged.mesh
		var leaf := _leaf_box(mesh)
		var stand := _leaf_box(ChoppableTree.stand_in(kind))
		for f in world.tree_fields:
			if tree in f.alive:
				var list: Array = f._stand_in_list()
				stand = _leaf_box(list[f._stand_in_index(kind)][0])
		var h := (float(kind.height[0]) + float(kind.height[1])) * 0.5
		var sc := tree.trunk_height / h
		print("SIZES %-14s tree %.1f m: crown %.1f wide, %.1f..%.1f up | stand-in x%.2f: %.1f wide, %.1f..%.1f up" % [
			name, tree.trunk_height, maxf(leaf.size.x, leaf.size.z), leaf.position.y, leaf.end.y,
			sc, maxf(stand.size.x, stand.size.z) * sc, stand.position.y * sc, stand.end.y * sc])

static func _leaf_box(mesh: Mesh) -> AABB:
	var arrays := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var box := AABB()
	var first := true
	for i in v.size():
		if c.size() == v.size() and c[i].a > 0.5:
			continue
		if first:
			box = AABB(v[i], Vector3.ZERO)
			first = false
		else:
			box = box.expand(v[i])
	return box

## The sky round the day (moving sun on): dawn, morning, noon, golden hour,
## sunset, dusk and night, looking towards the sun's side and away from it.
## --view=<part of a name> for one; --hours=5.5,19.5 for others.
func shot_skies() -> void:
	Settings.set_value(&"moving_sun", true, false)
	var hours: Array = [5.3, 6.2, 8.0, 12.0, 18.6, 20.4, 21.3, 23.5]
	if args.has("hours"):
		hours = Array(String(args["hours"]).split(",")).map(func(x): return float(x))
	var from := Vector3(-380, 0, -60)
	world.player.global_position = world.terrain.place(from, 1.0)
	for i in 30:
		await get_tree().process_frame
	var ground := world.terrain.height_at(from.x, from.z)
	for h in hours:
		Economy.day_time = fposmod(float(h) - 6.0, 24.0) / 24.0 * Economy.day_length()
		for side in [["east", Vector3(-400, 10, -60)], ["west", Vector3(400, 10, 60)]]:
			var name := "sky_%05.2f_%s" % [h, side[0]]
			if args.has("view") and not name.contains(args["view"]):
				continue
			var eye := from + Vector3(0, ground + 25.0, 0)
			var at: Vector3 = eye + side[1]
			await look(eye, at)
			for k in 20:
				await get_tree().process_frame
			await snap(name)

## As you play: on foot in the meadow by the plot, through the player's own
## camera (whatever view the settings give), at --hours (default 9), looking
## round in four directions. For checking the lighting as players see it.
func shot_ingame() -> void:
	Settings.set_value(&"moving_sun", true, false)
	var h := float(args.get("hours", "9"))
	Economy.day_time = fposmod(h - 6.0, 24.0) / 24.0 * Economy.day_length()
	var town := Vector3(20, 0, 70)
	if args.has("at"):
		town = world.terrain.works_done[String(args["at"])].at + Vector3(4, 0, 14)
	world.player.global_position = world.terrain.place(town, 1.0)
	for i in 60:
		await get_tree().process_frame
	for dir in [["north", 0.0], ["east", -PI / 2.0], ["south", PI], ["west", PI / 2.0]]:
		if args.has("view") and not String(dir[0]).contains(args["view"]):
			continue
		world.player.rotation.y = dir[1]
		for i in 30:
			await get_tree().process_frame
		await snap("ingame_%s_%s" % [h, dir[0]])

## Heat, cold, hunger and rough country: the cab view, the desert, a rest in
## the sun, and the grocery.
func shot_survival() -> void:
	var land := world.terrain
	var spot := Vector3.INF
	for ring in range(300, 2600, 40):
		for i in 40:
			var a := TAU * float(i) / 40.0
			var x := cos(a) * ring
			var z := sin(a) * ring
			if spot == Vector3.INF and land.biome_at(x, z) == Terrain.Biome.DESERT and not land.is_road(x, z) \
					and land.water_depth(x, z) <= 0.0 and Climate.land(Vector3(x, land.height_at(x, z), z)) > 0.75:
				spot = Vector3(x, land.height_at(x, z), z)
	print("desert at ", spot)
	var shop: Store = world.grocery_store
	if shop != null:
		var door := shop.global_transform * Vector3(0, 1.6, shop.extents.z * 0.5 + 9.0)
		await look(door + Vector3(4, 2, 0), shop.global_transform * Vector3(0, 0.6, shop.extents.z * 0.5))
		await snap("grocery_door")
		for i in 90:
			await get_tree().process_frame
		await look(shop.global_transform * Vector3(0, 2.4, 4.0), shop.global_transform * Vector3(0, 0.8, -shop.extents.z * 0.5))
		await snap("grocery_inside")
	world.player.camera.top_level = false
	world.hud.visible = true
	if spot == Vector3.INF:
		return
	var p := world.player
	p.global_position = spot + Vector3(0, 0.5, 0)
	PlayerState.vitals.heat = 1.0
	PlayerState.vitals.resting = true
	PlayerState.vitals.fed = 0.2
	PlayerState.vitals.add_food(&"sandwich", 2)
	p.set_third_person(true)
	for i in 60:
		await get_tree().physics_frame
	await snap("resting")
	p.set_third_person(false)
	PlayerState.vitals.reset()
	for id in [&"hauler", &"buggy"]:
		var v := Hauler.new()
		v.setup(world.manager, 0, id)
		v.terrain = land
		v.position = spot + Vector3(0, v.spawn_height() + 0.6, 0)
		world.add_child(v)
		for i in 60:
			await get_tree().physics_frame
		world.drive(v)
		Settings.set_value(&"drive_first_person", true, false)
		v.trail.heat = 0.6
		v.trail._next_bog = 0.5
		Input.action_press("move_forward")
		Input.action_press("move_left")
		for i in 130:
			await get_tree().physics_frame
		Input.action_release("move_left")
		await snap("cab_%s" % id)
		Settings.set_value(&"drive_first_person", false, false)
		for i in 40:
			await get_tree().physics_frame
		await snap("chase_%s" % id)
		Input.action_release("move_forward")
		p.exit_vehicle()
		v.queue_free()

## The newer places, each from its road and from eye height by its middle.
## --only=name,name for some of them; --built shows the crossings finished.
func shot_frontier() -> void:
	var t: Terrain = world.terrain
	world.player.set_physics_process(false)
	Economy.day_time = Economy.DAY_SECONDS * 0.42 if "DAY_SECONDS" in Economy else Economy.day_time
	if args.has("built"):
		for c: Crossing in get_tree().get_nodes_in_group(&"crossings"):
			WorldBuilt.add(c.place, {Crossing.Kind.PLANKS: &"lumber_oak", Crossing.Kind.LOGS: &"wood_redwood",
				Crossing.Kind.DAM: &"wood_pine", Crossing.Kind.SHAFT: &"lumber_pine"}[c.kind], c.need)
	var only: PackedStringArray = String(args.get("only", "")).split(",", false)
	for name: String in FrontierBuilder.PLACES.keys() + ["Collapsed Bridge", "Beaver Eyot Dam"]:
		if not only.is_empty() and not only.has(name.replace(" ", "")):
			continue
		var g: Dictionary = t.works_done["Beaver Eyot" if name.ends_with("Dam") else name]
		var at: Vector3 = g.at
		var front := FrontierBuilder.way_in(t, g)
		if name == "Collapsed Bridge":
			at = g.a
			front = -(g.b - g.a).normalized().rotated(Vector3.UP, 0.5)
		elif name.ends_with("Dam"):
			at = g.dam
			front = Vector3.UP.cross(g.feed)
		var reach := minf(float(g.get("outer", g.reach)), 60.0)
		if name.contains("Bridge") or name.ends_with("Dam"):
			reach = 8.0
		var side := Vector3.UP.cross(front)
		for v in [["road", front * (reach + 26.0) + side * 7.0, 5.5, front * reach * 0.2], ["near", front * reach * 0.75 - side * 4.0, 1.75, -front * reach * 0.3 + side * 2.0]]:
			var from: Vector3 = at + v[1]
			from.y = maxf(t.height_at(from.x, from.z), maxf(t.water_surface(from.x, from.z), at.y - 3.0)) + v[2]
			world.player.global_position = from
			await look(from, at + v[3] + Vector3(0, 2.0, 0))
			for i in 50:
				await get_tree().process_frame
			await snap("%s_%s" % [name.replace(" ", "").replace("'", ""), v[0]])

## The notices and signs at the crossings, close to.
func shot_signs() -> void:
	world.player.set_physics_process(false)
	var n := 0
	for l: Label3D in world.find_children("*", "Label3D", true, false):
		var on := l.get_parent()
		if not (on is Crossing or on is FrontierPlace) or on is RaceTrack or l.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
			continue
		var out := l.global_transform.basis.z.normalized()
		var from := l.global_position + out * 3.6
		var ground := world.terrain.height_at(from.x, from.z)
		from.y = maxf(from.y, ground + 0.6)
		world.player.global_position = from + Vector3(0, 0, 0.01)
		await look(from, l.global_position)
		for i in 20:
			await get_tree().process_frame
		n += 1
		await snap("sign%02d_%s" % [n, String(on.name).left(14).validate_filename()])

## The race tracks: each start from the grid, from the paddock and from above,
## then a pickup racing its own ghost with the clock up.
func shot_races() -> void:
	var t: Terrain = world.terrain
	world.player.set_physics_process(false)
	Economy.day_time = Economy.DAY_SECONDS * 0.42 if "DAY_SECONDS" in Economy else Economy.day_time
	for track in world.races.tracks:
		for row in [["Bob", 47.9], ["Ann", 48.31], ["Cass", 51.02]]:
			RaceBook.enter(RaceBook.bracket(track.place_name, 1, "pickup", 1), row[0], row[1])
		var tag := track.place_name.replace(" ", "")
		for v in [["grid", Vector3(-1.5, 2.2, 21.0), Vector3(1.5, 2.5, -20.0)], ["boards", Vector3(-1.0, 1.75, 5.0), Vector3(12.0, 2.0, 4.0)],
				["high", Vector3(-16.0, 17.0, 34.0), Vector3(3.0, 0.0, -24.0)]]:
			var from := track.to_global(v[1])
			from.y = maxf(from.y, t.height_at(from.x, from.z) + float(v[1].y))
			world.player.global_position = from
			await look(from, track.to_global(v[2]))
			for i in 50:
				await get_tree().process_frame
			await snap("%s_%s" % [tag, v[0]])
	# Racing: the truck set along the track, its ghost a little ahead.
	var ring := world.races.tracks[0]
	var truck := Hauler.new()
	truck.setup(world.manager, 0, &"pickup")
	truck.terrain = t
	world.add_child(truck)
	world.hauler = truck
	world.player.set_physics_process(true)
	world.drive(truck)
	truck.freeze = true
	var put := func(d: float) -> Transform3D:
		var dir := ring.dir_at(d)
		return Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), ring.point_at(d) + Vector3(0, truck.spawn_height() - 0.2, 0))
	var poses := PackedFloat32Array()
	for k in 200:
		poses.append_array(GhostCar.pose_of(put.call(RaceTrack.LINE_AT - 6.0 + 4.0 * k)))
	var key := ring.key_for(truck)
	RaceBook.keep_lap(key, world.races.driver_name(world.player), 39.8, [4.8, 9.3, 13.9], poses)
	truck.global_transform = put.call(RaceTrack.LINE_AT - 6.0)
	ring._start(truck)
	var d := RaceTrack.LINE_AT - 6.0
	while d < RaceTrack.LINE_AT + 108.0:
		d += 0.31
		truck.global_transform = put.call(d)
		await get_tree().physics_frame
	await snap("racing")


## The land itself, from the same spots at the same hours every time, for
## before-and-after pictures: --shot=land [--only=<name>].
func shot_land() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	world.hud.visible = false
	world.player.visible = false
	world.player.process_mode = Node.PROCESS_MODE_DISABLED
	var land := world.terrain
	if args.has("plain"):
		Settings.set_value(&"shaders", false, false)
		world._apply_all_settings()
	for s in _land_spots():
		if args.has("only") and not (String(args["only"]).split(",") as Array).has(s[0]):
			continue
		var from: Vector3 = s[1]
		var at: Vector3 = s[2]
		from.y += maxf(land.height_at(from.x, from.z), Terrain.WATER_LEVEL)
		at.y += maxf(land.height_at(at.x, at.z), Terrain.WATER_LEVEL)
		_set_hour(float(s[3]))
		world.player.global_position = from
		var cam := world.player.camera
		cam.top_level = true
		cam.global_transform = Transform3D(Basis(), from).looking_at(at, Vector3.UP)
		world.grass.refresh()
		world.grass.build_around(from)
		for i in 150:
			await get_tree().process_frame
		_set_hour(float(s[3]))
		world._sky_repaint = 0.0
		for i in 12:
			await get_tree().process_frame
		await _cost(String(s[0]))
		await snap("land_" + String(s[0]))

## What a view costs the graphics card, over a second or so.
func _cost(what: String) -> void:
	var view := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var gpu := 0.0
	var cpu := 0.0
	for i in 70:
		await get_tree().process_frame
		if i >= 10:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(view) / 60.0
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(view) / 60.0
	print("LAND %-8s gpu %.2f ms  cpu %.2f ms  %d draws  %dk tris" % [what, gpu, cpu,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000])

## Everything made by hand, from the same spots every time: shops, traders,
## machines, places, ore, tools and people. --shot=props [--only=<name>,...].
func shot_props() -> void:
	if args.has("plain"):
		Settings.set_value(&"shaders", false, false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	world.hud.visible = false
	world.player.set_physics_process(false)
	_set_hour(16.5)
	var t := world.terrain
	var views: Array = []
	for p in [[world.store, "store"], [world.dealer_store, "dealer"], [world.works_store, "works"]]:
		var s: Store = p[0]
		if s == null:
			continue
		views.append([p[1], s.global_transform * Vector3(9, 4.0, s.extents.z * 0.5 + 16.0), s.global_transform * Vector3(0, 2.0, 0)])
		views.append([p[1] + "_in", s.global_transform * Vector3(0, 3.0, 3.0), s.global_transform * Vector3(0, 0.8, -s.extents.z * 0.5)])
	for tp in world.trade_posts:
		var kind := String(TradePost.Kind.keys()[tp.kind]).to_lower()
		views.append([kind, tp.global_transform * Vector3(6.0, 5.0, 22.0), tp.global_transform * Vector3(2.0, 2.0, 0.0)])
		views.append([kind + "_who", tp.keeper.global_transform * Vector3(1.6, 1.7, -3.2), tp.keeper.global_transform * Vector3(0, 1.0, 0)])
	for name: String in ["Abandoned Mine Camp", "Redsand Oasis", "Ranger Station", "Summit Shrine", "Smugglers' Dock", "Star Crater Dig"]:
		if not t.works_done.has(name):
			continue
		var g: Dictionary = t.works_done[name]
		var front := FrontierBuilder.way_in(t, g)
		var reach := minf(float(g.get("outer", g.reach)), 60.0)
		var from: Vector3 = g.at + front * reach * 0.75 - Vector3.UP.cross(front) * 4.0
		from.y = maxf(t.height_at(from.x, from.z), g.at.y - 3.0) + 2.4
		views.append([name.get_slice(" ", 0).to_lower(), from, g.at + Vector3(0, 2.0, 0)])
	var way := world.plot.global_position + Vector3(0, 0, 40)
	way.y = t.height_at(way.x, way.z)
	views.append(["home", way + Vector3(6, 4, 0), world.plot.global_position + Vector3(0, 1, 0)])
	# The two demo lines, ore, loose pieces and the tools, on the plot.
	var plot := world.plot.global_position
	var show := Showcase.new()
	show.setup(world.manager)
	world.add_child(show)
	show.global_position = plot + Vector3(0, 0.6, -6)
	views.append(["machines", plot + Vector3(11, 5.5, 10), plot + Vector3(0, 1.6, -5)])
	views.append(["machine", plot + Vector3(-3.0, 2.6, 7), plot + Vector3(-7, 1.6, -1)])
	var ores := [&"ore_iron", &"ore_copper", &"ore_gold", &"ore_silver", &"ore_magnetite", &"gem_amethyst", &"gem_opal", &"stone_granite"]
	var yard := plot + Vector3(-60, 0, 10)
	for i in ores.size():
		if GameData.item(ores[i]) == null:
			continue
		var rock := OreRock.new()
		rock.manager = world.manager
		rock.ore_item = ores[i]
		rock.seed_form(100 + i)
		rock.volume = 1.4
		world.add_child(rock)
		var at := yard + Vector3(float(i % 4) * 3.6, 0, float(i / 4) * 4.0)
		rock.global_position = Vector3(at.x, t.height_at(at.x, at.z), at.z)
	var loose := [[&"wood_pine", Solid.cylinder(0.25, 0.22, 2.4)], [&"wood_oak", Solid.cylinder(0.3, 0.3, 1.6)],
		[&"lumber_pine", Solid.box(Vector3(0.25, 0.08, 2.2))], [&"lumber_oak", Solid.box(Vector3(0.4, 0.4, 1.8))], [&"ore_iron", Solid.chunk(0.5)]]
	for i in loose.size():
		var at := yard + Vector3(float(i) * 2.4, 0, 8.0)
		at.y = t.height_at(at.x, at.z) + 0.5
		var piece := world.manager.spawn(loose[i][0], Transform3D(Basis(), at), 0, Vector3.ZERO, loose[i][1])
		if piece != null:
			piece.freeze = true
	var tools: Array = GameData.tools.keys()
	for i in mini(tools.size(), 10):
		var mi := MeshInstance3D.new()
		mi.mesh = ToolModel.mesh(GameData.tools[tools[i]])
		world.add_child(mi)
		var at := yard + Vector3(float(i) * 0.5 + 2.0, 0, 11.0)
		mi.global_position = Vector3(at.x, t.height_at(at.x, at.z) + 0.6, at.z)
	yard.y = t.height_at(yard.x, yard.z)
	views.append(["ore", yard + Vector3(5.4, 4.6, 11.0), yard + Vector3(5.4, 0.4, 1.5)])
	views.append(["loose", yard + Vector3(5.0, 2.6, 12.6), yard + Vector3(4.8, 0.4, 7.6)])
	views.append(["tools", yard + Vector3(4.3, 1.5, 13.6), yard + Vector3(4.3, 0.9, 11.0)])
	for v in views:
		if args.has("only") and not (String(args["only"]).split(",") as Array).has(v[0]):
			continue
		world.player.global_position = v[1]
		world.grass.refresh()
		world.grass.build_around(v[1])
		await look(v[1], v[2])
		for i in 60:
			await get_tree().process_frame
		await _cost(v[0])
		await snap("props_" + String(v[0]))

func _set_hour(h: float) -> void:
	Economy.day_time = fposmod(h - 6.0, 24.0) / 24.0 * Economy.day_length()

## [name, from, towards, hour]: heights are above the ground there.
func _land_spots() -> Array:
	var out: Array = [
		["meadow", Vector3(-20, 1.7, 150), Vector3(-160, 6, 300), 18.6],
		["road", Vector3(150, 1.8, -70), Vector3(260, 1, -170), 9.0],
		["noon", Vector3(-20, 1.8, 300), Vector3(60, 3, 470), 13.0],
		["river", Vector3(-150, 3.0, 40), Vector3(-95, 0, 170), 17.5],
		["dunes", Vector3(-560, 1.8, 640), Vector3(-640, 4, 540), 17.0],
		["cliffs", Vector3(520, 6.0, -160), Vector3(690, 40, -400), 10.0],
		["above", Vector3(0, 110, 520), Vector3(-60, 0, 100), 16.5],
		["home", Vector3(60, 3.0, 120), Vector3(0, 2, 0), 18.0],
	]
	var works := world.terrain.works_done
	for w in [["oasis", "Redsand Oasis", 40.0, 16.5], ["snow", "Ranger Station", 34.0, 9.5]]:
		if works.has(w[1]):
			var p: Vector3 = works[w[1]].at
			var front := FrontierBuilder.way_in(world.terrain, works[w[1]]).rotated(Vector3.UP, 0.5)
			p.y = 0.0
			out.append([w[0], p + front * float(w[2]) + Vector3(0, 1.9, 0), p + Vector3(0, 1.5, 0), w[3]])
	# The nearest sea, looking along the shore into the evening.
	out.append(["shore", Vector3(-1010, 2.5, -90), Vector3(-1120, 0, -40), 19.6])
	out.append(["sunset", Vector3(-150, 3.0, 40), Vector3(150, 6, 150), 20.4])
	out.append(["night", Vector3(60, 3.0, 120), Vector3(0, 2, 0), 23.5])
	return out

## The whole fleet parked on open ground, then somebody at the wheel of each
## closed cab: from the door side, and from the driver's own eyes.
func shot_fleet() -> void:
	world.hud.visible = false
	RenderingServer.render_loop_enabled = false
	var t := world.terrain
	# The flattest dry ground about, off the road.
	var best := INF
	var at := Vector3.ZERO
	for gx in range(-400, 401, 20):
		for gz in range(-400, 401, 20):
			var low := INF
			var high := -INF
			var bad := false
			for dx in range(-24, 25, 8):
				for dz in range(-18, 19, 6):
					var h := t.height_at(gx + dx, gz + dz)
					low = minf(low, h)
					high = maxf(high, h)
					bad = bad or t.is_road(gx + dx, gz + dz) or t.water_depth(gx + dx, gz + dz) > 0.0
			if not bad and high - low < best:
				best = high - low
				at = Vector3(gx, low, gz)
	print("fleet at ", at, " flat to ", best)
	world.player.global_position = at + Vector3(0, 1, 30)
	for i in 60:
		await get_tree().physics_frame
	var rows := [["dirtbike", "quad", "buggy", "pickup", "mower_trailer", "trailer"], ["hauler", "log_truck", "dump_truck", "loader"], ["crane_truck", "dump_trailer", "low_loader", "log_trailer"]]
	var gaps := [4.6, 6.0, 7.0]
	var parked := {}
	for r in rows.size():
		for k in (rows[r] as Array).size():
			var v := Hauler.new()
			v.setup(world.manager, 0, StringName(rows[r][k]))
			v.terrain = t
			world.add_child(v)
			var x: float = at.x + (float(k) - (rows[r].size() - 1) * 0.5) * gaps[r]
			var z: float = at.z + 11.0 - 11.0 * r
			v.global_transform = Transform3D(Basis(Vector3.UP, PI + 0.5), Vector3(x, t.height_at(x, z) + v.spawn_height() + 0.1, z))
			parked[rows[r][k]] = v
	for i in 120:
		await get_tree().physics_frame
	await _draw_now("fleet", at + Vector3(-9, 9.5, 29), at + Vector3(0, 0.5, 2))
	if args.has("hours"):
		_set_hour(float(args["hours"]))
	for id in String(args.get("ids", "pickup,hauler,crane_truck,loader,buggy,quad,dirtbike")).split(","):
		var v: Hauler = parked[id]
		world.hauler = v
		world.drive(v)
		for i in 40:
			await get_tree().physics_frame
		var f := v.global_transform
		var far := v.body_size.z * 0.85
		await _draw_now("look_" + id, f * Vector3(-far * 0.62, 2.6, -far), f * Vector3(0, 0.6, -v.body_size.z * 0.08))
		await _draw_now("side_" + id, f * Vector3(-far * 1.4, 1.4, 0), f * Vector3(0, 0.7, 0))
		var seat := f * v.eye_point()
		await _draw_now("drive_" + id, seat + f.basis * Vector3(-1.9, 0.35, -1.5), seat + f.basis * Vector3(0, -0.3, -0.1))
		# The game's own first-person view.
		Settings.set_value(&"drive_first_person", true)
		for i in 20:
			await get_tree().process_frame
		await _draw_now("eyes_" + id)
		Settings.set_value(&"drive_first_person", false)
		world.player.exit_vehicle()

## Draws at once, from `from` toward `to`, or from the player's own camera.
func _draw_now(name: String, from := Vector3.INF, to := Vector3.ZERO) -> void:
	# The window losing the focus pauses the game: not in a picture.
	if get_tree().paused:
		world.pause_menu.visible = false
		get_tree().paused = false
	var cam: Camera3D = null
	if from != Vector3.INF:
		cam = Camera3D.new()
		world.add_child(cam)
		cam.fov = 50.0
		cam.look_at_from_position(from, to)
		cam.make_current()
		await get_tree().process_frame
		cam.make_current()
	else:
		world.player.camera.make_current()
	for i in 6:
		RenderingServer.force_draw(false)
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	img.save_png("user://shots/%s.png" % name)
	print("saved ", name)
	if cam != null:
		cam.queue_free()

## Round the Three Steps map (--map=steps): --only=03,07 for some of them.
## Each: name, from x, z, metres over the ground or water, at x, z, metres over.
const STEPS_VIEWS := [
	["01-above-south", 100, 3400, 2100, 0, 150, 0],
	["02-above-west", -3100, 900, 1100, -300, -300, 0],
	["03-top-falls", -985, -1085, 9, -1056, -1192, 12],
	["04-top-falls-bridge", -1000, -950, 26, -985, -1130, 4],
	["05-low-falls", -800, 740, 9, -731, 628, 6],
	["06-spine", 900, -600, 150, 0, -1600, 60],
	["07-high-lake", -1000, -1230, 90, -1150, -1800, 0],
	["08-middle-lake", -560, 330, 70, -760, -450, 0],
	["09-mill-isle", -400, -310, 16, -640, -215, 5],
	["10-low-lake", -560, 760, 70, -1150, 1200, 0],
	["11-armsmeet", 190, 980, 22, 110, 860, 3],
	["12-frostpan", -1690, -1790, 50, -1930, -1930, 0],
	["13-watchman", 820, -1080, 45, 250, -1500, 60],
	["14-redrock", 1880, 480, 60, 2200, 100, 0],
	["15-bogs", -1350, 1500, 30, -1750, 1800, 0],
	["16-ashmouth", 1150, 1450, 60, 1760, 2060, 110],
	["17-westfarm", -1180, 560, 30, -1390, 370, 0],
	["18-home", 180, 190, 45, -40, -60, 0],
	["19-redcut", 1520, 190, 9, 1690, -50, 4],
	["20-stairs", -640, 900, 16, -700, 700, 10],
	["21-north-fjord", 470, -1350, 60, 560, -2300, 0],
	["22-the-sound", 150, 900, 60, 650, 1500, 0],
	["23-the-neck", 1330, 1000, 60, 1640, 1500, 20],
	["24-pineland", 700, -2150, 60, 1350, -2000, 0],
	["25-greywall", -1250, -250, 40, -2000, -800, 90],
	["26-beaver-arm", 760, 300, 45, 930, -500, 0],
	["27-wood-yard", 8, 138, 7, 44, 122, 1],
	["28-yard-and-home", 85, 185, 26, 20, 60, 0],
	["29-frostpan-side", -1700, -1880, 9, -1850, -1900, 0],
	["30-frostpan-above", -1930, -1640, 230, -1930, -1900, 0],
]

func shot_steps() -> void:
	Settings.set_value(&"moving_sun", true, false)
	Economy.day_time = fposmod(float(args.get("hours", "10")) - 6.0, 24.0) / 24.0 * Economy.day_length()
	var land := world.terrain
	world.player.set_physics_process(false)
	for v in STEPS_VIEWS:
		if args.has("only") and not String(args["only"]).split(",").has(String(v[0]).left(2)):
			continue
		var from := Vector3(v[1], 0, v[2])
		from.y = maxf(land.height_at(from.x, from.z), land.lake_level(from.x, from.z)) + float(v[3])
		var at := Vector3(v[4], 0, v[5])
		at.y = maxf(land.height_at(at.x, at.z), land.lake_level(at.x, at.z)) + float(v[6])
		world.player.global_position = from + Vector3.UP * 2.0
		world.player.camera.far = 7000.0
		world.environment.fog_enabled = float(v[3]) < 300.0
		await look(from, at)
		for i in 60:
			await get_tree().process_frame
		await snap(v[0])

## What the Three Steps map came out as, in words (headless is enough).
func shot_stepsreport() -> void:
	var land := world.terrain
	for w in ThreeSteps.WORKS:
		if not land.works_done.has(w.name):
			print("MISSING ", w.name)
		elif land.works_done[w.name].has("at"):
			var there: Dictionary = land.works_done[w.name]
			print("at %s %s%s" % [w.name, (there.at as Vector3).snapped(Vector3.ONE * 0.1), " to %s and %s" % [there.a, there.b] if there.has("a") else ""])
	var slide := FrontierBuilder.slide_path(land, ThreeSteps.SLIDE)
	var rises := slide.map(func(p: Vector3) -> int:
		var most := -INF
		for k in 16:
			var q := p + Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * RockSlide.ABOVE
			most = maxf(most, land.height_at(q.x, q.z) - p.y)
		return roundi(most))
	print("slide corner ", slide.slice(0, 1), " to ", slide.slice(-1), " metres up the slope ", rises)
	print("stairs ", land.works_done["The Stairs"].path.map(func(p: Vector3) -> int: return roundi(p.y)))
	print("works ", land.works_done.keys(), " caves ", land.caves.size(), " found ", land.found_sites)
	print("tracks ", world.races.tracks.map(func(q): return q.place_name))
	for b in land.bridges:
		var ends := land.bridge_ends(b)
		print("bridge %s to %s, %d m" % [ends[0].snapped(Vector3.ONE * 0.1), ends[1].snapped(Vector3.ONE * 0.1), int(b.span)])
	for road in land.road_paths:
		var line := ""
		for k in range(0, road.path.size(), maxi(1, road.path.size() / 24)):
			line += "%d,%d " % [road.path[k].x, road.path[k].z]
		var turned := 0.0
		var worst := 0.0
		var where := Vector3.ZERO
		var way: Array = road.path
		for k in range(1, way.size() - 1):
			turned = turned * 0.965 + (way[k] - way[k - 1]).signed_angle_to(way[k + 1] - way[k], Vector3.UP)
			if absf(turned) > worst:
				worst = absf(turned)
				where = way[k]
		print("road %s%d m, worst turn %d deg at %d, %d" % [line, int(land._path_length(way)), int(rad_to_deg(worst)), where.x, where.z])
	land.map_image().save_png("user://steps_map.png")

## Three Steps, played a little: a swim in the Middle Lake, a truck parked on
## the bridge over it and one in it.
func shot_stepsplay() -> void:
	var land := world.terrain
	var p := world.player
	p.global_position = Vector3(-660, ThreeSteps.MIDDLE_LAKE + 1.0, 60)
	for i in 240:
		await get_tree().physics_frame
	print("swimmer at %.2f (lake %.2f, bed %.2f), swimming %s" % [p.global_position.y, land.water_surface(p.global_position.x, p.global_position.z),
		land.height_at(p.global_position.x, p.global_position.z), p.swimming()])
	for spot in [["bridge", Vector3(-784, 9, -203.7)], ["lake", Vector3(-660, 0, 60)]]:
		var v := Hauler.new()
		v.setup(world.manager, 0, &"pickup")
		v.terrain = land
		world.add_child(v)
		v.global_position = spot[1] + Vector3.UP * (land.lake_level(spot[1].x, spot[1].z) + 1.0)
		world.drive(v)
		for i in 400:
			await get_tree().physics_frame
		print("truck on the %s: at %.2f, engine under water %s" % [spot[0], v.global_position.y, v.flooded()])

## Milliseconds a frame, standing at home and looking round (in a window).
func shot_fps() -> void:
	var town := Vector3(20, 0, 70)
	if args.has("at"):
		town = world.terrain.works_done[String(args["at"])].at + Vector3(4, 0, 14)
	world.player.global_position = world.terrain.place(town, 1.0)
	for i in 200:
		await get_tree().process_frame
	for turn in 4:
		world.player.rotation.y = turn * PI / 2.0
		for i in 40:
			await get_tree().process_frame
		var from := Time.get_ticks_usec()
		for i in 200:
			await get_tree().process_frame
		print("fps: facing %d: %.2f ms a frame" % [turn * 90, float(Time.get_ticks_usec() - from) / 200000.0])

## Snowy trees as they are close to, a little way off and far away, side by
## side against the sky: the three should look like the same trees.
## The groves of the two rare trees, from close to and with the sun behind.
func shot_groves() -> void:
	world.hud.visible = false
	world.player.set_physics_process(false)
	_set_hour(11.0)
	for name: String in ["Old Root Island", "Cinder Ledge"]:
		if not world.terrain.works_done.has(name):
			print("no ", name)
			continue
		var at: Vector3 = world.terrain.works_done[name].at
		world.player.global_position = at + Vector3(0, 3, 0)
		for i in 240:
			await get_tree().physics_frame
		var best: ChoppableTree = null
		for t in world.trees():
			if t.species == ("Spirit Tree" if name == "Old Root Island" else "Emberbark") and t.standing() and (best == null or t.trunk_height > best.trunk_height):
				best = t
		if best == null:
			print("no tree at ", name)
			continue
		var h := best.trunk_height
		var from := best.global_position + Vector3(0.6, 0, 1).normalized() * (h * 1.4 + 4.0)
		from.y = maxf(world.terrain.height_at(from.x, from.z), best.global_position.y - 1.0) + 2.2
		await look(from, best.global_position + Vector3(0, h * 0.5, 0))
		await _frames(20)
		await snap("grove_" + best.species.get_slice(" ", 0).to_lower())

## The hunger warning, and a truck's prompt with its food box.
func shot_hunger() -> void:
	var p := world.player
	var at := world.plot.global_position + Vector3(0, 0, 30)
	at.y = world.terrain.height_at(at.x, at.z)
	var v := Hauler.new()
	v.setup(world.manager, 0, &"pickup")
	world.add_child(v)
	v.global_position = at + Vector3(0, v.spawn_height(), 0)
	p.global_position = at + Vector3(-3.2, 0.3, 0.5)
	var vit = p.kit_of().vitals
	vit.pack = {&"stew": 3}
	vit.fed = 0.0
	vit.starving = 0.45
	for i in 60:
		await get_tree().physics_frame
	p.rotation.y = -PI * 0.5
	p.camera.rotation = Vector3(-0.35, 0, 0)
	for i in 40:
		await get_tree().physics_frame
	print("fleet at prompt: ", p.last_prompt.replace("\n", " | "), " fed ", vit.fed, " starving ", vit.starving)
	await snap("hunger")

func shot_firs() -> void:
	var at := world.player.global_position + Vector3(0, 300, 0)
	world.player.set_physics_process(false)
	_set_hour(11.0)
	var x := 0.0
	for name: StringName in [&"spruce", &"frost"]:
		for level in 3:
			var mi := MeshInstance3D.new()
			var made := ChoppableTree._new_arrays()
			var look := {}
			for k: Dictionary in TreeLooks.KINDS.values():
				if k.crown == name:
					look = k
			var leaf := Color(0.52, 0.60, 0.58) if name == &"spruce" else Color(0.62, 0.86, 1.0)
			var piece := TreeLooks.piece(name)
			ChoppableTree._add_shape(made, piece if level == 0 else TreeLooks.far_of(piece, level), Transform3D(Basis.from_scale(Vector3(1.8, 7, 1.8)), Vector3.ZERO), leaf, Color(0.5, 0.4, 0.3), look, 0.0)
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made)
			mesh.surface_set_material(0, ChoppableTree.merged_material())
			mi.mesh = mesh
			world.add_child(mi)
			mi.global_position = at + Vector3(x, 0, 0)
			x += 4.5
	await look(at + Vector3(11, 5, 17), at + Vector3(11, 3.4, 0))
	await _frames(30)
	await snap("firs")
	await look(at + Vector3(11, 5, -17), at + Vector3(11, 3.4, 0))
	await _frames(30)
	await snap("firs_back")

## Drives a pickup over each broken bridge once it is mended (headless is
## enough), and says whether there was a gap to mend.
func shot_stepscross() -> void:
	var land := world.terrain
	var space := world.get_world_3d().direct_space_state
	var deck := func(p: Vector3) -> float:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p - Vector3(0, 3, 0), Layers.WORLD)
		return float(space.intersect_ray(q).get("position", Vector3(0, -99, 0)).y)
	for name: String in ThreeSteps.BROKEN:
		if args.has("only") and not name.begins_with(String(args["only"])):
			continue
		var g: Dictionary = land.works_done[name]
		var before: float = deck.call(g.at)
		var c: Crossing = null
		for each: Crossing in get_tree().get_nodes_in_group(&"crossings"):
			if each.place == name:
				c = each
		WorldBuilt.add(name, &"lumber_oak", c.need)
		await _frames(5)
		for i in 5:
			await get_tree().physics_frame
		var dir: Vector3 = (g.b - g.a).normalized()
		var from: Vector3 = g.a - dir * 25.0
		var v := Hauler.new()
		v.setup(world.manager, 0, &"pickup")
		v.terrain = land
		world.add_child(v)
		v.global_transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), land.place(from) + Vector3(0, v.spawn_height() + 0.3, 0))
		for i in 60:
			await get_tree().physics_frame
		v.contact_monitor = true
		v.max_contacts_reported = 6
		world.drive(v)
		var goal: Vector3 = g.b + dir * 18.0
		var ticks := 0
		var low := INF
		while ticks < 60 * 40 and (goal - v.global_position).dot(dir) > 0.0:
			var aim := v.to_local(v.global_position + dir * 14.0 + Vector3.UP.cross(dir) * -(v.global_position - g.a).dot(Vector3.UP.cross(dir)))
			var steer := clampf(atan2(-aim.x, -aim.z) * 1.6, -1.0, 1.0)
			for key: Array in [["move_left", steer], ["move_right", -steer]]:
				if key[1] > 0.02:
					Input.action_press(key[0], key[1])
				else:
					Input.action_release(key[0])
			if v.linear_velocity.length() < 9.0:
				Input.action_press("move_forward")
			else:
				Input.action_release("move_forward")
			low = minf(low, v.global_position.y)
			await get_tree().physics_frame
			if args.has("trace") and ticks % 45 == 0:
				var hits: Array = v.get_colliding_bodies().map(func(b: Node) -> String: return str(b.get_path()).right(60)) if v.contact_monitor else []
				print("     stuck %s flooded %s ground %s wheels %s" % [v.trail.stuck, v.trail.flooded, v.trail.ground, v.wheel_bodies.map(func(b: RigidBody3D) -> String:
					return "%.2f over ground, spin %.0f" % [b.global_position.y - land.height_at(b.global_position.x, b.global_position.z), b.angular_velocity.length()])])
				print("   %s v %.1f steer %.2f aim %s %s" % [v.global_position.snapped(Vector3.ONE * 0.1), v.linear_velocity.length(), steer, aim.snapped(Vector3.ONE * 0.1), hits])
			ticks += 1
		for a in ["move_left", "move_right", "move_forward"]:
			Input.action_release(a)
		print("%s: middle before mending %.1f (deck %.1f), after %.1f; truck %s in %.0f s, lowest %.1f" % [name, before, g.a.y, deck.call(g.at),
			"over" if (goal - v.global_position).dot(dir) <= 0.0 else "STUCK at %s" % v.global_position, ticks / 60.0, low])
		world.player.exit_vehicle()
		# Out of the cab, as the door puts him: left in it he jams the next one.
		world.player.global_position = v.global_position + Vector3(0, 1, 6)
		for i in 10:
			await get_tree().physics_frame

## The new places on Three Steps, each from its road: `--only=Eastshore,...`.
func shot_stepsplaces() -> void:
	Settings.set_value(&"moving_sun", true, false)
	_set_hour(float(args.get("hours", "10")))
	var land := world.terrain
	world.player.set_physics_process(false)
	world.player.camera.far = 7000.0
	var only := String(args.get("only", "")).split(",", false)
	for name: String in land.works_done:
		var g: Dictionary = land.works_done[name]
		if (not only.is_empty() and not only.has(name.replace(" ", ""))) or g.kind in ["track", "climb", "link"] or name.ends_with(" West") or name.ends_with(" East"):
			continue
		var at: Vector3 = g.at
		var front := FrontierBuilder.way_in(land, g)
		if g.kind == "abutments":
			at = g.a
			front = (g.a - g.b).normalized().rotated(Vector3.UP, 0.6)
		var reach := minf(float(g.get("outer", g.reach)), 45.0) if g.kind != "abutments" else 6.0
		var from := at + front * (reach + 20.0) + Vector3.UP.cross(front) * 9.0
		from.y = maxf(maxf(land.height_at(from.x, from.z), land.lake_level(from.x, from.z)), at.y - 2.0) + 6.5
		world.player.global_position = from + Vector3.UP * 2.0
		await look(from, at + Vector3(0, 1.5, 0))
		for i in 40:
			await get_tree().process_frame
		if args.has("cost"):
			await _cost(name.replace(" ", ""))
		await snap("p_" + name.replace(" ", "").replace("'", ""))

## Somebody stands at Slide Corner for a while: do rocks come down on it?
func shot_stepsslide() -> void:
	var slide := world.get_node("SlideCorner") as RockSlide
	var mid: Vector3 = slide.path[slide.path.size() / 2]
	world.player.set_physics_process(false)
	world.player.global_position = mid + Vector3(0, 1, 0)
	var fell := {}
	for i in 60 * 60:
		await get_tree().physics_frame
		for entry: Array in slide._rocks:
			var rock := entry[0] as Node3D
			var near := INF
			for p: Vector3 in slide.path:
				near = minf(near, Vector2(p.x - rock.global_position.x, p.z - rock.global_position.z).length())
			fell[rock.get_instance_id()] = minf(fell.get(rock.get_instance_id(), INF), near)
	print("rocks in a minute, and how near the middle of the road each came: ", fell.values().map(func(d: float) -> float: return snappedf(d, 0.1)))

## Over each broken bridge again and again, both ways and at all speeds, once
## it is mended: how often does a wheel catch on the way on or off?
func shot_stepslips() -> void:
	var land := world.terrain
	var name := String(args.get("only", "Top Falls Bridge")).replace("_", " ")
	var g: Dictionary = land.works_done[name]
	for c: Crossing in get_tree().get_nodes_in_group(&"crossings"):
		if c.place == name:
			WorldBuilt.add(name, &"lumber_oak", c.need)
	for i in 10:
		await get_tree().physics_frame
	var caught: Array = []
	var runs := int(args.get("runs", "30"))
	for run in runs:
		var a: Vector3 = g.a if run % 2 == 0 else g.b
		var dir: Vector3 = (g.b - g.a).normalized() * (1.0 if run % 2 == 0 else -1.0)
		var across := Vector3.UP.cross(dir)
		var v := Hauler.new()
		v.setup(world.manager, 0, [&"pickup", &"hauler"][run / 2 % 2])
		v.terrain = land
		world.add_child(v)
		var aside := (float(run % 5) - 2.0) * 0.25
		v.global_transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), land.place(a - dir * 20.0 + across * aside) + Vector3(0, v.spawn_height() + 0.1, 0))
		for i in 40:
			await get_tree().physics_frame
		world.drive(v)
		var top := 5.0 + float(run % 7) * 1.5
		var peak := 0.0
		var worst := 1.0
		var ticks := 0
		while (v.global_position - a).dot(dir) < 7.0 and ticks < 60 * 9:
			var aim := v.to_local(v.global_position + dir * 12.0 + across * (aside - (v.global_position - a).dot(across)))
			var steer := clampf(atan2(-aim.x, -aim.z) * 1.6, -1.0, 1.0)
			for key: Array in [["move_left", steer], ["move_right", -steer], ["move_forward", 1.0 if v.linear_velocity.length() < top else 0.0]]:
				if key[1] > 0.02:
					Input.action_press(key[0], key[1])
				else:
					Input.action_release(key[0])
			await get_tree().physics_frame
			ticks += 1
			var speed := v.linear_velocity.dot(dir)
			peak = maxf(peak, speed)
			if peak > 3.0:
				worst = minf(worst, speed / peak)
		for key in ["move_left", "move_right", "move_forward"]:
			Input.action_release(key)
		if ticks >= 60 * 9 or worst < 0.5:
			caught.append("%d at %.0f m/s, %.0f m on" % [run, top, (v.global_position - a).dot(dir)])
		world.player.exit_vehicle()
		world.player.global_position = v.global_position + across * 5.0 + Vector3.UP
		await get_tree().physics_frame
		v.queue_free()
		for i in 3:
			await get_tree().physics_frame
	print("%s: %d of %d caught %s" % [name, caught.size(), runs, caught])

## Drives `v` along `pts` by the player's own keys. How far it got (0 to 1),
## how long it took, its slowest once under way, and how far it strayed.
func _drive_line(v: Hauler, pts: Array, top: float, seconds: float, ahead: float = 9.0) -> Dictionary:
	var flat: Array = pts.map(func(p: Vector3) -> Vector3: return Vector3(p.x, 0, p.z))
	var along: Array = [0.0]
	for i in range(1, flat.size()):
		along.append(float(along[-1]) + (flat[i] as Vector3).distance_to(flat[i - 1]))
	var span := float(along[-1])
	var ticks := 0
	var still := 0
	var done := 0.0
	var stray := 0.0
	var low := INF
	while ticks < int(seconds * 60.0) and done < span - 1.0 and still < 60 * 8:
		var here := Vector3(v.global_position.x, 0, v.global_position.z)
		var best := INF
		var at := done
		for i in flat.size() - 1:
			if float(along[i + 1]) < done - 2.0 or float(along[i]) > done + 15.0:
				continue
			var q := Geometry3D.get_closest_point_to_segment(here, flat[i], flat[i + 1])
			var d := q.distance_to(here)
			if d < best:
				best = d
				at = float(along[i]) + q.distance_to(flat[i])
		done = maxf(done, at)
		stray = maxf(stray, best)
		var want := minf(span, done + ahead)
		var aim_at: Vector3 = flat[-1]
		for i in flat.size() - 1:
			if float(along[i + 1]) >= want:
				aim_at = (flat[i] as Vector3).lerp(flat[i + 1], inverse_lerp(along[i], maxf(float(along[i + 1]), float(along[i]) + 0.01), want))
				break
		var aim := v.to_local(Vector3(aim_at.x, v.global_position.y, aim_at.z))
		var steer := clampf(atan2(-aim.x, -aim.z) * 1.8, -1.0, 1.0)
		var speed := v.linear_velocity.length()
		var limit := lerpf(top, 4.0, minf(1.0, absf(steer) * 1.4))
		for key: Array in [["move_left", steer], ["move_right", -steer], ["move_forward", 1.0 if speed < limit else 0.0], ["move_back", 1.0 if speed > limit + 3.0 else 0.0]]:
			if key[1] > 0.02:
				Input.action_press(key[0], key[1])
			else:
				Input.action_release(key[0])
		await get_tree().physics_frame
		ticks += 1
		still = still + 1 if speed < 0.4 else 0
		low = minf(low, v.global_position.y)
		if args.has("trace") and ticks % 60 == 0:
			print("     %.0f/%.0f m %s v %.1f off %.1f steer %.2f %s hits %s" % [done, span, v.global_position.snapped(Vector3.ONE * 0.1), speed, best, steer, v.trail.line(), v.get_colliding_bodies()])
			if v.towing != null:
				var t := v.towing
				print("        trailer %s tilt %.2f turned %.0f deg v %.1f, tongue to hitch %.2f, stand %s hits %s" % [t.global_position.snapped(Vector3.ONE * 0.1), t.global_transform.basis.y.y,
					rad_to_deg(t.global_rotation.y - v.global_rotation.y), t.linear_velocity.length(), t.tongue_point().distance_to(v.hitch_point()), t.get("_stand"), t.get_colliding_bodies()])
	for key in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(key)
	return {"share": done / span, "through": done >= span - 1.0, "time": ticks / 60.0, "stray": stray, "at": v.global_position, "why": v.trail.line(), "low": low}

func _heading(d: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(-d.x, -d.z))

## A truck set down on `pts`, `trailers` hitched on behind, the player driving.
func _rig(id: StringName, trailers: Array, at: Vector3, dir: Vector3) -> Array:
	var all: Array = []
	var ahead: Hauler = null
	var spot := at
	for each: StringName in [id] + trailers:
		var v := Hauler.new()
		v.setup(world.manager, 0, each)
		v.terrain = world.terrain
		world.add_child(v)
		if ahead != null:
			spot = ahead.hitch_point() - _heading(dir) * v.tongue_offset
		v.global_transform = Transform3D(_heading(dir), Vector3(spot.x, world.terrain.surface_at(spot.x, spot.z) + v.spawn_height() + 0.15, spot.z))
		for i in 50:
			await get_tree().physics_frame
		if ahead != null:
			var why := ahead.hitch(v)
			if why != "":
				print("   NOT HITCHED %s to %s: %s" % [each, ahead.vehicle_id, why])
			for i in 20:
				await get_tree().physics_frame
		all.append(v)
		ahead = v
	for v: Hauler in all:
		v.contact_monitor = args.has("trace")
		v.max_contacts_reported = 6
	world.player.set_physics_process(true)
	world.drive(all[0])
	return all

func _put_away(all: Array) -> void:
	world.player.exit_vehicle()
	world.player.set_physics_process(false)
	world.player.velocity = Vector3.ZERO
	# Well out of the way, and not dropped from a height: he would go limp and
	# lie under the next truck.
	world.player.global_position = (all[0] as Hauler).global_position + Vector3(0, 60, 0)
	for v: Hauler in all:
		v.unhitch()
	await get_tree().physics_frame
	for v: Hauler in all:
		v.queue_free()
	for i in 10:
		await get_tree().physics_frame

const RIGS := [[&"pickup", [&"trailer"]], [&"hauler", [&"trailer", &"trailer"]], [&"log_truck", [&"log_trailer"]], [&"hauler", [&"low_loader"]]]

## Trucks with trailers over the mended bridges, both ways, lane to lane.
func shot_stepstow() -> void:
	var land := world.terrain
	var lanes := {"Mill Isle Bridge": ["Mill Isle Lane West", "Mill Isle Lane East"], "Top Falls Bridge": ["Top Falls Lane West", "Top Falls Lane East"], "Heron Causeway": ["Heron Lane North", "Heron Lane South"]}
	for name: String in ThreeSteps.BROKEN:
		if not name.begins_with(String(args.get("only", "")).replace("_", " ")):
			continue
		var g: Dictionary = land.works_done[name]
		WorldBuilt.add(name, &"lumber_oak", 999.0)
		await _frames(5)
		var line: Array = (land.works_done[lanes[name][0]].path as Array).slice(-7)
		line = line.slice(0, -1) + [g.a, g.b]
		var far: Array = (land.works_done[lanes[name][1]].path as Array).slice(-7, -1)
		far.reverse()
		line += far
		for k in RIGS.size():
			if args.has("rig") and int(args["rig"]) != k:
				continue
			for back in [false, true]:
				var pts := line.duplicate()
				if back:
					pts.reverse()
				var dir: Vector3 = ((pts[1] - pts[0]) * Vector3(1, 0, 1)).normalized()
				var rig: Array = await _rig(RIGS[k][0], RIGS[k][1], pts[0] + dir * 2.0, dir)
				var r: Dictionary = await _drive_line(rig[0], pts, 9.0, 70.0)
				var last := rig[-1] as Hauler
				print("%s %s %s+%s: %s %.0f%% in %.0f s, stray %.1f; last trailer up %.2f, still hitched %s, %.1f m off the line" % [name, "back" if back else "out", RIGS[k][0], RIGS[k][1], "OVER" if r.through else "STOPPED at %s %s" % [r.at, r.why],
					r.share * 100.0, r.time, r.stray, last.global_transform.basis.y.y, last.towed_by != null, land._distance_to_path(last.global_position, pts).x])
				await _put_away(rig)

## Into every grove by its own road, as it is found and with its crossing done.
func shot_stepsgroves() -> void:
	var land := world.terrain
	for name: String in ThreeSteps.GROVES:
		if not name.begins_with(String(args.get("only", "")).replace("_", " ")):
			continue
		var w: Dictionary = land.works_done[name]
		var front := FrontierBuilder.way_in(land, w)
		var best := {}
		var near := INF
		for road: Dictionary in land.road_paths:
			var end: Vector3 = road.path[-1]
			var d := Vector2(end.x - w.road_end.x, end.z - w.road_end.z).length() if w.has("road_end") else INF
			if d < near:
				near = d
				best = road
		var pts: Array = (best.path as Array).duplicate()
		var span := land._path_length(pts) if land.has_method(&"_path_length") else 0.0
		var place := world.get_node(NodePath(name.replace(" ", ""))) as FrontierPlace
		if w.has("outer"):
			pts.append(w.at + front * (float(w.outer) + 6.0))
			if place.look == FrontierPlace.Look.ROOTS:
				for p in place.root_line():
					pts.append(place.to_global(p))
			pts.append(w.at + front * (float(w.inner) - 12.0))
		else:
			pts.append(w.at + front * 6.0)
		while pts.size() > 12:
			pts.pop_front()
			if land._distance_to_path(w.at, pts).x > 400.0:
				break
			var left := 0.0
			for i in pts.size() - 1:
				left += (pts[i] as Vector3).distance_to(pts[i + 1])
			if left < 190.0:
				break
		# Not from the middle of a bridge: the truck is set down on the ground.
		while pts.size() > 4 and (land.water_depth(pts[0].x, pts[0].z) > 0.0 or land.height_at(pts[0].x, pts[0].z) < pts[0].y - 0.8):
			pts.pop_front()
		print("%s: road end %.1f m from its mark, line of %d points, kind %s" % [name, near, pts.size(), w.kind])
		for mended in [false, true]:
			if mended:
				var had := false
				for c: Crossing in get_tree().get_nodes_in_group(&"crossings"):
					if Vector2(c.global_position.x - w.at.x, c.global_position.z - w.at.z).length() < float(w.get("outer", 30.0)) + 80.0 and not ThreeSteps.BROKEN.has(c.place):
						WorldBuilt.add(c.place, &"lumber_oak" if c.worth.has("lumber") else &"wood_oak", 999.0)
						had = true
				if not had:
					continue
				for i in 60 * 8:
					await get_tree().physics_frame
			for k: Array in [[&"pickup", []], [&"hauler", []], [&"pickup", [&"trailer"]]]:
				if args.has("rig") and int(args["rig"]) != k[1].size():
					continue
				for back in ([false, true] if mended or not w.has("outer") or w.kind == "wall" or place.look == FrontierPlace.Look.ROOTS else [false]):
					var way := pts.duplicate()
					if back:
						way.reverse()
					var dir: Vector3 = ((way[1] - way[0]) * Vector3(1, 0, 1)).normalized()
					var rig: Array = await _rig(k[0], k[1], way[0] + dir * 1.0, dir)
					var r: Dictionary = await _drive_line(rig[0], way, 5.0 if place.look == FrontierPlace.Look.ROOTS else 8.0, 80.0, 5.5 if place.look == FrontierPlace.Look.ROOTS else 9.0)
					print("  %s %s %s+%s: %s %.0f%% in %.0f s, stray %.1f, lowest %.1f (heart %.1f)" % ["done" if mended else "as found", "out" if back else "in", k[0], k[1], "THROUGH" if r.through else "STOPPED at %s %s" % [r.at, r.why], r.share * 100.0, r.time, r.stray, r.low, w.at.y])
					await _put_away(rig)

## Down in the towns at head height: `--only=Eastshore,...`.
func shot_townwalk() -> void:
	Settings.set_value(&"moving_sun", true, false)
	_set_hour(float(args.get("hours", "10")))
	world.player.set_physics_process(false)
	for name: String in String(args.get("only", "Armsmeet,Northhead,Eastshore,Westfarm,Southbank")).split(",", false):
		var town := world.get_node(NodePath(name)) as Settlement
		var from := town.to_global(Vector3(3.5, 0, 25))
		from.y = world.terrain.height_at(from.x, from.z) + 1.7
		world.player.global_position = from + Vector3.UP * 2.0
		await look(from, town.to_global(Vector3(-9, 2.2, 0)))
		for i in 40:
			await get_tree().process_frame
		await snap("w_" + name)

## What solid parts of a place are near a spot: `--only=BogrootIsland --x= --z=`.
func shot_solids() -> void:
	var place := world.get_node(NodePath(String(args["only"]))) as Node3D
	var p := Vector3(float(args["x"]), 0, float(args["z"]))
	p.y = world.terrain.height_at(p.x, p.z)
	print("place at ", place.global_position, " spot local ", place.to_local(p), " ground ", p.y)
	for cs: CollisionShape3D in place.find_children("*", "CollisionShape3D", true, false):
		var at := cs.global_position
		if cs.shape is ConcavePolygonShape3D:
			for v in (cs.shape as ConcavePolygonShape3D).get_faces():
				var w := cs.global_transform * v
				if Vector2(w.x - p.x, w.z - p.z).length() < 4.0:
					print("  face corner of ", cs.name, " ", w.snapped(Vector3.ONE * 0.01), " over ground %.2f" % (w.y - world.terrain.height_at(w.x, w.z)))
		elif Vector2(at.x - p.x, at.z - p.z).length() < 8.0:
			print("  ", cs.name, " ", cs.shape.get("size"), " at ", at, " local ", place.to_local(at))

## Commissions on this map: many of each kind made up and looked over, then one
## of each taken and done the way a player would leave it. `--snap=1` pictures.
func shot_jobs() -> void:
	var c: Commissions = world.commissions
	world.playing = true
	for i in 60:
		await get_tree().physics_frame
	c.set_process(false)
	JobBook.offers.clear()
	var each := int(args.get("each", "12"))
	var picked := {}
	for kind: String in ["clear", "build", "fell", "supply"]:
		var made := 0
		var pays: Array = []
		var slowest := 0
		var where := {}
		for i in each:
			var t := Time.get_ticks_msec()
			var j := c.make(kind, i % 4)
			slowest = maxi(slowest, Time.get_ticks_msec() - t)
			if j.is_empty():
				continue
			made += 1
			pays.append(int(j.pay))
			where[j.to_name] = true
			if not picked.has(kind) or (kind == "build" and picked[kind].what == "" and j.what != ""):
				picked[kind] = j
			if i < 2:
				print("   %s | %s | $%d" % [j.title, j.text, int(j.pay)])
		pays.sort()
		print("JOBS %s: %d of %d made, pay %s to %s, %d places, slowest %d ms" % [kind, made, each, pays[0] if made > 0 else "-", pays[-1] if made > 0 else "-", where.size(), slowest])
	var space := world.get_world_3d().direct_space_state
	c.set_process(true)
	JobBook.day = Economy.day
	for kind: String in picked:
		var j: Dictionary = picked[kind]
		JobBook.offers = [j]
		print("TAKE ", c.take(int(j.id)))
		var to := JobBook.point(j.to)
		var site_at := to if (j.from as Array).is_empty() else JobBook.point(j.from)
		world.player.global_position = to + Vector3(9, 3, 9)
		world.player.set_physics_process(false)
		for i in 60 * 6:
			await get_tree().physics_frame
		await _job_snap(j, "%s-before" % kind)
		var money := Economy.money
		match kind:
			"clear":
				print("   in the way: %d of %d" % [c._debris(j).size(), int(j.need)])
				var n := 0
				for p in c._debris(j):
					p.teleport(Transform3D(Basis(), world.terrain.place(to + Basis(Vector3.UP, float(j.yaw)) * Vector3(11.0 + float(n % 3) * 1.5, 0, -6.0 + 2.0 * float(n))) + Vector3.UP))
					n += 1
			"build":
				for i in 40:
					if not JobBook.taken.has(j):
						break
					var pile := to + Basis(Vector3.UP, float(j.yaw)) * Vector3(0, 0, 8.0) if j.what != "" else to
					world.manager.spawn(&"lumber_oak", Transform3D(Basis(), world.terrain.place(pile) + Vector3(0, 0.8, 0)), 0, Vector3.ZERO, Solid.box(Vector3(0.6, 0.3, 2.4)), true)
					for k in 60:
						await get_tree().physics_frame
					if i == 2:
						await _job_snap(j, "%s-during" % kind)
			"fell":
				for i in 30:
					if not JobBook.taken.has(j):
						break
					world.manager.spawn(StringName(j.item), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), to + Vector3(0, 0.8, 0)), 0, Vector3.ZERO, Solid.cylinder(0.25, 0.22, 2.4), true)
					for k in 60:
						await get_tree().physics_frame
			"supply":
				print("   crates waiting: %d of %d, %.0f m apart" % [c._crates().size(), int(j.need), site_at.distance_to(to)])
				for crate in c._crates():
					crate.teleport(Transform3D(Basis(), to + Vector3(0, 0.8, 0)))
					for k in 60:
						await get_tree().physics_frame
		for i in 60 * 3:
			await get_tree().physics_frame
		print("DONE %s: %s, paid %d of %d, rep %d, left standing %d" % [kind, not JobBook.taken.has(j), Economy.money - money, int(j.pay), JobBook.rep, JobBook.left.size()])
		await _job_snap(j, "%s-after" % kind)
	print("JOBS END board %s offers %d" % [JobBook.board, JobBook.offers.size()])
	if args.has("snap"):
		for i in 60 * 5:
			await get_tree().physics_frame
		var b := JobBook.point(JobBook.board)
		var out := Vector3(sin(float(JobBook.board[3])), 0, cos(float(JobBook.board[3])))
		world.player.global_position = b + out * 12.0 + Vector3.UP * 3.0
		await look(b + out * 5.0 + Vector3(1.5, 1.9, 0), b + Vector3(0, 1.4, 0))
		await snap("job_board")
		world.hud.visible = true
		if not JobBook.offers.is_empty():
			c.take(int(JobBook.offers[0].id))
		world.hud.open_journal("Jobs")
		for i in 40:
			await get_tree().process_frame
		await snap("job_journal")

func _job_snap(j: Dictionary, name: String) -> void:
	if not args.has("snap"):
		return
	var to := JobBook.point(j.to)
	var out := Vector3(sin(float(j.yaw)), 0, cos(float(j.yaw)))
	var from := to + out * 15.0 + Vector3.UP.cross(out) * 6.0
	from.y = world.terrain.height_at(from.x, from.z) + 4.2
	world.player.global_position = from + Vector3.UP * 3.0
	await look(from, to + Vector3(0, 0.8, 0))
	for i in 30:
		await get_tree().process_frame
	await snap("job_" + name)

## Jobs taken from home, saved half done and loaded again.
func shot_jobsave() -> void:
	var c: Commissions = world.commissions
	world.playing = true
	for i in 60:
		await get_tree().physics_frame
	var road := {}
	var run := {}
	for i in 60:
		road = c.make("clear", 0) if road.is_empty() else road
		run = c.make("supply", 0) if run.is_empty() else run
	JobBook.day = Economy.day
	JobBook.offers = [road, run]
	c.take(int(road.id))
	c.take(int(run.id))
	for i in 60 * 12:
		await get_tree().physics_frame
	var id := int(road.id)
	print("FAR from home (%.0f m): %d of %d in the way, have %d, crates %d of %d" % [world.player.global_position.distance_to(JobBook.point(road.to)),
		c._debris(road).size(), int(road.need), int(road.have), c._crates().size(), int(run.need)])
	for p in c._debris(road).slice(0, 4):
		p.teleport(Transform3D(Basis(), JobBook.point(road.to) + Basis(Vector3.UP, float(road.yaw)) * Vector3(12, 2, 0)))
	for i in 60 * 2:
		await get_tree().physics_frame
	print("MOVED four: have %d" % int(road.have))
	var path := "user://jobsave_test.json"
	var money := Economy.money
	SaveSystem.save_game(world.plot, world.player, path, world.manager)
	SaveSystem.load_game(world.plot, world.player, path, world.manager)
	for i in 60 * 8:
		await get_tree().physics_frame
	var back := JobBook.find(JobBook.taken, id)
	print("LOADED: jobs on %d, have %s, in the way %d, crates %d, money moved %d" % [JobBook.taken.size(), back.get("have"),
		c._debris(back).size() if not back.is_empty() else -1, c._crates().size(), Economy.money - money])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
## What a stuck hauler touches on the root path: `--at` along the root line.
func shot_rootstick() -> void:
	var place := world.get_node(^"BogrootIsland") as FrontierPlace
	var line: Array = place.root_line().map(func(p: Vector3) -> Vector3: return place.to_global(p))
	for i in line.size():
		print("%d  %s  land %.2f" % [i, line[i], world.terrain.height_at(line[i].x, line[i].z)])
	var space := world.get_world_3d().direct_space_state
	for i in line.size() - 1:
		var a: Vector3 = line[i]
		var b: Vector3 = line[i + 1]
		var across := (b - a).cross(Vector3.UP).normalized()
		var row := ""
		for k in 9:
			var p := a + across * (float(k) - 4.0) * 0.7
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 6.0, p + Vector3.DOWN * 6.0, Layers.WORLD | Layers.TREE | Layers.LOOSE))
			row += " %5.2f" % (hit.position.y if not hit.is_empty() else -9.0)
		print("ROW %d%s" % [i, row])

## Ground heights and what stands along a line: `--line=x,z,x,z`.
func shot_along() -> void:
	var n: Array = Array(String(args["line"]).split(",")).map(func(s: String) -> float: return float(s))
	var space := world.get_world_3d().direct_space_state
	for i in 60:
		await get_tree().physics_frame
	for k in 41:
		var p := Vector3(lerpf(n[0], n[2], k / 40.0), 0, lerpf(n[1], n[3], k / 40.0))
		var y := world.terrain.height_at(p.x, p.z)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 30.0, p.z), Vector3(p.x, y - 2.0, p.z), Layers.WORLD | Layers.TREE | Layers.LOOSE))
		print("ALONG %.0f,%.0f land %.1f top %.1f %s" % [p.x, p.z, y, hit.position.y if not hit.is_empty() else NAN, String(hit.collider.get_path()).right(50) if not hit.is_empty() else ""])

## How steep each road is at its worst, over any 15 metres of it.
func shot_grades() -> void:
	var land := world.terrain
	for road: Dictionary in land.road_paths:
		var span := land._path_length(road.path)
		var worst := 0.0
		var where := Vector3.ZERO
		var steep := 0
		for k in range(0, maxi(1, int(span) - 15), 5):
			var a := land._point_along(road.path, k)
			var b := land._point_along(road.path, k + 15.0)
			# The ground's own height, leaving out what a bridge carries it over.
			if land.bridges.any(func(d: Dictionary) -> bool: return land._distance_to_path(a, [d.a, d.b]).x < 20.0):
				continue
			var g := absf(land.height_at(b.x, b.z) - land.height_at(a.x, a.z)) / 15.0
			steep += int(g > 0.25) * 5
			if g > worst:
				worst = g
				where = a
		print("GRADE %4d m from %d,%d: worst %d%% at %d,%d; %d m over 25%%" % [span, road.path[0].x, road.path[0].z, worst * 100.0, where.x, where.z, steep])

## Round every frozen track: whether anywhere beside it grips better, and
## whether a truck that slid off gets back. Then the wood yard by home: a truck
## in off the road, and a log sold.
func shot_icefield() -> void:
	var land := world.terrain
	# `--field=N` tries another width of ice (its grip, not its looks).
	if args.has("field"):
		land.ice_field = float(args["field"])
		for road in land.road_paths:
			road.erase("field")
	var reach := float(args.get("reach", str(land.ice_field - 2.0)))
	for t in world.races.tracks:
		if land.ice_road_gap(t.point_at(0.0).x, t.point_at(0.0).z) > 5.0:
			continue
		var n := {"all": 0, "firm": 0, "lane": 0, "not ice": 0, "wet": 0}
		var slopes: Array = []
		var firm_at: Array = []
		for d in range(0, int(t._length), 8):
			var p := t.point_at(d)
			var side := t.dir_at(d).cross(Vector3.UP)
			for off in range(-int(reach), int(reach) + 1, 4):
				var q := p + side * off
				n.all += 1
				if land.water_depth(q.x, q.z) > 0.0:
					n.wet += 1
				elif not land.is_sheer_ice(q.x, q.z):
					n["lane" if land.is_road(q.x, q.z) else "firm"] += 1
					if not land.is_road(q.x, q.z):
						firm_at.append(q.round())
				elif land.biome_at(q.x, q.z) != Terrain.Biome.ICE:
					n["not ice"] += 1
				slopes.append(1.0 - land.normal_at(q.x, q.z).y if land.has_method(&"normal_at") else absf(land.height_at(q.x + 3.0, q.z) - land.height_at(q.x - 3.0, q.z)) / 6.0)
		slopes.sort()
		print("ICEFIELD %s %s, slope middle %.2f, worst twentieth %.2f; firm at %s" % [t.place_name, n, slopes[slopes.size() / 2], slopes[slopes.size() * 19 / 20], firm_at.slice(0, 5)])
		for k in 8:
			var d := t._length * k / 8.0
			for off: float in [-minf(reach, 70.0), minf(reach, 70.0)]:
				var on := t.point_at(d)
				var from := on + t.dir_at(d).cross(Vector3.UP) * off
				if land.water_depth(from.x, from.z) > 0.0:
					continue
				from.y = land.height_at(from.x, from.z)
				var way := [from, from.lerp(on, 0.5), on]
				way[1].y = land.height_at(way[1].x, way[1].z)
				var rig: Array = await _rig(&"pickup", [], from, ((on - from) * Vector3(1, 0, 1)).normalized())
				var r: Dictionary = await _drive_line(rig[0], way, 6.0, 40.0, 25.0)
				print("  back from %.0f m at %s: %s in %.0f s, grip %.2f" % [off, from.round(), "THROUGH" if r.through else "STOPPED at %s %s" % [r.at, r.why], r.time, rig[0].trail.grip if rig[0].get("trail") != null else NAN])
				await _put_away(rig)
	if world.country == null or not world.country.SITES.has("yard"):
		return
	var yard := world.depot
	var heights: Array = [-9.0, 0.0, 9.0].map(func(x: float) -> float:
		var c := yard.to_global(Vector3(x, 0, x))
		return snappedf(land.height_at(c.x, c.z) - yard.global_position.y, 0.01))
	print("YARD at %s, ground %s, %.0f m from the plot, %.0f m from a road" % [yard.global_position.round(), heights, yard.global_position.distance_to(world.plot.global_position), land.road_gap(yard.global_position)])
	var way_in := [Vector3(6, 0, 86), Vector3(10, 0, 110), yard.to_global(Vector3(0, 0, 16)), yard.to_global(Vector3(0, 0, 1))]
	for p in 4:
		way_in[p].y = land.height_at(way_in[p].x, way_in[p].z)
	for pulls: Array in [[], [&"trailer"]]:
		var rig: Array = await _rig(&"pickup", pulls, way_in[0], ((way_in[1] - way_in[0]) * Vector3(1, 0, 1)).normalized())
		var r: Dictionary = await _drive_line(rig[0], way_in, 5.0, 60.0, 8.0)
		print("  yard with %s: %s in %.0f s" % [pulls, "THROUGH" if r.through else "STOPPED at %s %s" % [r.at, r.why], r.time])
		await _put_away(rig)
	for id: StringName in [&"wood_pine", &"lumber_pine", &"ore_iron"]:
		var had := Economy.money
		var shape := Solid.cylinder(0.24, 0.22, 3.4) if id == &"wood_pine" else Solid.chunk(0.3)
		world.manager.spawn(id, Transform3D(LooseItem.lying_basis(0.4), yard.to_global(Vector3(0, 1.0, 1))), 0, Vector3.ZERO, shape, true)
		for i in 60:
			await get_tree().physics_frame
		print("  selling %s: %s, money %+d" % [id, yard.sell_all(), Economy.money - had])
	print("  on the map: ", world.points_of_interest().filter(func(p: Dictionary) -> bool: return p.kind == "trade").map(func(p: Dictionary) -> String: return p.name))

## A base: a garage with a truck in it, a bunkhouse and its hands, a watchdog.
func shot_base() -> void:
	var o := world.plot.global_position
	var g := world.plot.place(GameData.building(&"garage"), Vector2i(-36, -30), Vector3i.ZERO, false)
	var b := world.plot.place(GameData.building(&"bunkhouse"), Vector2i(6, -30), Vector3i.ZERO, false)
	var k := world.plot.place(GameData.building(&"kennel"), Vector2i(-6, -26), Vector3i.ZERO, false)
	var s := world.plot.place(GameData.building(&"storage"), Vector2i(22, 6), Vector3i.ZERO, false)
	print("LAND base ", g != null, b != null, k != null, s != null)
	var truck := Hauler.new()
	truck.setup(world.manager, 0, &"pickup")
	truck.terrain = world.terrain
	truck.position = g.global_position + Vector3(0, truck.spawn_height() + 0.1, 0)
	world.add_child(truck)
	for i in 6:
		world.manager.spawn(&"wood_pine", Transform3D(LooseItem.lying_basis(float(i)), o + Vector3(-1.5 + 0.9 * float(i), 0.3, 3.0 + 0.4 * float(i % 3))), 0, Vector3.ZERO, Solid.cylinder(0.09, 0.08, 1.2), true)
	world.player.global_position = o + Vector3(0, 1, 60)
	# The hands at work: caught carrying, from the yard's side.
	for i in 900:
		await get_tree().physics_frame
		if i > 60 and (b as Bunkhouse)._hands.any(func(h: Dictionary) -> bool: return h.get("load", false)):
			break
	for i in 25:
		await get_tree().physics_frame
	await look(o + Vector3(-3.5, 2.6, 10.5), o + Vector3(2.0, 0.6, 1.0))
	await snap("hands")
	var front := func(n: Node3D, side: float, up: float, far: float) -> Vector3: return n.to_global(Vector3(side, up, -far))
	await look(front.call(g, 5.0, 3.2, 12.0), g.global_position + Vector3(0, 1.8, 0))
	await snap("garage")
	await look(front.call(b, -4.0, 2.6, 8.5), b.global_position + Vector3(0, 1.3, 0))
	await snap("bunkhouse")
	await look(front.call(k, 1.4, 1.2, 2.9), k.global_position + Vector3(0, 0.6, 0))
	await snap("kennel")
	await look(o + Vector3(-9, 7, 14), o + Vector3(0, 0, -3))
	await snap("yard")

## The starter truck, the pump by the yard gate, and the money pages.
func shot_economy() -> void:
	args["hud"] = "1"
	print("saved game: loaded=%s money=%d old_money=%s old_prices=%s pads=%d offers=%d" % [world.loaded_game, Economy.money, Economy.old_money,
		SaveSystem.from_old_prices, world.plot.pads().size(), world.quests.offers.size()])
	var p := world.player
	for pad in world.plot.pads():
		if pad.has_vehicle():
			var t := pad.vehicle as Hauler
			print("saved truck: %s fuel %.2f bill %d at %s, plot %s" % [t.vehicle_id, t.upkeep.fuel, t.upkeep.bill(), t.global_position, world.plot.global_position])
			await look(t.global_position + Vector3(6, 3.5, 7), t.global_position)
			await snap("starter")
			break
	var pump := world.depot.get_node("Pump") as Node3D
	var out := (pump.global_position - world.depot.global_position) * Vector3(1, 0, 1)
	p.global_position = pump.global_position + out.normalized() * 3.0 + Vector3.UP
	await look(pump.global_position + out.normalized() * 7.0 + Vector3.UP * 2.6, pump.global_position + Vector3.UP)
	await snap("pump")
	for i in mini(2, world.quests.offers.size()):
		world.quests.take(int(world.quests.offers[0].id), p.known_as())
	world.hud.open_journal("Orders")
	await _frames(20)
	await snap("orders")
	world.hud.open_journal("Market")
	await _frames(20)
	await snap("market")
