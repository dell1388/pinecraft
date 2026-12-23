class_name Settlement
extends FrontierPlace

## A small town out on the map, of the 1970s back country: clapboard and brick
## ranch houses, a main street of shops, cabins under sheet iron, a farm. Each
## has its own arrangement, with lamps, power poles, and fields round it where
## the country allows. The buildings are shut: nobody goes in, so each is one
## solid block. (Low Falls Station is one too: a power house instead of homes.)

enum Style { GREEN, CABINS, STREET, FARM, SHORE, POWER }
enum Build { RANCH, BRICK, SHOP, CABIN, BARN, FARMHOUSE }

## Where each building stands, in metres from the middle with the road coming
## in on +Z: x, z, the way its front faces in degrees (0 is +Z), what it is,
## which of the town's paints it wears, and a shop's sign.
const PLANS := {
	# Homes round a green, the water tower over it.
	Style.GREEN: [[-19, 12, 78, Build.RANCH, 0], [-22, -7, 98, Build.RANCH, 1], [-9, -23, 12, Build.RANCH, 2],
		[10, -22, -14, Build.RANCH, 3], [21, -5, -96, Build.RANCH, 1], [19, 14, -84, Build.RANCH, 0]],
	# Cabins anyhow among the snow, wherever there was room.
	Style.CABINS: [[-15, 14, 52, Build.CABIN, 0], [-20, -9, 110, Build.CABIN, 1], [-2, -13, -8, Build.CABIN, 0],
		[13, -22, -30, Build.CABIN, 2], [21, 2, -118, Build.CABIN, 1], [-14, -24, 25, Build.CABIN, 2]],
	# Shops down both sides of a main street, homes at the far end.
	Style.STREET: [[-13, 13, 90, Build.SHOP, 0, "HARDWARE"], [-13, 1, 90, Build.SHOP, 1, "BARBER"], [-13, -11, 90, Build.SHOP, 2, "FEED & SEED"],
		[13, 9, -90, Build.SHOP, 2, "DINER"], [13, -3, -90, Build.SHOP, 0, "RADIO & TV"],
		[14, -19, -90, Build.BRICK, 1], [-8, -26, 0, Build.BRICK, 0]],
	# A farmyard: the big barn at its head, the house to one side.
	Style.FARM: [[3, -20, 0, Build.BARN, 0], [-20, 3, 90, Build.FARMHOUSE, 1], [20, -5, -90, Build.BARN, 0],
		[-17, -17, 45, Build.CABIN, 2]],
	# A single line of houses facing the way to the water.
	Style.SHORE: [[-24, 9, 60, Build.RANCH, 0], [-17, -9, 36, Build.RANCH, 1], [-2, -17, 8, Build.RANCH, 2],
		[14, -13, -24, Build.RANCH, 3], [24, 3, -58, Build.RANCH, 0]],
	Style.POWER: [],
}
## The paints a town has to choose from, and its trim and its roofs.
const PAINT := {
	Style.GREEN: [Color(0.62, 0.74, 0.70), Color(0.86, 0.78, 0.54), Color(0.80, 0.60, 0.50), Color(0.66, 0.72, 0.80)],
	Style.CABINS: [Color(0.46, 0.31, 0.19), Color(0.40, 0.27, 0.17), Color(0.52, 0.36, 0.22)],
	Style.STREET: [Color(0.58, 0.31, 0.23), Color(0.66, 0.48, 0.34), Color(0.50, 0.28, 0.22)],
	Style.FARM: [Color(0.62, 0.17, 0.13), Color(0.90, 0.88, 0.82), Color(0.52, 0.46, 0.38)],
	Style.SHORE: [Color(0.66, 0.66, 0.60), Color(0.48, 0.56, 0.58), Color(0.72, 0.66, 0.54), Color(0.54, 0.60, 0.50)],
	Style.POWER: [Color(0.62, 0.61, 0.57)],
}
const ROOFS := {
	Style.GREEN: [Color(0.42, 0.34, 0.28), Color(0.34, 0.38, 0.36)],
	Style.CABINS: [Color(0.44, 0.47, 0.48), Color(0.46, 0.28, 0.20)],
	Style.STREET: [Color(0.34, 0.33, 0.33), Color(0.40, 0.30, 0.24)],
	Style.FARM: [Color(0.52, 0.55, 0.56), Color(0.50, 0.28, 0.20)],
	Style.SHORE: [Color(0.50, 0.54, 0.55), Color(0.46, 0.27, 0.19)],
	Style.POWER: [Color(0.26, 0.36, 0.38)],
}
const WHITE := Color(0.88, 0.86, 0.80)
const DARK_GLASS := Color(0.2, 0.26, 0.3)
const STEEL := Color(0.52, 0.55, 0.55)
const LIT := Color(1.0, 0.82, 0.48)
const LAMPLIT := Color(0.42, 0.29, 0.13)    ## a room with the lamp on, seen by day
const SOIL := Color(0.30, 0.21, 0.13)
## How far out from a town's ground a field may lie.
const FIELD_FROM := 14.0
const FIELD_DEEP := 26.0

var style: Style = Style.GREEN
var houses: int = 0
var farm: bool = false
## Where each front door is, in this place's own space.
var doors: Array[Vector3] = []
## How many rows of crops were planted.
var rows: int = 0

func setup_town(p_name: String, p_terrain: Terrain, p_ground: Dictionary, spec: Dictionary) -> void:
	setup_place(Look.RANGER, p_name, p_terrain, p_ground, 0)
	style = spec.style
	houses = (PLANS[style] as Array).size()
	farm = bool(spec.farm)

func _ready() -> void:
	_body = StaticBody3D.new()
	_body.name = "Structure"
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	_g = Greeble.new()
	if style == Style.POWER:
		_power_house()
	else:
		_town()
	add_child(_g.instance("TownMesh"))
	if farm:
		_fields()
	Nameplate.landmark(self, place_name.to_upper(), 16.0 if style == Style.GREEN else 11.0, Color(0.98, 0.84, 0.52))
	set_process(false)

func _town() -> void:
	var radius := float(ground.reach)
	var paths: Array = []
	for p: Array in PLANS[style]:
		var at := _f(p[0], p[1], deg_to_rad(p[2]))
		var paint: Color = (PAINT[style][p[4]] as Color).lightened(_rng.randf_range(-0.03, 0.03))
		var roof: Color = ROOFS[style][doors.size() % 2]
		var deep := 0.0
		match int(p[3]):
			Build.RANCH:
				deep = _ranch(at, paint, roof, false)
			Build.BRICK:
				deep = _ranch(at, paint, roof, true)
			Build.SHOP:
				deep = _shop(at, paint, String(p[5]))
			Build.CABIN:
				deep = _cabin_home(at, paint, roof)
			Build.BARN:
				deep = _barn(at, paint, roof)
			Build.FARMHOUSE:
				deep = _farmhouse(at, paint, roof)
		var door := at * Vector3(0, 0, deep * 0.5 + 0.9)
		doors.append(door)
		paths.append(Vector2(door.x, door.z))
	match style:
		Style.GREEN:
			_water_tower(_f(-1.0, -5.0))
			for a: float in [0.8, -0.8]:
				_bench(Vector3(sin(a) * 7.0, _ground(sin(a) * 7.0, cos(a) * 7.0), cos(a) * 7.0), a + PI)
			_poles([Vector2(27, 24), Vector2(29, 4), Vector2(26, -16), Vector2(2, -31)])
		Style.CABINS:
			_hand_pump(_f(3.0, 3.0, 0.5))
			for spot in [Vector3(-9.0, 21.0, 0.3), Vector3(6.0, -20.0, 1.2), Vector3(21.0, 11.0, 0.9)]:
				_log_pile(Vector3(spot.x, _ground(spot.x, spot.y), spot.y), spot.z)
			_shed(_f(-24.0, 4.0, 1.4), PAINT[style][1], ROOFS[style][0])
		Style.STREET:
			_poles([Vector2(-7.4, 28), Vector2(-7.4, 7), Vector2(-7.4, -5), Vector2(-7.4, -18)])
			_crate_stack(_f(-20.0, -17.0).origin, 3)
			_look_drum(_f(20.0, 2.6), RUST)
			_bench(_f(7.6, 3.0).origin, -PI * 0.5)
		Style.FARM:
			_silo(_f(15.0, -22.0))
			_hand_pump(_f(-9.0, 9.0, 1.0))
			_shed(_f(-24.0, -8.0, PI * 0.5), PAINT[style][1], ROOFS[style][0])
			_crate_stack(_f(13.0, 5.0).origin, 3)
			_fence_run(_f(10.0, 20.0).origin, _f(24.0, 12.0).origin)
			_poles([Vector2(-11, 28), Vector2(-26, 14), Vector2(-29, -4)])
		Style.SHORE:
			for spot in [Vector3(-7.0, 1.0, 0.5), Vector3(8.0, -3.0, -0.9)]:
				_look_boat(_flat_on(spot))
				_collider(Vector3(1.9, 1.0, 4.6), _flat_on(spot) * _flat(0, 0, 0.4))
			_hand_pump(_f(1.0, 4.0))
			_poles([Vector2(-31, 12), Vector2(-25, -12), Vector2(-8, -26), Vector2(12, -23), Vector2(29, -8)])
	for spot in [Vector2(-5.0, radius * 0.72), Vector2(5.0, radius * 0.45), Vector2(-5.0, 2.0)]:
		_lamp_post(_f(spot.x, spot.y))
	var board := {Style.GREEN: 6.6, Style.CABINS: -6.4, Style.STREET: 7.4, Style.FARM: -7.2, Style.SHORE: -6.8}
	var side := float(board[style])
	_sign(_f(side, radius + (4.0 if style in [Style.STREET, Style.SHORE] else -1.0), -0.2 * signf(side)), "%s. Drive slowly" % place_name)
	_bed_in(radius * 0.7, paths)

func _flat_on(spot: Vector3) -> Transform3D:
	return _f(spot.x, spot.y, spot.z, 0.08)

# --- Buildings ----------------------------------------------------------------------
# Each stands on `at` with its front to local +Z, and gives back how deep it is.

## Boards, or bricks, on a footing that goes down into a slope.
func _walls(at: Transform3D, size: Vector3, wall: Color, brick: bool) -> void:
	_solid(Vector3(size.x + 0.3, 1.6, size.z + 0.3), at * _flat(0, 0, -0.5), STONE)
	_g.stuff = Greeble.Stuff.STONE if brick else Greeble.Stuff.WOOD
	_g.box(size, at * _flat(0, 0, size.y * 0.5 + 0.3), wall)
	_collider(size, at * _flat(0, 0, size.y * 0.5 + 0.3))
	if brick:
		for k in int(size.y / 0.3):
			_g.box(Vector3(size.x + 0.03, 0.03, size.z + 0.03), at * _flat(0, 0, 0.5 + 0.3 * float(k)), wall.lightened(0.22))
	else:
		# The laps of the clapboard, and white boards at the corners.
		for k in int(size.y / 0.36):
			_g.box(Vector3(size.x + 0.05, 0.035, size.z + 0.05), at * _flat(0, 0, 0.6 + 0.36 * float(k)), wall.darkened(0.14))
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				_g.box(Vector3(0.2, size.y, 0.2), at * _flat(sx * size.x * 0.5, sz * size.z * 0.5, size.y * 0.5 + 0.3), WHITE)
	_g.stuff = Greeble.Stuff.AUTO

## Two shallow slopes of sheet iron or shingle, the ridge along the front.
func _low_roof(at: Transform3D, size: Vector3, wall: Color, roof: Color, tilt: float, over: float = 0.7) -> float:
	var foot := size.y + 0.34
	var half := size.z * 0.5
	var rise := tan(tilt) * half
	var run := (half + over) / cos(tilt)
	_g.stuff = Greeble.Stuff.SHEET
	for s: float in [-1.0, 1.0]:
		var slope := at * Transform3D(Basis(Vector3.RIGHT, s * tilt), Vector3(0, foot + rise - tan(tilt) * (half + over) * 0.5, s * (half + over) * 0.5))
		_g.box(Vector3(size.x + over * 1.6, 0.12, run + 0.06), slope, roof)
		_collider(Vector3(size.x + over * 1.6, 0.12, run), slope)
	_g.stuff = Greeble.Stuff.WOOD
	_g.box(Vector3(size.x + over * 1.6 + 0.04, 0.1, 0.3), at * _flat(0, 0, foot + rise + 0.05), roof.darkened(0.2))
	for s: float in [-1.0, 1.0]:
		var x := s * size.x * 0.5
		_g.tri(at * Vector3(x, foot - 0.06, -half), at * Vector3(x, foot - 0.06, half), at * Vector3(x, foot + rise - 0.04, 0), at.basis * Vector3(s, 0, 0), wall.darkened(0.05))
		_g.box(Vector3(size.x + over * 1.6, 0.2, 0.06), at * _flat(0, s * (half + over + 0.02), foot - tan(tilt) * over - 0.02), WHITE)
	_g.stuff = Greeble.Stuff.AUTO
	return foot + rise

## A white frame round glass, lit from inside or not.
func _pane(at: Transform3D, size: Vector2, panes: int, lit: bool) -> void:
	_g.stuff = Greeble.Stuff.AUTO if lit else Greeble.Stuff.GLASS
	_g.box(Vector3(size.x, size.y, 0.06), at, LAMPLIT if lit else DARK_GLASS, lit)
	_g.stuff = Greeble.Stuff.WOOD
	for s: float in [-1.0, 1.0]:
		_g.box(Vector3(size.x + 0.2, 0.11, 0.13), at * _flat(0, 0.03, s * size.y * 0.5), WHITE)
		_g.box(Vector3(0.11, size.y, 0.12), at * _flat(s * size.x * 0.5, 0.03), WHITE)
	for k in range(1, panes):
		_g.box(Vector3(0.06, size.y, 0.09), at * _flat(-size.x * 0.5 + size.x * float(k) / float(panes), 0.03), WHITE)
	_g.stuff = Greeble.Stuff.AUTO

func _door(at: Transform3D, color: Color) -> void:
	_g.stuff = Greeble.Stuff.WOOD
	_g.box(Vector3(1.25, 2.3, 0.1), at * _flat(0, 0.02, 1.45), WHITE)
	_g.box(Vector3(1.0, 2.1, 0.14), at * _flat(0, 0.03, 1.35), color)
	_g.stuff = Greeble.Stuff.AUTO
	_g.box(Vector3(0.07, 0.07, 0.1), at * _flat(0.36, 0.12, 1.3), STEEL)
	_solid(Vector3(1.7, 0.3, 0.9), at * _flat(0, 0.5, 0.12), STONE)
	_g.lamp(at * _flat(0.9, 0.12, 2.2))

## Low and long: a picture window, a porch on posts, and a carport at one end.
func _ranch(at: Transform3D, wall: Color, roof: Color, brick: bool) -> float:
	var n := doors.size()
	var size := Vector3(9.6, 2.9, 6.6)
	var flip := -1.0 if n % 2 == 0 else 1.0
	_walls(at, size, wall, brick)
	var top := _low_roof(at, size, WHITE if brick else wall, roof, 0.27)
	var front := size.z * 0.5
	var door := at * _flat(0, front)
	_door(door, [Color(0.62, 0.28, 0.16), Color(0.28, 0.42, 0.38), Color(0.76, 0.56, 0.20)][n % 3])
	_pane(at * _flat(flip * 2.9, front + 0.02, 1.85), Vector2(2.5, 1.35), 3, n % 3 != 1)
	_pane(at * _flat(-flip * 2.9, front + 0.02, 2.05), Vector2(1.3, 0.95), 2, n % 2 == 0)
	for x: float in [-2.6, 2.4]:
		_pane(at * Transform3D(Basis(Vector3.UP, PI), Vector3(x, 2.05, -front - 0.02)), Vector2(1.3, 0.95), 2, x > 0.0)
	# The porch: a lean-to roof out over the door and the big window.
	var px := flip * 1.7
	_g.stuff = Greeble.Stuff.SHEET
	_g.box(Vector3(6.0, 0.08, 1.7), at * Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(px, 2.72, front + 0.95)), roof.lightened(0.05))
	_g.stuff = Greeble.Stuff.WOOD
	for x: float in [-2.8, 0.0, 2.8]:
		if absf(px + x) > 1.0:
			_g.box(Vector3(0.12, 2.8, 0.12), at * _flat(px + x, front + 1.65, 1.25), WHITE)
	# The carport: a flat roof on posts beside the house.
	var cx := -flip * (size.x * 0.5 + 1.9)
	_g.stuff = Greeble.Stuff.SHEET
	_g.box(Vector3(3.8, 0.1, 5.6), at * _flat(cx, 0, 2.62), roof)
	_collider(Vector3(3.8, 0.1, 5.6), at * _flat(cx, 0, 2.62))
	_g.stuff = Greeble.Stuff.AUTO
	for z: float in [-2.6, 2.6]:
		_g.box(Vector3(0.1, 3.0, 0.1), at * _flat(cx - flip * 1.8, z, 1.1), STEEL)
		_collider(Vector3(0.14, 3.0, 0.14), at * _flat(cx - flip * 1.8, z, 1.1))
	_aerial(at * _flat(flip * 3.4, -0.4, top - 0.15))
	_g.pipe(at * Vector3(-flip * 2.2, top - 0.6, -1.4), at * Vector3(-flip * 2.2, top + 0.6, -1.4), 0.14, STEEL.darkened(0.25), 8)
	if n % 2 == 0:
		_smoke(at * Vector3(-flip * 2.2, top + 0.8, -1.4), 6)
	_propane(at * Transform3D(Basis(), Vector3(flip * 2.0, 0, -front - 1.3)))
	_mailbox(at * _flat(-flip * 2.0, front + 4.4), roof)
	return size.z

## A shop on a main street: a square brick front, a wide window under an
## awning, a painted board, and rooms over it.
func _shop(at: Transform3D, wall: Color, says: String) -> float:
	var n := doors.size()
	var tall := n % 2 == 0
	var size := Vector3(10.4, 6.4 if tall else 4.3, 8.4)
	var front := size.z * 0.5
	_walls(at, size, wall, true)
	_g.stuff = Greeble.Stuff.STONE
	_g.box(Vector3(size.x + 0.3, 0.4, size.z + 0.3), at * _flat(0, 0, size.y + 0.4), wall.lightened(0.25))
	_g.stuff = Greeble.Stuff.AUTO
	_collider(Vector3(size.x + 0.3, 0.4, size.z + 0.3), at * _flat(0, 0, size.y + 0.4))
	_door(at * _flat(0, front), Color(0.24, 0.36, 0.34))
	for s: float in [-1.0, 1.0]:
		_pane(at * _flat(s * 3.0, front + 0.02, 1.65), Vector2(3.4, 1.9), 3, n % 3 == 0)
	var awn := [Color(0.70, 0.24, 0.16), Color(0.24, 0.42, 0.40), Color(0.80, 0.56, 0.20)][n % 3] as Color
	_g.stuff = Greeble.Stuff.CLOTH
	for k in 14:
		_g.box(Vector3(9.8 / 14.0, 0.05, 1.5), at * Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(-4.55 + 0.7 * float(k), 2.86, front + 0.7)), awn if k % 2 == 0 else CREAM)
	_g.stuff = Greeble.Stuff.WOOD
	_g.box(Vector3(7.0, 0.85, 0.12), at * _flat(0, front + 0.08, 3.78), awn.darkened(0.25))
	_g.stuff = Greeble.Stuff.AUTO
	var l := Label3D.new()
	l.text = says
	l.font = UITheme.display_font()
	l.font_size = 64
	l.pixel_size = 0.0085
	l.outline_size = 0
	l.modulate = CREAM
	l.double_sided = false
	l.transform = at * _flat(0, front + 0.16, 3.78)
	l.visibility_range_end = 140.0
	add_child(l)
	if tall:
		for x: float in [-3.2, 0.0, 3.2]:
			_pane(at * _flat(x, front + 0.02, 5.35), Vector2(1.2, 1.4), 1, x > 1.0)
		_aerial(at * _flat(2.6, -2.0, size.y + 0.6))
	for x: float in [-2.6, 2.6]:
		_pane(at * Transform3D(Basis(Vector3.UP, PI), Vector3(x, 2.3, -front - 0.02)), Vector2(1.2, 1.0), 2, false)
	_g.block(Vector3(1.3, 0.8, 1.1), at * Vector3(-2.6, size.y + 1.0, -1.6), STEEL)
	return size.z

## A log cabin under sheet iron, with the snow lying on it.
func _cabin_home(at: Transform3D, wall: Color, roof: Color) -> float:
	var n := doors.size()
	var size := Vector3(6.8 + 0.8 * float(n % 3), 2.8, 5.6)
	var front := size.z * 0.5
	_solid(Vector3(size.x + 0.3, 1.6, size.z + 0.3), at * _flat(0, 0, -0.5), STONE)
	_solid(size, at * _flat(0, 0, size.y * 0.5 + 0.3), wall)
	_g.stuff = Greeble.Stuff.WOOD
	for k in int(size.y / 0.36):
		var y := 0.5 + 0.36 * float(k)
		for s: float in [-1.0, 1.0]:
			_g.pipe(at * Vector3(-size.x * 0.5 - 0.3, y, s * front), at * Vector3(size.x * 0.5 + 0.3, y, s * front), 0.18, wall.lightened(0.05 if k % 2 == 0 else -0.04), 7)
			_g.pipe(at * Vector3(s * size.x * 0.5, y + 0.18, -front - 0.3), at * Vector3(s * size.x * 0.5, y + 0.18, front + 0.3), 0.18, wall, 7)
	_g.stuff = Greeble.Stuff.AUTO
	var top := _low_roof(at, size, wall, roof, 0.5)
	if style == Style.CABINS:
		var half := front + 0.7
		for s: float in [-1.0, 1.0]:
			_g.box(Vector3(size.x + 0.5, 0.14, half / cos(0.5) * 0.7), at * Transform3D(Basis(Vector3.RIGHT, s * 0.5), Vector3(0, top - tan(0.5) * half * 0.38 + 0.12, s * half * 0.38)), SNOW)
	_door(at * _flat(0, front + 0.14), Color(0.34, 0.24, 0.16))
	for s: float in [-1.0, 1.0]:
		_pane(at * _flat(s * size.x * 0.32, front + 0.17, 1.85), Vector2(1.0, 0.9), 2, (n + int(s)) % 3 != 0)
	_g.pipe(at * Vector3(size.x * 0.28, top - 1.0, -1.2), at * Vector3(size.x * 0.28, top + 0.7, -1.2), 0.15, STEEL.darkened(0.3), 8)
	if n % 2 == 0:
		_smoke(at * Vector3(size.x * 0.28, top + 0.9, -1.2), 8)
	return size.z

## Two floors of white boards with a porch right along the front.
func _farmhouse(at: Transform3D, wall: Color, roof: Color) -> float:
	var size := Vector3(9.0, 5.4, 7.0)
	var front := size.z * 0.5
	_walls(at, size, wall, false)
	var top := _low_roof(at, size, wall, roof, 0.55, 0.5)
	_door(at * _flat(0, front), Color(0.28, 0.40, 0.36))
	for x: float in [-3.0, 3.0]:
		_pane(at * _flat(x, front + 0.02, 1.85), Vector2(1.4, 1.4), 2, x > 0.0)
	for x: float in [-3.0, 0.0, 3.0]:
		_pane(at * _flat(x, front + 0.02, 4.45), Vector2(1.0, 1.3), 2, x < 0.0)
	for s: float in [-1.0, 1.0]:
		for y: float in [1.9, 4.45]:
			_pane(at * Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * (size.x * 0.5 + 0.02), y, 0.6)), Vector2(1.0, 1.3), 2, y < 2.0)
	_g.stuff = Greeble.Stuff.SHEET
	_g.box(Vector3(size.x + 0.4, 0.08, 2.3), at * Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 3.05, front + 1.05)), roof)
	_g.stuff = Greeble.Stuff.WOOD
	_solid(Vector3(size.x, 0.9, 2.0), at * _flat(0, front + 1.0, -0.22), TIMBER)
	for x: float in [-4.3, -1.5, 1.5, 4.3]:
		_g.box(Vector3(0.14, 2.7, 0.14), at * _flat(x, front + 1.9, 1.55), WHITE)
	_g.stuff = Greeble.Stuff.AUTO
	_g.box(Vector3(0.8, 2.2, 0.8), at * _flat(2.4, -1.5, top - 0.2), Color(0.50, 0.28, 0.22))
	_smoke(at * Vector3(2.4, top + 1.1, -1.5), 8)
	_aerial(at * _flat(-3.2, 0, top - 0.1))
	_propane(at * Transform3D(Basis(), Vector3(-2.0, 0, -front - 1.3)))
	_mailbox(at * _flat(3.0, front + 5.0), roof)
	return size.z + 2.0

func _barn(at: Transform3D, wall: Color, roof: Color) -> float:
	var size := Vector3(9.0, 4.6, 10.0)
	var front := size.z * 0.5
	_walls(at, size, wall, false)
	# The gable faces the yard: the roof turned a quarter round.
	var turned := Vector3(size.z, size.y, size.x)
	var top := _low_roof(at * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), turned, wall, roof, 0.6)
	_g.stuff = Greeble.Stuff.WOOD
	for sx: float in [-1.0, 1.0]:
		_g.box(Vector3(1.8, 3.2, 0.12), at * _flat(sx * 0.92, front + 0.1, 1.9), wall.darkened(0.2))
		for turn: float in [-1.0, 1.0]:
			_g.box(Vector3(0.18, 3.5, 0.06), at * Transform3D(Basis(Vector3.BACK, turn * 0.5), Vector3(sx * 0.92, 1.9, front + 0.19)), WHITE)
	_g.box(Vector3(1.3, 1.3, 0.12), at * _flat(0, front + 0.06, size.y + 1.0), WHITE)
	_g.stuff = Greeble.Stuff.AUTO
	_g.lamp(at * _flat(0, front + 0.3, 4.0))
	_g.prism(8, 0.4, 0.4, 0.6, at * _flat(0, 0, top), STEEL)
	return size.z

# --- Round the houses -----------------------------------------------------------------

func _aerial(at: Transform3D) -> void:
	_g.pipe(at.origin, at * Vector3(0, 1.9, 0), 0.03, STEEL, 5)
	_g.pipe(at * Vector3(0, 1.75, -0.7), at * Vector3(0, 1.75, 0.7), 0.02, STEEL, 4)
	for k in 5:
		var w := 0.62 - 0.08 * float(k)
		_g.pipe(at * Vector3(-w, 1.75, -0.6 + 0.3 * float(k)), at * Vector3(w, 1.75, -0.6 + 0.3 * float(k)), 0.015, STEEL, 4)

func _propane(at: Transform3D) -> void:
	_g.pipe(at * Vector3(-0.9, 0.85, 0), at * Vector3(0.9, 0.85, 0), 0.42, WHITE, 12)
	for s: float in [-1.0, 1.0]:
		_g.block(Vector3(0.14, 0.9, 0.7), at * Vector3(s * 0.6, 0.1, 0), STONE)
	_collider(Vector3(1.9, 1.4, 0.9), at * _flat(0, 0, 0.6))

func _mailbox(at: Transform3D, color: Color) -> void:
	var y := _ground(at.origin.x, at.origin.z) - at.origin.y
	_g.box(Vector3(0.1, 1.3, 0.1), at * _flat(0, 0, y + 0.55), TIMBER)
	_g.box(Vector3(0.24, 0.26, 0.52), at * _flat(0, 0, y + 1.25), STEEL.lightened(0.15))
	_g.box(Vector3(0.03, 0.2, 0.08), at * _flat(0.14, 0.1, y + 1.4), RED)

## Power poles in a line with the wires hung between them.
func _poles(spots: Array) -> void:
	var tops: Array = []
	for i in spots.size():
		var p: Vector2 = spots[i]
		var near: Vector2 = spots[i + 1] if i + 1 < spots.size() else spots[i - 1]
		var at := _f(p.x, p.y, atan2(near.x - p.x, near.y - p.y))
		_g.pipe(at * Vector3(0, -0.6, 0), at * Vector3(0, 7.6, 0), 0.14, TIMBER_DARK, 8)
		_g.box(Vector3(2.0, 0.14, 0.12), at * _flat(0, 0, 7.0), TIMBER_DARK)
		_collider(Vector3(0.3, 7.6, 0.3), at * _flat(0, 0, 3.8))
		var ends: Array = []
		for x: float in [-0.85, 0.85]:
			_g.prism(6, 0.07, 0.05, 0.18, at * _flat(x, 0, 7.07), CREAM)
			ends.append(at * Vector3(x, 7.24, 0))
		if i % 2 == 1:
			_g.prism(10, 0.26, 0.26, 0.8, at * _flat(0.36, 0, 5.8), STEEL)
		tops.append(ends)
	for i in tops.size() - 1:
		for s in 2:
			# Whichever end is the nearer, so the wires do not cross.
			var a: Vector3 = tops[i][s]
			var b: Vector3 = tops[i + 1][s]
			var last := a
			for k in range(1, 7):
				var u := float(k) / 6.0
				var q := a.lerp(b, u) - Vector3(0, 0.9 * 4.0 * u * (1.0 - u), 0)
				_g.pipe(last, q, 0.018, Color(0.1, 0.1, 0.1), 3)
				last = q

## A tank on four legs with the town's name round it.
func _water_tower(at: Transform3D) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_g.pipe(at * Vector3(sx * 2.3, -0.4, sz * 2.3), at * Vector3(sx * 1.6, 9.0, sz * 1.6), 0.13, STEEL, 8)
			_collider(Vector3(0.5, 9.0, 0.5), at * _flat(sx * 2.0, sz * 2.0, 4.5))
		for y: float in [3.0, 6.0]:
			var r := 2.3 - 0.7 * y / 9.0
			_g.pipe(at * Vector3(-r, y, sx * r), at * Vector3(r, y, sx * r), 0.06, STEEL, 6)
			_g.pipe(at * Vector3(sx * r, y, -r), at * Vector3(sx * r, y, r), 0.06, STEEL, 6)
	_g.pipe(at * Vector3(0, 0, 0), at * Vector3(0, 9.0, 0), 0.16, STEEL, 8)
	_g.prism(16, 2.4, 2.4, 3.2, at * _flat(0, 0, 9.0), Color(0.66, 0.76, 0.76))
	_g.prism(16, 2.6, 0.2, 1.1, at * _flat(0, 0, 12.2), RUST)
	_g.prism(16, 2.5, 2.5, 0.12, at * _flat(0, 0, 8.95), STEEL)
	_collider(Vector3(4.2, 4.2, 4.2), at * _flat(0, 0, 11.0))
	for turn: float in [0.0, PI]:
		var l := Label3D.new()
		l.text = place_name.to_upper()
		l.font = UITheme.display_font()
		l.font_size = 64
		l.pixel_size = 0.0075
		l.outline_size = 0
		l.modulate = Color(0.16, 0.20, 0.22)
		l.double_sided = false
		l.transform = at * Transform3D(Basis(Vector3.UP, turn), Basis(Vector3.UP, turn) * Vector3(0, 10.7, 2.46))
		l.visibility_range_end = 200.0
		add_child(l)

func _hand_pump(at: Transform3D) -> void:
	_solid(Vector3(1.6, 0.5, 1.6), at * _flat(0, 0, 0.02), STONE)
	_g.pipe(at * Vector3(0, 0.2, 0), at * Vector3(0, 1.25, 0), 0.1, Color(0.24, 0.38, 0.34), 8)
	_g.pipe(at * Vector3(0, 1.0, 0), at * Vector3(0, 0.9, 0.42), 0.05, Color(0.24, 0.38, 0.34), 6)
	_g.pipe(at * Vector3(0, 1.25, 0.1), at * Vector3(0, 0.75, -0.65), 0.03, STEEL, 5)
	_collider(Vector3(0.4, 1.3, 0.4), at * _flat(0, 0, 0.8))

func _shed(at: Transform3D, wall: Color, roof: Color) -> void:
	_solid(Vector3(2.6, 2.6, 2.2), at * _flat(0, 0, 1.0), wall.lightened(0.08))
	_g.box(Vector3(3.1, 0.14, 2.8), at * Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0, 2.45, 0)), roof)
	_g.box(Vector3(1.0, 1.9, 0.08), at * _flat(0, 1.12, 1.0), wall.darkened(0.2))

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
	var wall: Color = PAINT[style][0]
	var steel := Color(0.30, 0.34, 0.36)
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
