class_name EventStorm
extends EventScene

## A thunderstorm. Every so often lightning comes down on a tree not far from
## somebody and splits it: the logs lie there for whoever gets to them.

var _due: float = 25.0
var _bolts: Array = []                  ## [node, seconds left]
var _drawn: int = 0

func begin() -> void:
	if not d.has("hits"):
		d["hits"] = []
	_drawn = (d.hits as Array).size()

func tick(delta: float) -> void:
	if (d.hits as Array).size() >= int(def.strikes) or float(e.left) < 20.0:
		return
	_due -= delta
	if _due > 0.0:
		return
	_due = 25.0
	strike()

## Hits a standing tree in reach. False when there is none.
func strike() -> bool:
	var people := world.players()
	if people.is_empty():
		return false
	var who: Player = people[rng.randi() % people.size()]
	var near: Array[ChoppableTree] = []
	for tree in world.trees():
		var far := EventPlaces.flat(tree.global_position, who.global_position)
		if far > 28.0 and far < 120.0 and not world.plot.contains_world(tree.global_position, 10.0) and nearest(tree.global_position) > 22.0:
			near.append(tree)
	if near.is_empty():
		return false
	var tree := near[rng.randi() % near.size()]
	var at := tree.global_position
	var tall := tree.trunk_height
	var girth := tree.trunk_radius
	var wood := tree.wood_item
	tree.fell(at + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)))
	# What the lightning split off it, thrown about.
	for k in 3:
		var a := TAU * float(k) / 3.0 + rng.randf()
		var p := at + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.5, 4.5)
		world.manager.spawn(wood, Transform3D(Basis(Vector3(sin(a), 0, -cos(a)).normalized(), PI * 0.5), t.place(p, girth + 0.4)), 0,
			Vector3.ZERO, Solid.cylinder(girth * 0.6, girth * 0.5, minf(3.0, tall * 0.35)))
	(d.hits as Array).append([snappedf(at.x, 0.1), snappedf(at.y, 0.1), snappedf(at.z, 0.1), snappedf(tall, 0.1)])
	events.tell_all("Lightning split a %s" % GameData.item_name(wood).to_lower().replace(" wood", " tree"))
	events.touch(self)
	return true

func changed() -> void:
	var hits: Array = d.get("hits", [])
	while _drawn < hits.size():
		var h: Array = hits[_drawn]
		_drawn += 1
		bolt(vec(h), float(h[3]))

func bolt(at: Vector3, tall: float) -> void:
	var g := Greeble.new()
	var last := at + Vector3(14, 95, -8)
	var steps := 11
	for k in range(1, steps + 1):
		var u := float(k) / float(steps)
		var p := (at + Vector3(14, 95, -8)).lerp(at + Vector3(0, tall * 0.4, 0), u)
		if k < steps:
			p += Vector3(rng.randf_range(-3.2, 3.2), 0, rng.randf_range(-3.2, 3.2))
		g.pipe(last, p, 0.24 * (1.0 - u * 0.5), Color(0.86, 0.92, 1.0), 5, true)
		if k % 3 == 0:
			g.pipe(p, p + Vector3(rng.randf_range(-7, 7), -7, rng.randf_range(-7, 7)), 0.09, Color(0.76, 0.85, 1.0), 4, true)
		last = p
	var node := Node3D.new()
	node.top_level = true
	add_child(node)
	node.add_child(g.instance("Bolt", false))
	_bolts.append([node, 0.35])
	events.sky.flash = 1.0
	Sfx.play(&"boom", at, 4.0, 0.8)
	Sfx.play(&"crack", at, 4.0, 0.7)
	var smoke := plume(to_local(at + Vector3(0, 0.6, 0)), Color(0.35, 0.34, 0.34, 0.5), 14, 1.4, 1.8, 3.0)
	smoke.one_shot = false
	get_tree().create_timer(20.0).timeout.connect(smoke.queue_free)

func show_tick(delta: float) -> void:
	for i in range(_bolts.size() - 1, -1, -1):
		_bolts[i][1] = float(_bolts[i][1]) - delta
		var node: Node3D = _bolts[i][0]
		node.visible = fmod(float(_bolts[i][1]), 0.14) > 0.04
		if float(_bolts[i][1]) <= 0.0:
			node.queue_free()
			_bolts.remove_at(i)

func line() -> String:
	var n := (d.get("hits", []) as Array).size()
	return super.line() if n == 0 else "%d tree%s split so far. The logs are anybody's." % [n, "" if n == 1 else "s"]

func where() -> Vector3:
	var hits: Array = d.get("hits", [])
	return vec(hits[hits.size() - 1]) if not hits.is_empty() else Vector3.INF
