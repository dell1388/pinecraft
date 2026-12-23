extends Node

## Drives a real truck round every real race track by itself, with the keys'
## own inputs, and says whether it got round and how long it took:
##   godot --headless --path . --fixed-fps 60 scenes/race_probe.tscn -- [vehicle]

func _ready() -> void:
	# RACE_MAP=steps for another map's tracks.
	if OS.has_environment("RACE_MAP"):
		WorldMap.forced = WorldMap.valid(OS.get_environment("RACE_MAP"))
	var world: World = load("res://scenes/world.tscn").instantiate()
	world.autosave = false
	add_child(world)
	while world.player == null or world.races == null:
		await get_tree().process_frame
	for i in 30:
		await get_tree().physics_frame
	var args := OS.get_cmdline_user_args()
	var kind := StringName(args[0]) if not args.is_empty() else &"pickup"
	var bad := 0
	if OS.has_environment("RACE_ICE"):
		TruckTrail.ICE_ROAD_GRIP = float(OS.get_environment("RACE_ICE"))
	for t in world.races.tracks:
		if OS.has_environment("RACE_ONLY") and not t.place_name.contains(OS.get_environment("RACE_ONLY")):
			continue
		var v := Hauler.new()
		v.setup(world.manager, 0, kind)
		v.terrain = world.terrain
		world.add_child(v)
		if OS.has_environment("RACE_CHAINS"):
			v.set_parts({&"snow_chains": 2})
		world.hauler = v
		var steep := []
		for k in range(0, int(t._length) - 10, 10):
			steep.append(roundi((t.point_at(k + 10.0).y - t.point_at(k).y) * 10.0))
		print("  %s, percent slope every 10 m: %s" % [t.place_name, steep])
		var d := RaceTrack.LINE_AT - 7.0
		var dir := t.dir_at(d)
		v.global_transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), t.point_at(d) + Vector3(0, v.spawn_height(), 0))
		for i in 60:
			await get_tree().physics_frame
		world.drive(v)
		var waited := 0
		while t.racers.is_empty() and waited < 60 * 10:
			await get_tree().physics_frame
			waited += 1
			if waited % 60 == 0 and OS.has_environment("RACE_TRACE"):
				print("    %s speed %.2f in grid %s at %s driver %s listed %s count %.1f" % [t.place_name, v.linear_velocity.length(), t.in_grid(v.global_position), t.to_local(v.global_position), v.driver != null, world.vehicles().has(v), t.count_left])
		var started := not t.racers.is_empty()
		var key := t.key_for(v)
		var ticks := 0
		var gate := 0
		var slide := 0.0
		var sideways := 0
		var widest := 0.0
		while started and not t.racers.is_empty() and ticks < 60 * 150:
			# Aim up the road, slower into bends.
			var best := INF
			var p := v.global_position
			for k in range(-10, 30):
				var q := t.point_at(d + k)
				var far := Vector2(q.x - p.x, q.z - p.z).length()
				if far < best:
					best = far
					gate = k
			d += gate
			var speed := v.linear_velocity.length()
			widest = maxf(widest, best)
			if speed > 4.0:
				var drift := v.linear_velocity.signed_angle_to(-v.global_transform.basis.z, Vector3.UP)
				slide = maxf(slide, absf(drift))
				sideways += 1 if absf(drift) > deg_to_rad(8.0) else 0
			var aim := v.to_local(t.point_at(d + 8.0 + speed * 0.5))
			var bend := absf(t.dir_at(d + 4.0).angle_to(t.dir_at(d + 14.0 + speed)))
			var want := lerpf(24.0, 8.0, clampf(bend / 0.9, 0.0, 1.0))
			var steer := clampf(atan2(-aim.x, -aim.z) * 1.8, -1.0, 1.0)
			_press("move_left", maxf(0.0, steer))
			_press("move_right", maxf(0.0, -steer))
			_press("move_forward", 1.0 if speed < want else 0.0)
			_press("jump", 1.0 if speed > want + 3.0 else 0.0)
			if ticks % 300 == 0 and OS.has_environment("RACE_TRACE"):
				print("    %.0f m along, %.1f m/s, checkpoint %d, %.1f m off the middle" % [d, speed, t.racers[0].gate, best])
			if speed < 1.5 and ticks % 300 == 0 and ticks > 200 and OS.has_environment("RACE_TRACE"):
				var hits := []
				for b in [v] + v.wheel_bodies:
					var q := PhysicsShapeQueryParameters3D.new()
					for cs in b.get_children():
						if cs is CollisionShape3D and cs.shape != null and not cs.disabled:
							q.shape = cs.shape
							q.transform = cs.global_transform
							q.collision_mask = b.collision_mask
							q.exclude = [v.get_rid()] + v.wheel_bodies.map(func(w: Node) -> RID: return w.get_rid())
							for h in v.get_world_3d().direct_space_state.intersect_shape(q, 4):
								hits.append("%s:%s" % [b.name, h.collider.get_path()])
				print("      grip %.2f speed %.2f heat %.2f boiled %s flooded %s road %s throttle %.1f brake %s frozen %s up %.2f grounded %s driver %s touching %s" % [v.trail.grip, v.trail.speed,
					v.trail.heat, v.trail.boiled, v.trail.flooded, v.on_road(), v.input_throttle, v.input_brake, v.freeze, v.global_transform.basis.y.y, v._grounded, v.driver != null, hits])
			await get_tree().physics_frame
			ticks += 1
		var time := RaceBook.best(key, Net.player_name)
		var ok := is_finite(time)
		bad += 0 if ok else 1
		print("  [%s] %s: %.0f m, %d checkpoints, started %s, %s; ended %.0f m along%s" % ["ok  " if ok else "FAIL", t.place_name, t._length,
			t.gates.size(), started, RaceBook.clock(time), d, "" if ok else " at %s" % v.global_position])
		print("      slid %.0f degrees at most, sideways for %.1f s, %.1f m off the middle at most" % [rad_to_deg(slide), sideways / 60.0, widest])
		for a in ["move_left", "move_right", "move_forward", "jump"]:
			Input.action_release(a)
		# Out the way a player gets out.
		world._toggle_vehicle(world.player)
		await get_tree().physics_frame
		world.hauler = null
		v.queue_free()
		await get_tree().physics_frame
	print("RACEPROBE %s" % ("PASS" if bad == 0 else "FAIL (%d)" % bad))
	get_tree().quit(1 if bad > 0 else 0)

func _press(action: String, strength: float) -> void:
	if strength > 0.02:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)
