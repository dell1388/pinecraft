class_name EventSites
extends EventScene

## Somebody wants something brought to them: a town its festival, a ship its
## cargo, settlers their road and houses, a collector one perfect log, a shop
## the crates that end a shortage. Bring it to the stakes, or hand it over with
## [E] at the board. Each piece is paid for as it is taken, over the day's
## price, and there is a reward for the lot.

const PILE := 3.2
const RARE := ["Cherry Blossom", "Redwood", "Ironwood", "Desert Ironwood", "Baobab", "Frostbark", "Mahogany", "Ebony", "Spirit Tree", "Emberbark"]
const PUMPED := 3                       ## crates over what is needed

var _labels: Array[Label3D] = []
var _look: Node3D
var _drawn: Vector2i = Vector2i(-1, -1)
var _poll: float = 0.0
var _drove: Dictionary = {}
var _owed: float = 0.0
var _keeper: NpcFigure

func site() -> String:
	return String(def.site)

# --- Where and what ---------------------------------------------------------------------

func choose(places: EventPlaces) -> bool:
	if not _pick():
		return false
	var spot := {}
	match String(def.where):
		"town":
			spot = places.town_spot(8.0)
		"shore":
			spot = places.shore_spot(90.0, 1600.0, 9.0, 24.0, 1.8)
		"open":
			spot = places.open_spot(def.biomes, num("near", 150.0), num("far", 900.0), num("radius", 14.0), Vector3.INF, 0.16)
		"shop:dealer", "shop:grocery":
			var shop: Store = world.dealer_store if String(def.where) == "shop:dealer" else world.grocery_store
			if shop == null:
				return false
			spot = places.open_spot([], 20.0, 75.0, 5.0, shop.global_position)
			var from := places.open_spot([], 220.0, 750.0, 6.0)
			if from.is_empty():
				return false
			d["from"] = arr(from.at)
			d["left"] = int(def.need) + PUMPED
	return settle(spot)

func _pick() -> bool:
	match String(def.get("pick", "")):
		"lumber":
			var can: Array = []
			for w: String in EventMarket.WOODS:
				if w not in ["cherry", "ironwood"]:
					can.append(w)
			var w: String = can[rng.randi() % can.size()]
			d["want"] = {"item": "lumber_" + w}
			d["label"] = GameData.item_name(StringName("lumber_" + w)).to_lower()
		"rare":
			var here := {}
			for c in world.census():
				here[String(c.species)] = true
			var can: Array = []
			for kind: Dictionary in World.SPECIES:
				if RARE.has(kind.name) and here.has(kind.name):
					can.append(kind)
			if can.is_empty():
				return false
			var kind: Dictionary = can[rng.randi() % can.size()]
			var r := (float(kind.radius[0]) + float(kind.radius[1])) * 0.5
			# Most of a middling tree, in one piece.
			var v := PI * r * r * (float(kind.height[0]) + float(kind.height[1])) * 0.5 * 0.42
			d["want"] = {"item": String(kind.item), "least": snappedf(v, 0.01)}
			d["label"] = "%s log of %.2f m³ or more" % [GameData.item_name(kind.item).to_lower().replace(" wood", ""), v]
	return true

func stage() -> int:
	return int(d.get("stage", 0))

func want() -> Dictionary:
	if d.has("want"):
		return d.want
	if def.has("stages"):
		return def.stages[mini(stage(), def.stages.size() - 1)].want
	return def.want

func need() -> float:
	if def.has("stages"):
		return float(def.stages[mini(stage(), def.stages.size() - 1)].need) * effort()
	return num("need", 1.0)

func by_piece() -> bool:
	return String(def.get("unit", "")) == "pieces"

func share() -> float:
	var one := clampf(float(e.got) / need(), 0.0, 1.0)
	return one if not def.has("stages") else (float(stage()) + one) / float(def.stages.size())

func wants(item_id: StringName) -> bool:
	var w := want()
	var it := GameData.item(item_id)
	if it == null or over:
		return false
	if w.has("item"):
		return String(item_id) == String(w.item)
	return String(it.category) == String(w.category) and it.value_per_m3 >= float(w.get("min_rate", 0.0))

func fits(item: LooseItem) -> bool:
	return wants(item.item_id) and item.volume() >= float(want().get("least", 0.0))

func take(item: LooseItem) -> bool:
	if not fits(item):
		return false
	var v := item.volume()
	# Crates sell for little: what they are for is ending the shortage.
	if def.has("pay"):
		Economy.add_money(int(round(float(Economy.price_of(item.item_id, item.dims)) * num("pay", 1.0))))
	d["wood"] = String(item.item_id)
	world.manager.despawn(item)
	Sfx.play(&"place", place())
	e.got = snappedf(float(e.got) + (1.0 if by_piece() else v), 0.001)
	if float(e.got) >= need() - 0.001:
		if def.has("stages") and stage() + 1 < def.stages.size():
			d["stage"] = stage() + 1
			e.got = 0.0
			events.tell_all("%s: now they need %s" % [def.name, def.stages[stage()].label])
		else:
			events.pay(int(num("reward", 0.0)), "%s: done" % def.name)
			if def.has("keeps"):
				events.settle_camp(place(), float(e.yaw))
			over = true
	events.touch(self)
	return true

# --- The host's side ----------------------------------------------------------------------

func begin() -> void:
	clear_ground(place(), num("radius", 9.0) + 2.0)
	if d.has("from"):
		var from := vec(d.from)
		clear_ground(from, 6.0)
		for i in int(d.left):
			var p := t.place(from + Vector3(-1.6 + float(i % 4) * 1.05, 0, 0.6 * float(i / 4)), 0.45 + 0.75 * float(i / 4))
			world.manager.spawn(&"crate", Transform3D(Basis(Vector3.UP, 0.05 * float(i)), p), 0)

func _drop() -> Vector3:
	return t.place(transform * _pile_at())

## Where the stakes are, in this event's own space.
func _pile_at() -> Vector3:
	match site():
		"ship": return Vector3(-9.0, 0, -7.0)
		"festival": return Vector3(9.0, 0, 7.5)
		"camp": return Vector3(8.0, 0, 9.0)
	return Vector3(5.6, 0, 2.6)

func tick(delta: float) -> void:
	if def.has("toll"):
		_toll()
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.4
	# How many are still waiting where they were left: as many are put back
	# there when the game is loaded.
	if d.has("from"):
		var n := 0
		for item in world.manager._active:
			if String(item.item_id) == String(def.want.item) and item.state == LooseItem.State.FREE and EventPlaces.flat(item.global_position, vec(d.from)) < 9.0:
				n += 1
		d["left"] = mini(n, int(d.left))
	for item in laid_down(_drop(), PILE):
		if fits(item):
			take(item)
			return

## With the pumps dry, every hundred metres driven costs.
func _toll() -> void:
	for v in world.vehicles():
		if v.driver == null:
			_drove.erase(v)
			continue
		var now := v.global_position
		var step := EventPlaces.flat(now, _drove.get(v, now))
		_drove[v] = now
		if step < 5.0:
			_owed += step * num("toll", 4.0) / 100.0
	if _owed >= 5.0:
		var bill := int(_owed)
		if Economy.try_spend(mini(bill, Economy.money)):
			d["spent"] = int(d.get("spent", 0)) + bill
		_owed -= float(bill)
		events.touch(self)

# --- [E] --------------------------------------------------------------------------------------

func prompt(_key: StringName) -> String:
	if by_piece() and need() <= 1.0:
		return "Wanted: %s. [E] hand it over, or leave it inside the stakes" % d.get("label", "one log")
	return "%s: %s of %s. [E] give what you carry, or leave it inside the stakes" % [_asking(), _amount(float(e.got)), _amount(need())]

func _amount(v: float) -> String:
	return "%d" % int(v) if by_piece() else "%.1f m³" % v

func _asking() -> String:
	if d.has("label"):
		return String(d.label).capitalize()
	if def.has("stages"):
		return String(def.stages[stage()].label).capitalize()
	return {"festival": "Fine boards", "fuel": "Fuel crates", "food": "Food crates"}.get(site(), "Wanted")

func use(_key: StringName, player: Player, sink: EventPost) -> String:
	var n := player.deposit_into(sink)
	return "handed over %d" % n if n > 0 else "they need %s" % _asking().to_lower()

func line() -> String:
	var text := super.line()
	if by_piece() and need() <= 1.0:
		return text
	text += " %s: %s of %s." % [_asking(), _amount(float(e.got)), _amount(need())]
	if int(d.get("spent", 0)) > 0:
		text += " Fuel has cost %s." % UIKit.money(int(d.spent))
	return text

func marks() -> Array:
	var out := [[String(def.name), place()]]
	if d.has("from"):
		out.append(["Fuel Crates" if site() == "fuel" else "Food Crates", vec(d.from)])
	return out

# --- Looks ---------------------------------------------------------------------------------------

func build() -> void:
	var g := Greeble.new()
	var pile := _pile_at()
	pile.y = ground(pile.x, pile.z)
	EventProps.look_stakes(g, Transform3D(Basis(), pile), PILE * 0.72)
	_labels = board(g, &"board", on_ground(pile.x - 3.6, pile.z + 1.2), "", 2.8)
	var keeper_at := on_ground(pile.x - 5.4, pile.z + 0.6)
	match site():
		"ship":
			# Alongside a quay run out from the bank, her deck over it.
			var up := t.lake_level(place().x, place().z) - position.y
			var deck := maxf(0.9, up + 1.3)
			EventProps.look_quay(g, Transform3D(Basis(), Vector3(0, deck, 0)), 22.0, 4.2, deck + 5.0)
			solid_box(Vector3(4.2, 0.4, 22.0), Transform3D(Basis(), Vector3(0, deck - 0.2, 11.0)))
			# Up onto it from the bank.
			var ramp := deck - ground(0, -5.0)
			var slope := Basis(Vector3.RIGHT, -atan2(ramp, 5.0))
			var long := sqrt(25.0 + ramp * ramp)
			g.box(Vector3(4.0, 0.12, long), Transform3D(slope, Vector3(0, deck - ramp * 0.5 - 0.06, -2.5)), EventProps.TIMBER)
			solid_box(Vector3(4.0, 0.3, long), Transform3D(slope, Vector3(0, deck - ramp * 0.5 - 0.15, -2.5)))
			var ship := Node3D.new()
			ship.name = "Ship"
			ship.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.0, up - 2.0, 27.6))
			add_child(ship)
			var s := Greeble.new()
			EventProps.look_ship(s, Transform3D())
			ship.add_child(s.instance("ShipMesh"))
			solid_box(Vector3(34.0, 9.0, 7.8), Transform3D(Basis(), Vector3(1.0, up + 1.0, 27.6)))
			# Her funnel is over her stern, which this turn puts at -X.
			plume(Vector3(1.0 - 12.2, up + 9.2, 27.6), Color(0.28, 0.27, 0.27, 0.55), 26, 2.6, 2.6, 5.0)
			glow(Vector3(-6.0, up + 8.0, 22.0), Color(1.0, 0.78, 0.45), 16.0)
			for k in 3:
				EventProps.look_crate(g, on_ground(-5.0 + float(k) * 1.2, -3.2, 0.2 * float(k)), 1.0)
		"collector":
			EventProps.look_stall(g, on_ground(0, 0))
			solid_box(Vector3(4.6, 1.2, 1.0), on_ground(0, 0.6, 0.0, 0.6))
			# The plinth waiting for it, roped off.
			g.prism(16, 0.95, 0.85, 0.55, on_ground(-4.4, 1.8), EventProps.STONE.lightened(0.2))
			g.box(Vector3(1.5, 0.08, 0.7), on_ground(-4.4, 1.8, 0.0, 0.6), EventProps.RED)
			keeper_at = on_ground(0.5, -0.4)
		"fuel":
			for k in 2:
				var x := on_ground(-1.8 + float(k) * 2.4, 0)
				g.box(Vector3(1.5, 0.2, 0.9), x * EventProps.at(0, 0.1, 0), EventProps.STONE)
				g.prism(14, 0.40, 0.36, 1.45, x * EventProps.at(0, 0.2, 0), EventProps.RED)
				g.box(Vector3(0.5, 0.5, 0.06), x * EventProps.at(0, 1.25, 0.36), EventProps.CANVAS)
				g.prism(14, 0.3, 0.3, 0.18, x * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 2.0, -0.09)), EventProps.CANVAS.lightened(0.2), true)
				g.pipe(x * Vector3(0, 1.6, 0), x * Vector3(0, 1.8, 0), 0.1, EventProps.IRON, 8)
				g.pipe(x * Vector3(0.4, 1.3, 0), x * Vector3(0.62, 0.5, 0.2), 0.045, EventProps.CHAR, 6)
				solid_box(Vector3(1.4, 2.2, 0.8), x * EventProps.at(0, 1.1, 0))
			for k in 4:
				EventProps.look_barrel(g, on_ground(-4.4 + 0.75 * float(k % 2), -0.8 + 0.7 * float(k / 2)), EventProps.BLUE)
		"food":
			EventProps.look_stall(g, on_ground(0, 0))
			solid_box(Vector3(4.6, 1.2, 1.0), on_ground(0, 0.6, 0.0, 0.6))
			keeper_at = on_ground(0.5, -0.4)
	mesh(g)
	if site() != "camp":
		_keeper = person(NpcFigure.Role.SHOPKEEP, keeper_at)
	if d.has("from"):
		_look_dump()

## Where the crates were left: a sheet over a rack, a sign to say what they are.
func _look_dump() -> void:
	var holder := Node3D.new()
	holder.top_level = true
	add_child(holder)
	holder.global_transform = Transform3D(Basis(), t.place(vec(d.from)))
	var g := Greeble.new()
	EventProps.look_tent(g, EventProps.at(0, 0, -3.6, PI * 0.5), Vector3(3.2, 2.2, 3.4))
	EventProps.look_barrel(g, EventProps.at(3.0, 0, -1.5), EventProps.BLUE if site() == "fuel" else EventProps.TIMBER)
	EventProps.look_barrel(g, EventProps.at(3.6, 0, -0.9), EventProps.BLUE if site() == "fuel" else EventProps.TIMBER)
	holder.add_child(g.instance("Dump"))
	Nameplate.landmark(holder, "FUEL CRATES" if site() == "fuel" else "FOOD CRATES", 4.6, Color(0.98, 0.84, 0.52))

func changed() -> void:
	for l in _labels:
		l.text = "WANTED\n%s" % d.get("label", "one perfect log") if by_piece() and need() <= 1.0 \
			else "%s\n%s of %s" % [_asking(), _amount(float(e.got)), _amount(need())]
	var now := Vector2i(stage(), int(clampf(float(e.got) / need(), 0.0, 1.0) * 12.0))
	if now == _drawn:
		return
	if _drawn.x >= 0 and _keeper != null:
		_keeper.gesture(&"cheer")
	_drawn = now
	if site() not in ["festival", "camp"]:
		return
	if _look != null:
		_look.queue_free()
	_look = Node3D.new()
	add_child(_look)
	var it := GameData.item(StringName(String(d.get("wood", ""))))
	var wood: Color = it.color if it != null and it.category == &"lumber" else EventProps.PALE
	if site() == "festival":
		var g := Greeble.new()
		EventProps.look_bandstand(g, Transform3D(Basis(), Vector3(0, _highest(3.6), 0)), clampf(float(e.got) / need(), 0.0, 1.0), wood)
		_look.add_child(g.instance("Stand"))
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 3.5
		cyl.height = 1.6
		cs.shape = cyl
		cs.position.y = _highest(3.6) - 0.35
		body.add_child(cs)
		_look.add_child(body)
	else:
		_camp(_look, self, float(e.got) / need() if stage() == 0 else 1.0, float(e.got) / need() if stage() == 1 else 0.0, wood, true)

func _highest(r: float) -> float:
	var y := ground(0, 0)
	for k in 8:
		y = maxf(y, ground(cos(TAU * k / 8.0) * r, sin(TAU * k / 8.0) * r))
	return y

## The settlement: a road laid in stone toward the way in, cabins going up
## beside it, tents until there are houses to sleep in.
static func _camp(into: Node3D, scene: EventScene, road: float, houses: float, wood: Color, tents: bool) -> void:
	var g := Greeble.new()
	g.greys = Greeble.Stuff.STONE
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for k in int(road * 130.0):
		var z := 15.0 - 22.0 * float(k) / 130.0
		var x := r.randf_range(-1.9, 1.9)
		g.prism(6, r.randf_range(0.26, 0.42), 0.24, 0.09, scene.on_ground(x, z, r.randf() * TAU, 0.0), EventProps.STONE.lightened(r.randf_range(-0.08, 0.12)))
	var plots := [Vector3(-7.5, 0, -2.0), Vector3(7.0, 0, -3.5), Vector3(0.0, 0, -11.5)]
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	into.add_child(body)
	for k in 3:
		var p: Vector3 = plots[k]
		var up := clampf(houses * 3.0 - float(k), 0.0, 1.0)
		var yaw := atan2(-p.x, 5.0 - p.z)
		var y := maxf(scene.ground(p.x + 2.0, p.z), maxf(scene.ground(p.x - 2.0, p.z), scene.ground(p.x, p.z + 2.0)))
		var x := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, y, p.z))
		if up > 0.0:
			EventProps.look_cabin(g, x, up, wood)
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(4.8, 4.0 * up + 0.4, 5.8)
			cs.shape = box
			cs.transform = x * EventProps.at(0, box.size.y * 0.5, 0)
			body.add_child(cs)
		elif tents:
			EventProps.look_tent(g, scene.on_ground(p.x, p.z, yaw), Vector3(3.6, 2.4, 4.0), EventProps.CANVAS.darkened(0.07 * float(k)))
	EventProps.look_fire(g, scene.on_ground(1.6, 1.2))
	for k in 4:
		var a := 0.5 + float(k) * 1.4
		g.pipe(scene.on_ground(1.6 + cos(a) * 2.1 - 0.7, 1.2 + sin(a) * 2.1, 0, 0.22).origin, scene.on_ground(1.6 + cos(a) * 2.1 + 0.7, 1.2 + sin(a) * 2.1, 0, 0.22).origin, 0.2, EventProps.TIMBER, 8)
	EventProps.look_barrel(g, scene.on_ground(-3.2, 3.4))
	EventProps.look_crate(g, scene.on_ground(-4.2, 3.0, 0.3), 0.9)
	EventProps.look_crate(g, scene.on_ground(-4.1, 4.1, 0.1), 0.7)
	into.add_child(g.instance("Camp"))
	var fire := OmniLight3D.new()
	fire.light_color = Color(1.0, 0.58, 0.25)
	fire.omni_range = 9.0
	fire.light_energy = 1.6
	fire.position = scene.on_ground(1.6, 1.2, 0, 0.8).origin
	fire.distance_fade_enabled = true
	fire.distance_fade_begin = 80.0
	into.add_child(fire)
	for k in (2 if tents else 3):
		var who := scene.person([NpcFigure.Role.HELPER, NpcFigure.Role.LUMBERMAN, NpcFigure.Role.GRANNY][k],
			scene.on_ground([3.9, -1.0, 4.6][k], [2.2, 3.2, -0.4][k], [-1.9, 2.2, -0.9][k]))
		who.reparent(into, false)

## A camp that was helped, for good: its road, its cabins, its people.
static func hamlet(p_events: WorldEvents, at: Vector3, yaw: float) -> EventScene:
	var scene := EventScene.new()
	scene.setup(p_events, {"id": "settler_camp", "n": 0, "at": arr(at), "yaw": yaw, "left": 0.0, "got": 0.0, "d": {}}, WorldEvents.row("settler_camp"))
	scene.name = "Hamlet"
	p_events.add_child(scene)
	scene.stand()
	_camp(scene, scene, 1.0, 1.0, EventProps.PALE, false)
	Nameplate.landmark(scene, "SETTLEMENT", 8.0, Color(0.98, 0.84, 0.52))
	return scene
