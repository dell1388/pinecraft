class_name Bunkhouse
extends StaticBody3D

## Somewhere for hired hands to live. Each picks up what lies loose in the
## yard and puts it in a storage bin that has room, for a wage by the day.
## [E] sends them off or takes them on again.

static var HANDS: int = int(Balance.num("base.bunkhouse_hands", 2.0))
static var WAGE: float = Balance.num("other.hand_wage", 25.0)
static var LIFTS: float = Balance.num("base.hand_lifts", 60.0)
const PAY_EVERY := 60.0
const REACH := 1.1

var def: BuildingDef
var manager: LooseItemManager
var plot: Plot
var hired: bool = true
var broke: bool = false
var _size := Vector3(6, 3, 4)
var _owed: float = 0.0
var _pay_t: float = PAY_EVERY
var _hands: Array[Dictionary] = []      ## {who, item, bin, wait, load}

func setup(p_manager: LooseItemManager, p_def: BuildingDef, p_plot: Plot) -> void:
	manager = p_manager
	def = p_def
	plot = p_plot

func _ready() -> void:
	add_to_group(&"bunkhouses")
	collision_layer = Layers.MACHINE
	collision_mask = 0
	_size = def.footprint_world(Plot.CELL)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(_size.x - 0.2, _size.y - 0.3, _size.z - 1.2)
	cs.shape = box
	cs.position = Vector3(0, box.size.y * 0.5, 0.5)
	add_child(cs)
	add_child(_look().instance("Bunkhouse"))
	for i in HANDS:
		var who := NpcFigure.new(NpcFigure.Role.HELPER, "Yard hand")
		who.stationary = true
		add_child(who)
		who.top_level = true
		who.global_position = _door(i)
		who.ground = func(x: float, z: float) -> float:
			return plot.global_position.y + 0.02 if plot != null and plot.contains_world(Vector3(x, 0, z)) else (plot.terrain.height_at(x, z) if plot != null and plot.terrain != null else 0.0)
		_hands.append({"who": who, "item": null, "bin": null, "wait": 1.0 + float(i) * 2.0})

func _look() -> Greeble:
	var g := Greeble.new()
	var log_c := Color(0.48, 0.32, 0.20)
	var w := _size.x - 0.2
	var h := 2.2
	var z0 := -_size.z * 0.5 + 1.1
	var z1 := _size.z * 0.5 - 0.1
	for k in 9:
		var y := 0.14 + 0.25 * k
		for z in [z0, z1]:
			g.pipe(Vector3(-w * 0.5 - 0.1, y, z), Vector3(w * 0.5 + 0.1, y, z), 0.13, log_c.darkened(0.05 * (k % 3)), 8)
		for s: float in [-1.0, 1.0]:
			g.pipe(Vector3(s * w * 0.5, y + 0.12, z0 - 0.15), Vector3(s * w * 0.5, y + 0.12, z1 + 0.1), 0.13, log_c.darkened(0.05 * ((k + 1) % 3)), 8)
	# Door, two windows with light in them, a porch and a stove pipe.
	g.block(Vector3(0.95, 1.95, 0.1), Vector3(0, 0.98, z0 - 0.12), Color(0.24, 0.36, 0.30))
	for s: float in [-1.0, 1.0]:
		g.block(Vector3(0.9, 0.7, 0.08), Vector3(s * w * 0.32, 1.35, z0 - 0.12), Color(0.88, 0.84, 0.74))
		g.box(Vector3(0.74, 0.54, 0.05), Transform3D(Basis(), Vector3(s * w * 0.32, 1.35, z0 - 0.16)), Color(0.62, 0.42, 0.18), true)
		g.block(Vector3(0.05, 0.56, 0.07), Vector3(s * w * 0.32, 1.35, z0 - 0.17), Color(0.88, 0.84, 0.74))
		g.block(Vector3(0.14, 2.1, 0.14), Vector3(s * (w * 0.5 - 0.1), 1.05, -_size.z * 0.5 + 0.15), log_c)
		g.box(Vector3(w * 0.5 + 0.5, 0.1, _size.z + 0.3), Transform3D(Basis(Vector3.BACK, s * -0.32), Vector3(s * w * 0.25, h + 0.42, 0)), Color(0.36, 0.26, 0.20))
		for k in 5:
			var y := h + 0.1 + 0.16 * k
			g.block(Vector3(maxf(0.2, w * (1.0 - 0.21 * k)), 0.17, 0.1), Vector3(0, y, z0 if s < 0.0 else z1), log_c.darkened(0.1))
	g.block(Vector3(w, 0.1, 1.1), Vector3(0, 0.05, -_size.z * 0.5 + 0.55), Color(0.56, 0.42, 0.27))
	g.pipe(Vector3(w * 0.3, h + 0.2, 0.8), Vector3(w * 0.3, h + 1.35, 0.8), 0.1, Color(0.2, 0.2, 0.21), 8)
	g.block(Vector3(1.3, 0.08, 0.35), Vector3(-w * 0.32, 0.5, z0 - 0.45), log_c.lightened(0.1))
	return g

func _door(i: int) -> Vector3:
	return to_global(Vector3(-0.8 + 1.6 * float(i), 0.0, -_size.z * 0.5 - 0.5))

## How many hands live on this plot: for anything else that needs workers.
static func living(tree: SceneTree) -> int:
	var n := 0
	for b in tree.get_nodes_in_group(&"bunkhouses"):
		if (b as Bunkhouse).working():
			n += HANDS
	return n

func working() -> bool:
	return hired and not broke

func _physics_process(delta: float) -> void:
	for i in _hands.size():
		_carry(_hands[i])
	if manager == null or manager.mirror or plot == null:
		return
	_wages(delta)
	for i in _hands.size():
		_step(i, delta)

## By the minute, out of the purse. Nothing in it, and they sit down.
func _wages(delta: float) -> void:
	if not hired:
		return
	_pay_t -= delta
	if _pay_t > 0.0:
		return
	_pay_t = PAY_EVERY
	_owed += WAGE * float(HANDS) * PAY_EVERY / Economy.day_length()
	var due := int(_owed)
	if due <= 0:
		return
	broke = not Economy.try_spend(due)
	_owed -= float(due)

func _step(i: int, delta: float) -> void:
	var h := _hands[i]
	var who: NpcFigure = h.who
	if not is_instance_valid(who) or who.walking():
		return
	h.wait = float(h.wait) - delta
	if float(h.wait) > 0.0:
		return
	var item: LooseItem = h.item if is_instance_valid(h.item) else null
	if h.get("load", false):
		_put_away(h, item)
		return
	if item != null:
		# He is where it lay. Somebody may have had it first.
		if _loose(item) and flat(who.global_position, item.global_position) < REACH + 1.0:
			item.set_state(LooseItem.State.CAPTURED)
			item.collision_layer = 0
			h["load"] = true
			who.hold(Node3D.new())
			_go(who, _beside(h.bin, who.global_position))
		else:
			h.item = null
		return
	h.wait = 1.5
	if not working():
		if flat(who.global_position, _door(i)) > 1.0:
			_go(who, _door(i))
		return
	var next := _find(who.global_position)
	if next.is_empty():
		h.wait = 4.0
		if flat(who.global_position, _door(i)) > 1.0:
			_go(who, _door(i))
		return
	h.item = next.item
	h.bin = next.bin
	h.wait = 0.0
	_go(who, next.item.global_position)

func _go(who: NpcFigure, to: Vector3) -> void:
	for h in _hands:
		if h.who == who:
			h["go"] = [snappedf(to.x, 0.1), snappedf(to.z, 0.1)]
	# Top level, so the frame they walk in is the world's.
	who.walk(Vector3(to.x, who.global_position.y, to.z))

func _put_away(h: Dictionary, item: LooseItem) -> void:
	var who: NpcFigure = h.who
	who.hold(null)
	h["load"] = false
	h.item = null
	h.wait = 0.6
	if item == null or item.state != LooseItem.State.CAPTURED:
		return
	item.set_state(LooseItem.State.FREE)
	item.collision_layer = Layers.LOOSE
	if is_instance_valid(h.bin) and (h.bin as StorageBin).accept_item(item):
		Sfx.play(&"place", who.global_position, -10.0)
		return
	item.teleport(Transform3D(LooseItem.lying_basis(), who.global_position + Vector3(0, 0.6, 0)))
	h.wait = 5.0

## What a hand has in his arms goes where he goes.
func _carry(h: Dictionary) -> void:
	if not h.get("load", false) or not is_instance_valid(h.item):
		return
	var who: NpcFigure = h.who
	var item: LooseItem = h.item
	if item.state != LooseItem.State.CAPTURED:
		return
	item.teleport(Transform3D(Basis(Vector3.UP, who.global_rotation.y) * Basis(Vector3.FORWARD, PI * 0.5),
		who.global_position + Vector3(0, 1.05, 0) - who.global_transform.basis.z.normalized() * 0.45))

## Lying about in the yard, still, and light enough: not on a belt, in a truck
## or on top of something.
func _loose(item: LooseItem) -> bool:
	return item.owned and not item.shop_stock and item.state == LooseItem.State.FREE and item.carrier == null and item.holders.is_empty() \
		and item.mass <= LIFTS and item.limbs.is_empty() and item.linear_velocity.length() < 0.2 \
		and plot.contains_world(item.global_position, -0.5) and item.global_position.y - plot.global_position.y < 0.9 \
		and Bunkhouse._free_ground(plot, item.global_position)

static func _free_ground(on: Plot, p: Vector3) -> bool:
	for index: int in on.indices_at_cell(on.world_to_cell(p)):
		if index >= 0 and index < on.placed.size() and (on.placed[index].def as BuildingDef).kind != &"doodad":
			return false
	return true

func _find(from: Vector3) -> Dictionary:
	var taken := {}
	for b in get_tree().get_nodes_in_group(&"bunkhouses"):
		for h in (b as Bunkhouse)._hands:
			if is_instance_valid(h.item):
				taken[h.item] = true
	var best := {}
	var near := INF
	for item in manager.owned_items():
		if taken.has(item) or not _loose(item):
			continue
		var far := flat(from, item.global_position)
		if far >= near:
			continue
		var bin := _bin_for(item)
		if bin != null:
			near = far
			best = {"item": item, "bin": bin}
	return best

func _bin_for(item: LooseItem) -> StorageBin:
	var best: StorageBin = null
	var near := INF
	for rec in plot.placed:
		var bin := rec.node as StorageBin
		if bin == null or not bin.can_accept(item.item_id):
			continue
		var far := flat(bin.global_position, item.global_position)
		if far < near:
			near = far
			best = bin
	return best

func _beside(bin: Variant, from: Vector3) -> Vector3:
	if not is_instance_valid(bin):
		return from
	var b := bin as Node3D
	var out := from - b.global_position
	out.y = 0.0
	return b.global_position + out.normalized() * 2.0

static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _exit_tree() -> void:
	# Taken down with something in their arms: it is put down here.
	for h in _hands:
		if h.get("load", false) and is_instance_valid(h.item) and (h.item as LooseItem).state == LooseItem.State.CAPTURED:
			(h.item as LooseItem).set_state(LooseItem.State.FREE)
			(h.item as LooseItem).collision_layer = Layers.LOOSE

func interact_prompt() -> String:
	var doing := "sent home" if not hired else ("waiting to be paid" if broke else "tidying loose pieces into your storage bins")
	return "%s: %d hands, $%d a day each\n%s   [E] %s" % [def.display_name, HANDS, int(WAGE), doing, "send them home" if hired else "take them on"]

func interact(_player: Node = null) -> String:
	hired = not hired
	broke = false
	return "the hands are back at work" if hired else "the hands have the day off - no wages"

func to_dict() -> Dictionary:
	return {"hired": hired, "broke": broke, "hands": _hands.map(func(h: Dictionary) -> Array: return [h.get("go", []), h.get("load", false)])}

func from_dict(d: Dictionary) -> void:
	hired = bool(d.get("hired", true))
	broke = bool(d.get("broke", false))
	if manager == null or not manager.mirror:
		return
	# A guest's copy: the hands walk where the host's do. What they carry is
	# sent like any other piece.
	var sent: Array = d.get("hands", [])
	for i in mini(sent.size(), _hands.size()):
		var go: Array = sent[i][0]
		var h := _hands[i]
		if go.size() == 2 and h.get("go", []) != go:
			_go(h.who, Vector3(float(go[0]), 0, float(go[1])))
		if bool(sent[i][1]) != (h.who as NpcFigure).holding():
			(h.who as NpcFigure).hold(Node3D.new() if bool(sent[i][1]) else null)
