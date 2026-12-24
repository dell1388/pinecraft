class_name EventPeople
extends RefCounted

## People passing through: a crew after the same trees, somebody broken down,
## somebody lost, the inspector, a trader, a felling match, a race with a purse
## and somebody who lifts loads off trucks. Nobody fights anybody.

class Rival extends EventScene:
	const CREW := 3
	var _due: float = 0.0
	var _count_in: float = 1.0
	var _crew: Array[NpcFigure] = []
	var _pile: MeshInstance3D
	var _drawn: int = -1
	var _at_work: Array = []

	func choose(places: EventPlaces) -> bool:
		var s := places.open_spot(def.biomes, num("near", 150.0), num("far", 900.0), num("radius", 24.0) * 0.7, Vector3.INF, 0.35)
		if s.is_empty():
			return false
		settle(s)
		var kinds: Array = {Terrain.Biome.SWAMP: ["Mahogany", "Ebony"], Terrain.Biome.MOUNTAIN: ["Ironwood"], Terrain.Biome.TAIGA: ["Redwood", "Maple"]}.get(t.biome_at(place().x, place().z), ["Cherry Blossom", "Maple", "Mahogany"])
		d["kind"] = kinds[rng.randi() % kinds.size()]
		var pts: Array = []
		var r := num("radius", 24.0)
		for i in 400:
			if pts.size() >= int(def.count):
				break
			var a := rng.randf() * TAU
			var p := place() + Vector3(cos(a), 0, sin(a)) * r * sqrt(rng.randf_range(0.06, 1.0))
			if t.water_depth(p.x, p.z) > 0.0 or t.is_road(p.x, p.z):
				continue
			var clear := true
			for q: Array in pts:
				if EventPlaces.flat(vec(q), p) < 5.0:
					clear = false
			if clear:
				pts.append(arr(t.place(p)))
		if pts.size() < 8:
			return false
		d["trees"] = pts
		d["theirs"] = 0
		d["ours"] = 0
		return true

	func begin() -> void:
		clear_ground(place(), num("radius", 24.0) + 3.0)
		var pts: Array = []
		# Loaded part way through, what was taken stays taken.
		for p: Array in (d.trees as Array).slice(0, d.trees.size() - int(d.theirs) - int(d.ours)):
			pts.append(vec(p))
		grow([species(d.kind)], pts, true)
		_due = num("every", 38.0)

	func left() -> int:
		return d.trees.size() - int(d.theirs) - int(d.ours)

	func tick(delta: float) -> void:
		_count_in -= delta
		if _count_in <= 0.0:
			_count_in = 0.5
			var gone := left() - standing()
			if gone > 0:
				d["ours"] = int(d.ours) + gone
				events.touch(self)
				_check()
		if over:
			return
		_due -= delta
		if _due <= 0.0:
			_due = num("every", 38.0) * rng.randf_range(0.85, 1.2)
			_cut()

	## The crew takes one: never one a player is standing at.
	func _cut() -> void:
		var field := _fields[0]
		var best: Node3D = null
		for k in _crew.size():
			for node in field.alive:
				if not is_instance_valid(node) or nearest(node.global_position) < 7.0:
					continue
				if best == null or node.global_position.distance_to(place()) < best.global_position.distance_to(place()):
					best = node
		if best == null:
			return
		Sfx.play(&"fall", best.global_position)
		field.alive.erase(best)
		field._grid_remove(best.position)
		best.queue_free()
		d["theirs"] = int(d.theirs) + 1
		events.touch(self)
		_check()

	func _check() -> void:
		if left() <= 0 and not over:
			over = true

	func finish(_won: bool) -> void:
		if int(d.ours) > int(d.theirs):
			events.pay(int(num("reward", 0.0)), "You out-cut the rival crew, %d trees to %d" % [int(d.ours), int(d.theirs)])
		else:
			events.tell_all("The rival crew has gone home with %d trees to your %d" % [int(d.theirs), int(d.ours)])

	func build() -> void:
		var g := Greeble.new()
		EventProps.look_tent(g, on_ground(-8.0, num("radius", 24.0) - 1.0, 0.4), Vector3(3.4, 2.3, 3.8), EventProps.BLUE.lightened(0.15))
		EventProps.look_barrel(g, on_ground(-5.2, num("radius", 24.0)))
		board(g, &"sign", on_ground(6.0, num("radius", 24.0) + 1.0), "CROWLEY & SONS\nLUMBER CO.", 3.0)
		mesh(g)
		for k in CREW:
			var who := person(NpcFigure.Role.LUMBERMAN, on_ground(-2.0 + 2.0 * float(k), 2.0, 0.0), false)
			who.ground = func(x: float, z: float) -> float: return t.height_at(x, z)
			_crew.append(who)
			_at_work.append(Vector3.INF)
		Nameplate.landmark(self, "RIVAL COMPANY", 10.0, Color(0.98, 0.70, 0.48))

	## Each of the crew at a tree still standing, swinging at it.
	func changed() -> void:
		var stack := int(d.theirs)
		if stack != _drawn:
			_drawn = stack
			if _pile != null:
				_pile.queue_free()
				_pile = null
			if stack > 0:
				var it := GameData.item(StringName(String(species(d.kind).item)))
				var g := Greeble.new()
				for i in stack:
					var row := 0 if i < 5 else (1 if i < 9 else 2)
					var k: int = i - [0, 5, 9][row]
					var p := on_ground(-1.8 + 0.72 * float(k) + 0.36 * float(row), num("radius", 24.0) + 0.5, 0, 0.36 + 0.6 * float(row)).origin
					g.pipe(p - Vector3(0, 0, 2.4), p + Vector3(0, 0, 2.4), 0.34, it.color.darkened(0.04 * float(i % 3)), 9)
				_pile = g.instance("Pile")
				add_child(_pile)
		var trees: Array = d.trees
		for k in _crew.size():
			var i := (int(d.theirs) + k * 3) % trees.size()
			var at := to_local(vec(trees[i]))
			if at.is_equal_approx(_at_work[k]):
				continue
			_at_work[k] = at
			var side := Vector3(at.x, 0, at.z).normalized() * -1.3 if Vector2(at.x, at.z).length() > 0.5 else Vector3(1.3, 0, 0)
			var stood := at + side
			stood.y = ground(stood.x, stood.z)
			_crew[k].work_at = at
			_crew[k].post = stood
			_crew[k].walk(stood, &"work")

	func prompt(_key: StringName) -> String:
		return "Crowley & Sons: \"May the quickest saw win\""

	func line() -> String:
		return "Another crew is cutting a rich grove. You %d, them %d, %d still standing." % [int(d.ours), int(d.theirs), left()]

	func share() -> float:
		return float(int(d.ours) + int(d.theirs)) / float(maxi(1, d.trees.size()))


## A truck that will not go. It hitches and tows like a trailer.
class Stranded extends EventScene:
	const HERE := 34.0
	var truck: Hauler
	var _driver: NpcFigure

	func choose(places: EventPlaces) -> bool:
		var s := places.road_spot([0, 1, 2, 3, 4, 5, 6, 7], num("near", 160.0), num("far", 900.0), WorldEvents.CLEAR)
		if s.is_empty():
			return false
		# Pulled over at the side.
		s.at = t.place((s.at as Vector3) + Vector3(cos(float(s.yaw)), 0, -sin(float(s.yaw))) * 4.4)
		var best := {}
		for town in places.towns():
			var far := EventPlaces.flat(town.at, s.at)
			if far > 130.0 and (best.is_empty() or far < EventPlaces.flat(best.at, s.at)):
				best = town
		if best.is_empty():
			return false
		d["town"] = best.name
		d["to"] = arr(best.at)
		return settle(s)

	func begin() -> void:
		truck = Hauler.new()
		truck.stranded = true
		truck.setup(world.manager, 0, &"pickup")
		truck.paint_override = Color(0.36, 0.52, 0.50)
		truck.terrain = t
		var from: Vector3 = vec(d.truck) if d.has("truck") else place()
		truck.position = t.place(from, 1.2)
		truck.rotation.y = float(d.get("truck_yaw", e.yaw))
		world.add_child(truck)

	func vehicles() -> Array[Hauler]:
		var out: Array[Hauler] = []
		if truck != null and is_instance_valid(truck) and not truck.is_queued_for_deletion():
			out.append(truck)
		return out

	func build() -> void:
		var g := Greeble.new()
		# A red triangle and a lamp in the road behind it.
		for k in [-5.5, 6.5]:
			var x := on_ground(-0.5, k)
			for s in [-1.0, 1.0]:
				g.pipe(x * Vector3(s * 0.38, 0.06, 0), x * Vector3(0, 0.75, 0), 0.05, EventProps.RED, 6)
			g.pipe(x * Vector3(-0.38, 0.06, 0), x * Vector3(0.38, 0.06, 0), 0.05, EventProps.RED, 6)
			g.lamp(x * EventProps.at(0.7, 0.2, 0), Color(1.0, 0.5, 0.15), 0.2)
		mesh(g)
		_driver = person(NpcFigure.Role.HELPER, on_ground(2.6, -1.4, 0.6))
		_driver.say("She just died on me!", 6.0)

	func tick(_delta: float) -> void:
		if truck == null or not is_instance_valid(truck):
			return
		var p := truck.global_position
		if not d.has("truck") or vec(d.truck).distance_to(p) > 3.0:
			d["truck"] = arr(p)
			d["truck_yaw"] = snappedf(truck.global_rotation.y, 0.01)
			events.touch(self)
		if EventPlaces.flat(p, vec(d.to)) < HERE and truck.linear_velocity.length() < 1.5:
			if truck.towed_by != null and is_instance_valid(truck.towed_by):
				truck.towed_by.unhitch()
			events.pay(int(num("reward", 0.0)), "You got the driver to %s" % d.town)
			over = true

	func changed() -> void:
		if _driver != null and d.has("truck") and vec(d.truck).distance_to(place()) > 12.0:
			_driver.queue_free()
			_driver = null

	func finish(_won: bool) -> void:
		if truck == null or not is_instance_valid(truck):
			return
		if truck.towed_by != null and is_instance_valid(truck.towed_by):
			truck.towed_by.unhitch()
		truck.queue_free()

	func _exit_tree() -> void:
		if truck != null and is_instance_valid(truck) and not truck.is_queued_for_deletion():
			truck.queue_free()

	func marks() -> Array:
		return [["Stranded Driver", vec(d.truck) if d.has("truck") else place()], ["Tow to %s" % d.town, vec(d.to)]]

	func line() -> String:
		if d.has("truck") and vec(d.truck).distance_to(place()) > 12.0:
			return "Tow the truck to %s: %d m to go." % [d.town, int(EventPlaces.flat(vec(d.truck), vec(d.to)))]
		return super.line()


class Hiker extends EventScene:
	const LOOK := 90.0                  ## metres the search ring is off by, at most

	func choose(places: EventPlaces) -> bool:
		if not settle(places.open_spot(def.biomes, num("near", 220.0), num("far", 1000.0), 4.0, Vector3.INF, 0.9)):
			return false
		var a := rng.randf() * TAU
		d["guess"] = arr(t.place(place() + Vector3(cos(a), 0, sin(a)) * rng.randf_range(LOOK * 0.4, LOOK)))
		return true

	func build() -> void:
		var g := Greeble.new()
		EventProps.look_fire(g, on_ground(0, 1.4))
		EventProps.look_tent(g, on_ground(-2.8, -1.2, 0.7), Vector3(2.0, 1.4, 2.5), Color(0.80, 0.42, 0.18))
		g.box(Vector3(0.45, 0.6, 0.3), on_ground(1.7, 0.1, 0.5, 0.3), Color(0.30, 0.40, 0.26))
		g.pipe(on_ground(1.4, 0.1, 0, 0.62).origin, on_ground(2.0, 0.2, 0, 0.62).origin, 0.1, EventProps.CANVAS, 8)
		mesh(g)
		plume(on_ground(0, 1.4, 0, 0.6).origin, Color(0.86, 0.16, 0.12, 0.62), 60, 4.6, 7.5, 7.0, 0.2)
		glow(on_ground(0, 1.4, 0, 0.8).origin, Color(1.0, 0.5, 0.25), 8.0)
		var who := person(NpcFigure.Role.HELPER, on_ground(0.4, -0.4))
		who.say("Over here! Over here!", 8.0)
		post(&"hiker", on_ground(0.4, -0.4), Vector3(1.3, 2.0, 1.3))

	func prompt(_key: StringName) -> String:
		return "\"Am I glad to see you.\" [E] show them the way home"

	func use(_key: StringName, _player: Player, _post: EventPost) -> String:
		events.pay(int(num("reward", 0.0)), "The hiker is safe")
		over = true
		return "\"Thank you. I had been walking in circles.\""

	func marks() -> Array:
		return [["Lost Hiker, somewhere near", vec(d.guess)]]


class Inspector extends EventScene:
	func choose(places: EventPlaces) -> bool:
		if world.plot == null:
			return false
		# By the gate, on whichever side of the yard has room.
		var c := places.home()
		var out := world.plot.half_extent + 4.0
		for side in [Vector3(6, 0, out), Vector3(out, 0, 6), Vector3(-out, 0, 6), Vector3(6, 0, -out)]:
			var p := t.place(c + side)
			if t.water_depth(p.x, p.z) <= 0.0:
				return settle({"at": p, "yaw": atan2(c.x - p.x, c.z - p.z)})
		return false

	## Pieces of the player's lying loose about the yard, not in a machine, a
	## truck or a hand.
	func loose() -> int:
		var n := 0
		for item in world.manager._active:
			if item.owned and item.state == LooseItem.State.FREE and item.carrier == null and world.plot.contains_world(item.global_position, 0.0):
				n += 1
		return n

	func bonus() -> int:
		return int(round(num("reward", 0.0) * clampf(1.0 - float(loose()) / num("most", 24.0), 0.0, 1.0) / 10.0)) * 10

	func build() -> void:
		var who := person(NpcFigure.Role.SHOPKEEP, Transform3D())
		who.say("Don't mind me. Just looking.", 6.0)
		post(&"inspector", Transform3D(), Vector3(1.4, 2.1, 1.4))
		var g := Greeble.new()
		EventProps.look_car(g, Color(0.24, 0.27, 0.30))
		var car := g.instance("Car")
		car.transform = on_ground(4.2, -2.0, PI * 0.5)
		add_child(car)
		solid_box(Vector3(4.3, 1.4, 1.75), on_ground(4.2, -2.0, 0.0, 0.8))

	func prompt(_key: StringName) -> String:
		return "The inspector counts %d loose pieces in your yard, worth a bonus of %s now. [E] ask for the report" % [loose(), UIKit.money(bonus())]

	func use(_key: StringName, _player: Player, _post: EventPost) -> String:
		over = true
		return "the inspector signs the report"

	func finish(_won: bool) -> void:
		var got := bonus()
		events.pay(got, "Inspection: %d loose pieces" % loose() + ("" if got > 0 else ", no bonus"))


class Trader extends EventScene:
	func choose(places: EventPlaces) -> bool:
		if not _stock():
			return false
		for i in 30:
			# Within a walk of home if there is a spot, further off if not.
			var s := places.road_spot([0, 1, 2, 3, 4, 5, 6, 7], num("near", 90.0), num("far", 420.0) * (1.0 + float(i) / 8.0), 40.0)
			if s.is_empty():
				continue
			var way := Vector3(cos(float(s.yaw)), 0, -sin(float(s.yaw)))
			for out: float in [11.0, -11.0, 14.0, -14.0, 18.0, -18.0]:
				var side := signf(out)
				var p: Vector3 = t.place((s.at as Vector3) + way * out)
				if places.level(p, 3.0, 0.6) and places.open(p, 4.0):
					return settle({"at": p, "yaw": atan2(-way.x * side, -way.z * side)})
		return false

	## Three tools they have not got yet, a dear one, a middling one, a cheap one.
	func _stock() -> bool:
		var can: Array = []
		for id: StringName in GameData.tools:
			if int(GameData.tool(id).get("cost", 0)) > 500 and not PlayerState.owns_tool(id):
				can.append(id)
		if can.size() < 2:
			return false
		can.sort_custom(func(a: StringName, b: StringName) -> bool: return int(GameData.tool(a).cost) > int(GameData.tool(b).cost))
		var goods: Array = []
		for k: int in ([0, can.size() / 2, can.size() - 1] if can.size() > 2 else [0, 1]):
			goods.append(String(can[k]))
		d["goods"] = goods
		return true

	func begin() -> void:
		clear_ground(place(), 6.0)

	func price(k: int) -> int:
		return int(round(float(GameData.tool(StringName(String(d.goods[k]))).cost) * num("off", 0.75) / 10.0)) * 10

	func build() -> void:
		var g := Greeble.new()
		EventProps.look_stall(g, on_ground(0, 0), 5.0)
		solid_box(Vector3(5.0, 1.1, 0.95), on_ground(0, 0.6, 0.0, 0.55))
		for k in 3:
			EventProps.look_crate(g, on_ground(-3.6, -0.6 + float(k) * 0.9, 0.2 * float(k)), 0.7)
		EventProps.look_barrel(g, on_ground(3.4, 0.2))
		mesh(g)
		person(NpcFigure.Role.LUMBERMAN, on_ground(0, -0.5))
		for k in d.goods.size():
			var id := StringName(String(d.goods[k]))
			var x := on_ground(-1.6 + 1.6 * float(k), 0.6, 0.0, 1.08)
			var show := MeshInstance3D.new()
			show.mesh = ToolModel.mesh(GameData.tool(id))
			add_child(show)
			show.transform = x * Transform3D(Basis(Vector3.BACK, 1.25), Vector3(0.25, 0.1, 0))
			var stand := post(StringName("tool%d" % k), x, Vector3(1.3, 0.8, 0.9))
			stand.name = "Goods%d" % k
			var l := Label3D.new()
			l.text = "%s\n%s" % [GameData.tool_name(id), UIKit.money(price(k))]
			l.font = UITheme.display_font()
			l.font_size = 44
			l.pixel_size = 0.0034
			l.outline_size = 10
			l.outline_modulate = Color(0.08, 0.06, 0.04)
			l.position = (x * Vector3(0, -0.45, 0.48))
			l.visibility_range_end = 30.0
			add_child(l)
		Nameplate.landmark(self, "TRAVELING TRADER", 4.6, Color(0.98, 0.84, 0.52))

	func _k(key: StringName) -> int:
		return int(String(key).trim_prefix("tool"))

	func prompt(key: StringName) -> String:
		var id := StringName(String(d.goods[_k(key)]))
		return "%s, %s instead of %s. [E] buy" % [GameData.tool_name(id), UIKit.money(price(_k(key))), UIKit.money(int(GameData.tool(id).cost))]

	func use(key: StringName, player: Player, _post: EventPost) -> String:
		var id := StringName(String(d.goods[_k(key)]))
		var kit := player.kit_of()
		if kit.owns_tool(id):
			return "you already have a %s" % GameData.tool_name(id)
		if not Economy.try_spend(price(_k(key))):
			return "%s costs %s" % [GameData.tool_name(id), UIKit.money(price(_k(key)))]
		kit.give_tool(id)
		Sfx.play(&"cash", place())
		return "%s is yours - it is on the hotbar [I]" % GameData.tool_name(id)


class Contest extends EventScene:
	const RING := 5.5
	const NAMES := ["Big Ole", "Marta", "The Dutchman"]
	var _labels: Array[Label3D] = []
	var _poll: float = 0.0
	var _crew: Array[NpcFigure] = []

	func choose(places: EventPlaces) -> bool:
		if not settle(places.open_spot(def.biomes, num("near", 130.0), num("far", 700.0), 17.0, Vector3.INF, 0.22)):
			return false
		var times: Array = []
		for k in 3:
			times.append(snappedf(rng.randf_range([170.0, 235.0, 310.0][k], [225.0, 300.0, 400.0][k]), 0.1))
		d["times"] = times
		d["stack"] = 0.0
		return true

	func begin() -> void:
		clear_ground(place(), num("radius", 30.0))
		var pts: Array = []
		for i in 16:
			var a := TAU * float(i) / 16.0
			var p := transform * Vector3(cos(a) * 21.0, 0, sin(a) * 21.0 - 4.0)
			if t.water_depth(p.x, p.z) <= 0.0 and not t.is_road(p.x, p.z):
				pts.append(t.place(p))
		grow([species("Pine"), species("Birch")], pts, true)

	func build() -> void:
		var g := Greeble.new()
		# The ring to stack in, chalked, with a rail for the crowd behind.
		for k in 30:
			var a := TAU * float(k) / 30.0
			var b := TAU * float(k + 1) / 30.0
			g.pipe(on_ground(cos(a) * RING, sin(a) * RING, 0, 0.05).origin, on_ground(cos(b) * RING, sin(b) * RING, 0, 0.05).origin, 0.07, EventProps.CANVAS, 5)
		for k in 6:
			var x := -8.0 + 3.2 * float(k)
			g.pipe(on_ground(x, -9.0).origin, on_ground(x, -9.0, 0, 1.1).origin, 0.08, EventProps.TIMBER, 7)
			if k < 5:
				g.pipe(on_ground(x, -9.0, 0, 1.0).origin, on_ground(x + 3.2, -9.0, 0, 1.0).origin, 0.06, EventProps.PALE, 7)
		for k in 2:
			var a := on_ground(-9.0 + 18.0 * float(k), -7.0, 0, 4.2).origin
			g.pipe(Vector3(a.x, ground(a.x, a.z) - 0.3, a.z), a + Vector3(0, 0.3, 0), 0.09, EventProps.TIMBER_DARK, 7)
		EventProps.look_bunting(g, on_ground(-9.0, -7.0, 0, 4.2).origin, on_ground(9.0, -7.0, 0, 4.2).origin)
		_labels = board(g, &"board", on_ground(7.5, 5.0, -0.35), "", 3.2)
		# Each rival's own stack, over to the side.
		for k in 3:
			_crew.append(person(NpcFigure.Role.LUMBERMAN, on_ground(-6.0 + 5.0 * float(k), -11.5)))
			_crew[k].has_work = false
		mesh(g)
		Nameplate.landmark(self, "LOGGING COMPETITION", 8.0, Color(0.98, 0.84, 0.52))

	## Wood of the player's standing in the ring.
	func stacked() -> float:
		var v := 0.0
		for item in laid_down(place(), RING + 0.6):
			if GameData.item(item.item_id).category == &"wood":
				v += item.volume()
		return v

	func going() -> bool:
		return d.has("t")

	func beaten() -> int:
		var n := 0
		for x: float in d.times:
			if going() and float(d.t) > x:
				n += 1
		return n

	func tick(delta: float) -> void:
		if not going():
			return
		d["t"] = float(d.t) + delta
		_poll -= delta
		if _poll > 0.0:
			return
		_poll = 0.5
		var v := snappedf(stacked(), 0.01)
		if v != float(d.stack):
			d["stack"] = v
		d["clock"] = int(float(d.t))
		if v >= num("need", 3.0):
			var rank := beaten()
			var prizes: Array = def.prizes
			var said := ["First", "Second", "Third", "Last"][rank] as String
			events.pay(int(prizes[rank]) if rank < prizes.size() else 0, "%s place in %s. The wood is yours too" % [said, UIKit.clock(float(d.t))])
			over = true
		elif float(d.t) > num("limit", 420.0):
			events.tell_all("Time is up. %s won the competition" % NAMES[0])
			over = true
		events.touch(self)

	func prompt(_key: StringName) -> String:
		if going():
			return "%.1f of %.1f m³ stacked in %s" % [float(d.stack), num("need", 3.0), UIKit.clock(float(d.t))]
		return "Fell trees and stack %.0f m³ of logs in the ring. [E] start the clock" % num("need", 3.0)

	func use(_key: StringName, _player: Player, _post: EventPost) -> String:
		if going():
			return "the clock is running"
		if stacked() > 0.05:
			return "clear the ring first: everybody starts with nothing"
		d["t"] = 0.0
		e.left = maxf(float(e.left), num("limit", 420.0) + 5.0)
		events.touch(self)
		Sfx.play(&"whoosh", place())
		return "Go!"

	func changed() -> void:
		var text := "FELL AND STACK\n%.0f m³" % num("need", 3.0)
		if going():
			text = "%s   YOU %.1f\n" % [UIKit.clock(float(d.t)), float(d.stack)]
			for k in 3:
				text += "%s %.1f  " % [["OLE", "MARTA", "DUTCH"][k], num("need", 3.0) * clampf(float(d.t) / float(d.times[k]), 0.0, 1.0)]
		for l in _labels:
			l.text = text

	func share() -> float:
		return clampf(float(d.stack) / num("need", 3.0), 0.0, 1.0) if going() else -1.0

	func line() -> String:
		if not going():
			return super.line()
		return "%.1f of %.1f m³ stacked. %d of 3 rivals are done." % [float(d.stack), num("need", 3.0), beaten()]


class RaceDay extends EventScene:
	const PAR := 11.5                   ## metres a second round the course for the full purse
	var _track: RaceTrack

	func choose(_places: EventPlaces) -> bool:
		if world.races == null or world.races.tracks.is_empty():
			return false
		var tr := world.races.tracks[rng.randi() % world.races.tracks.size()]
		d["town"] = tr.place_name
		return settle({"at": tr.global_position, "yaw": tr.global_rotation.y})

	func par(laps: int) -> float:
		return _track._length * float(laps) / PAR if _track != null else 0.0

	func build() -> void:
		_track = world.races.track(String(d.town)) if world.races != null else null
		var g := Greeble.new()
		for k in 6:
			var z := 12.0 - 9.0 * float(k)
			var here := [Vector3.ZERO, Vector3.ZERO]
			for s in 2:
				var x := (RaceTrack.HALF + 3.0) * (1.0 if s == 0 else -1.0)
				here[s] = on_ground(x, z, 0, 5.6).origin
				g.pipe(Vector3(x, ground(x, z) - 0.3, z), here[s] + Vector3(0, 0.3, 0), 0.08, EventProps.CANVAS, 7)
			EventProps.look_bunting(g, here[0], here[1], k)
		mesh(g)
		for k in 3:
			person([NpcFigure.Role.HELPER, NpcFigure.Role.MINER, NpcFigure.Role.GRANNY][k] if k < 2 else NpcFigure.Role.SHOPKEEP, on_ground(-RaceTrack.HALF - 4.5, 2.0 - 3.0 * float(k), PI * 0.5))

	func begin() -> void:
		if _track != null and not _track.finished.is_connected(_on_finished):
			_track.finished.connect(_on_finished)

	func _on_finished(_who: Variant, laps: int, total: float) -> void:
		if over:
			return
		var full := total <= par(laps)
		events.pay(int(num("reward", 0.0) * (1.0 if full else 0.35)), "Race day: %s in %s" % ["the whole purse, home" if full else "a share of the purse, home", UIKit.clock(total)])
		over = true

	func line() -> String:
		return "%s Beat %s a lap for all of it." % [super.line(), UIKit.clock(par(1))]


## Loads go missing from trucks left alone out in the country, unless they are
## locked. Nothing is lost for good: it is all at the thief's camp.
class Thief extends EventScene:
	const ALONE := 55.0
	const LOOK_AFTER := 14.0
	const MOST_TAKEN := 6
	var _watching: Dictionary = {}      ## truck -> seconds alone
	var _camp: Node3D
	var _step: float = 0.0
	var _yard: float = 0.0              ## seconds the yard has been left alone

	func choose(places: EventPlaces) -> bool:
		var s := places.open_spot([], 200.0, 700.0, 6.0, Vector3.INF, 0.3)
		if s.is_empty():
			return false
		d["hits"] = 0
		return settle(s)

	func begin() -> void:
		clear_ground(place(), 8.0)

	## Somebody walks into the camp: he is caught, and there is a bounty on him.
	func _caught() -> bool:
		if int(d.hits) == 0 or nearest(place()) > 9.0:
			return false
		events.pay(int(num("reward", 0.0)), "Caught him. Your things are here, and there was a bounty")
		over = true
		return true

	func tick(delta: float) -> void:
		if _caught():
			return
		_step += delta
		if _step < 1.0:
			return
		var dt := _step
		_step = 0.0
		for v in world.vehicles():
			if not tempting(v):
				_watching.erase(v)
				continue
			var was := float(_watching.get(v, 0.0))
			var now := was + dt
			_watching[v] = now
			if was < LOOK_AFTER and now >= LOOK_AFTER:
				events.tell_all("Somebody is looking at the load on your %s. Lock it with [F6]" % v.display_name.to_lower())
			if now >= num("every", 40.0):
				_watching.erase(v)
				steal(v)
				return
		_look_over_yard(dt)

	## A truck with the player's things on it, nobody near, not at home and not
	## locked. One lock does for the truck and what it tows.
	func tempting(v: Hauler) -> bool:
		if v.stranded or v.lead().locked or v.locked or v.driver != null or v.cargo_count() == 0:
			return false
		var p := v.global_position
		return nearest(p) > ALONE and not guarded(p)

	## In a garage, by a watchdog or under a lit lamp: left alone.
	func guarded(p: Vector3) -> bool:
		if Garage.covers(get_tree(), p) or Kennel.at(get_tree(), p) != null:
			return true
		for lamp in get_tree().get_nodes_in_group(&"yard_lamps"):
			if (lamp as Node3D).global_position.distance_to(p) < Kennel.LAMP:
				return true
		return false

	## What lies about in the yard with nobody home. In a storage bin it is safe.
	func yard_pickings() -> Array[LooseItem]:
		var out: Array[LooseItem] = []
		if nearest(world.plot.global_position) < ALONE:
			return out
		for item in world.manager.owned_items(world.plot.global_position, world.plot.half_extent * 1.4142):
			if item.state == LooseItem.State.FREE and item.carrier == null and not item.shop_stock \
					and world.plot.contains_world(item.global_position) and not guarded(item.global_position):
				out.append(item)
		return out

	func _look_over_yard(dt: float) -> void:
		var there := yard_pickings()
		if there.is_empty():
			_yard = 0.0
			return
		var was := _yard
		_yard += dt
		if was < LOOK_AFTER and _yard >= LOOK_AFTER:
			for k in get_tree().get_nodes_in_group(&"kennels"):
				(k as Kennel).bark()
			events.tell_all("Somebody is hanging about your yard. A bin, a watchdog or a lit lamp keeps your things safe")
		if _yard >= num("every_yard", 90.0):
			_yard = 0.0
			var n := _take(there)
			_robbed(n, "from your yard")

	func steal(v: Hauler) -> int:
		var load := v.cargo_list()
		v.release_load()
		var n := _take(load)
		_robbed(n, "off your %s" % v.display_name.to_lower())
		return n

	func _robbed(n: int, from: String) -> void:
		if n == 0:
			return
		d["hits"] = int(d.hits) + 1
		events.tell_all("Somebody took %d pieces %s. There are tracks leading to a camp" % [n, from])
		events.touch(self)

	func _take(load: Array[LooseItem]) -> int:
		var n := 0
		for item in load:
			if n >= MOST_TAKEN:
				break
			if not is_instance_valid(item) or item.state != LooseItem.State.FREE:
				continue
			var a := TAU * float(n) / float(MOST_TAKEN)
			var p := t.place(place() + transform.basis * Vector3(cos(a) * 3.0, 0, 3.0 + sin(a) * 2.4), 0.8)
			item.teleport(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), p))
			n += 1
		return n

	func changed() -> void:
		if int(d.hits) == 0 or _camp != null:
			return
		_camp = Node3D.new()
		add_child(_camp)
		var g := Greeble.new()
		EventProps.look_tent(g, on_ground(0, -2.0), Vector3(3.0, 2.0, 3.4), Color(0.36, 0.38, 0.28))
		EventProps.look_fire(g, on_ground(-2.6, 1.2))
		EventProps.look_crate(g, on_ground(2.5, -1.2, 0.4), 0.8)
		EventProps.look_barrel(g, on_ground(3.2, -0.5))
		_camp.add_child(g.instance("Camp"))
		var who := person(NpcFigure.Role.MINER, on_ground(-1.2, 1.0))
		who.say("All right, all right. Take it back.", 10.0)

	func where() -> Vector3:
		return place() if int(d.hits) > 0 else Vector3.INF

	func marks() -> Array:
		return [["Thief's Camp", place()]] if int(d.hits) > 0 else []

	func line() -> String:
		return super.line() if int(d.hits) == 0 else "Your load is at a camp out in the country. Go and fetch it: there is a bounty on him."
