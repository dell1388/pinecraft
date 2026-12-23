class_name Settlement
extends FrontierPlace

## A small town out on the map: houses round a green with a well, lamps along
## the way in, sheds and stacks behind, and fields round it where the country
## allows. The buildings are shut: nobody goes in, so each is one solid block.
## (Low Falls Station is one too: a power house instead of homes.)

enum Style { PLASTER, LOG, BRICK, BARN, POWER }

## Walls, trim, roof, and the odd house's roof, for each style.
const COLORS := {
	Style.PLASTER: [Color(0.88, 0.82, 0.70), Color(0.34, 0.23, 0.14), Color(0.56, 0.25, 0.17), Color(0.30, 0.40, 0.44)],
	Style.LOG: [Color(0.46, 0.31, 0.19), Color(0.30, 0.20, 0.12), Color(0.28, 0.33, 0.30), Color(0.36, 0.25, 0.20)],
	Style.BRICK: [Color(0.62, 0.34, 0.25), Color(0.86, 0.80, 0.70), Color(0.30, 0.31, 0.35), Color(0.45, 0.24, 0.18)],
	Style.BARN: [Color(0.62, 0.17, 0.13), Color(0.90, 0.87, 0.80), Color(0.34, 0.30, 0.28), Color(0.44, 0.40, 0.34)],
	Style.POWER: [Color(0.62, 0.61, 0.57), Color(0.30, 0.34, 0.36), Color(0.26, 0.36, 0.38), Color(0.26, 0.36, 0.38)],
}
const LIT := Color(1.0, 0.82, 0.48)
const SOIL := Color(0.30, 0.21, 0.13)
## How far out from the middle the houses stand, as a share of the ground, and
## how far a field may lie.
const RING := 0.70
const FIELD_FROM := 14.0
const FIELD_DEEP := 26.0

var style: Style = Style.PLASTER
var houses: int = 6
var farm: bool = false
## Where each house stands, in this place's own space.
var doors: Array[Vector3] = []
## How many rows of crops were planted.
var rows: int = 0

func setup_town(p_name: String, p_terrain: Terrain, p_ground: Dictionary, spec: Dictionary) -> void:
	setup_place(Look.RANGER, p_name, p_terrain, p_ground, 0)
	style = spec.style
	houses = int(spec.houses)
	farm = bool(spec.farm)

func _ready() -> void:
	_body = StaticBody3D.new()
	_body.name = "Structure"
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	_g = Greeble.new()
	var plate := 11.0
	if style == Style.POWER:
		_power_house()
	else:
		_town()
	add_child(_g.instance("TownMesh"))
	if farm:
		_fields()
	Nameplate.landmark(self, place_name.to_upper(), plate, Color(0.98, 0.84, 0.52))
	set_process(false)

func _town() -> void:
	var radius := float(ground.reach)
	var ring := radius * RING
	var colors: Array = COLORS[style]
	var paths: Array = []
	# Round the green, leaving the side the road comes in on open.
	for k in houses:
		var a := lerpf(0.62, TAU - 0.62, (float(k) + 0.5) / float(houses))
		var at := _f(sin(a) * ring, cos(a) * ring, a + PI + _rng.randf_range(-0.12, 0.12))
		var big := k % 3 == 1
		var barn := style == Style.BARN and k % 2 == 0
		var size := Vector3(_rng.randf_range(6.4, 7.6), 3.1, _rng.randf_range(5.4, 6.2))
		if barn:
			size = Vector3(8.4, 4.6, 9.0)
		elif big:
			size = Vector3(7.2, 5.6, 6.2)
		var roof: Color = colors[3] if k % 4 == 2 else colors[2]
		_house(at, size, (colors[0] as Color).lightened(_rng.randf_range(-0.05, 0.06)), colors[1], roof, big and not barn, barn)
		var door := at * Vector3(0, 0, size.z * 0.5 + 0.8)
		doors.append(door)
		paths.append(Vector2(door.x, door.z))
		# Behind: a shed, a stack of wood or crates.
		var back := at * Vector3(size.x * 0.5 + 2.2, 0, -1.0)
		var rest := Vector3(back.x, _ground(back.x, back.z), back.z)
		if k % 3 == 0:
			_log_pile(rest, a)
		elif k % 3 == 1:
			_crate_stack(rest, 3)
		else:
			_shed(_f(back.x, back.z, a + PI), colors[1], roof)
	_well(Vector3(0, _ground(0, 0), 0))
	for a: float in [0.9, -0.9, PI]:
		var p := Vector2(sin(a), cos(a)) * 5.0
		_bench(Vector3(p.x, _ground(p.x, p.y), p.y), a + PI)
	for spot in [Vector2(-4.4, radius * 0.62), Vector2(4.4, radius * 0.62), Vector2(-7.0, -4.0), Vector2(7.0, -4.0)]:
		_lamp_post(_f(spot.x, spot.y))
	_sign(_f(6.4, radius + 1.0, -0.2), "%s. Drive slowly" % place_name)
	_bed_in(ring, paths)
	if style == Style.BARN:
		_silo(_f(-radius * 0.95, -radius * 0.55))

## One house on its footing, front to local +Z.
func _house(at: Transform3D, size: Vector3, wall: Color, trim: Color, roof: Color, tall: bool, barn: bool) -> void:
	var h := size * 0.5
	var snow := style == Style.LOG
	# Down into the ground on a slope, so no corner hangs in the air.
	_solid(Vector3(size.x + 0.3, 1.6, size.z + 0.3), at * _flat(0, 0, -0.45), STONE)
	_g.box(size, at * _flat(0, 0, h.y + 0.3), wall)
	_collider(size + Vector3(0, 0.4, 0), at * _flat(0, 0, h.y + 0.3))
	var top := size.y + 0.3
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_g.box(Vector3(0.28, size.y, 0.28), at * _flat(sx * h.x, sz * h.z, h.y + 0.3), trim)
	if style == Style.PLASTER or tall:
		for y: float in ([3.0, top - 0.15] if tall else [top - 0.15]):
			for sz: float in [-1.0, 1.0]:
				_g.box(Vector3(size.x + 0.1, 0.24, 0.14), at * _flat(0, sz * (h.z + 0.02), y), trim)
			for sx: float in [-1.0, 1.0]:
				_g.box(Vector3(0.14, 0.24, size.z + 0.1), at * _flat(sx * (h.x + 0.02), 0, y), trim)
	elif style == Style.LOG:
		for k in int(size.y / 0.42):
			for sz: float in [-1.0, 1.0]:
				_g.box(Vector3(size.x + 0.5, 0.3, 0.16), at * _flat(0, sz * (h.z + 0.04), 0.52 + float(k) * 0.42), wall.lightened(0.05 if k % 2 == 0 else -0.04))
	# The roof: two slopes with a good overhang, the gables under them.
	var pitch := 0.72 if not barn else 0.62
	var rise := tan(pitch) * h.x
	var run := h.x / cos(pitch) + 0.7
	for sx: float in [-1.0, 1.0]:
		var lean := Basis(Vector3.FORWARD, sx * pitch)
		var mid := Vector3(sx * (h.x * 0.5 + 0.25), top + rise * 0.5 - tan(pitch) * 0.25 + 0.1, 0)
		_g.box(Vector3(run, 0.2, size.z + 1.1), at * Transform3D(lean, mid), roof)
		_collider(Vector3(run, 0.2, size.z + 1.1), at * Transform3D(lean, mid))
		if snow:
			_g.box(Vector3(run * 0.92, 0.16, size.z + 0.9), at * Transform3D(lean, mid + lean * Vector3(0, 0.17, 0)), SNOW)
	_g.box(Vector3(0.34, 0.26, size.z + 1.2), at * _flat(0, 0, top + rise + 0.12), roof.darkened(0.2) if not snow else SNOW)
	for sz: float in [-1.0, 1.0]:
		_g.tri(at * Vector3(-h.x, top, sz * h.z), at * Vector3(h.x, top, sz * h.z), at * Vector3(0, top + rise, sz * h.z),
			at.basis * Vector3(0, 0, sz), wall.darkened(0.06))
	if barn:
		# Big crossed doors and a hayloft hatch.
		for sx: float in [-1.0, 1.0]:
			_g.box(Vector3(1.8, 3.2, 0.12), at * _flat(sx * 0.92, h.z + 0.06, 1.9), wall.darkened(0.2))
			for turn: float in [-1.0, 1.0]:
				_g.box(Vector3(0.18, 3.5, 0.06), at * Transform3D(Basis(Vector3.BACK, turn * 0.5), Vector3(sx * 0.92, 1.9, h.z + 0.15)), trim)
		_g.box(Vector3(1.3, 1.3, 0.12), at * _flat(0, h.z + 0.06, top + 0.5), trim)
		return
	# The door, a step up to it and a hood over it.
	_g.box(Vector3(1.4, 2.4, 0.12), at * _flat(0, h.z + 0.05, 1.5), trim)
	_g.box(Vector3(1.1, 2.15, 0.14), at * _flat(0, h.z + 0.07, 1.4), roof.lightened(0.08))
	_solid(Vector3(1.9, 0.3, 1.0), at * _flat(0, h.z + 0.6, 0.12), STONE)
	_g.box(Vector3(2.0, 0.12, 1.1), at * Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, 2.95, h.z + 0.45)), roof)
	_g.lamp(at * _flat(0.95, h.z + 0.18, 2.3))
	# Windows, lit, with shutters and a box of flowers under those in front.
	for y: float in ([1.75, 4.5] if tall else [1.75]):
		for sx: float in [-1.0, 1.0]:
			_window(at * _flat(sx * size.x * 0.31, h.z, y), trim, roof, y < 3.0 and not snow)
			_window(at * Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3(sx * h.x, y, 0)), trim, roof, false)
	# The chimney, up through the back slope.
	var c := at * Vector3(h.x * 0.45, 0, -h.z * 0.45)
	var high := top + rise + 0.7
	_g.box(Vector3(0.8, high - top + 0.6, 0.8), at * _flat(h.x * 0.45, -h.z * 0.45, (high + top) * 0.5 - 0.3), STONE.darkened(0.12))
	_g.box(Vector3(1.0, 0.2, 1.0), at * _flat(h.x * 0.45, -h.z * 0.45, high), STONE.darkened(0.25))
	if doors.size() % 2 == 0:
		_smoke(c + Vector3(0, high + 0.3, 0), 8)

func _window(at: Transform3D, trim: Color, shutter: Color, flowers: bool) -> void:
	_g.box(Vector3(1.2, 1.25, 0.1), at * _flat(0, 0.03), trim)
	_g.box(Vector3(0.95, 1.0, 0.12), at * _flat(0, 0.05), LIT, true)
	_g.box(Vector3(0.07, 1.0, 0.14), at * _flat(0, 0.06), trim)
	for sx: float in [-1.0, 1.0]:
		_g.box(Vector3(0.42, 1.2, 0.08), at * _flat(sx * 0.84, 0.05), shutter)
	if flowers:
		_g.box(Vector3(1.2, 0.24, 0.3), at * _flat(0, 0.18, -0.75), TIMBER)
		for k in 4:
			_g.box(Vector3(0.2, 0.2, 0.2), at * _flat(-0.42 + 0.28 * float(k), 0.2, -0.56),
				[Color(0.88, 0.30, 0.30), Color(0.95, 0.80, 0.30), Color(0.80, 0.45, 0.75)][k % 3])

func _shed(at: Transform3D, wall: Color, roof: Color) -> void:
	_solid(Vector3(2.6, 2.6, 2.2), at * _flat(0, 0, 1.0), wall.lightened(0.08))
	_g.box(Vector3(3.1, 0.14, 2.8), at * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 2.45, 0)), roof)
	_g.box(Vector3(1.0, 1.9, 0.08), at * _flat(0, 1.12, 1.0), wall.darkened(0.2))

func _well(at: Vector3) -> void:
	_g.prism(10, 1.15, 1.1, 0.95, Transform3D(Basis(), at), STONE)
	_g.prism(10, 0.85, 0.85, 0.02, Transform3D(Basis(), at + Vector3(0, 0.96, 0)), Color(0.08, 0.18, 0.26))
	_collider(Vector3(2.1, 1.4, 2.1), Transform3D(Basis(), at + Vector3(0, 0.6, 0)))
	for sx: float in [-1.05, 1.05]:
		_g.block(Vector3(0.16, 2.5, 0.16), at + Vector3(sx, 1.25, 0), TIMBER_DARK)
	_g.pipe(at + Vector3(-1.05, 2.0, 0), at + Vector3(1.05, 2.0, 0), 0.09, TIMBER, 6)
	for sz: float in [-1.0, 1.0]:
		_g.box(Vector3(2.7, 0.1, 1.2), Transform3D(Basis(Vector3.RIGHT, sz * 0.6), at + Vector3(0, 2.6, sz * 0.48)), COLORS[style][2])

func _lamp_post(at: Transform3D) -> void:
	_g.box(Vector3(0.16, 3.2, 0.16), at * _flat(0, 0, 1.5), TIMBER_DARK)
	_g.box(Vector3(0.7, 0.1, 0.1), at * _flat(0.3, 0, 2.95), TIMBER_DARK)
	_g.lamp(at * _flat(0.58, 0, 2.65), LIT, 0.3)
	_collider(Vector3(0.24, 3.2, 0.24), at * _flat(0, 0, 1.6))
	_firelight(at * Vector3(0.58, 2.4, 0), 9.0)

func _silo(at: Transform3D) -> void:
	_g.prism(12, 2.2, 2.2, 9.0, at * _flat(0, 0, -0.4), TIN)
	_g.prism(12, 2.35, 0.3, 1.6, at * _flat(0, 0, 8.6), RUST)
	for k in 4:
		_g.prism(12, 2.26, 2.26, 0.14, at * _flat(0, 0, 1.2 + 2.0 * float(k)), TIN.darkened(0.2))
	for turn: float in [0.0, PI * 0.25]:
		_collider(Vector3(3.9, 9.0, 3.9), at * Transform3D(Basis(Vector3.UP, turn), Vector3(0, 4.4, 0)))

# --- Fields -----------------------------------------------------------------------

## Rows of crops on the flattest open ground behind the houses: turned ridges
## lying on the land, with a fence along the outside.
func _fields() -> void:
	var g := Greeble.new()
	var from := float(ground.reach) + FIELD_FROM
	for k in 3:
		# Off to the sides and behind; the road comes in on +Z.
		var a := PI * (0.55 + 0.45 * float(k))
		var out := Vector2(sin(a), cos(a))
		var along := Vector2(out.y, -out.x)
		var kind := k % 3
		for row in int(FIELD_DEEP / 2.0):
			var line := out * (from + 2.0 * float(row))
			var run := 0
			for step in 14:
				var p := line + along * (float(step) - 6.5) * 2.6
				if not _tillable(p):
					continue
				run += 1
				_crop(g, p, atan2(along.x, along.y), kind)
			if run > 0:
				rows += 1
	if g.is_empty():
		return
	var mesh := g.instance("Crops", false)
	mesh.visibility_range_end = 520.0
	add_child(mesh)

## Dry, open and not steep.
func _tillable(p: Vector2) -> bool:
	var w := to_global(Vector3(p.x, 0, p.y))
	if terrain.is_road(w.x, w.z) or terrain.water_depth(w.x, w.z) > 0.0 or terrain.in_cave_zone(w.x, w.z):
		return false
	for near in [Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]:
		if terrain.is_road(w.x + near.x, w.z + near.y) or absf(terrain.height_at(w.x + near.x, w.z + near.y) - terrain.height_at(w.x, w.z)) > 1.3:
			return false
	return true

func _crop(g: Greeble, p: Vector2, yaw: float, kind: int) -> void:
	var dir := Vector2(sin(yaw), cos(yaw))
	var y0 := _ground(p.x - dir.x * 1.3, p.y - dir.y * 1.3)
	var y1 := _ground(p.x + dir.x * 1.3, p.y + dir.y * 1.3)
	var lie := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -atan2(y1 - y0, 2.6)), Vector3(p.x, (y0 + y1) * 0.5, p.y))
	g.box(Vector3(1.0, 0.36, 2.7), lie, SOIL)
	match kind:
		0:
			g.box(Vector3(0.7, 0.95, 2.4), lie * _flat(0, 0, 0.6), Color(0.86, 0.68, 0.27).lightened(_rng.randf_range(-0.06, 0.06)))
		1:
			for k in 3:
				g.prism(6, 0.38, 0.2, 0.34, lie * _flat(0, -0.85 + 0.85 * float(k), 0.16), Color(0.36, 0.58, 0.28).lightened(_rng.randf_range(-0.06, 0.08)))
		_:
			for k in 2:
				g.prism(5, 0.42, 0.1, 1.25, lie * _flat(0, -0.6 + 1.2 * float(k), 0.16), Color(0.30, 0.50, 0.20).lightened(_rng.randf_range(-0.05, 0.08)))
				g.box(Vector3(0.14, 0.34, 0.14), lie * _flat(0.2, -0.6 + 1.2 * float(k), 0.95), Color(0.93, 0.76, 0.26))

## Where fields may lie, for the trees to be kept off (before it is built).
static func keep_clear(t: Terrain, ground: Dictionary, front: Vector3) -> void:
	var from := float(ground.reach) + FIELD_FROM + FIELD_DEEP * 0.5
	var yaw := atan2(front.x, front.z)
	for k in 3:
		var a := PI * (0.55 + 0.45 * float(k)) + yaw
		var out := Vector3(sin(a), 0, cos(a))
		var along := Vector3(out.z, 0, -out.x)
		for s: float in [-12.0, 0.0, 12.0]:
			t.mark_blocked((ground.at as Vector3) + out * from + along * s, FIELD_DEEP * 0.5 + 2.0)

# --- The power house --------------------------------------------------------------

## An old station that still runs on the river: a concrete hall with tall lit
## windows, a transformer yard behind a fence, pipes, and a line of pylons.
func _power_house() -> void:
	var wall: Color = COLORS[style][0]
	var steel: Color = COLORS[style][1]
	var hall := _f(0, -3.0)
	_solid(Vector3(14.6, 2.0, 8.6), hall * _flat(0, 0, -0.5), wall.darkened(0.2))
	_solid(Vector3(14.0, 6.4, 8.0), hall * _flat(0, 0, 3.6), wall)
	_solid(Vector3(14.8, 0.5, 8.8), hall * _flat(0, 0, 7.0), steel)
	for k in 5:
		var x := -5.4 + 2.7 * float(k)
		_g.box(Vector3(0.5, 6.4, 0.4), hall * _flat(x - 1.35, 4.05, 3.6), wall.darkened(0.12))
		if k != 2:
			_g.box(Vector3(1.4, 3.8, 0.12), hall * _flat(x, 4.03, 3.8), steel)
			for y in 4:
				_g.box(Vector3(1.15, 0.78, 0.16), hall * _flat(x, 4.05, 2.4 + 0.92 * float(y)), LIT, true)
	_g.box(Vector3(2.2, 3.0, 0.14), hall * _flat(0, 4.04, 1.9), steel.darkened(0.2))
	_g.lamp(hall * _flat(0, 4.3, 3.9), LIT, 0.34)
	# Pipes in from the river side, and the transformers.
	for s: float in [-1.0, 1.0]:
		var a := _f(s * 3.0 - 12.0, -5.0)
		_g.pipe(a.origin + Vector3(0, 0.8, 0), hall * Vector3(s * 1.5 - 7.0, 1.2, -1.0), 0.7, RUST, 10)
	for k in 2:
		var at := _f(9.6 + 3.0 * float(k), 1.5)
		_solid(Vector3(1.8, 2.2, 1.6), at * _flat(0, 0, 0.9), steel.lightened(0.1))
		for j in 3:
			_g.prism(6, 0.14, 0.1, 0.8, at * _flat(-0.5 + 0.5 * float(j), 0, 2.0), CREAM)
	_fence_run(_f(7.6, 4.0).origin, _f(15.0, 4.0).origin)
	_fence_run(_f(15.0, 4.0).origin, _f(15.0, -2.0).origin)
	_firelight(hall * Vector3(0, 3.6, 5.6), 12.0)
	_sign(_f(-5.6, 9.5, 0.2), "Low Falls Station. High voltage")
	_bed_in(11.0, [Vector2(0, 2.0)])
