extends Node

## Every world event in the real, assembled world: does it find a place, stand
## up, tell a guest, survive a save, and give back all it took?
##   godot --headless --path . --fixed-fps 60 scenes/event_probe.tscn -- --map=isles
## --only=<id,id> for some of them. --shots=<folder>, in a window, takes a
## picture of each instead.

## Not on every map: no race tracks on the Ostars, no volcanic country on the Isles.
const MAY_LACK := {"ostars": ["race_day", "bridge_collapse"], "steps": [], "isles": ["ash_fall"]}

var world: World
var ev: WorldEvents
var failures: int = 0
var args := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := String(a).trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var map := String(args.get("map", "isles"))
	WorldMap.forced = WorldMap.valid(map)
	world = load("res://scenes/world.tscn").instantiate()
	world.show_menu = false
	world.autosave = false
	add_child(world)
	await frames(20)
	ev = world.events
	ev.rng.seed = int(args.get("seed", "5"))
	# No railway in the game yet: as if there were.
	EventEffects.trains_running = true
	var only: PackedStringArray = String(args.get("only", "")).split(",", false)
	var ran := 0
	for r: Dictionary in WorldEvents.table():
		if not only.is_empty() and not only.has(r.id):
			continue
		if args.has("shots"):
			await _shoot(r)
		else:
			await _try(r, (MAY_LACK.get(map, []) as Array).has(r.id))
		ran += 1
	if not args.has("shots") and only.is_empty():
		await _play()
	print("EVENTPROBE %s: %d events, %s" % [map, ran, "PASS" if failures == 0 else "FAIL (%d)" % failures])
	get_tree().quit(1 if failures > 0 else 0)

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func check(ok: bool, what: String) -> bool:
	if not ok:
		failures += 1
		print("  [FAIL] ", what)
	return ok

func _count() -> Array:
	return [world.tree_fields.size(), world.rock_fields.size(), world.terrain._blocked.size(), world.terrain.inland.size(), world.vehicles().size()]

func _try(r: Dictionary, may_lack: bool) -> void:
	var id := String(r.id)
	var before := _count()
	var t0 := Time.get_ticks_msec()
	var found := false
	for i in 4:
		if ev.start(id):
			found = true
			break
	var ms := Time.get_ticks_msec() - t0
	if not found:
		check(may_lack, "%s has nowhere to happen" % id)
		print("  %-18s no place (%d ms)" % [id, ms])
		return
	var e := ev.of(id)
	var scene := ev.scene_of(id)
	var home := EventPlaces.flat(scene.where(), world.plot.global_position) if scene.where() != Vector3.INF else -1.0
	await frames(30)
	check(scene.line() != "" and not scene.line().contains("{"), "%s says \"%s\"" % [id, scene.line()])
	check(ev.running(id), "%s was over at once" % id)
	# A guest is told, builds its copy, and hears of a change.
	var sent: Dictionary = bytes_to_var(var_to_bytes(ev.net_state()))
	var copy := WorldEvents.new()
	copy.world = world
	copy.mirror = true
	world.add_child(copy)
	copy.apply(sent)
	check(copy.active.size() == ev.active.size() and copy.scene_of(id) != null, "%s: the guest has no copy" % id)
	copy.apply(bytes_to_var(var_to_bytes(ev.net_state())))
	await frames(3)
	check(copy.scene_of(id) == null or copy.scene_of(id).line() == scene.line(), "%s: the guest reads something else" % id)
	copy.apply({"on": [], "camps": []})
	check(copy.active.is_empty(), "%s: the guest's copy stays" % id)
	copy.free()
	EventEffects.terrain = world.terrain
	ev.refresh()
	# Saved, and loaded again, by way of the file's own text.
	ev._write_book()
	var text := JSON.stringify(EventBook.to_dict())
	EventBook.from_dict(JSON.parse_string(text))
	await frames(8)
	if check(ev.running(id), "%s was lost in the save" % id):
		check(ev.scene_of(id).where().is_equal_approx(scene.where()) if is_instance_valid(scene) else true, "%s moved in the save" % id)
		ev.stop(ev.of(id))
	await frames(4)
	EventEffects.zones.clear()
	ev.refresh()
	check(_count() == before, "%s left things behind: %s, was %s" % [id, _count(), before])
	check(is_equal_approx(EventEffects.price(&"wood_pine"), 1.0) and is_equal_approx(EventEffects.price(&"ore_iron"), 1.0) and EventEffects.shop.is_empty(), "%s left prices changed" % id)
	print("  %-18s %4d ms, %5.0f m from home  %s" % [id, ms, home, e.get("at", "")])

# --- Seeing some through ------------------------------------------------------------------

func _give(id: StringName, at: Vector3, volume: float) -> LooseItem:
	return world.manager.spawn(id, Transform3D(Basis(), at + Vector3(0, 0.8, 0)), 0, Vector3.ZERO, Solid.cube(volume), true)

func _feed(id: String, tries: int = 40) -> void:
	if not ev.start(id):
		print("  (no %s to see through)" % id)
		return
	var had := Economy.money
	var scene := ev.scene_of(id) as EventSites
	for i in tries:
		if not ev.running(id):
			break
		var want := scene.want()
		var item := String(want.get("item", "lumber_oak" if want.get("category", "") == "lumber" else "stone_granite"))
		if want.has("min_rate"):
			item = "lumber_mahogany"
		var v: float = maxf(float(want.get("least", 0.0)) * 1.1, 0.8)
		var piece := world.manager.spawn(&"crate", Transform3D(Basis(), scene._drop() + Vector3(0, 1, 0)), 0, Vector3.ZERO, {}, true) if item == "crate" else _give(StringName(item), scene._drop(), v)
		if i == 0 and not scene.fits(piece):
			check(false, "%s will not take %s" % [id, item])
		await frames(45)
	check(not ev.running(id), "%s never got enough: %s" % [id, scene.line() if is_instance_valid(scene) else ""])
	check(Economy.money > had, "%s paid nothing" % id)
	ev.stop_all()
	await frames(3)

func _play() -> void:
	print("  seeing some through")
	for id in ["town_festival", "harbour_ship", "celebrity_buyer", "fuel_shortage", "grocery_shortage", "settler_camp"]:
		await _feed(id)
	check(ev.camps.size() == 1, "the settlers did not stay")
	ev.camps.clear()
	ev._show_camps()
	# Word of one first, then the thing itself: for the host, a guest and a save.
	for id in ["rockslide", "timber_boom", "road_thief"]:
		if not ev.start(id, true):
			continue
		var e := ev.of(id)
		check(e.has("soon") and ev.scene_of(id) is EventScene.Soon and not ev.scene_of(id).line().contains("{"), "%s comes without a warning" % id)
		check(is_equal_approx(EventEffects.price(&"wood_pine"), 1.0) and EventEffects.prices.is_empty(), "%s has begun already" % id)
		var copy := WorldEvents.new()
		copy.world = world
		copy.mirror = true
		world.add_child(copy)
		copy.apply(bytes_to_var(var_to_bytes(ev.net_state())))
		check(copy.scene_of(id) is EventScene.Soon, "%s: the guest is not warned" % id)
		ev._write_book()
		EventBook.from_dict(JSON.parse_string(JSON.stringify(EventBook.to_dict())))
		await frames(4)
		check(ev.scene_of(id) is EventScene.Soon, "%s: the warning was lost in the save" % id)
		ev.of(id).soon = 0.02
		await frames(6)
		check(ev.running(id) and not ev.scene_of(id) is EventScene.Soon, "%s never came" % id)
		copy.apply(bytes_to_var(var_to_bytes(ev.net_state())))
		check(copy.scene_of(id) != null and not copy.scene_of(id) is EventScene.Soon, "%s never came for the guest" % id)
		check(id != "timber_boom" or not EventEffects.prices.is_empty(), "the boom changed no price")
		copy.free()
		EventEffects.terrain = world.terrain
		ev.stop_all()
		await frames(3)
	# Beating a fire out, one flame at a time.
	if ev.start("forest_fire"):
		var scene := ev.scene_of("forest_fire") as EventFinds.Fire
		var had := Economy.money
		for k in mini(9, scene.d.trees.size()):
			for n in 4:
				scene.use(StringName("fire%d" % k), world.player, null)
		check(scene.d.has("out") and Economy.money > had, "beating the fire out paid nothing")
		await frames(4)
		ev.stop_all()
	# Fewer hands, a smaller job.
	if ev.start("settler_camp"):
		var scene := ev.scene_of("settler_camp") as EventSites
		scene.e["crew"] = 1
		var alone := scene.need()
		scene.e["crew"] = 4
		check(alone < scene.need() * 0.7 and scene.need() >= 2.0, "one alone is asked for as much as four")
		ev.stop_all()
	check(WorldEvents.in_play().size() == 10, "%d events in play" % WorldEvents.in_play().size())
	for r: Dictionary in WorldEvents.in_play():
		check(r.has("warn") or r.id in ["stranded_driver", "ancient_tree"], "%s gives no warning" % r.id)
		check(float(r.get("reward", 0.0)) > 0.0 or r.id in ["thunderstorm", "timber_boom"], "%s has nothing in it for you" % r.id)
	# The thief in the yard: what lies about goes, unless a dog is by it.
	if ev.start("road_thief"):
		var scene := ev.scene_of("road_thief") as EventPeople.Thief
		var was := world.player.global_position
		var home: Vector3 = world.plot.global_position
		var piece := _give(&"wood_pine", home + Vector3(2, 0, 2), 0.05)
		await frames(20)
		world.player.global_position = home
		check(scene.yard_pickings().is_empty(), "he comes while you are at home")
		world.player.global_position = home + Vector3(300, 60, 0)
		check(scene.yard_pickings().has(piece), "a piece lying in the yard is safe without a guard")
		var dog := Kennel.new()
		dog.setup(GameData.building(&"kennel"))
		world.add_child(dog)
		dog.global_position = home + Vector3(6, 0, 2)
		check(scene.yard_pickings().is_empty(), "the dog does not keep him off")
		dog.free()
		var n := scene._take(scene.yard_pickings())
		scene._robbed(n, "from your yard")
		check(n >= 1 and EventPlaces.flat(piece.global_position, scene.place()) < 8.0, "nothing was taken from the yard")
		var had := Economy.money
		world.player.global_position = scene.place()
		await frames(90)
		check(Economy.money > had and not ev.running("road_thief"), "there is no bounty on him")
		world.player.global_position = was
		ev.stop_all()
		await frames(5)
	# The thief: an unlocked load is taken and lies at the camp; a locked one is left.
	if ev.start("road_thief"):
		var scene := ev.scene_of("road_thief") as EventPeople.Thief
		var places := EventPlaces.new(world, ev.rng)
		var spot := places.open_spot([], 250.0, 700.0, 6.0)
		var truck := Hauler.new()
		truck.setup(world.manager, 0, &"pickup")
		truck.terrain = world.terrain
		truck.position = world.terrain.place(spot.at, truck.spawn_height())
		world.add_child(truck)
		await frames(40)
		var piece := world.manager.spawn(&"crate", Transform3D(Basis(), truck.global_position + Vector3(0, 1.5, 0)), 0)
		truck.accept_item(piece)
		await frames(90)
		check(truck.cargo_count() == 1, "the crate is not in the bed")
		truck.locked = true
		check(not scene.tempting(truck), "a locked truck is a target")
		truck.locked = false
		scene.world = world
		world.hauler = truck if world.hauler == null else world.hauler
		check(scene.tempting(truck), "a loaded truck alone in the country is not a target")
		check(scene.steal(truck) == 1, "nothing was taken")
		await frames(5)
		check(EventPlaces.flat(piece.global_position, scene.place()) < 8.0 and scene.where() != Vector3.INF, "the load is not at the camp")
		truck.queue_free()
		ev.stop_all()
	# A stranded truck, brought to its town.
	if ev.start("stranded_driver"):
		var scene := ev.scene_of("stranded_driver") as EventPeople.Stranded
		await frames(60)
		check(scene.truck.is_trailer and scene.truck.tow_limit <= 0.0 or scene.truck.stranded, "the stranded truck drives")
		var had := Economy.money
		PhysicsServer3D.body_set_state(scene.truck.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis(), world.terrain.place(scene.vec(scene.d.to), 1.5)))
		await frames(240)
		check(not ev.running("stranded_driver") and Economy.money > had, "getting the driver to town paid nothing")
		ev.stop_all()
	# Trees and ore run out.
	for id in ["forest_fire", "meteor_strike", "old_mine"]:
		if ev.start(id):
			var scene := ev.scene_of(id)
			await frames(70)
			check(scene.standing() >= 5, "%s has only %d in it" % [id, scene.standing()])
			for f in scene._fields:
				for node in f.alive.duplicate():
					f.alive.erase(node)
					node.queue_free()
			await frames(80)
			check(not ev.running(id), "%s goes on with nothing left" % id)
			ev.stop_all()
	# A trader's tool is cheaper, and is yours.
	if ev.start("traveling_trader"):
		var scene := ev.scene_of("traveling_trader") as EventPeople.Trader
		Economy.add_money(10000000)
		var id := StringName(String(scene.d.goods[0]))
		check(scene.price(0) < int(GameData.tool(id).cost), "the trader is no cheaper")
		scene.use(&"tool0", world.player, null)
		check(PlayerState.owns_tool(id), "the tool was not handed over")
		ev.stop_all()
	await frames(3)

# --- Pictures ---------------------------------------------------------------------------------

func _shoot(r: Dictionary) -> void:
	var id := String(r.id)
	for i in 4:
		if ev.start(id):
			break
	if not ev.running(id):
		print("  no place for ", id)
		return
	var scene := ev.scene_of(id)
	if scene is EventPeople.Thief:
		scene.d["hits"] = 1
		scene.changed()
	var d: Dictionary = (r.get("shot", {}) as Dictionary)
	var at := scene.place() if scene.e.has("at") else world.player.global_position
	var yaw := float(scene.e.get("yaw", 0.0)) + float(d.get("turn", 0.5))
	var far := float(args.get("far", d.get("far", 20.0)))
	var eye := at + Vector3(sin(yaw) * far, far * float(d.get("up", 0.36)), cos(yaw) * far)
	eye.y = maxf(eye.y, world.terrain.height_at(eye.x, eye.z) + 2.0)
	world.player.global_position = world.terrain.place(at + Vector3(sin(yaw), 0, cos(yaw)) * (far + 6.0), 1.5)
	world.player.velocity = Vector3.ZERO
	world.player.set_physics_process(false)
	var cam := world.player.camera
	cam.top_level = true
	cam.global_transform = Transform3D(Basis(), eye).looking_at(at + Vector3(0, far * 0.09, 0), Vector3.UP)
	world.hud.visible = args.has("hud")
	for z in EventEffects.zones:
		z.k = z.target
	for i in int(args.get("wait", "150")):
		await get_tree().process_frame
	for z in EventEffects.zones:
		z.k = z.target
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [args.shots, id])
	print("shot ", id)
	ev.stop_all()
	EventEffects.zones.clear()
	await frames(2)
