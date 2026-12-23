class_name FrontierPlace
extends Wayside

## One of the newer places (see Frontier): the mine camp, the oasis, the
## ranger station and the rest, and the way in to each grove of good wood.
##
## One function draws each object (`_look_<thing>`), in the space given to it,
## and draws only: what is solid is added beside it by the place's own layout.
## Local +Z is the way in.

enum Look { MINE_CAMP, OASIS, RANGER, CARAVAN, SHRINE, DOCK, DIG, RAVEN, BEAVER, ROOTS, CINDER, NEEDLE }

const LOG_WALL := Color(0.45, 0.30, 0.18)
const SNOW := Color(0.93, 0.95, 0.98)
const SAND_ROCK := Color(0.74, 0.50, 0.32)
const RED := Color(0.72, 0.20, 0.15)
const BLUE := Color(0.24, 0.36, 0.58)
const BRASS := Color(0.78, 0.62, 0.28)
const ROOT := Color(0.40, 0.28, 0.18)
## Clear height and width under the Needle's Eye.
const EYE_HEIGHT := 3.7
const EYE_WIDTH := 5.0
## The root path: how wide, and how far it winds either side of straight.
const ROOT_WIDTH := 4.0
const ROOT_WIND := 7.0

var look: Look = Look.MINE_CAMP
## What the ground pass made here (Terrain.works_done).
var ground: Dictionary = {}

func setup_place(p_look: Look, p_name: String, p_terrain: Terrain, p_ground: Dictionary, reward: int) -> void:
	setup(Kind.CAMP, p_name, hash(p_name), reward)
	look = p_look
	terrain = p_terrain
	ground = p_ground

func _ready() -> void:
	_body = StaticBody3D.new()
	_body.name = "Structure"
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	_g = Greeble.new()
	var plate := 7.0
	match look:
		Look.MINE_CAMP:
			_mine_camp()
			plate = 12.0
		Look.OASIS:
			_oasis()
		Look.RANGER:
			_ranger()
			plate = 13.0
		Look.CARAVAN:
			_caravan()
		Look.SHRINE:
			_shrine()
		Look.DOCK:
			_dock()
		Look.DIG:
			_dig()
		Look.RAVEN:
			_raven()
		Look.BEAVER:
			_beaver()
		Look.ROOTS:
			_roots()
		Look.CINDER:
			_cinder()
		Look.NEEDLE:
			_needle()
			plate = 14.0
	if not _g.is_empty():
		add_child(_g.instance("PlaceMesh"))
	Nameplate.landmark(self, place_name.to_upper(), plate, Color(0.98, 0.84, 0.52))
	set_process(_flag != null)

# --- Helpers --------------------------------------------------------------------

## Here it is warmer (over 0) or cooler (under 0) than the country round it.
func _climate(at: Vector3, shift: float, radius: float) -> void:
	var zone := Node3D.new()
	zone.name = "Climate"
	zone.position = at
	zone.set_meta("climate_shift", shift)
	zone.set_meta("climate_radius", radius)
	zone.add_to_group(&"climate_zone")
	add_child(zone)

func _f(x: float, z: float, yaw: float = 0.0, y: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))

func _on_land(x: float, z: float, yaw: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, _ground(x, z), z))

func _sign(at: Transform3D, text: String, wide: float = 3.0) -> void:
	_look_board(at, wide)
	_collider(Vector3(wide, 2.4, 0.2), at * Transform3D(Basis(), Vector3(0, 1.2, 0)))
	for face in [1.0, -1.0]:
		var l := Label3D.new()
		l.text = text
		l.font = UITheme.display_font()
		l.font_size = 64
		l.pixel_size = 0.0052
		l.outline_size = 0
		l.modulate = Color(0.14, 0.09, 0.05)
		l.width = wide / l.pixel_size * 0.92
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.double_sided = false
		l.transform = at * Transform3D(Basis(Vector3.UP, 0.0 if face > 0.0 else PI), Vector3(0, 1.85, face * 0.09))
		l.visibility_range_end = 90.0
		add_child(l)

func _banner(at: Vector3, color: Color) -> void:
	_g.pipe(at, at + Vector3(0, 5.2, 0), 0.07, TIMBER_DARK, 6)
	_collider(Vector3(0.2, 5.0, 0.2), Transform3D(Basis(), at + Vector3(0, 2.5, 0)))
	_flag = Node3D.new()
	_flag.position = at + Vector3(0, 4.9, 0)
	add_child(_flag)
	var g := Greeble.new()
	_look_banner(g, color)
	_flag.add_child(g.instance("Banner"))

# --- Objects ----------------------------------------------------------------------

func _look_board(at: Transform3D, wide: float) -> void:
	for s in [-1.0, 1.0]:
		_g.box(Vector3(0.14, 2.5, 0.14), at * Transform3D(Basis(), Vector3(s * wide * 0.42, 1.25, 0)), TIMBER_DARK)
	_g.box(Vector3(wide, 1.05, 0.12), at * Transform3D(Basis(), Vector3(0, 1.85, 0)), Color(0.80, 0.66, 0.42))

func _look_banner(g: Greeble, color: Color) -> void:
	g.box(Vector3(1.0, 0.06, 0.06), Transform3D(Basis(), Vector3(0.5, 0.05, 0)), TIMBER_DARK)
	g.box(Vector3(0.86, 1.9, 0.03), Transform3D(Basis(), Vector3(0.52, -0.95, 0)), color)
	g.box(Vector3(0.86, 0.14, 0.035), Transform3D(Basis(), Vector3(0.52, -1.6, 0)), BRASS)
	g.box(Vector3(0.4, 0.4, 0.035), Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(0.52, -0.85, 0)), BRASS)

func _look_barrel(at: Transform3D) -> void:
	_g.prism(9, 0.34, 0.40, 0.5, at, TIMBER.lightened(0.05))
	_g.prism(9, 0.40, 0.34, 0.5, at * Transform3D(Basis(), Vector3(0, 0.5, 0)), TIMBER.lightened(0.05))
	for y in [0.2, 0.75]:
		_g.prism(9, 0.41, 0.41, 0.07, at * Transform3D(Basis(), Vector3(0, y, 0)), Color(0.28, 0.28, 0.3))

func _look_pot(at: Transform3D, size: float) -> void:
	_g.prism(9, size * 0.35, size * 0.6, size * 0.6, at, Color(0.70, 0.40, 0.24))
	_g.prism(9, size * 0.6, size * 0.3, size * 0.45, at * Transform3D(Basis(), Vector3(0, size * 0.6, 0)), Color(0.74, 0.44, 0.27))
	_g.prism(9, size * 0.36, size * 0.4, size * 0.12, at * Transform3D(Basis(), Vector3(0, size * 1.05, 0)), Color(0.62, 0.34, 0.2))

## A round-shouldered hill of rock with a square timbered hole in it.
func _look_adit(at: Transform3D) -> void:
	for spec in [[-6.4, 0.0, -1.0, 4.6], [6.4, 0.0, -1.0, 4.6], [-4.4, 0.5, -5.0, 5.2], [4.4, 0.5, -5.0, 5.2],
			[0.0, 4.4, -4.6, 4.3], [-3.4, 4.0, -2.4, 3.0], [3.4, 4.0, -2.4, 3.0], [0.0, 0.5, -9.5, 6.0]]:
		_g.dodecahedron(spec[3], at * Transform3D(Basis(Vector3.UP, float(spec[0]) * 1.7).scaled(Vector3(1.0, 0.86, 1.0)),
			Vector3(spec[0], spec[1], spec[2])), ROCK.lightened(0.05 + float(int(spec[3] * 10.0) % 3) * 0.03))
	_g.box(Vector3(4.2, 3.4, 0.2), at * Transform3D(Basis(), Vector3(0, 1.7, -4.4)), Color(0.05, 0.05, 0.06))
	for s in [-1.0, 1.0]:
		_g.box(Vector3(0.5, 3.6, 0.5), at * Transform3D(Basis(), Vector3(s * 2.25, 1.8, 0.9)), TIMBER)
	_g.box(Vector3(5.6, 0.55, 0.6), at * Transform3D(Basis(), Vector3(0, 3.75, 0.9)), TIMBER.lightened(0.06))
	# Rails out of the hole, and a tub on them.
	for s in [-0.45, 0.45]:
		_g.box(Vector3(0.08, 0.09, 11.0), at * Transform3D(Basis(), Vector3(s, 0.1, 1.6)), Color(0.45, 0.32, 0.26))
	for k in 12:
		_g.box(Vector3(1.4, 0.07, 0.2), at * Transform3D(Basis(), Vector3(0, 0.05, -3.4 + float(k) * 0.9)), TIMBER_DARK)

func _look_ore_cart(at: Transform3D) -> void:
	_g.box(Vector3(1.1, 0.12, 1.5), at * Transform3D(Basis(), Vector3(0, 0.45, 0)), Color(0.30, 0.30, 0.32))
	for s in [-1.0, 1.0]:
		_g.box(Vector3(0.08, 0.65, 1.5), at * Transform3D(Basis(Vector3.BACK, -s * 0.15), Vector3(s * 0.58, 0.8, 0)), Color(0.42, 0.33, 0.28))
		_g.box(Vector3(1.15, 0.65, 0.08), at * Transform3D(Basis(), Vector3(0, 0.8, s * 0.72)), Color(0.40, 0.32, 0.27))
		for z in [-0.5, 0.5]:
			_g.prism(8, 0.22, 0.22, 0.08, at * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 0.45, 0.24, z)), Color(0.2, 0.2, 0.22))
	for k in 5:
		_g.dodecahedron(0.26, at * Transform3D(Basis(), Vector3(-0.3 + 0.15 * float(k), 1.0, -0.4 + 0.2 * float(k))), ROCK.darkened(0.15))

## The winding tower: four splayed legs, a platform and the wheel.
func _look_headframe(at: Transform3D) -> void:
	var h := 9.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_g.pipe(at * Vector3(sx * 2.0, 0, sz * 2.0), at * Vector3(sx * 0.8, h, sz * 0.8), 0.17, TIMBER, 6)
	for k in 4:
		var y := 1.6 + float(k) * 2.0
		var w := lerpf(2.0, 0.8, y / h)
		for side in 4:
			var b := Basis(Vector3.UP, float(side) * PI * 0.5)
			_g.pipe(at * (b * Vector3(-w, y, w)), at * (b * Vector3(w, y + 1.4, w * 0.86)), 0.07, TIMBER_DARK, 5)
			_g.pipe(at * (b * Vector3(-w, y, w)), at * (b * Vector3(w, y, w)), 0.09, TIMBER_DARK, 5)
	_g.box(Vector3(2.6, 0.2, 2.6), at * Transform3D(Basis(), Vector3(0, h, 0)), TIMBER.darkened(0.1))
	var hub := at * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, h + 1.1, 0))
	for k in 12:
		var a0 := TAU * float(k) / 12.0
		var a1 := TAU * float(k + 1) / 12.0
		_g.pipe(hub * Vector3(cos(a0), 0, sin(a0)), hub * Vector3(cos(a1), 0, sin(a1)), 0.07, Color(0.28, 0.26, 0.26), 5)
		if k % 3 == 0:
			_g.pipe(hub.origin, hub * Vector3(cos(a0), 0, sin(a0)), 0.04, Color(0.28, 0.26, 0.26), 4)

func _look_shed(at: Transform3D, size: Vector3) -> void:
	_g.box(Vector3(size.x, size.y, 0.15), at * Transform3D(Basis(), Vector3(0, size.y * 0.5, -size.z * 0.5)), Color(0.48, 0.46, 0.44))
	for s in [-1.0, 1.0]:
		_g.box(Vector3(0.15, size.y, size.z), at * Transform3D(Basis(), Vector3(s * size.x * 0.5, size.y * 0.5, 0)), Color(0.44, 0.42, 0.40))
	_g.box(Vector3(size.x + 0.8, 0.12, size.z + 1.0), at * Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(0, size.y + 0.25, 0)), Color(0.42, 0.28, 0.22))
	for k in int(size.x):
		_g.box(Vector3(0.05, 0.05, size.z + 1.0), at * Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(-size.x * 0.5 + 0.5 + float(k), size.y + 0.34, 0)), Color(0.36, 0.23, 0.18))

func _look_well(at: Transform3D) -> void:
	for k in 10:
		var a := TAU * float(k) / 10.0
		for row in 3:
			_g.box(Vector3(0.62, 0.32, 0.4), at * Transform3D(Basis(Vector3.UP, -a + PI * 0.5 + 0.15 * float(row % 2)),
				Vector3(cos(a + 0.15 * float(row % 2)) * 0.95, 0.16 + float(row) * 0.33, sin(a + 0.15 * float(row % 2)) * 0.95)),
				SAND_ROCK.lightened(0.10 + 0.05 * float((k + row) % 3)))
	_g.prism(10, 0.8, 0.8, 0.05, at * Transform3D(Basis(), Vector3(0, 0.55, 0)), Color(0.14, 0.42, 0.62))
	for s in [-1.0, 1.0]:
		_g.box(Vector3(0.16, 2.6, 0.16), at * Transform3D(Basis(), Vector3(s * 1.1, 1.3, 0)), TIMBER)
		_g.box(Vector3(3.0, 0.12, 1.3), at * Transform3D(Basis(Vector3.RIGHT, s * 0.6), Vector3(0, 2.75, s * 0.5)), Color(0.76, 0.62, 0.36))
	_g.pipe(at * Vector3(-1.1, 2.0, 0), at * Vector3(1.1, 2.0, 0), 0.09, TIMBER_DARK, 7)

## A striped awning on four poles.
func _look_awning(at: Transform3D, wide: float, deep: float, a: Color, b: Color) -> void:
	for sx in [-1.0, 1.0]:
		_g.pipe(at * Vector3(sx * wide * 0.48, 0, deep * 0.48), at * Vector3(sx * wide * 0.48, 2.3, deep * 0.48), 0.07, TIMBER, 6)
		_g.pipe(at * Vector3(sx * wide * 0.48, 0, -deep * 0.48), at * Vector3(sx * wide * 0.48, 2.9, -deep * 0.48), 0.07, TIMBER, 6)
	var n := maxi(3, int(wide / 0.7))
	for k in n:
		var x := -wide * 0.5 + (float(k) + 0.5) * wide / float(n)
		var c := a if k % 2 == 0 else b
		_g.box(Vector3(wide / float(n), 0.05, deep * 1.06), at * Transform3D(Basis(Vector3.RIGHT, 0.6 / deep), Vector3(x, 2.62, 0)), c)
		_g.box(Vector3(wide / float(n), 0.36, 0.04), at * Transform3D(Basis(), Vector3(x, 2.12, deep * 0.53)), c)

func _look_mesa(at: Transform3D, size: float) -> void:
	for k in 3:
		var s := size * (1.0 - 0.2 * float(k))
		_g.prism(7, s, s * 0.86, size * 0.5, at * Transform3D(Basis(Vector3.UP, float(k) * 0.5), Vector3(0, size * 0.5 * float(k) - 0.4, 0)),
			SAND_ROCK.lightened(0.07 * float(k)))

func _look_log_cabin(at: Transform3D, size: Vector3) -> void:
	var rows := int(size.y / 0.34)
	for r in rows:
		var y := 0.17 + float(r) * 0.34
		var c := LOG_WALL.lightened(0.05 * float(r % 3) - 0.04)
		for s in [-1.0, 1.0]:
			_g.pipe(at * Vector3(s * size.x * 0.5, y, -size.z * 0.5 - 0.3), at * Vector3(s * size.x * 0.5, y, size.z * 0.5 + 0.3), 0.18, c, 6)
		_g.pipe(at * Vector3(-size.x * 0.5 - 0.3, y, -size.z * 0.5), at * Vector3(size.x * 0.5 + 0.3, y, -size.z * 0.5), 0.18, c, 6)
		var doorway := 0.75
		for s in [-1.0, 1.0]:
			if y < 2.2:
				_g.pipe(at * Vector3(s * doorway, y, size.z * 0.5), at * Vector3(s * (size.x * 0.5 + 0.3), y, size.z * 0.5), 0.18, c, 6)
		if y >= 2.2:
			_g.pipe(at * Vector3(-size.x * 0.5 - 0.3, y, size.z * 0.5), at * Vector3(size.x * 0.5 + 0.3, y, size.z * 0.5), 0.18, c, 6)
	var pitch := 0.55
	var run := (size.z * 0.5 + 1.0) / cos(pitch)
	for s in [-1.0, 1.0]:
		var b := Basis(Vector3.RIGHT, s * pitch)
		var mid := Vector3(0, size.y + tan(pitch) * size.z * 0.25 + 0.2, s * (size.z * 0.25 + 0.25))
		_g.box(Vector3(size.x + 1.4, 0.16, run), at * Transform3D(b, mid), TIMBER_DARK)
		_g.box(Vector3(size.x + 1.5, 0.22, run + 0.1), at * Transform3D(b, mid + b.y * 0.19), SNOW)
	for sx in [-1.0, 1.0]:
		_g.tri(at * Vector3(sx * size.x * 0.5, size.y, -size.z * 0.5), at * Vector3(sx * size.x * 0.5, size.y, size.z * 0.5),
			at * Vector3(sx * size.x * 0.5, size.y + tan(pitch) * size.z * 0.5, 0), at.basis * Vector3(sx, 0, 0), LOG_WALL.darkened(0.1))
		_g.box(Vector3(0.9, 0.8, 0.12), at * Transform3D(Basis(), Vector3(sx * size.x * 0.3, 1.4, size.z * 0.5 + 0.17)), Color(1.0, 0.82, 0.45), true)
		_g.box(Vector3(1.15, 1.05, 0.08), at * Transform3D(Basis(), Vector3(sx * size.x * 0.3, 1.4, size.z * 0.5 + 0.14)), TIMBER_DARK)
	_g.box(Vector3(0.8, 2.2, 0.8), at * Transform3D(Basis(), Vector3(size.x * 0.32, size.y + 1.6, -size.z * 0.2)), STONE)

func _look_coat_rack(at: Transform3D) -> void:
	for s in [-1.0, 1.0]:
		_g.box(Vector3(0.1, 1.9, 0.1), at * Transform3D(Basis(), Vector3(s * 1.6, 0.95, 0)), TIMBER)
	_g.pipe(at * Vector3(-1.7, 1.85, 0), at * Vector3(1.7, 1.85, 0), 0.05, TIMBER, 5)
	for k in 3:
		var x := -1.0 + float(k)
		var c: Color = [RED, BLUE, Color(0.30, 0.42, 0.26)][k]
		_g.box(Vector3(0.62, 0.85, 0.2), at * Transform3D(Basis(), Vector3(x, 1.3, 0)), c)
		for s in [-1.0, 1.0]:
			_g.box(Vector3(0.18, 0.75, 0.18), at * Transform3D(Basis(Vector3.BACK, s * 0.2), Vector3(x + s * 0.38, 1.3, 0)), c.darkened(0.1))
		_g.box(Vector3(0.66, 0.16, 0.26), at * Transform3D(Basis(), Vector3(x, 1.72, 0)), Color(0.88, 0.82, 0.7))

func _look_sledge(at: Transform3D) -> void:
	for s in [-1.0, 1.0]:
		_g.box(Vector3(0.09, 0.12, 2.6), at * Transform3D(Basis(), Vector3(s * 0.45, 0.1, 0)), TIMBER)
		_g.pipe(at * Vector3(s * 0.45, 0.12, 1.3), at * Vector3(s * 0.45, 0.6, 1.75), 0.05, TIMBER, 5)
		for z in [-0.9, 0.0, 0.9]:
			_g.box(Vector3(0.08, 0.3, 0.08), at * Transform3D(Basis(), Vector3(s * 0.45, 0.28, z)), TIMBER_DARK)
	_g.box(Vector3(1.1, 0.07, 2.3), at * Transform3D(Basis(), Vector3(0, 0.45, 0)), TIMBER.lightened(0.08))
	for k in 5:
		var up := k >= 3
		_g.pipe(at * Vector3(-0.36 + 0.36 * float(k % 3) + (0.18 if up else 0.0), 0.65 + (0.3 if up else 0.0), -1.0),
			at * Vector3(-0.36 + 0.36 * float(k % 3) + (0.18 if up else 0.0), 0.65 + (0.3 if up else 0.0), 1.0), 0.17, LOG_WALL.lightened(0.1), 7)

## A covered wagon, down to its axles in the sand.
func _look_wagon(at: Transform3D, covered: bool) -> void:
	_g.box(Vector3(1.9, 0.18, 4.0), at * Transform3D(Basis(), Vector3(0, 0.9, 0)), TIMBER)
	for s in [-1.0, 1.0]:
		_g.box(Vector3(0.12, 0.7, 4.0), at * Transform3D(Basis(Vector3.BACK, -s * 0.12), Vector3(s * 0.98, 1.25, 0)), Color(0.46, 0.34, 0.24))
		for z in [-1.3, 1.3]:
			var hub := at * Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 1.25, 0.7, z))
			for k in 10:
				var a0 := TAU * float(k) / 10.0
				var a1 := TAU * float(k + 1) / 10.0
				_g.pipe(hub * Vector3(cos(a0) * 0.72, 0, sin(a0) * 0.72), hub * Vector3(cos(a1) * 0.72, 0, sin(a1) * 0.72), 0.07, TIMBER_DARK, 5)
				if k % 2 == 0:
					_g.pipe(hub.origin, hub * Vector3(cos(a0) * 0.72, 0, sin(a0) * 0.72), 0.04, TIMBER_DARK, 4)
	if covered:
		for k in 6:
			var a0 := PI * float(k) / 6.0
			var a1 := PI * float(k + 1) / 6.0
			var p0 := Vector3(cos(a0) * 1.15, 1.5 + sin(a0) * 1.3, 0)
			var p1 := Vector3(cos(a1) * 1.15, 1.5 + sin(a1) * 1.3, 0)
			var mid := (p0 + p1) * 0.5
			var t := (p1 - p0).normalized()
			_g.box(Vector3(p0.distance_to(p1) + 0.04, 0.06, 3.8 - 0.3 * float(k % 2)), at * Transform3D(Basis(t, Vector3.BACK.cross(t), Vector3.BACK), mid), CANVAS)

func _look_ribs(at: Transform3D) -> void:
	var bone := Color(0.90, 0.86, 0.76)
	for k in 6:
		var z := float(k) * 0.8
		var r := 1.5 - absf(float(k) - 2.0) * 0.16
		for s in [-1.0, 1.0]:
			var last := at * Vector3(0, 0.2, z)
			for j in range(1, 6):
				var a := float(j) / 5.0 * 2.4
				var p := at * Vector3(s * sin(a) * r, 0.2 + (1.0 - cos(a)) * r * 0.75, z)
				_g.pipe(last, p, 0.09 - 0.012 * float(j), bone, 5)
				last = p

func _look_standing_stone(at: Transform3D, h: float) -> void:
	_g.box(Vector3(1.0, h, 0.6), at * Transform3D(Basis(Vector3.BACK, 0.04), Vector3(0, h * 0.5, 0)), STONE.lightened(0.05))
	_g.box(Vector3(0.44, 0.44, 0.05), at * Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(0, h * 0.7, 0.31)), Color(0.45, 0.95, 0.88), true)

func _look_boat(at: Transform3D) -> void:
	var hull := Color(0.26, 0.38, 0.34)
	_g.box(Vector3(1.5, 0.14, 4.2), at, hull.darkened(0.3))
	for s in [-1.0, 1.0]:
		_g.box(Vector3(0.12, 0.7, 4.2), at * Transform3D(Basis(Vector3.BACK, -s * 0.22), Vector3(s * 0.85, 0.34, 0)), hull)
		_g.box(Vector3(0.12, 0.7, 1.4), at * Transform3D(Basis(Vector3.UP, -s * 0.62), Vector3(s * 0.45, 0.36, 2.55)), hull)
	_g.box(Vector3(1.7, 0.7, 0.12), at * Transform3D(Basis(), Vector3(0, 0.34, -2.1)), hull)
	for z in [-1.1, 0.4]:
		_g.box(Vector3(1.6, 0.08, 0.4), at * Transform3D(Basis(), Vector3(0, 0.4, z)), TIMBER)

func _look_crane_post(at: Transform3D) -> void:
	_g.pipe(at.origin, at * Vector3(0, 3.6, 0), 0.16, TIMBER_DARK, 7)
	_g.pipe(at * Vector3(0, 2.0, 0), at * Vector3(0, 4.3, 2.4), 0.11, TIMBER, 6)
	_g.pipe(at * Vector3(0, 4.3, 2.4), at * Vector3(0, 1.9, 2.4), 0.03, Color(0.75, 0.68, 0.5), 4)
	_g.box(Vector3(0.8, 0.8, 0.8), at * Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 1.5, 2.4)), TIMBER.lightened(0.1))

func _look_telescope(at: Transform3D) -> void:
	for k in 3:
		var a := TAU * float(k) / 3.0
		_g.pipe(at * Vector3(cos(a) * 0.7, 0, sin(a) * 0.7), at * Vector3(0, 1.5, 0), 0.05, TIMBER_DARK, 5)
	_g.pipe(at * Vector3(0, 1.3, -0.7), at * Vector3(0, 2.4, 0.9), 0.14, BRASS, 8)
	_g.pipe(at * Vector3(0, 2.4, 0.9), at * Vector3(0, 2.7, 1.35), 0.19, BRASS.darkened(0.15), 8)

## A slab of fallen star, humming to itself in its pit.
func _look_star_shard(at: Transform3D) -> void:
	_g.dodecahedron(1.1, at * Transform3D(Basis(Vector3.RIGHT, 0.4).scaled(Vector3(0.8, 1.3, 0.8)), Vector3(0, 0.6, 0)), Color(0.20, 0.20, 0.30))
	for k in 5:
		var a := TAU * float(k) / 5.0
		_g.prism(4, 0.2, 0.0, 1.3, at * Transform3D(Basis(Vector3(cos(a), 0, sin(a)), 0.6), Vector3(cos(a + 1.5) * 0.7, 0.4, sin(a + 1.5) * 0.7)), Color(0.55, 0.65, 1.0), true)

func _look_beaver_lodge(at: Transform3D, size: float) -> void:
	for k in 46:
		var a := _rng.randf() * TAU
		var up := _rng.randf()
		var r := size * (1.0 - up * 0.75)
		var p := Vector3(cos(a) * r, up * size * 0.62, sin(a) * r)
		var d := Vector3(-sin(a), _rng.randf_range(-0.2, 0.3), cos(a)) * _rng.randf_range(0.7, 1.4)
		_g.pipe(at * (p - d), at * (p + d), _rng.randf_range(0.06, 0.13), LOG_WALL.lightened(_rng.randf_range(-0.12, 0.16)), 5)
	_g.dodecahedron(size * 0.8, at * Transform3D(Basis().scaled(Vector3(1, 0.6, 1)), Vector3(0, 0.1, 0)), Color(0.30, 0.23, 0.16))

## The path of living root: three great roots plaited side by side, and the
## small ones hanging from them down to the water.
func _look_root_path(pts: Array[Vector3], sides: Array[Vector3]) -> void:
	for i in pts.size() - 1:
		var u := float(i) / float(pts.size() - 1)
		for k in 5:
			var s := (float(k) - 2.0) / 2.0
			var off := s * (ROOT_WIDTH * 0.5 - 0.3)
			var y := -0.42 + (0.1 if absf(s) > 0.9 else 0.0) + 0.05 * sin(u * 18.0 + float(k) * 2.0)
			_g.pipe(pts[i] + sides[i] * off + Vector3(0, y, 0), pts[i + 1] + sides[i + 1] * off + Vector3(0, y, 0),
				0.46 + 0.05 * sin(u * 11.0 + float(k)), ROOT.lightened(0.05 * float(k % 3) - 0.03), 7)
		_g.quad(pts[i] - sides[i] * ROOT_WIDTH * 0.5, pts[i] + sides[i] * ROOT_WIDTH * 0.5,
			pts[i + 1] + sides[i + 1] * ROOT_WIDTH * 0.5, pts[i + 1] - sides[i + 1] * ROOT_WIDTH * 0.5, Vector3.UP, ROOT.darkened(0.08))
		for s in [-1.0, 1.0]:
			if _rng.randf() < 0.55:
				var top: Vector3 = pts[i] + sides[i] * s * (ROOT_WIDTH * 0.5 + 0.1) - Vector3(0, 0.4, 0)
				var low: Vector3 = top + sides[i] * s * _rng.randf_range(0.2, 1.2) - Vector3(0, _rng.randf_range(1.4, 3.4), 0)
				_g.pipe(top, low, _rng.randf_range(0.06, 0.14), ROOT.darkened(0.15), 5)

func _look_ember_vent(at: Transform3D) -> void:
	for k in 6:
		var a := TAU * float(k) / 6.0
		_g.dodecahedron(0.55, at * Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 0.9, 0.15, sin(a) * 0.9)), Color(0.20, 0.18, 0.18))
	_g.prism(6, 0.7, 0.55, 0.2, at * Transform3D(Basis(), Vector3(0, 0.02, 0)), Color(1.0, 0.42, 0.12), true)

## Two horns of rock leaning together over the road.
func _look_needle(at: Transform3D) -> void:
	for s in [-1.0, 1.0]:
		for k in 5:
			var w := 5.6 - 0.5 * float(k)
			_g.prism(7, w, w * 0.9, 3.0, at * Transform3D(Basis(Vector3.UP, 0.7 * float(k) + s), Vector3(s * (EYE_WIDTH * 0.5 + 5.0 - 0.25 * float(k)), float(k) * 2.8 - 0.5, 0)),
				SAND_ROCK.lightened(0.05 * float(k % 3)))
	_g.box(Vector3(EYE_WIDTH + 5.0, 2.4, 4.4), at * Transform3D(Basis(), Vector3(0, EYE_HEIGHT + 1.2, 0)), SAND_ROCK.darkened(0.05))
	_g.box(Vector3(EYE_WIDTH + 3.0, 2.2, 3.2), at * Transform3D(Basis(Vector3.BACK, 0.06), Vector3(0.3, EYE_HEIGHT + 3.2, 0)), SAND_ROCK.lightened(0.06))
	# A bar on chains in front, so what is too tall finds out gently.
	for s in [-1.0, 1.0]:
		_g.pipe(at * Vector3(s * 1.9, EYE_HEIGHT + 0.6, 2.5), at * Vector3(s * 1.9, EYE_HEIGHT + 0.12, 2.5), 0.03, Color(0.3, 0.3, 0.32), 4)
	_g.stripes(4.2, 0.24, at * Transform3D(Basis(), Vector3(0, EYE_HEIGHT + 0.1, 2.52)))

# --- The places --------------------------------------------------------------------

func _mine_camp() -> void:
	var hole := _f(0, -9.0)
	_look_adit(hole)
	for s in [-1.0, 1.0]:
		_collider(Vector3(7.0, 6.5, 8.0), hole * Transform3D(Basis(), Vector3(s * 5.9, 3.0, -2.6)))
	_collider(Vector3(5.0, 4.0, 8.0), hole * Transform3D(Basis(), Vector3(0, 5.9, -2.6)))
	_collider(Vector3(5.0, 4.0, 0.4), hole * Transform3D(Basis(), Vector3(0, 2.0, -4.6)))
	_look_ore_cart(_f(0, -2.4))
	_collider(Vector3(1.3, 1.2, 1.6), _f(0, -2.4, 0.0, 0.6))
	var tower := _f(12.0, -7.0, 0.3)
	_look_headframe(tower)
	for sx in [-1.7, 1.7]:
		for sz in [-1.7, 1.7]:
			_collider(Vector3(0.5, 5.0, 0.5), tower * Transform3D(Basis(), Vector3(sx, 2.5, sz)))
	var shed := _f(-13.0, -2.0, 0.7)
	_look_shed(shed, Vector3(6.0, 2.6, 4.0))
	_collider(Vector3(6.0, 2.6, 0.3), shed * Transform3D(Basis(), Vector3(0, 1.3, -2.0)))
	for s in [-1.0, 1.0]:
		_collider(Vector3(0.3, 2.6, 4.0), shed * Transform3D(Basis(), Vector3(s * 3.0, 1.3, 0)))
	_crate_stack(shed * Vector3(-1.6, 0, 0), 3)
	for p in [Vector2(-8.0, 5.0), Vector2(-7.2, 5.6)]:
		_look_barrel(_f(p.x, p.y))
		_collider(Vector3(0.7, 1.0, 0.7), _f(p.x, p.y, 0.0, 0.5))
	_sign(_f(8.5, 11.0, 0.35), place_name)
	_banner(Vector3(-9.5, 0, 10.0), RED)
	_add_cache(shed * Vector3(1.4, 0, -1.0), 0.7)

func _oasis() -> void:
	var pool := float(ground.get("pool", 16.0))
	_look_well(_f(-14.0, 17.0))
	_collider(Vector3(2.2, 1.0, 2.2), _f(-14.0, 17.0, 0.0, 0.5))
	for spec in [[15.0, 17.0, -0.5, RED], [22.0, 9.0, -1.1, BLUE]]:
		var at := _f(spec[0], spec[1], spec[2])
		_look_awning(at, 5.0, 3.4, spec[3], Color(0.92, 0.88, 0.76))
		for sx in [-2.4, 2.4]:
			for sz in [-1.6, 1.6]:
				_collider(Vector3(0.2, 2.6, 0.2), at * Transform3D(Basis(), Vector3(sx, 1.3, sz)))
		_look_barrel(at * Transform3D(Basis(), Vector3(-1.5, 0, -0.8)))
		_look_pot(at * Transform3D(Basis(), Vector3(-0.4, 0, -0.9)), 0.8)
		_look_pot(at * Transform3D(Basis(), Vector3(0.6, 0, -0.7)), 0.6)
		_collider(Vector3(2.8, 1.0, 0.9), at * Transform3D(Basis(), Vector3(-0.5, 0.5, -0.8)))
	for spec in [[0.0, -27.0, 6.5], [-14.0, -23.0, 5.0], [13.0, -24.0, 5.4], [-24.0, -12.0, 4.2]]:
		_look_mesa(_f(spec[0], spec[1], spec[0] * 0.3), spec[2])
		_collider(Vector3(spec[2] * 1.5, spec[2] * 1.4, spec[2] * 1.5), _f(spec[0], spec[1], 0.0, spec[2] * 0.6))
	# Reeds and big-leaved clumps round the water's edge.
	for k in 42:
		var a := _rng.randf() * TAU
		var r := pool * _rng.randf_range(0.86, 1.12)
		var at := _on_land(cos(a) * r, sin(a) * r, _rng.randf() * TAU)
		if k % 3 == 0:
			for j in 5:
				var b := TAU * float(j) / 5.0
				_g.box(Vector3(0.34, 0.05, 1.1), at * Transform3D(Basis(Vector3.UP, b) * Basis(Vector3.RIGHT, -0.6), Vector3(sin(b) * 0.45, 0.35, cos(b) * 0.45)), Color(0.26, 0.52, 0.22))
		else:
			for j in 4:
				_g.pipe(at * Vector3(_rng.randf_range(-0.4, 0.4), -0.2, _rng.randf_range(-0.4, 0.4)),
					at * Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.9, 1.6), _rng.randf_range(-0.6, 0.6)), 0.035, Color(0.46, 0.60, 0.28), 4)
	_banner(Vector3(8.0, 0, 22.0), BLUE)
	_sign(_f(-6.0, 26.0, 0.25), place_name)
	_add_cache(Vector3(23.4, 0, 10.4), -1.1)
	# Shade, water to drink from the air: cooler anywhere round the pool.
	_climate(Vector3.ZERO, -0.75, 30.0)

func _ranger() -> void:
	var cabin := _f(-2.0, -8.0)
	var size := Vector3(9.0, 2.9, 6.0)
	_look_log_cabin(cabin, size)
	for s in [-1.0, 1.0]:
		_collider(Vector3(0.4, size.y, size.z), cabin * Transform3D(Basis(), Vector3(s * size.x * 0.5, size.y * 0.5, 0)))
		_collider(Vector3(size.x * 0.5 - 0.75, size.y, 0.4), cabin * Transform3D(Basis(), Vector3(s * (size.x * 0.25 + 0.375), size.y * 0.5, size.z * 0.5)))
	_collider(Vector3(size.x, size.y, 0.4), cabin * Transform3D(Basis(), Vector3(0, size.y * 0.5, -size.z * 0.5)))
	for s in [-1.0, 1.0]:
		_collider(Vector3(size.x + 1.4, 0.3, 4.7), cabin * Transform3D(Basis(Vector3.RIGHT, s * 0.55), Vector3(0, size.y + 1.1, s * 1.75)))
	_g.lamp(cabin * Transform3D(Basis(), Vector3(0, 2.0, -1.5)), Color(1.0, 0.8, 0.45), 0.3)
	_firelight(cabin * Vector3(0, 2.0, 0), 7.0)
	_sign(_f(-7.8, 1.6, 0.2), place_name)
	_fire_ring(Vector3(3.0, 0, 2.6))
	_bench(Vector3(3.0, 0, 5.4), PI)
	_bench(Vector3(5.9, 0, 2.6), -PI * 0.5)
	_look_coat_rack(_f(-6.0, -3.6))
	_look_sledge(_f(9.0, 2.0, 0.5))
	_collider(Vector3(1.2, 1.1, 2.6), _f(9.0, 2.0, 0.5, 0.55))
	_look_watchtower(_f(11.0, -9.0))
	for sx in [-1.5, 1.5]:
		for sz in [-1.5, 1.5]:
			_collider(Vector3(0.4, 7.0, 0.4), _f(11.0 + sx, -9.0 + sz, 0.0, 3.5))
	_banner(Vector3(-11.0, 0, 6.0), RED)
	_add_cache(cabin * Vector3(-2.8, 0.1, -1.8), 0.5)
	# The fire outside, and warmer still by the stove indoors.
	_climate(Vector3(3.0, 0, 2.6), 0.8, 9.0)
	_climate(cabin * Vector3(0, 1, 0), 0.9, 5.5)

func _look_watchtower(at: Transform3D) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_g.pipe(at * Vector3(sx * 1.9, 0, sz * 1.9), at * Vector3(sx * 1.2, 7.0, sz * 1.2), 0.15, TIMBER, 6)
	for k in 3:
		for side in 4:
			var b := Basis(Vector3.UP, float(side) * PI * 0.5)
			var y := 0.8 + 2.0 * float(k)
			_g.pipe(at * (b * Vector3(-1.7, y, 1.7)), at * (b * Vector3(1.5, y + 1.8, 1.5)), 0.07, TIMBER_DARK, 5)
	_g.box(Vector3(3.8, 0.2, 3.8), at * Transform3D(Basis(), Vector3(0, 7.0, 0)), TIMBER)
	for side in 4:
		var b := Basis(Vector3.UP, float(side) * PI * 0.5)
		_g.box(Vector3(3.8, 0.9, 0.1), at * Transform3D(b, b * Vector3(0, 7.5, 1.85)), TIMBER.darkened(0.12))
		_g.box(Vector3(0.14, 2.3, 0.14), at * Transform3D(b, b * Vector3(1.8, 8.2, 1.8)), TIMBER_DARK)
	_g.prism(4, 3.2, 0.0, 1.5, at * Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, 9.3, 0)), SNOW)

func _caravan() -> void:
	for spec in [[-5.0, -3.0, 0.5, -0.45, true, 0.16], [3.0, -6.0, -0.3, -0.7, true, -0.2], [7.0, 2.0, 1.2, -0.95, false, 0.3]]:
		var at := Transform3D(Basis(Vector3.UP, spec[2]) * Basis(Vector3.BACK, spec[5]), Vector3(spec[0], spec[3], spec[1]))
		_look_wagon(at, spec[4])
		_collider(Vector3(2.3, 2.4, 4.2), at * Transform3D(Basis(), Vector3(0, 1.0, 0)))
	_look_ribs(_f(-1.0, 4.5, 0.9))
	for k in 6:
		_look_pot(_f(_rng.randf_range(-7, 7), _rng.randf_range(4.0, 9.0), _rng.randf() * 6.0, -0.25), _rng.randf_range(0.5, 0.9))
	var tent := _f(-8.0, 5.0, 0.8)
	_look_awning(tent, 4.0, 3.0, CANVAS, CANVAS.darkened(0.12))
	for sx in [-1.9, 1.9]:
		for sz in [-1.4, 1.4]:
			_collider(Vector3(0.2, 2.6, 0.2), tent * Transform3D(Basis(), Vector3(sx, 1.3, sz)))
	_sign(_f(5.5, 10.0, 0.2), place_name)
	_add_cache(tent * Vector3(0, 0, -0.8), 0.8)
	_climate(tent.origin, -0.45, 5.0)

func _shrine() -> void:
	for k in 7:
		var a := TAU * float(k) / 7.0 + 0.4
		var at := _f(sin(a) * 7.0, cos(a) * 7.0, a + PI)
		var h := 2.4 + 0.7 * float(k % 3)
		_look_standing_stone(at, h)
		_collider(Vector3(1.0, h, 0.6), at * Transform3D(Basis(), Vector3(0, h * 0.5, 0)))
	for k in 3:
		_at(Vector3(5.0 - float(k) * 1.3, 0.3, 5.0 - float(k) * 1.3), Vector3(0, 0.15 + float(k) * 0.3, 0), STONE.lightened(0.04 * float(k)))
	_g.prism(6, 0.5, 0.35, 1.0, _f(0, 0, 0, 0.9), STONE)
	_g.prism(5, 0.3, 0.0, 0.8, _f(0, 0, 0, 1.9), Color(1.0, 0.6, 0.2), true)
	_firelight(Vector3(0, 2.6, 0), 12.0)
	_add_cache(Vector3(1.6, 0.6, 0), PI * 0.5)
	_bench(Vector3(0, 0, 9.6), 0.0)
	_climate(Vector3.ZERO, 0.6, 8.0)

func _dock() -> void:
	# Out to the water, wherever it lies from here.
	var out: Vector3 = global_transform.basis.inverse() * (ground.get("out", Vector3.FORWARD) as Vector3)
	var shore := 4.0
	while shore < 90.0 and _ground(out.x * shore, out.z * shore) + global_position.y > Terrain.WATER_LEVEL:
		shore += 2.0
	var from := out * maxf(3.0, shore - 7.0)
	var to := out * (shore + 16.0)
	var deck := Terrain.WATER_LEVEL + 1.0 - global_position.y
	from.y = maxf(deck, _ground(from.x, from.z) + 0.1)
	to.y = deck
	var f := Basis.looking_at(to - from, Vector3.UP)
	var long := from.distance_to(to)
	_solid(Vector3(3.0, 0.2, long), Transform3D(f, (from + to) * 0.5), TIMBER.darkened(0.12))
	for k in int(long / 0.5):
		_g.box(Vector3(3.1, 0.07, 0.42), Transform3D(f, from.lerp(to, (float(k) + 0.5) * 0.5 / long) + f.y * 0.12), TIMBER.lightened(_rng.randf_range(-0.06, 0.08)))
	for t in [0.3, 0.6, 0.97]:
		for s in [-1.5, 1.5]:
			var at: Vector3 = from.lerp(to, t) + f.x * s
			_g.pipe(at - Vector3(0, 4.0, 0), at + Vector3(0, 0.9, 0), 0.14, TIMBER_DARK, 6)
	_look_boat(Transform3D(f, to.lerp(from, 0.25) + f.x * 2.7 + Vector3(0, -0.95, 0)))
	_look_crane_post(Transform3D(f * Basis(Vector3.UP, -PI * 0.5), to.lerp(from, 0.12) + Vector3(0, 0.1, 0)))
	_cabin(Vector3(-4.0, 0, -4.0), Vector3(5.0, 2.7, 4.0), Color(0.34, 0.30, 0.27), Color(0.24, 0.22, 0.22), 0.4)
	_crate_stack(Vector3(3.0, 0, -3.0), 5)
	for k in 4:
		_look_barrel(_f(4.6 + 0.85 * float(k % 2), -0.4 + 0.9 * float(k / 2)))
	_collider(Vector3(1.8, 1.0, 1.9), _f(5.0, 0.0, 0.0, 0.5))
	_add_cache(Vector3(-4.0, 0.1, -5.0), 0.4)

func _dig() -> void:
	_look_star_shard(_f(0, -1.0))
	_collider(Vector3(1.6, 2.0, 1.6), _f(0, -1.0, 0.0, 1.0))
	for k in 12:
		var a := TAU * float(k) / 12.0
		if k % 4 != 0:
			_boulder(Vector3(sin(a) * 4.6, 0, cos(a) * 4.6 - 1.0), _rng.randf_range(0.5, 0.9))
	var tent := _f(-8.0, 3.0, 1.0)
	_look_awning(tent, 4.6, 3.2, BLUE, Color(0.90, 0.88, 0.80))
	for sx in [-2.2, 2.2]:
		for sz in [-1.5, 1.5]:
			_collider(Vector3(0.2, 2.6, 0.2), tent * Transform3D(Basis(), Vector3(sx, 1.3, sz)))
	_solid(Vector3(2.6, 0.1, 1.1), tent * Transform3D(Basis(), Vector3(0, 0.9, 0)), TIMBER)
	for s in [-1.1, 1.1]:
		_g.box(Vector3(0.1, 0.9, 0.9), tent * Transform3D(Basis(), Vector3(s, 0.45, 0)), TIMBER_DARK)
	_look_telescope(_f(7.0, 4.0, 2.4))
	_collider(Vector3(1.2, 1.8, 1.2), _f(7.0, 4.0, 0.0, 0.9))
	_crate_stack(Vector3(6.5, 0, -5.5), 3)
	_sign(_f(2.5, 9.5, -0.1), place_name)
	_add_cache(tent * Vector3(1.0, 0, -1.4), 1.0)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.55, 0.65, 1.0)
	glow.omni_range = 9.0
	glow.position = Vector3(0, 2.0, -1.0)
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 60.0
	add_child(glow)

## A grove's own marks at the far side of its trouble: a cache and a few rocks.
func _grove_heart() -> void:
	_add_cache(Vector3(0, 0, 0), _rng.randf() * TAU)
	for k in 5:
		var a := _rng.randf() * TAU
		var r := float(ground.get("inner", ground.get("reach", 24.0))) * _rng.randf_range(0.55, 0.8)
		_boulder(Vector3(cos(a) * r, 0, sin(a) * r), _rng.randf_range(0.5, 1.0), true)

func _raven() -> void:
	_grove_heart()
	var outer := float(ground.outer)
	_sign(_on_land(5.5, outer + 9.0, -0.2), "Raven's Table: no bridge")
	# A way up out of the ravine for whoever ends up in it: planks pegged to
	# the wall, climbing round.
	var deep := float(ground.bed) - global_position.y
	var pts: Array[Vector3] = []
	var sides: Array[Vector3] = []
	for k in 15:
		var u := float(k) / 14.0
		var a := 0.32 + u * 0.62
		var r := outer - lerpf(7.5, -1.5, smoothstep(0.55, 1.0, u))
		pts.append(Vector3(sin(a) * r, lerpf(deep, 0.05, minf(1.0, u * 1.06)), cos(a) * r))
		sides.append(Vector3(sin(a), 0, cos(a)))
	_look_plank_way(pts, sides, 2.0)
	var cs := CollisionShape3D.new()
	cs.name = "WayUp"
	cs.shape = Crossing.ribbon(pts, sides, 2.0)
	_body.add_child(cs)

func _look_plank_way(pts: Array[Vector3], sides: Array[Vector3], wide: float) -> void:
	for i in pts.size() - 1:
		var run := pts[i + 1] - pts[i]
		var n := maxi(1, int(run.length() / 0.5))
		var f := Basis.looking_at(run, Vector3.UP)
		for k in n:
			_g.box(Vector3(wide, 0.09, 0.42), Transform3D(f, pts[i].lerp(pts[i + 1], (float(k) + 0.5) / float(n)) - Vector3(0, 0.05, 0)), TIMBER.lightened(_rng.randf_range(-0.05, 0.08)))
		if i % 2 == 0:
			for s in [-0.45, 0.45]:
				var top: Vector3 = pts[i] + sides[i] * wide * s
				_g.pipe(top - Vector3(0, 3.0, 0), top, 0.1, TIMBER_DARK, 5)

func _beaver() -> void:
	_grove_heart()
	_sign(_on_land(5.0, float(ground.outer) + 9.0, -0.2), "Deep water: stop the brook upstream")
	var mid := (float(ground.inner) + float(ground.outer)) * 0.5
	var a := PI + 0.4
	var lodge := Transform3D(Basis(), Vector3(sin(a) * mid, float(ground.bed) - global_position.y + 0.6, cos(a) * mid))
	_look_beaver_lodge(lodge, 3.4)
	_collider(Vector3(4.6, 2.6, 4.6), lodge * Transform3D(Basis(), Vector3(0, 0.6, 0)))

## The line of the root path from the road's side over to the island, local.
func root_line() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var a := float(ground.outer) + 4.0
	var b := float(ground.inner) - 4.0
	var n := 36
	for i in n + 1:
		var u := float(i) / float(n)
		# Straight on and straight off, winding both ways between.
		var ease_ends := smoothstep(0.0, 0.18, u) * smoothstep(0.0, 0.18, 1.0 - u)
		var y := 0.06 + 1.1 * sin(PI * u)
		if i == 0 or i == n:
			y = -0.25
		out.append(Vector3(sin(TAU * u) * ROOT_WIND * ease_ends, y, lerpf(a, b, u)))
	return out

func _roots() -> void:
	_grove_heart()
	var pts := root_line()
	var sides: Array[Vector3] = []
	for i in pts.size():
		var d := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(0, i - 1)]
		sides.append(Vector3.UP.cross(Vector3(d.x, 0, d.z)).normalized())
	_look_root_path(pts, sides)
	var cs := CollisionShape3D.new()
	cs.name = "RootPath"
	cs.shape = Crossing.ribbon(pts, sides, ROOT_WIDTH)
	_body.add_child(cs)
	_sign(_on_land(6.0, float(ground.outer) + 10.0, -0.2), "The old root path: narrow, winding. One short trailer at most", 3.6)

func _cinder() -> void:
	_add_cache(Vector3(0, 0, -6.0), 0.3)
	for k in 5:
		var a := TAU * float(k) / 5.0 + 0.9
		var at := _f(cos(a) * 14.0, sin(a) * 14.0)
		_look_ember_vent(at)
		_smoke(at.origin + Vector3(0, 0.6, 0), 6)
		_firelight(at.origin + Vector3(0, 0.9, 0), 6.0)
	_climate(Vector3.ZERO, 0.45, 22.0)

func _needle() -> void:
	_grove_heart()
	var mid := (float(ground.inner) + float(ground.outer)) * 0.5
	var at := _f(0, mid)
	_look_needle(at)
	for s in [-1.0, 1.0]:
		_collider(Vector3(8.5, 14.0, 7.0), at * Transform3D(Basis(), Vector3(s * (EYE_WIDTH * 0.5 + 4.25), 6.5, 0)))
	_collider(Vector3(EYE_WIDTH + 1.0, 6.0, 4.4), at * Transform3D(Basis(), Vector3(0, EYE_HEIGHT + 3.0, 0)))
	_sign(_on_land(5.6, float(ground.outer) + 9.0, -0.25), "Low rock ahead: %.1f metres" % EYE_HEIGHT)
