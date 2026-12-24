class_name StorageBin
extends Node3D

## A buffer that swallows items into counters and can pour them back out.
## Useful as an automation sink and as a stockpile while prices are bad.

signal contents_changed(bin: StorageBin)

@export var building_id: StringName = &"storage"

var def: BuildingDef
var manager: LooseItemManager
var plot_id: int = 0
var contents: Array[Dictionary] = []   ## {id: StringName, dims: Dictionary}
var capacity_m3: float = 6.0

var _area: Area3D
var _area_shape: CollisionShape3D
var _output_point: Node3D
var _dispensing: Array[Dictionary] = []   ## queued {id, dims} to pour out
var _dispense_timer: float = 0.0
var _poll_timer: float = 0.0

func setup(p_manager: LooseItemManager, p_def: BuildingDef, p_plot_id: int = 0) -> void:
	manager = p_manager
	def = p_def
	building_id = p_def.id
	capacity_m3 = float(p_def.capacity)
	plot_id = p_plot_id

func _ready() -> void:
	if def == null:
		def = GameData.building(building_id)
		capacity_m3 = float(def.capacity)
	var size: Vector3 = def.footprint_world(1.0)

	var body := StaticBody3D.new()
	body.collision_layer = Layers.MACHINE
	body.collision_mask = Layers.MASK_MACHINE
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = Vector3(0, size.y * 0.5, 0)
	body.add_child(cs)
	body.add_child(_dress(size).instance("Bin"))
	add_child(body)

	_area = Area3D.new()
	_area.collision_layer = Layers.TRIGGER
	_area.collision_mask = Layers.LOOSE
	var acs := CollisionShape3D.new()
	var ab := BoxShape3D.new()
	ab.size = Vector3(size.x * 0.95, 1.2, size.z * 0.95)
	acs.shape = ab
	acs.position = Vector3(0, size.y + 0.3, 0)
	_area_shape = acs
	_area.add_child(acs)
	_area.body_entered.connect(_on_body)
	add_child(_area)

	_output_point = Node3D.new()
	_output_point.position = Vector3(0, size.y * 0.6, -size.z * 0.5 - 0.8)
	add_child(_output_point)
	set_physics_process(true)

## A ribbed steel bin with a framed hopper lip, stripes and a stencil plate.
func _dress(size: Vector3) -> Greeble:
	var g := Greeble.new()
	var body := Color(0.30, 0.38, 0.30)
	var trim := body.darkened(0.35)
	var centre := Transform3D(Basis(), Vector3(0, size.y * 0.5, 0))
	g.box(size, centre, body)
	g.frame(size, centre, 0.12, trim)
	# Ribs up each side.
	for face in 4:
		var yaw := float(face) * PI * 0.5
		var half := (size.z if face % 2 == 0 else size.x) * 0.5
		var along := (size.x if face % 2 == 0 else size.z)
		var f := Transform3D(Basis(Vector3.UP, yaw), Vector3(0, 0, 0)) * Transform3D(Basis(), Vector3(0, 0, half))
		for k in 3:
			var x := -along * 0.3 + along * 0.3 * float(k)
			g.box(Vector3(0.1, size.y * 0.8, 0.06), f * Transform3D(Basis(), Vector3(x, size.y * 0.5, 0.03)), body.lightened(0.06))
		g.stripes(along - 0.3, 0.14, f * Transform3D(Basis(), Vector3(0, 0.16, 0.0)))
	# The hopper lip on top, and a plate saying what it is.
	g.frame(Vector3(size.x * 0.9, 0.18, size.z * 0.9), Transform3D(Basis(), Vector3(0, size.y + 0.09, 0)), 0.12, Color(0.55, 0.56, 0.58))
	g.box(Vector3(size.x * 0.78, 0.04, size.z * 0.78), Transform3D(Basis(), Vector3(0, size.y + 0.01, 0)), Color(0.12, 0.12, 0.12))
	g.plate(size.x * 0.4, size.y * 0.2, Transform3D(Basis(), Vector3(0, size.y * 0.62, size.z * 0.5 + 0.03)), Color(0.85, 0.80, 0.62))
	# The dispensing port on the front, where Shift+E pours it out.
	g.box(Vector3(0.9, 0.7, 0.3), Transform3D(Basis(), Vector3(0, size.y * 0.3, -size.z * 0.5 - 0.12)), trim)
	g.box(Vector3(0.7, 0.5, 0.06), Transform3D(Basis(), Vector3(0, size.y * 0.3, -size.z * 0.5 - 0.28)), Color(0.08, 0.08, 0.08))
	return g

func count() -> int:
	return contents.size()

## Bins hold a volume, not a number of items, so one trunk fills more of a bin
## than one billet does.
func stored_m3() -> float:
	var total := 0.0
	for entry in contents:
		total += Solid.volume(entry.dims)
	return total

func can_accept(_item_id: StringName) -> bool:
	return stored_m3() < capacity_m3

func accept_item(item: LooseItem) -> bool:
	if not can_accept(item.item_id):
		return false
	contents.append({"id": item.item_id, "dims": item.dims.duplicate(), "owned": item.owned, "claim": item.claim})
	# Branches on a trunk go in with it, and come out as pieces of their own.
	for i in item.limbs.size():
		contents.append({"id": item.item_id, "dims": item.limb_dims(i), "owned": item.owned, "claim": item.claim})
	manager.despawn(item)
	contents_changed.emit(self)
	return true

func _on_body(body: Node) -> void:
	var item := body as LooseItem
	if item == null or item.state != LooseItem.State.FREE:
		return
	if not Trigger.contains_point(_area_shape, item.global_position, 0.25):
		return
	accept_item(item)

## Queue everything (or one kind) to be poured back out of the front port.
func dispense_all(item_id: StringName = &"") -> int:
	var keep: Array[Dictionary] = []
	var queued := 0
	for entry in contents:
		if item_id != &"" and entry.id != item_id:
			keep.append(entry)
			continue
		_dispensing.append(entry)
		queued += 1
	contents = keep
	contents_changed.emit(self)
	return queued

func _physics_process(delta: float) -> void:
	_poll_timer -= delta
	if _poll_timer <= 0.0:
		_poll_timer = 0.25
		for body in Trigger.bodies_inside(_area, _area_shape):
			_on_body(body)
	if _dispensing.is_empty():
		return
	_dispense_timer -= delta
	if _dispense_timer > 0.0:
		return
	_dispense_timer = 0.12       # paced so a full bin cannot spike the solver
	var entry: Dictionary = _dispensing.pop_front()
	var origin := _output_point.global_transform
	var out := manager.spawn(entry.id, Transform3D(LooseItem.lying_basis(origin.basis.get_euler().y),
		origin.origin), plot_id, -global_transform.basis.z * 1.5, entry.dims,
		bool(entry.get("owned", false)))
	if out != null:
		out.claim = String(entry.get("claim", ""))

func summary() -> String:
	if contents.is_empty():
		return "Storage: empty (0.0/%.1f m3)" % capacity_m3
	var counts: Dictionary = {}
	for entry in contents:
		counts[entry.id] = int(counts.get(entry.id, 0)) + 1
	var parts: Array[String] = []
	for k in counts:
		parts.append("%s x%d" % [GameData.item_name(k), int(counts[k])])
	return "Storage (%.2f/%.1f m3): %s" % [stored_m3(), capacity_m3, ", ".join(parts)]

func to_dict() -> Dictionary:
	var out: Array = []
	for entry in contents:
		out.append({"id": String(entry.id), "dims": Solid.to_dict(entry.dims),
			"owned": bool(entry.get("owned", false)), "claim": String(entry.get("claim", ""))})
	return {"contents": out}

func from_dict(d: Dictionary) -> void:
	contents.clear()
	for entry in d.get("contents", []):
		contents.append({"id": StringName(entry.get("id", "")),
			"dims": Solid.from_dict(entry.get("dims", {})),
			"owned": bool(entry.get("owned", false)), "claim": String(entry.get("claim", ""))})
	contents_changed.emit(self)
