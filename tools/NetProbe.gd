extends Node

## Co-op end to end, as two real games talking over localhost. Run the host,
## then the guest:
##   godot --headless --path . scenes/net_probe.tscn -- --host
##   godot --headless --path . scenes/net_probe.tscn -- --join
## Each checks its side and prints PASS or FAIL lines, then quits.

## With --map=<id> as well (steps, ostars), a short run on another map instead:
## the same land and lakes on both sides, and the host seen swimming in the
## highest lake. Both print a LAND line, to be compared.
## Another with --port=<n>, so two sessions' probes do not meet.
var PORT := 24599
var world: World
var failures: int = 0
var map: StringName = &""

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--port="):
			PORT = int(arg.trim_prefix("--port="))
		if arg.begins_with("--map="):
			map = StringName(arg.trim_prefix("--map="))
	if map != &"" and args.has("--host"):
		await _host_map()
	elif args.has("--host"):
		await _host()
	else:
		await _join()
	print("NETPROBE %s: %s" % ["HOST" if args.has("--host") else "GUEST", "PASS" if failures == 0 else "FAIL (%d)" % failures])
	Net.leave()
	get_tree().quit(1 if failures > 0 else 0)

func _check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1

func _load_world() -> void:
	world = load("res://scenes/world.tscn").instantiate()
	world.autosave = false
	# As the boot screen loads it: in stages, with frames (and the network)
	# going by, not one long freeze.
	world.staged_load = true
	world.show_menu = false
	add_child(world)
	await world.finished_loading
	await get_tree().physics_frame

## The land in a line: which map, and every height and lake level on a wide grid.
func _land() -> String:
	var bits := PackedStringArray()
	var half := world.terrain.half_extent
	for iz in 61:
		for ix in 61:
			var x := lerpf(-half, half, float(ix) / 60.0) * 0.99
			var z := lerpf(-half, half, float(iz) / 60.0) * 0.99
			bits.append("%.2f %.2f" % [world.terrain.height_at(x, z), world.terrain.water_surface(x, z)])
	return "%s %d m %s" % [WorldMap.current, int(half * 2.0), "|".join(bits).md5_text()]

## The middle of some deep water, as high up as there is any.
func _high_lake() -> Vector3:
	var best := Vector3(NAN, -INF, NAN)
	var half := world.terrain.half_extent
	for iz in 161:
		for ix in 161:
			var x := lerpf(-half, half, float(ix) / 160.0) * 0.99
			var z := lerpf(-half, half, float(iz) / 160.0) * 0.99
			var level := world.terrain.lake_level(x, z)
			if level > best.y and level - world.terrain.height_at(x, z) > 3.0:
				best = Vector3(x, level, z)
	return best

func _host_map() -> void:
	WorldMap.forced = map
	_check(Net.host(PORT) == "", "the host opened its port")
	await _load_world()
	_check(WorldMap.current == map, "the host built %s" % map)
	print("LAND ", _land())
	var lake := _high_lake()
	world.player.global_position = lake + Vector3(0, -1.2, 0)
	var t := 0.0
	while world.guests.is_empty() and t < 120.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(world.guests.size() == 1, "a guest joined (%d)" % world.guests.size())
	# Everything that can be mended or built on this map is, while they are here.
	for c in world.find_children("*", "Crossing", true, false):
		WorldBuilt.add((c as Crossing).place, &"lumber_oak", 99.0)
	# Stays in the water while the guest looks, until they leave.
	t = 0.0
	var depth := 0.0
	while not world.guests.is_empty() and t < 40.0:
		await get_tree().create_timer(0.25).timeout
		depth = maxf(depth, world.player.water_depth())
		t += 0.25
	_check(depth > 0.5, "the host swam in the lake at %.0f m (%.1f m deep in it)" % [lake.y, depth])

func _see_map(client: NetClient) -> void:
	_check(WorldMap.current == map, "the guest built the host's map (%s)" % WorldMap.current)
	print("LAND ", _land())
	var lake := _high_lake()
	await get_tree().create_timer(3.0).timeout
	var found: Avatar = null
	for id in client._nodes:
		if client._nodes[id] is Avatar:
			found = client._nodes[id]
	_check(found != null, "the host's player is drawn here")
	if found != null:
		var off := found.global_position.distance_to(lake)
		_check(off < 6.0 and found.swimming(), "the host is seen swimming in the lake at %.0f m (%.1f m from it, %.1f m deep)" % [lake.y, off, found.water_depth()])
	var works := world.find_children("*", "Crossing", true, false)
	var left := works.filter(func(c): return not (c.done() and c._was_done))
	_check(not works.is_empty() and left.is_empty(), "the %d bridges and dams the host finished are whole here%s" % [works.size(),
		"" if left.is_empty() else ", but not " + ", ".join(left.map(func(c): return c.place))])

func _host() -> void:
	_check(Net.host(PORT) == "", "the host opened its port")
	await _load_world()
	var start_money := Economy.money
	# The starter truck is put away: the guest looks for the one truck there is.
	for pad in world.plot.pads():
		pad.recall()
	# The whole base goes to the guest: more land than at the start, and a
	# bin with something in it.
	world.plot._apply_expansion(mini(2, GameData.max_expansion_tier()))
	var bin := world.plot.place(GameData.building(&"storage"), Vector2i(-40, -40), Vector3i.ZERO, false) as StorageBin
	_check(bin != null, "the host put up a storage bin")
	if bin != null:
		bin.contents.append({"id": &"wood_pine", "dims": Solid.cylinder(0.1, 0.1, 1.0), "owned": true})
	var built_before := world.plot.placed.size()
	# Wait for a guest to arrive and look round.
	var t := 0.0
	while world.guests.is_empty() and t < 90.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(world.guests.size() == 1, "a guest joined (%d)" % world.guests.size())
	if world.guests.is_empty():
		return
	var guest: Player = world.guests.values()[0]
	_check(guest.avatar != null and guest.avatar.ready_to_draw() and guest.avatar._label != null,
		"the guest is drawn here as the lumberjack, with their name over him")
	var placeholders := 0
	for c in guest.get_children():
		if c is Avatar:
			placeholders += 1
	_check(placeholders == 0, "no stand-in figure on the guest's player (%d)" % placeholders)
	var from := guest.global_position
	# The bridge out on the south road is mended while they are here.
	WorldBuilt.add("Collapsed Bridge", &"lumber_oak", 99.0)
	# A time is set on a track, and its board turned to five laps.
	var ring := world.races.track("Redsand Raceway")
	ring.change_laps()
	RaceBook.enter(RaceBook.bracket(ring.place_name, 5, "pickup", 1), "Host", 71.5)
	# A supply run is going, for the guest to take.
	var run := {}
	for i in 60:
		run = world.commissions.make("supply", 0)
		if not run.is_empty():
			break
	JobBook.day = Economy.day
	JobBook.offers = [run]
	JobBook.version += 1
	# The guest walks forward for a while (it presses W at its end).
	t = 0.0
	while guest.global_position.distance_to(from) < 2.0 and t < 30.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(guest.global_position.distance_to(from) > 2.0,
		"the guest's player walked on the host (%.1f m)" % guest.global_position.distance_to(from))
	# The purse is shared: money earned here is the guest's money too.
	await get_tree().create_timer(2.0).timeout
	Economy.add_money(12345)
	# Tools are not: this one is the guest's alone.
	guest.kit.give_tool(&"steel_axe")
	# Nor is hunger, or what is in the pack.
	guest.kit.vitals.fed = 0.5
	guest.kit.vitals.add_food(&"stew", 2)
	_check(PlayerState.vitals.food_count() == 0, "the guest's food is not the host's")
	_check(not PlayerState.owns_tool(&"steel_axe"), "the guest's new axe is not the host's")
	t = 0.0
	while guest.selected_slot != 0 and t < 40.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(guest.selected_slot == 0, "the guest's key press picked a tool on the host (slot %d)" % guest.selected_slot)
	# The host's own number keys are the host's: the guest's hand stays put.
	var three := InputEventKey.new()
	three.keycode = KEY_3
	three.physical_keycode = KEY_3
	three.pressed = true
	Input.parse_input_event(three)
	await get_tree().create_timer(0.3).timeout
	_check(guest.selected_slot == 0, "the host's key 3 left the guest's hand alone (slot %d)" % guest.selected_slot)
	# The guest builds a bin on the host's land.
	t = 0.0
	while world.plot.placed.size() == built_before and t < 30.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(world.plot.placed.size() > built_before, "the guest's building went up on the host")
	# A log at the guest's feet: they pick it up (right mouse, at their end),
	# once they have seen the tool in hand and the hand is emptied again.
	await get_tree().create_timer(4.0).timeout
	guest.select_slot(0)
	var log_piece := world.manager.spawn(&"wood_pine", Transform3D(Basis(), guest.global_position + Vector3(0.8, 0.4, 0)),
		0, Vector3.ZERO, Solid.cylinder(0.1, 0.1, 1.0), true)
	t = 0.0
	while log_piece.state != LooseItem.State.HELD and t < 30.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(log_piece.state == LooseItem.State.HELD, "the guest picked up a log on the host")
	_check(log_piece.claim == guest.called and guest.called != world.player.known_as(), "the log is the guest's (%s, host %s)" % [log_piece.claim, world.player.known_as()])
	# The guest's machine gives the host permission for the guest's pieces (the
	# journal's button there); the host gives theirs by looking and pressing.
	var host_player := world.player
	t = 0.0
	while not Crew.allows(guest.called, host_player.known_as()) and t < 30.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(Crew.allows(guest.called, host_player.known_as()), "the guest gave the host permission from their own journal")
	var hosts_log := world.manager.spawn(&"wood_pine", Transform3D(Basis(), guest.global_position + Vector3(0, 6, 0)),
		0, Vector3.ZERO, Solid.cylinder(0.1, 0.1, 1.0), true)
	hosts_log.claim = host_player.known_as()
	_check(not guest.pick_up(hosts_log), "the host's log is not the guest's to take")
	var before_look := host_player.global_transform
	var pitch := host_player.camera.rotation.x
	host_player.global_position = guest.global_position + Vector3(0, 0.1, 2.5)
	host_player.rotation.y = 0.0
	host_player.camera.rotation.x = 0.0
	var f6 := InputEventKey.new()
	f6.keycode = KEY_F6
	f6.physical_keycode = KEY_F6
	f6.pressed = true
	world.handle_key(host_player, f6)
	_check(Crew.allows(host_player.known_as(), guest.called) and Crew.may_take(guest, hosts_log) == "", "[F6] at the guest gives them permission")
	host_player.global_transform = before_look
	host_player.camera.rotation.x = pitch
	world.manager.despawn(hosts_log)
	await _host_handling(guest)
	# A big log between the two of them: each takes an end, and it comes up.
	var big := world.manager.spawn(&"wood_ironwood", Transform3D(LooseItem.lying_basis(PI * 0.5), guest.global_position + Vector3(0, 1.0, -2.0)),
		0, Vector3.ZERO, Solid.cylinder(0.3, 0.3, 3.4), true)
	_check(big.takes_two(), "the big log takes two (%.0f kg)" % big.mass)
	var stood := host_player.global_transform
	host_player.global_position = guest.global_position + Vector3(1.3, 0.3, 0)
	await get_tree().create_timer(1.0).timeout
	var lay := big.global_position.y
	for pair in [[guest, -1.3], [host_player, 1.3]]:
		var who: Player = pair[0]
		who._hold_for_tests = true
		_check(who._grab_drag_item(big, big.global_transform * Vector3(0, pair[1], 0)), "%s took an end of it" % ("the guest" if who == guest else "the host"))
	await get_tree().create_timer(4.0).timeout
	_check(big.holders.size() == 2 and big.global_position.y > lay + 0.4, "host and guest lifted it together (%.2f m)" % (big.global_position.y - lay))
	for who: Player in [guest, host_player]:
		who._release_dragged()
		who._hold_for_tests = false
	big.global_position += Vector3(0, 0, -12.0)
	host_player.global_transform = stood
	# A truck beside them: they get in, drive off, get out.
	var truck := Hauler.new()
	truck.setup(world.manager, 0, &"pickup")
	truck.terrain = world.terrain
	truck.set_parts({&"dune_tires": 2})
	world.add_child(truck)
	var at := guest.global_position + Vector3(3.5, 0, 0)
	truck.global_position = Vector3(at.x, world.terrain.height_at(at.x, at.z) + truck.spawn_height(), at.z)
	world.hauler = truck
	t = 0.0
	while not guest.driving() and t < 40.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(guest.driving() and truck.driver == guest, "the guest got into the truck")
	# As if they had set off on a race, with a best lap of their own to beat.
	RaceBook.keep_lap(ring.key_for(truck), world.races.driver_name(guest), 40.0, [40.0], GhostCar.pose_of(truck.global_transform))
	for i in 12:
		if ring.racer_of(truck).is_empty():
			ring._start(truck)
		await get_tree().create_timer(0.25).timeout
	var parked := truck.global_position
	t = 0.0
	while truck.global_position.distance_to(parked) < 4.0 and t < 30.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(truck.global_position.distance_to(parked) >= 4.0, "the guest drove the truck (%.1f m)" % truck.global_position.distance_to(parked))
	t = 0.0
	while guest.driving() and t < 30.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(not guest.driving() and truck.driver == null, "the guest got out")
	# Locked by the host, it is not the guest's to drive.
	truck.locked = true
	truck.locked_by = world.player.known_as()
	world.drive(truck, guest)
	_check(not guest.driving() and truck.driver == null, "a truck the host locked stays shut to the guest")
	truck.locked = false
	truck.locked_by = ""
	# Now the host drives, and the guest rides along in the passenger seat.
	world.drive(truck)
	t = 0.0
	var apart := 0.0
	while is_instance_valid(guest) and not guest.driving() and t < 30.0:
		apart = guest.global_position.distance_to(truck.global_position)
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	if not is_instance_valid(guest):
		_check(false, "the guest left without getting in (%.1f m from the truck, rolling at %.1f m/s)" % [apart, truck.linear_velocity.length()])
		return
	_check(guest.driving() and guest.passenger and truck.passengers.has(guest) and truck.driver == world.player,
		"the guest got in beside the host's driver")
	var ride_from := truck.global_position
	Input.action_press("move_forward")
	await get_tree().create_timer(3.0).timeout
	Input.action_release("move_forward")
	await get_tree().create_timer(1.5).timeout
	_check(truck.global_position.distance_to(ride_from) > 4.0, "the host drove off with the guest (%.1f m)" % truck.global_position.distance_to(ride_from))
	_check(guest.global_position.distance_to(truck.seat_of(guest).origin) < 1.0, "the guest rode in the passenger seat")
	t = 0.0
	while guest.driving() and t < 30.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(not guest.driving() and not truck.passengers.has(guest), "the passenger got out")
	# The guest starves: down where they stand, then back at base with food in them.
	await get_tree().create_timer(1.0).timeout
	guest.kit.vitals.fed = 0.0
	guest.kit.vitals.starving = 0.9999
	t = 0.0
	while not guest.fainted() and t < 3.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	_check(guest.fainted(), "the guest starved")
	t = 0.0
	while guest.fainted() and t < Player.FAINT_SECONDS + 3.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	_check(not guest.fainted() and guest.kit.vitals.fed > 0.4 and Vector2(guest.global_position.x, guest.global_position.z - 12.0).length() < 6.0,
		"the guest came round at base (%s)" % guest.global_position)
	world._toggle_vehicle(world.player)
	# Hold on until the guest has checked its side and gone.
	t = 0.0
	while not world.guests.is_empty() and t < 60.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(world.guests.is_empty(), "the guest's player went when the guest left")
	Economy.from_dict({"money": start_money})

func _join() -> void:
	# As the menu does it: connect, and only then build the world as a guest's.
	var joined := false
	for attempt in 20:
		Net.join("127.0.0.1", PORT)
		var result := [0]
		var ok_cb := func(): result[0] = 1
		var fail_cb := func(_r: String): result[0] = -1
		Net.joined.connect(ok_cb, CONNECT_ONE_SHOT)
		Net.join_failed.connect(fail_cb, CONNECT_ONE_SHOT)
		var t := 0.0
		while result[0] == 0 and t < 8.0:
			await get_tree().create_timer(0.1).timeout
			t += 0.1
		for pair in [[Net.joined, ok_cb], [Net.join_failed, fail_cb]]:
			if (pair[0] as Signal).is_connected(pair[1]):
				(pair[0] as Signal).disconnect(pair[1])
		if result[0] == 1:
			joined = true
			break
		Net.leave()
		await get_tree().create_timer(1.0).timeout
	_check(joined, "the guest connected to the host")
	if not joined:
		return
	# Nothing of this player's own game comes along.
	PlayerState.give_tool(&"goldleaf_axe", false)
	Economy.from_dict({"money": 987654})
	# A long, blocking build with the connection open: it must survive it.
	await _load_world()
	_check(not PlayerState.owns_tool(&"goldleaf_axe") and Economy.money != 987654,
		"this player's own tools and money stayed at home")
	_check(Net.is_client() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED,
		"still connected after building the world")
	var client: NetClient = world.net_client
	_check(client != null, "the guest's world is in guest mode")
	# The world arrives.
	var t := 0.0
	while client._me < 0 and t < 30.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(client._me >= 0, "the host said which player is this one")
	if map != &"":
		await _see_map(client)
		return
	await get_tree().create_timer(2.0).timeout
	var kinds := {}
	for id in client._kinds:
		kinds[client._kinds[id]] = int(kinds.get(client._kinds[id], 0)) + 1
	print("    guest sees: ", kinds)
	_check(int(kinds.get("t", 0)) >= 20, "the guest sees the host's trees (%d)" % int(kinds.get("t", 0)))
	_check(int(kinds.get("r", 0)) >= 10, "the guest sees the host's rocks (%d)" % int(kinds.get("r", 0)))
	_check(int(kinds.get("p", 0)) >= 2, "the guest sees both players (%d)" % int(kinds.get("p", 0)))
	var avatars := 0
	for id in client._nodes:
		if client._nodes[id] is Avatar:
			avatars += 1
	_check(avatars == 1, "the host's player is drawn as a person here (%d)" % avatars)
	var lumberjacks := 0
	for id in client._nodes:
		var av := client._nodes[id] as Avatar
		if av != null and av.body != null and av.body.ready_to_draw():
			lumberjacks += 1
	_check(lumberjacks == 1, "the host's player is the lumberjack here (%d)" % lumberjacks)
	var want_tier := mini(2, GameData.max_expansion_tier())
	_check(world.plot.tier == want_tier, "the host's land size came across (tier %d, want %d)" % [world.plot.tier, want_tier])
	var bins := 0
	for rec in world.plot.placed:
		if rec.node is StorageBin and not (rec.node as StorageBin).contents.is_empty():
			bins += 1
	_check(bins >= 1, "what is in the host's bin came across (%d)" % bins)
	# Walk forward: the host moves this player, and this view follows.
	var money_before := Economy.money
	var from := world.player.global_position
	Input.action_press("move_forward")
	await get_tree().create_timer(3.0).timeout
	Input.action_release("move_forward")
	await get_tree().create_timer(0.5).timeout
	_check(world.player.global_position.distance_to(from) > 2.0,
		"this player walked here (%.1f m)" % world.player.global_position.distance_to(from))
	# The shared purse: the host adds money once it has seen the walk.
	var saw := false
	t = 0.0
	while t < 15.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
		if Economy.money >= money_before + 12345 - 1:
			saw = true
			break
	_check(saw, "money the host earned shows here (%d -> %d)" % [money_before, Economy.money])
	t = 0.0
	while not PlayerState.owns_tool(&"steel_axe") and t < 5.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(PlayerState.owns_tool(&"steel_axe"), "the axe the host gave this player is in its own inventory")
	var mended: Crossing = null
	for c in world.find_children("*", "Crossing", true, false):
		if (c as Crossing).place == "Collapsed Bridge":
			mended = c
	_check(mended != null and mended.done() and mended._was_done, "the bridge the host mended is whole here")
	var ring := world.races.track("Redsand Raceway")
	_check(ring.laps == 5 and absf(RaceBook.best(RaceBook.bracket(ring.place_name, 5, "pickup", 1), "Host") - 71.5) < 0.01,
		"the race board says here what it says on the host")
	# Take the supply run going: the host says yes, and its stakes stand here.
	t = 0.0
	var asked := -1
	while t < 20.0 and JobBook.taken.is_empty():
		for o: Dictionary in JobBook.offers:
			if o.kind == "supply" and asked < 0:
				asked = int(o.id)
				client.send_event({"t": "job", "do": "take", "id": asked})
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	await get_tree().create_timer(0.5).timeout
	_check(JobBook.taken.size() == 1 and int(JobBook.taken[0].id) == asked, "the guest took a job through the host")
	_check(world.commissions._sites.has(asked), "the job's stakes stand on the guest's side")
	# The orders are the host's; one taken here is this player's, there.
	var log := world.quests
	_check(log.mirror and not log.offers.is_empty(), "the host's orders are here (%d)" % log.offers.size())
	if not log.offers.is_empty():
		var order := int(log.offers[0].id)
		client.send_event({"t": "order", "do": "take", "id": order})
		t = 0.0
		while log.of(world.player.known_as()).is_empty() and t < 10.0:
			await get_tree().create_timer(0.25).timeout
			t += 0.25
		var mine := log.of(world.player.known_as())
		_check(mine.size() == 1 and int(mine[0].id) == order, "the guest took an order through the host")
	# The journal here lists the host, and its button gives them permission.
	var others: Array[String] = world.crew_names()
	_check(others.size() == 1 and world.player.known_as() != others[0], "the guest's journal lists the host (%s)" % [others])
	if not others.is_empty():
		var book: Journal = world.find_children("*", "Journal", true, false)[0]
		book.show_tab(book.tab_index("Orders"))
		var give := book.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.text == "Give permission")
		_check(give.size() == 1, "the journal has a button for the host (%d)" % give.size())
		if not give.is_empty():
			(give[0] as Button).pressed.emit()
		t = 0.0
		while not Crew.allows(world.player.known_as(), others[0]) and t < 10.0:
			await get_tree().create_timer(0.25).timeout
			t += 0.25
		_check(Crew.allows(world.player.known_as(), others[0]), "the permission shows here once the host has it")
	# Build a bin: the host puts it up, and here it is solid.
	var def := GameData.building(&"storage")
	client.send_build({"op": "place", "def": "storage", "tier": 1, "size": [def.size.x, def.size.y, def.size.z],
		"cell": [-20, -40], "rot": [0, 0, 0]})
	var bin_node: Node3D = null
	t = 0.0
	while bin_node == null and t < 15.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
		for id in client._kinds:
			if client._kinds[id] == "b" and client._nodes[id] is StorageBin \
					and (client._nodes[id] as StorageBin).contents.is_empty():
				bin_node = client._nodes[id]
	_check(bin_node != null, "the bin this player built showed up here")
	if bin_node != null:
		await get_tree().physics_frame
		var top := bin_node.global_position + Vector3(0.3, 8.0, 0.3)
		var q := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 12.0, Layers.MACHINE)
		var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
		var solid := false
		var n: Node = hit.get("collider") as Node
		while n != null:
			if n == bin_node:
				solid = true
				break
			n = n.get_parent()
		_check(solid, "the bin is solid here")
	# A key press, acted on by the host: 1 picks the first tool.
	var key := InputEventKey.new()
	key.keycode = KEY_1
	key.physical_keycode = KEY_1
	key.pressed = true
	client.send_press(key)
	t = 0.0
	while world.player.selected_slot != 0 and t < 5.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(world.player.selected_slot == 0, "the host's answer to pressing 1 came back (slot %d)" % world.player.selected_slot)
	# The host puts a log at our feet: pick it up.
	t = 0.0
	while world.player.carried_count() == 0 and t < 20.0:
		await get_tree().create_timer(1.0).timeout
		t += 1.0
		# On the rack since: another click would throw what is in hand next,
		# which is this player's end of the big log below.
		if world.player.carried_count() > 0:
			break
		var rmb := InputEventMouseButton.new()
		rmb.button_index = MOUSE_BUTTON_RIGHT
		rmb.pressed = true
		client.send_press(rmb)
	_check(world.player.carried_count() == 1, "the log is on this player's rack (%d)" % world.player.carried_count())
	await _join_handling(client)
	# A big log carried with the host slows this player here too.
	var slowest := 1.0
	t = 0.0
	while slowest > 0.95 and t < 15.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
		slowest = minf(slowest, world.player.drag_pace())
	_check(slowest <= 0.95, "sharing a big log slows this player (%.2f)" % slowest)
	# The host parks a truck by us: F to get in.
	var truck: Hauler = null
	t = 0.0
	while truck == null and t < 30.0:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
		for id in client._kinds:
			if client._kinds[id] == "v":
				truck = client._nodes[id]
	_check(truck != null, "the host's truck showed up here")
	if truck == null:
		return
	await get_tree().create_timer(1.5).timeout
	t = 0.0
	while not world.player.driving() and t < 20.0:
		client.send_press(_key(KEY_F))
		await get_tree().create_timer(1.0).timeout
		t += 1.0
	_check(world.player.driving() and world.player.vehicle == truck, "this player is in the truck here too")
	var racing := false
	t = 0.0
	while not (racing and not ring.my_ghost.is_empty()) and t < 5.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		racing = racing or not ring.racer_of(truck).is_empty()
	_check(racing, "this player's race shows here")
	_check(absf(float(ring.my_ghost.get("t", 0.0)) - 40.0) < 0.01, "their own best lap came over to race against")
	var mine := PlayerState.vitals
	_check(mine.fed < 0.55 and int(mine.pack.get(&"stew", 0)) == 2, "this player's hunger and food came over (%s)" % str(mine.to_dict()))
	_check(int(truck.part_levels.get(&"dune_tires", 1)) == 2, "the truck's parts came over (%s)" % str(truck.part_levels))
	var from_truck := truck.global_position
	Input.action_press("move_forward")
	await get_tree().create_timer(4.0).timeout
	Input.action_release("move_forward")
	await get_tree().create_timer(1.0).timeout
	_check(truck.global_position.distance_to(from_truck) > 4.0,
		"the truck drove off here too (%.1f m)" % truck.global_position.distance_to(from_truck))
	var sits := world.player.global_position.distance_to(truck.global_position) < 4.0
	_check(sits, "this player rode along in the truck")
	_check(truck.net_mirror, "the truck was driven here, not on the host")
	# Recovering it, from the seat: done on the host, and here too.
	var low := truck.global_position.y
	var rec_key := InputEventKey.new()
	for e in InputMap.action_get_events(&"recover"):
		if e is InputEventKey:
			rec_key.keycode = (e as InputEventKey).keycode
			rec_key.physical_keycode = (e as InputEventKey).physical_keycode
			if rec_key.keycode == KEY_NONE:
				rec_key.keycode = rec_key.physical_keycode
			break
	rec_key.pressed = true
	client.send_press(rec_key)
	var rose := 0.0
	t = 0.0
	while t < 3.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		rose = maxf(rose, truck.global_position.y - low)
	_check(rose > 0.8, "recovering the truck lifted it here too (%.2f m)" % rose)
	# Down on its wheels and stopped first: stepping out as it drops, it rolls
	# under you and carries you off.
	Input.action_press("jump")
	t = 0.0
	while t < 1.0 or (truck.linear_velocity.length() > 0.2 and t < 10.0):
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	Input.action_release("jump")
	client.send_press(_key(KEY_F))
	t = 0.0
	while world.player.driving() and t < 10.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(not world.player.driving(), "out of the truck again")
	# The host gets in to drive: this player rides along.
	await get_tree().create_timer(1.5).timeout
	t = 0.0
	while not world.player.driving() and t < 20.0:
		client.send_press(_key(KEY_F))
		await get_tree().create_timer(1.0).timeout
		t += 1.0
	_check(world.player.driving() and world.player.passenger, "this player is a passenger here")
	await get_tree().create_timer(5.0).timeout
	_check(not truck.net_mirror, "a passenger's copy of the truck is not driven here")
	_check(world.player.global_position.distance_to(truck.global_position) < 4.0, "this player rode along as a passenger")
	client.send_press(_key(KEY_F))
	t = 0.0
	while world.player.driving() and t < 10.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	_check(not world.player.driving() and not world.player.passenger, "out of the passenger seat")
	var fell := false
	var came_round := false
	for i in 150:
		await get_tree().create_timer(0.1).timeout
		fell = fell or world.player.knocked()
		var here := world.player.global_position
		if fell and not world.player.knocked() and Vector2(here.x, here.z - 12.0).length() < 6.0 and PlayerState.vitals.fed > 0.4:
			came_round = true
			break
	_check(fell, "starved, this player fell down here too")
	_check(came_round, "and came round at base (%s, fed %.2f)" % [world.player.global_position, PlayerState.vitals.fed])
	await get_tree().create_timer(1.0).timeout

## A loaded trailer by the guest: they drag a log about, strap the load down and
## undo it again, with their own mouse and keys.
func _host_handling(guest: Player) -> void:
	var trailer := Hauler.new()
	trailer.setup(world.manager, 0, &"log_trailer")
	trailer.terrain = world.terrain
	world.add_child(trailer)
	world.hauler = trailer
	var side := guest.global_position + Vector3(-3.4, 0, 0)
	trailer.global_position = Vector3(side.x, world.terrain.height_at(side.x, side.z) + trailer.spawn_height(), side.z)
	await get_tree().create_timer(1.5).timeout
	for i in 3:
		trailer.load_item(&"wood_pine", Solid.cylinder(0.15, 0.15, 3.0))
	guest.selected_slot = -1
	var it := world.manager.spawn(&"wood_pine", Transform3D(LooseItem.lying_basis(0.2), guest.global_position + Vector3(0, 0.4, -1.8)),
		0, Vector3.ZERO, Solid.cylinder(0.11, 0.11, 1.8), true)
	var t := 0.0
	while guest.dragged != it and t < 20.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	_check(guest.dragged == it, "the guest took hold of a log on the host")
	# Both reach for it at once: it is shared, not fought over.
	_check(world.player._grab_drag_item(it) and it.holders.size() == 2, "the host took the other end of it")
	world.player._release_dragged()
	_check(guest.dragged == it and it.state == LooseItem.State.CARRIED, "the host letting go left it with the guest")
	t = 0.0
	var offered := false
	while guest.dragged == it and t < 25.0:
		offered = offered or guest.snap_spot.get("truck") == trailer
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	_check(offered, "the guest was offered a row on the trailer")
	await get_tree().create_timer(1.0).timeout
	_check(trailer.cargo_list().has(it), "the log the guest let go of is on the trailer")
	var skew := absf((trailer.global_transform.basis.inverse() * it.global_transform.basis.y).normalized().z)
	_check(skew > 0.998, "it lies straight there (%.3f)" % skew)
	for want in [true, false]:
		t = 0.0
		while trailer.straps.on != want and t < 20.0:
			await get_tree().create_timer(0.1).timeout
			t += 0.1
		_check(trailer.straps.on == want, "the guest %s the load" % ("strapped" if want else "unstrapped"))
	await get_tree().create_timer(4.0).timeout
	for l in trailer.cargo_list():
		world.manager.despawn(l)
	trailer.queue_free()
	world.hauler = null

func _join_handling(client: NetClient) -> void:
	var p := world.player
	var it: LooseItem = null
	var trailer: Hauler = null
	var t := 0.0
	while (it == null or trailer == null) and t < 30.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
		it = null
		for id in client._kinds:
			if client._kinds[id] == "v" and (client._nodes[id] as Hauler).vehicle_id == &"log_trailer":
				trailer = client._nodes[id]
			var l := client._nodes[id] as LooseItem
			if l != null and absf(l.length() - 1.8) < 0.01 and l.global_position.distance_to(p.global_position) < 4.0:
				it = l
	_check(it != null and trailer != null, "the log and the trailer showed up here")
	if it == null or trailer == null:
		return
	await get_tree().create_timer(1.0).timeout
	_look(p, it.global_position)
	p._mouse_captured = true
	Input.action_press("primary")
	await get_tree().create_timer(0.3).timeout
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	client.send_press(click)
	t = 0.0
	while client.hand._id < 0 and t < 5.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	_check(client.hand.item() == it, "it is in this player's hand here")
	# The hand swings: the log starts after it in the very next frames.
	await get_tree().create_timer(1.0).timeout
	var from := it.global_position
	p.rotation.y += 0.5
	t = 0.0
	while t < 0.05:
		await get_tree().process_frame
		t += get_process_delta_time()
	_check(it.global_position.distance_to(from) > 0.004, "it went with the hand at once (%.3f m in a twentieth of a second)" % it.global_position.distance_to(from))
	# Over to the trailer beside us, and let go of over a free row.
	var over := trailer.global_transform * Vector3(trailer.bed_half_width - 0.35, trailer.bed_floor + trailer.wall_height + 0.35, 0.0)
	over.z = p.global_position.z
	for i in 60:
		p.camera.rotation.x = lerpf(p.camera.rotation.x, 0.6, 0.1)
		await get_tree().create_timer(0.03).timeout
	for i in 80:
		_look(p, over, 0.08)
		await get_tree().create_timer(0.03).timeout
	t = 0.0
	while client.hand.spot == null and t < 6.0:
		p.global_position.x = move_toward(p.global_position.x, over.x + 2.0, 0.05)
		_look(p, over)
		await get_tree().create_timer(0.05).timeout
		t += 0.05
	_check(client.hand.spot != null, "the place for it is shown here (log at %s, trailer at %s)" % [it.global_position, over])
	Input.action_release("primary")
	await get_tree().create_timer(2.0).timeout
	_check(client.hand._id < 0, "it is out of the hand")
	for turn in 2:
		Input.action_press("straps")
		await get_tree().create_timer(Straps.HOLD + 1.0).timeout
		Input.action_release("straps")
		await get_tree().create_timer(0.8).timeout
		_check(trailer.straps.on == (turn == 0) and (trailer.straps._looks != null) == (turn == 0),
			"the straps are %s here" % ("on" if turn == 0 else "off"))
	p._mouse_captured = false

## Turns the player to look at a point, all at once or a share of the way.
static func _look(p: Player, at: Vector3, share: float = 1.0) -> void:
	var to := at - p.eye()
	p.rotation.y = lerp_angle(p.rotation.y, atan2(-to.x, -to.z), share)
	p.camera.rotation.x = lerpf(p.camera.rotation.x, atan2(to.y, Vector2(to.x, to.z).length()), share)

static func _key(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	return key
