class_name Garage
extends StaticBody3D

## A roof for a truck. One left in here is safe from thieves, its engine cools
## at once, and after a few moments it has been looked over: for a good while
## after it drives out its engine takes the heat better.

static var LOOK_OVER: float = Balance.num("base.garage_seconds", 15.0)
static var LASTS: float = Balance.num("base.service_minutes", 20.0) * 60.0
static var HEAT: float = Balance.num("base.service_heat", 0.6)

var def: BuildingDef
var _size := Vector3(6, 5, 11)
var _in: Dictionary = {}           ## vehicle -> seconds stood here
var _poll: float = 0.0

func setup(p_def: BuildingDef) -> void:
	def = p_def

func _ready() -> void:
	add_to_group(&"garages")
	collision_layer = Layers.MACHINE
	collision_mask = 0
	_size = def.footprint_world(Plot.CELL)
	var w := _size.x
	var h := _size.y
	var l := _size.z
	for part in [[Vector3(0.24, h - 0.5, l - 0.4), Vector3(-w * 0.5 + 0.2, (h - 0.5) * 0.5, 0)],
			[Vector3(0.24, h - 0.5, l - 0.4), Vector3(w * 0.5 - 0.2, (h - 0.5) * 0.5, 0)],
			[Vector3(w - 0.4, h - 0.5, 0.24), Vector3(0, (h - 0.5) * 0.5, l * 0.5 - 0.3)],
			[Vector3(w, 0.3, l), Vector3(0, h - 0.35, 0)]]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = part[0]
		cs.shape = box
		cs.position = part[1]
		add_child(cs)
	add_child(_look(w, h, l).instance("Garage"))
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.86, 0.62)
	light.omni_range = 9.0
	light.light_energy = 1.1
	light.position = Vector3(0, h - 1.0, 0)
	add_child(light)

func _look(w: float, h: float, l: float) -> Greeble:
	var g := Greeble.new()
	var board := Color(0.50, 0.23, 0.16)
	var post := Color(0.86, 0.82, 0.72)
	var tin := Color(0.52, 0.54, 0.56)
	var dark := Color(0.16, 0.16, 0.17)
	g.block(Vector3(w, 0.04, l), Vector3(0, 0.02, 0), Color(0.46, 0.46, 0.45))
	var top := h - 0.55
	var n := int(top / 0.3)
	for s: float in [-1.0, 1.0]:
		for k in n:
			g.block(Vector3(0.09, 0.27, l - 0.4), Vector3(s * (w * 0.5 - 0.2), 0.18 + 0.3 * k, 0), board.darkened(0.06 * (k % 3)))
		for z in [-l * 0.5 + 0.25, 0.0, l * 0.5 - 0.3]:
			g.block(Vector3(0.24, top + 0.1, 0.24), Vector3(s * (w * 0.5 - 0.2), top * 0.5, z), post)
	for k in n:
		g.block(Vector3(w - 0.4, 0.27, 0.09), Vector3(0, 0.18 + 0.3 * k, l * 0.5 - 0.3), board.darkened(0.06 * ((k + 1) % 3)))
	# A low tin gable, ribbed, with the name over the way in.
	for s: float in [-1.0, 1.0]:
		var tilt := Transform3D(Basis(Vector3.BACK, s * -0.12), Vector3(s * w * 0.25, h - 0.3, 0))
		g.box(Vector3(w * 0.5 + 0.35, 0.08, l + 0.4), tilt, tin)
		for k in int(l / 0.9):
			g.box(Vector3(w * 0.5 + 0.35, 0.05, 0.07), tilt * Transform3D(Basis(), Vector3(0, 0.06, -l * 0.5 + 0.4 + 0.9 * k)), tin.lightened(0.08))
	g.block(Vector3(w - 0.1, 0.45, 0.16), Vector3(0, h - 0.72, -l * 0.5 + 0.2), post)
	# A bench along the back with a vice, tins and a tyre leaned on it.
	g.block(Vector3(w * 0.6, 0.1, 0.6), Vector3(0, 0.95, l * 0.5 - 0.75), Color(0.56, 0.42, 0.26))
	for x in [-w * 0.27, w * 0.27]:
		g.block(Vector3(0.1, 0.9, 0.5), Vector3(x, 0.45, l * 0.5 - 0.75), Color(0.46, 0.34, 0.22))
	g.block(Vector3(0.22, 0.2, 0.3), Vector3(-w * 0.2, 1.1, l * 0.5 - 0.8), dark)
	for k in 3:
		g.prism(8, 0.08, 0.08, 0.2, Transform3D(Basis(), Vector3(0.2 + 0.24 * k, 1.0, l * 0.5 - 0.7)), [Color(0.70, 0.20, 0.14), Color(0.86, 0.66, 0.20), Color(0.24, 0.40, 0.50)][k])
	g.prism(14, 0.42, 0.42, 0.24, Transform3D(Basis(Vector3.BACK, 1.35), Vector3(w * 0.5 - 0.5, 0.45, l * 0.5 - 1.3)), dark)
	return g

func holds(point: Vector3) -> bool:
	var p := to_local(point)
	return absf(p.x) < _size.x * 0.5 and absf(p.z) < _size.z * 0.5 and p.y > -0.5 and p.y < _size.y

## Is this spot in anybody's garage?
static func covers(tree: SceneTree, point: Vector3) -> bool:
	for g in tree.get_nodes_in_group(&"garages"):
		if (g as Garage).holds(point):
			return true
	return false

func _physics_process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.5
	var seen := {}
	for node in get_tree().get_nodes_in_group(&"vehicles"):
		var v := node as Hauler
		if v == null or v.is_trailer or v.driver != null or v.linear_velocity.length() > 0.3 or not holds(v.global_position):
			continue
		var stood := float(_in.get(v, 0.0)) + 0.5
		seen[v] = stood
		v.trail.heat = 0.0
		if stood >= LOOK_OVER and v.trail.serviced < LASTS - 5.0:
			v.trail.serviced = LASTS
			Sfx.play(&"click", global_position)
	_in = seen

func interact_prompt() -> String:
	for v: Hauler in _in:
		if is_instance_valid(v):
			return "%s\n%s" % [def.display_name, "%s: looked over, runs cooler for %d min" % [v.display_name, roundi(LASTS / 60.0)] if v.trail.serviced > 0.0
				else "%s: being looked over" % v.display_name]
	return "%s\npark a truck in here: safe from thieves, and its engine is looked over" % def.display_name
