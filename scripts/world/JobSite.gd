class_name JobSite
extends Crossing

## Where a commission is worked: the stakes and notice at the place things are
## brought to, or the thing being built there, or the warning boards either
## side of a blocked road. It takes material the way a crossing does: by hand,
## or left by the stakes, a loaded pallet too.

var task: Dictionary = {}
var book: Commissions           ## null in a test or for something left standing

func setup_task(p_task: Dictionary, p_book: Commissions, p_manager: LooseItemManager, p_terrain: Terrain) -> void:
	task = p_task
	book = p_book
	var at := JobBook.point(task.to)
	setup(Kind.PLANKS, String(task.place) if building() else String(task.title), p_manager, p_terrain, at, at + Vector3.FORWARD)
	name = "Job%d" % int(task.id)
	need = float(task.need)
	position = at
	rotation.y = float(task.yaw)
	match String(task.kind):
		"build":
			worth = {"wood": 1.0, "lumber": 1.0} if task.what == "logstore" else {"lumber": 1.0}
			wants = "logs or planks" if task.what == "logstore" else "planks"
			job = "build it"
			piles.append(at + Basis(Vector3.UP, rotation.y) * Vector3(0, 0, 4.8))
		"clear":
			wants = "road blocked"
		_:
			wants = "crates" if task.kind == "supply" else GameData.item_name(StringName(task.item))
			piles.append(at)
	for i in piles.size():
		if terrain != null:
			piles[i] = terrain.place(piles[i])

func building() -> bool:
	return String(task.kind) == "build"

func _ready() -> void:
	super._ready()
	# A crossing is there to be found; this comes and goes.
	remove_from_group(&"crossings")
	add_to_group(&"job_sites")

func done() -> bool:
	return super.done() if building() else float(task.have) >= need - 0.0005

func share() -> float:
	return super.share() if building() else JobBook.share(task)

func can_accept(item_id: StringName) -> bool:
	if done() or String(task.kind) == "clear":
		return false
	if building():
		return super.can_accept(item_id) or item_id == &"pallet"
	return item_id == &"pallet" and task.kind == "fell" or fits(item_id)

## Whether a piece is what the job is after: the very wood, as logs or planks.
func fits(item_id: StringName) -> bool:
	var want := StringName(task.item)
	if item_id == want:
		return true
	var made_of: StringName = GameData.material_of.get(want, &"")
	return made_of != &"" and GameData.material_of.get(item_id, &"") == made_of

## Everything a piece is: itself and its branches, or what a pallet carries.
static func goods_of(item: LooseItem) -> Array:
	if item.has_method(&"goods"):
		return item.call(&"goods")
	var out: Array = [{"id": item.item_id, "dims": item.dims}]
	for i in item.limbs.size():
		out.append({"id": item.item_id, "dims": item.limb_dims(i)})
	return out

func accept_item(item: LooseItem) -> bool:
	if not can_accept(item.item_id):
		return false
	var goods := goods_of(item)
	if building() and item.item_id != &"pallet":
		return super.accept_item(item)
	for g: Dictionary in goods:
		if not (super.can_accept(g.id) if building() else fits(g.id)):
			return false
	if goods.is_empty():
		return false
	var volume := 0.0
	for g: Dictionary in goods:
		var v := Solid.volume(g.dims)
		volume += v
		if building():
			WorldBuilt.add(place, g.id, v)
	manager.despawn(item)
	if not building():
		task.have = minf(need, float(task.have) + (1.0 if task.kind == "supply" else volume))
		JobBook.version += 1
	return true

func interact_prompt() -> String:
	if String(task.kind) == "clear":
		return "%s: %s" % [task.title, JobBook.progress(task)]
	if building():
		return super.interact_prompt()
	return "%s: %s - [E] hand over what you carry, or leave it between the stakes" % [task.title, JobBook.progress(task)]

func interact(player: Node) -> String:
	return "drag, winch or lift the logs and rocks off the road" if String(task.kind) == "clear" else super.interact(player)

# --- What is seen -------------------------------------------------------------------

var _drawn: String = ""

func _look(first: bool) -> void:
	_seen = WorldBuilt.version
	var is_done := done()
	if is_done and not _was_done and not first and not building():
		Sfx.play(&"cash", global_position)
	_was_done = is_done
	for l in _posts:
		l.text = "%s\n%s" % [String(task.title).to_upper(), "DONE" if is_done else ("%s  %d%%" % [wants.to_upper(), int(share() * 100.0)])]
	var laid := int(share() * 12.0)
	var sig := "%d" % laid
	if sig == _drawn:
		return
	_drawn = sig
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	if _mesh != null:
		_mesh.queue_free()
		_mesh = null
	var g := Greeble.new()
	match String(task.kind):
		"build":
			JobLooks.draw(StringName(task.what), g, _body, float(laid) / 12.0)
		"clear":
			_barriers(g)
		_:
			# What has come so far, stacked behind the stakes.
			JobLooks.draw(&"crates" if task.kind == "supply" else &"logs", g, _body, float(laid) / 12.0, JobLooks.behind(terrain, position, rotation.y))
	if not g.is_empty():
		_mesh = g.instance("Built")
		add_child(_mesh)

func _physics_process(delta: float) -> void:
	if _drawn != "%d" % int(share() * 12.0):
		_look(false)
	super._physics_process(delta)

## A warning either side of the block, by the edge of the road.
func _barriers(g: Greeble) -> void:
	for s: float in [-1.0, 1.0]:
		var at := Transform3D(Basis(), Vector3(s * 3.4, 0, s * 17.0))
		if terrain != null:
			var w := to_global(at.origin)
			at.origin.y = to_local(terrain.place(w)).y
		for x: float in [-1.0, 1.0]:
			g.box(Vector3(0.1, 1.2, 0.1), at * Transform3D(Basis(), Vector3(x, 0.6, 0)), OLD_WOOD)
		g.stripes(2.5, 0.32, at * Transform3D(Basis(), Vector3(0, 1.0, 0.08 * s)), Color(0.92, 0.44, 0.14), Color(0.93, 0.90, 0.82))
		g.box(Vector3(2.5, 0.3, 0.05), at * Transform3D(Basis(), Vector3(0, 0.55, 0)), Color(0.93, 0.90, 0.82))
		g.lamp(at * Transform3D(Basis(), Vector3(0, 1.35, 0)), Color(1.0, 0.62, 0.16), 0.2)
