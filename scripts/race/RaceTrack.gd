class_name RaceTrack
extends FrontierPlace

## A race track: stop on the painted grid behind the line and it counts you
## down; anyone else on the grid by then races too. Checkpoints have to be
## passed in order, so there is no cutting corners. One lap or five round a
## circuit; a hillclimb or a sprint is one run from end to end.
##
## It only watches where trucks are, and never touches how they drive. The
## host runs it; a guest's copy is told how things stand (see Races). The
## place's own space has the start line at its origin and -Z the way ahead.

const HALF := 6.5               ## the road's half width
const GATE_HALF := 10.0         ## how far off the middle still counts as through
const GRID_LONG := 15.0         ## the grid's length behind the line
const LINE_AT := 24.0           ## how far along the path the line is
const SETTLE := 1.5             ## seconds everyone stands still before the count
const LOST := 90.0              ## this far off the track is giving up
const SLOWEST := 240.0          ## seconds without a checkpoint, likewise
const SKIP := 15.0              ## moved further than this in one step: put there, not driven

static var COUNT: float = Balance.num("frontier.race_countdown_seconds", 3.0)
static var SPACING: float = Balance.num("frontier.race_checkpoint_metres", 90.0)

const STEEL := Color(0.70, 0.71, 0.70)
const TYRE := Color(0.10, 0.10, 0.11)

## Answers for the world round it: () -> Array of trucks; (Player) -> String;
## (Player, String) says something to them; (Player, Dictionary) their ghost.
var trucks: Callable
var name_of: Callable
var tell: Callable
var give_ghost: Callable
## A guest's copy: told, not deciding.
var mirror: bool = false

## Somebody finished: who, how many laps, in how many seconds.
signal finished(who: Variant, laps: int, total: float)

var loop: bool = false
var laps: int = 1
var gates: Array[Dictionary] = []       ## {at, dir}; the last is the finish
var racers: Array[Dictionary] = []
## Seconds left before the start; -1 with nobody waiting.
var count_left: float = -1.0
var on_grid: Array = []                 ## trucks standing on it
var shown: String = ""                  ## the bracket on the times board
var now: float = 0.0
## What this machine's player is racing against.
var my_ghost: Dictionary = {}

var _pts: Array = []
var _along: PackedFloat32Array = []
var _length: float = 0.0
var _still: float = 0.0
var _spent: Dictionary = {}             ## trucks that must leave the grid before starting again
var _heat: int = 0
var _look_timer: float = 0.0
var _ghost_car: GhostCar
var _gate_marks: Array[Node3D] = []
var _laps_text: Label3D
var _times_text: Label3D
var _text_key: Array = []

# --- The course ---------------------------------------------------------------------

func setup_track(p_name: String, p_terrain: Terrain, p_ground: Dictionary) -> void:
	setup_place(Look.TRACK, p_name, p_terrain, p_ground, 0)
	loop = bool(p_ground.get("loop", false))
	_pts = p_ground.path
	_along = PackedFloat32Array([0.0])
	for i in range(1, _pts.size()):
		_along.append(_along[i - 1] + (_pts[i] as Vector3).distance_to(_pts[i - 1]))
	_length = _along[_along.size() - 1]
	var course := _length if loop else _length - LINE_AT - 14.0
	var n := maxi(4, int(round(course / SPACING)))
	gates.clear()
	for k in range(1, n + 1):
		var d := LINE_AT + course * float(k) / float(n)
		gates.append({"at": point_at(d), "dir": dir_at(d)})
	var back := -dir_at(LINE_AT)
	transform = Transform3D(Basis(Vector3.UP, atan2(back.x, back.z)), point_at(LINE_AT))

func point_at(d: float) -> Vector3:
	d = fposmod(d, _length) if loop else clampf(d, 0.0, _length)
	var i := clampi(_along.bsearch(d), 1, _pts.size() - 1)
	return (_pts[i - 1] as Vector3).lerp(_pts[i], (d - _along[i - 1]) / maxf(0.001, _along[i] - _along[i - 1]))

## The way ahead there, flat.
func dir_at(d: float) -> Vector3:
	var a := point_at(d - 3.0)
	var b := point_at(d + 3.0)
	return Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()

func _off_track(p: Vector3) -> float:
	var best := INF
	for q: Vector3 in _pts:
		best = minf(best, Vector2(p.x - q.x, p.z - q.z).length_squared())
	return sqrt(best)

## How far between two points a checkpoint was crossed (0 to 1), the right way
## and between its posts; -1 if it was not.
static func crossing(gate: Dictionary, a: Vector3, b: Vector3) -> float:
	var at: Vector3 = gate.at
	var dir: Vector3 = gate.dir
	var da := (a - at).dot(dir)
	var db := (b - at).dot(dir)
	if da >= 0.0 or db < 0.0 or a.distance_to(b) > SKIP:
		return -1.0
	var u := da / (da - db)
	var p := a.lerp(b, u) - at
	return u if absf(p.dot(Vector3.UP.cross(dir))) <= GATE_HALF and absf(p.y) < 8.0 else -1.0

func in_grid(p: Vector3) -> bool:
	var q := to_local(p)
	return absf(q.x) < HALF + 0.5 and q.z > 1.0 and q.z < GRID_LONG + 1.0 and absf(q.y) < 6.0

# --- Racing -------------------------------------------------------------------------

func racer_of(truck: Node) -> Dictionary:
	for r in racers:
		if r.truck == truck:
			return r
	return {}

func _physics_process(delta: float) -> void:
	now += delta
	if mirror:
		if count_left > 0.0:
			count_left = maxf(0.0, count_left - delta)
		return
	for r in racers.duplicate():
		_follow(r)
	_watch_grid(delta)

func _watch_grid(delta: float) -> void:
	_look_timer -= delta
	if count_left < 0.0 and _look_timer > 0.0:
		return
	var gone := delta if count_left >= 0.0 else 0.1
	_look_timer = 0.1
	var here: Array = []
	var still := true
	for v: Hauler in trucks.call():
		if v.is_trailer or not in_grid(v.global_position):
			_spent.erase(v)
			continue
		if v.driver == null or _spent.has(v) or not racer_of(v).is_empty():
			continue
		here.append(v)
		still = still and v.linear_velocity.length() < 0.6
	if count_left >= 0.0:
		for v in on_grid:
			if is_instance_valid(v) and v.driver != null and not here.has(v):
				tell.call(v.driver, "False start - back behind the line")
	on_grid = here
	if here.is_empty():
		count_left = -1.0
		_still = 0.0
		return
	if count_left < 0.0:
		_still = _still + gone if still else 0.0
		if _still >= SETTLE:
			_still = 0.0
			count_left = COUNT
			shown = key_for(here[0])
		return
	count_left -= delta
	if count_left > 0.0:
		return
	count_left = -1.0
	_heat += 1
	for v: Hauler in here:
		if v.linear_velocity.length() > 2.0:
			tell.call(v.driver, "False start - stop on the grid and wait for the count")
		else:
			_start(v)
	on_grid = []

func key_for(v: Hauler) -> String:
	return RaceBook.bracket(place_name, laps, String(v.vehicle_id), int(v.part_levels.get(&"transmission", 1)))

func _start(v: Hauler) -> void:
	var r := {"truck": v, "who": v.driver, "name": String(name_of.call(v.driver)), "key": key_for(v), "laps": laps,
		"lap": 1, "gate": 0, "t0": now, "lap0": now, "done": [], "splits": [], "poses": PackedFloat32Array(),
		"last": v.global_position, "last_t": now, "moved": now, "heat": _heat, "empty": 0.0}
	racers.append(r)
	_spent[v] = true
	give_ghost.call(r.who, RaceBook.ghost(r.key, r.name))

func _drop(r: Dictionary, why: String) -> void:
	racers.erase(r)
	if is_instance_valid(r.who) and why != "":
		tell.call(r.who, "%s: %s" % [place_name, why])

func _follow(r: Dictionary) -> void:
	if not is_instance_valid(r.truck) or not is_instance_valid(r.who):
		racers.erase(r)
		return
	var v: Hauler = r.truck
	if v.driver != r.who:
		r.empty = float(r.empty) + get_physics_process_delta_time()
		if float(r.empty) > 5.0 or v.driver != null:
			_drop(r, "out of the race, you left the wheel")
			return
	else:
		r.empty = 0.0
	var p := v.global_position
	while (r.poses as PackedFloat32Array).size() / GhostCar.POSE * GhostCar.STEP <= now - float(r.lap0):
		var poses: PackedFloat32Array = r.poses
		poses.append_array(GhostCar.pose_of(v.global_transform))
		r.poses = poses
	if now - float(r.moved) > SLOWEST:
		_drop(r, "out of the race, too long without a checkpoint")
		return
	if Engine.get_physics_frames() % 30 == 0 and _off_track(p) > LOST:
		_drop(r, "out of the race, too far off the track")
		return
	# A guest's truck moves here only as word of it arrives, so the time it was
	# last somewhere else is what the crossing is measured from.
	if p.is_equal_approx(r.last):
		return
	var u := crossing(gates[int(r.gate)], r.last, p)
	if u >= 0.0:
		_passed(r, lerpf(maxf(float(r.last_t), now - 0.25), now, u))
	r.last = p
	r.last_t = now

func _passed(r: Dictionary, at: float) -> void:
	r.moved = now
	(r.splits as Array).append(snappedf(at - float(r.lap0), 0.001))
	r.gate = int(r.gate) + 1
	if int(r.gate) < gates.size():
		return
	var took := at - float(r.lap0)
	(r.done as Array).append(took)
	if RaceBook.keep_lap(r.key, r.name, took, r.splits, r.poses):
		give_ghost.call(r.who, RaceBook.ghost(r.key, r.name))
	r.gate = 0
	r.splits = []
	r.poses = PackedFloat32Array()
	r.lap0 = at
	if (r.done as Array).size() < int(r.laps):
		r.lap = int(r.lap) + 1
		tell.call(r.who, "Lap %d: %s" % [(r.done as Array).size(), RaceBook.clock(took)])
		return
	_finish(r, at - float(r.t0))

func _finish(r: Dictionary, total: float) -> void:
	racers.erase(r)
	var res := RaceBook.enter(r.key, r.name, total)
	shown = r.key
	var line := "%s in %s" % [place_name, RaceBook.clock(total)]
	if res.improved and is_finite(res.before):
		line += ", %.2f s better than your best" % (float(res.before) - total)
	elif res.improved:
		line += ", your first time here"
	else:
		line += ", your best is %s" % RaceBook.clock(res.before)
	if int(res.rank) > 0:
		line += ". Number %d in %s" % [res.rank, bracket_text(r.key)]
	tell.call(r.who, line)
	finished.emit(r.who, int(r.laps), total)
	# Whoever is still out there hears who is home.
	for other in racers:
		if other.heat == r.heat and is_instance_valid(other.who):
			tell.call(other.who, "%s finished in %s (%s)" % [r.name, RaceBook.clock(total), bracket_text(r.key)])

static func bracket_text(key: String) -> String:
	var p := RaceBook.parts(key)
	if p.is_empty():
		return ""
	return "%s, gearbox %d" % [String(GameData.vehicle(StringName(p.vehicle)).get("display_name", p.vehicle)), p.gearbox]

# --- The boards ---------------------------------------------------------------------

func laps_prompt() -> String:
	if not loop:
		return "%s: one run, start to finish. Stop on the grid to start" % place_name
	return "%s: %s - [E] race %s" % [place_name, "5 laps" if laps == 5 else "1 lap", "1 lap" if laps == 5 else "5 laps"]

func change_laps(_player: Node = null) -> String:
	if not loop:
		return "%s is one run, start to finish" % place_name
	if count_left >= 0.0:
		return "wait for the start"
	laps = 1 if laps == 5 else 5
	shown = ""
	return "%s: %s from here on" % [place_name, "5 laps" if laps == 5 else "1 lap"]

func times_prompt() -> String:
	return "Best times: %s - [E] next car and gearbox" % (bracket_text(shown) if shown != "" else "none yet")

func next_bracket(_player: Node = null) -> String:
	var all := RaceBook.brackets(place_name, laps)
	if all.is_empty():
		return "nobody has a time here yet"
	shown = all[(all.find(shown) + 1) % all.size()]
	return "best times: %s" % bracket_text(shown)

func board_text() -> String:
	if shown == "":
		var all := RaceBook.brackets(place_name, laps)
		if all.is_empty():
			return "BEST TIMES\n\nNobody yet"
		shown = all[0]
	var out := "BEST TIMES\n%s\n" % bracket_text(shown)
	var rows := RaceBook.board(shown)
	if rows.is_empty():
		out += "\nNobody yet"
	for i in mini(6, rows.size()):
		out += "\n%d  %s  %s" % [i + 1, RaceBook.clock(float(rows[i][1])), String(rows[i][0]).left(14)]
	return out

# --- What a guest is told -----------------------------------------------------------

## `id_of` gives a truck's number on the wire.
func state(id_of: Callable) -> Dictionary:
	var rs: Array = []
	for r in racers:
		if is_instance_valid(r.truck):
			rs.append({"v": id_of.call(r.truck), "n": r.name, "k": r.key, "of": r.laps, "lap": r.lap, "g": r.gate,
				"d": r.done, "s": r.splits, "a": now - float(r.t0), "b": now - float(r.lap0)})
	return {"laps": laps, "shown": shown, "c": count_left, "grid": on_grid.filter(func(v: Variant) -> bool:
		return is_instance_valid(v)).map(func(v: Node) -> int: return id_of.call(v)), "r": rs}

## The same without what changes by itself as time passes.
static func signature(s: Dictionary) -> int:
	var rs: Array = (s.r as Array).map(func(r: Dictionary) -> Array: return [r.v, r.k, r.lap, r.g, r.d])
	return hash([s.laps, s.shown, ceili(float(s.c)), s.grid, rs])

func apply(s: Dictionary, node_of: Callable) -> void:
	laps = int(s.laps)
	shown = String(s.shown)
	count_left = float(s.c)
	on_grid = (s.grid as Array).map(func(id: int) -> Variant: return node_of.call(id))
	racers.clear()
	for e: Dictionary in s.r:
		var v: Variant = node_of.call(int(e.v))
		if v != null:
			racers.append({"truck": v, "name": e.n, "key": e.k, "laps": e.of, "lap": e.lap, "gate": e.g, "done": e.d,
				"splits": e.s, "t0": now - float(e.a), "lap0": now - float(e.b)})

# --- Drawn on this machine ----------------------------------------------------------

## Shows this machine's driver their ghost and their next checkpoint.
func show_for(truck: Node3D) -> void:
	var r := racer_of(truck) if truck != null else {}
	var ghosting: bool = not r.is_empty() and not my_ghost.is_empty()
	if ghosting:
		if _ghost_car == null:
			_ghost_car = GhostCar.new()
			_ghost_car.name = "Ghost"
			_ghost_car.top_level = true
			add_child(_ghost_car)
		_ghost_car.load_lap(my_ghost)
		_ghost_car.copy(truck)
		var age := now - float(r.lap0)
		ghosting = _ghost_car.count() > 1 and age < float(my_ghost.t)
		if ghosting:
			_ghost_car.global_transform = _ghost_car.pose_at(age)
	if _ghost_car != null:
		_ghost_car.visible = ghosting
	for i in _gate_marks.size():
		_gate_marks[i].visible = not r.is_empty() and int(r.gate) == i
	var key := [laps, shown, RaceBook.version]
	if key != _text_key and _times_text != null:
		_times_text.text = board_text()
		_laps_text.text = "%s\n%s" % [place_name.to_upper(), "ONE RUN" if not loop else ("5 LAPS" if laps == 5 else "1 LAP")]
		_text_key = [laps, shown, RaceBook.version]

# --- Looks --------------------------------------------------------------------------

func _ready() -> void:
	_body = StaticBody3D.new()
	_body.name = "Structure"
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	_g = Greeble.new()
	_paint_grid()
	_look_gantry(place_name.to_upper(), Vector3.ZERO, 0.0)
	_paddock()
	add_child(_g.instance("PlaceMesh"))
	_gates()
	_tyre_walls()
	Nameplate.landmark(self, place_name.to_upper(), 11.0, Color(0.98, 0.84, 0.52))
	set_process(false)

## The road's own height at a spot in this place's space, `along` it from the line.
func _road_y(along: float) -> float:
	return point_at(LINE_AT - along).y - global_position.y

func _paint_grid() -> void:
	# A chequered line, and a box to stop in.
	for k in 26:
		for j in 2:
			_g.box(Vector3(0.5, 0.03, 0.5), Transform3D(Basis(), Vector3(-6.25 + 0.5 * k, _road_y(0.0) + 0.09, -0.25 + 0.5 * j)),
				CREAM if (k + j) % 2 == 0 else TYRE)
	for z in [2.0, 9.0]:
		for s in [-1.0, 1.0]:
			_g.box(Vector3(4.2, 0.03, 0.2), Transform3D(Basis(), Vector3(s * 3.1, _road_y(z) + 0.09, z)), CREAM)
			for e in [-2.1, 2.1]:
				_g.box(Vector3(0.2, 0.03, 1.6), Transform3D(Basis(), Vector3(s * 3.1 + e, _road_y(z + 0.8) + 0.09, z + 0.8)), CREAM)

## Painted pipe over the road with a tin board on it.
func _look_gantry(text: String, at: Vector3, yaw: float) -> void:
	var here := Transform3D(Basis(Vector3.UP, yaw), at)
	for s in [-1.0, 1.0]:
		var foot := here * Vector3(s * (HALF + 1.4), 0, 0)
		foot.y = _ground(foot.x, foot.z)
		var top := here * Vector3(s * (HALF + 1.4), 6.6, 0)
		_g.pipe(foot, top, 0.11, FADED_ORANGE, 8)
		_g.pipe(foot + here.basis * Vector3(0, 0, 1.3), here * Vector3(s * (HALF + 1.4), 4.6, 0), 0.07, FADED_ORANGE, 6)
		_look_drum(Transform3D(Basis(), foot + here.basis * Vector3(s * 0.7, 0, 0)), CREAM)
		_collider(Vector3(0.4, 7.0, 0.4), Transform3D(here.basis, foot + Vector3(0, 3.5, 0)))
	for y in [5.4, 6.6]:
		_g.pipe(here * Vector3(-HALF - 1.4, y, 0), here * Vector3(HALF + 1.4, y, 0), 0.08, FADED_ORANGE, 6)
	_g.box(Vector3(9.0, 1.15, 0.06), here * Transform3D(Basis(), Vector3(0, 6.0, 0)), CREAM)
	for y in [5.46, 6.54]:
		_g.box(Vector3(9.0, 0.09, 0.08), here * Transform3D(Basis(), Vector3(0, y, 0)), RED)
	for face in [0.0, PI]:
		_text(text, here * Transform3D(Basis(Vector3.UP, face), Vector3(0, 6.0, 0) + Basis(Vector3.UP, face) * Vector3(0, 0, 0.06)), 0.011, 8.6, RED.darkened(0.15), 260.0)

func _text(text: String, at: Transform3D, pixel: float, wide: float, color: Color, far: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.display_font()
	l.font_size = 64
	l.pixel_size = pixel
	l.outline_size = 0
	l.modulate = color
	l.width = wide / pixel
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.double_sided = false
	l.transform = at
	l.visibility_range_end = far
	add_child(l)
	return l

func _look_tyres(at: Transform3D, high: int = 3) -> void:
	for k in high:
		var c := CREAM if k == high - 1 else TYRE
		_g.prism(10, 0.42, 0.42, 0.24, at * Transform3D(Basis(), Vector3(0, 0.26 * k, 0)), c)
	_g.prism(10, 0.22, 0.22, 0.02, at * Transform3D(Basis(), Vector3(0, 0.26 * high - 0.02, 0)), Color(0.03, 0.03, 0.03))

## Planks on scaffold, four rows up.
func _look_stand(at: Transform3D) -> void:
	for k in 4:
		_g.box(Vector3(7.0, 0.08, 0.5), at * Transform3D(Basis(), Vector3(0, 0.45 + 0.4 * k, -0.7 * k)), HEARTWOOD.darkened(0.05 * (k % 2)))
		for x in [-3.2, 0.0, 3.2]:
			_g.pipe(at * Vector3(x, -0.4, -0.7 * k), at * Vector3(x, 0.42 + 0.4 * k, -0.7 * k), 0.04, STEEL, 5)

## Beside the line, where people stop: the boards, somewhere to sit, and what
## gets left about.
func _paddock() -> void:
	var earth := _earth()
	_worn([Vector2(HALF + 2.0, 14.0), Vector2(HALF + 7.0, 4.0), Vector2(HALF + 7.0, -4.0)], 5.0, earth)
	_laps_text = _board(_f(HALF + 4.6, 9.0, -PI * 0.5 + 0.35), 3.8, 1.7, 0.0058, laps_prompt, change_laps, "LapsBoard")
	_times_text = _board(_f(HALF + 6.4, 2.5, -PI * 0.5 + 0.1), 4.6, 3.0, 0.0056, times_prompt, next_bracket, "TimesBoard")
	var stand := _f(HALF + 8.5, -6.5, -PI * 0.5)
	_look_stand(stand)
	_collider(Vector3(7.0, 2.4, 2.8), stand * Transform3D(Basis(), Vector3(0, 0.6, -1.0)))
	_look_cooler(_f(HALF + 6.0, -2.0, 0.4), RED)
	_look_lawn_chair(_f(HALF + 5.4, -3.4, -1.3), FADED_ORANGE)
	for spec in [[-HALF - 3.6, 6.0, RUST], [-HALF - 4.3, 6.5, TEAL], [HALF + 3.4, 12.2, OLIVE]]:
		_look_drum(_f(spec[0], spec[1]), spec[2])
	for k in 4:
		_look_tyres(_f(-HALF - 3.4 - 0.9 * float(k % 2), 1.0 + 0.9 * float(k / 2)), 2 + k % 2)

## A plywood board on steel legs that [E] works. Its face is local +Z.
func _board(at: Transform3D, wide: float, tall: float, pixel: float, prompt: Callable, act: Callable, node_name: String) -> Label3D:
	var mid := 0.9 + tall * 0.5
	for s in [-1.0, 1.0]:
		_g.pipe(at * Vector3(s * wide * 0.42, -0.3, -0.08), at * Vector3(s * wide * 0.42, 0.9 + tall, -0.08), 0.06, STEEL, 6)
	_g.box(Vector3(wide, tall, 0.08), at * Transform3D(Basis(), Vector3(0, mid, 0)), CREAM)
	_g.box(Vector3(wide + 0.12, 0.12, 0.1), at * Transform3D(Basis(), Vector3(0, 0.9 + tall, 0)), RED)
	_g.box(Vector3(wide + 0.12, 0.08, 0.1), at * Transform3D(Basis(), Vector3(0, 0.9, 0)), RED)
	var body := RaceBoard.new()
	body.name = node_name
	body.prompt = prompt
	body.act = act
	body.collision_layer = Layers.MACHINE
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, 0.9 + tall, 0.24)
	cs.shape = box
	cs.position = Vector3(0, (0.9 + tall) * 0.5, 0)
	body.add_child(cs)
	body.transform = at
	add_child(body)
	return _text("", at * Transform3D(Basis(), Vector3(0, mid, 0.06)), pixel, wide * 0.94, Color(0.14, 0.09, 0.05), 90.0)

## Two painted posts at every checkpoint, and a lit bar over the next one,
## seen only by whoever is racing for it.
func _gates() -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.72, 0.25, 0.55)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.62, 0.18)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in gates.size():
		var at := to_local(gates[i].at)
		var dir: Vector3 = global_transform.basis.inverse() * (gates[i].dir as Vector3)
		var yaw := atan2(-dir.x, -dir.z)
		var last := i == gates.size() - 1
		_g = Greeble.new()
		if last and not loop:
			_look_gantry("FINISH", at, yaw)
		elif not last:
			for s in [-1.0, 1.0]:
				var foot := at + Basis(Vector3.UP, yaw) * Vector3(s * (HALF + 1.0), 0, 0)
				_look_post(_f(foot.x, foot.z, yaw), s)
		if not _g.is_empty():
			var mi := _g.instance("Gate%d" % (i + 1))
			mi.visibility_range_end = 450.0
			add_child(mi)
		var mark := MeshInstance3D.new()
		mark.name = "Next%d" % (i + 1)
		var bar := BoxMesh.new()
		bar.size = Vector3(HALF * 2.0 + 2.0, 0.22, 0.05)
		mark.mesh = bar
		mark.material_override = glow
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 4.6, 0))
		mark.visible = false
		add_child(mark)
		_gate_marks.append(mark)

func _look_post(at: Transform3D, side: float) -> void:
	for k in 4:
		_g.prism(8, 0.07, 0.07, 0.6, at * Transform3D(Basis(), Vector3(0, 0.6 * k - 0.2, 0)), CREAM if k % 2 == 0 else FADED_ORANGE)
	_g.box(Vector3(0.7, 0.42, 0.03), at * Transform3D(Basis(), Vector3(side * 0.42, 1.95, 0)), FADED_ORANGE)

## Tyres stacked round the outside of every bend.
func _tyre_walls() -> void:
	_g = Greeble.new()
	var d := 0.0
	while d < _length:
		var turn := dir_at(d - 8.0).signed_angle_to(dir_at(d + 8.0), Vector3.UP)
		if absf(turn) > 0.26 and (loop or (d > LINE_AT + 10.0 and d < _length - 24.0)):
			# Turning left is positive: the outside is then on the right.
			var out := dir_at(d).cross(Vector3.UP) * signf(turn)
			var p := to_local(point_at(d) + out * (HALF + 2.3))
			var clear := Vector2(p.x, p.z).length() > 22.0
			for g in gates:
				clear = clear and (g.at as Vector3).distance_to(point_at(d)) > 4.0
			if clear:
				var at := _f(p.x, p.z)
				_look_tyres(at, 3)
				_collider(Vector3(0.8, 1.0, 0.8), at * Transform3D(Basis(), Vector3(0, 0.4, 0)))
		d += 2.4
	if not _g.is_empty():
		var mi := _g.instance("Tyres")
		mi.visibility_range_end = 700.0
		add_child(mi)
