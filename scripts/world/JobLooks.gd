class_name JobLooks
extends RefCounted

## What commissions leave standing: a roadside shelter, a market stall, a log
## store, and the goods that were brought. Front to local +Z, on the ground.
## `share` is how much of it is up; `body` (or null) takes its collision.

const BUILDS := {
	&"shelter": ["Shelter", "wants a roadside shelter, for folk waiting out the rain", 2.4],
	&"stall": ["Market Stall", "wants a market stall put up", 1.8],
	&"logstore": ["Log Store", "wants a log store before the cold comes", 3.2],
}
const POST := Color(0.42, 0.30, 0.19)
const BOARD := Color(0.62, 0.46, 0.29)
const TIN := Color(0.52, 0.56, 0.57)
const STONE := Color(0.52, 0.52, 0.50)

## Where goods are stacked behind a site's stakes, let down onto the ground
## there, so that no corner of them hangs in the air on a slope.
static func behind(terrain: Terrain, at: Vector3, yaw: float) -> Vector3:
	var out := Vector3(0, 0, -4.6)
	if terrain == null:
		return out
	var low := INF
	for x: float in [-1.4, 0.0, 1.4]:
		for z: float in [-1.7, 0.0, 1.7]:
			var p := at + Basis(Vector3.UP, yaw) * (out + Vector3(x, 0, z))
			low = minf(low, terrain.height_at(p.x, p.z))
	return Vector3(out.x, low - at.y, out.z)

static func draw(what: StringName, g: Greeble, body: Node3D, share: float, at: Vector3 = Vector3.ZERO) -> void:
	var up := func(from: float) -> bool: return share >= from
	var put := func(size: Vector3, p: Vector3, c: Color, solid: bool = true, tilt: float = 0.0) -> void:
		var x := Transform3D(Basis(Vector3.RIGHT, tilt), at + p)
		g.box(size, x, c)
		if solid and body != null:
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = size
			cs.shape = box
			cs.transform = x
			body.add_child(cs)
	match what:
		&"shelter":
			put.call(Vector3(5.2, 1.0, 3.0), Vector3(0, -0.35, 0), STONE)
			if up.call(0.2):
				for x: float in [-2.4, 0.0, 2.4]:
					put.call(Vector3(0.18, 2.7, 0.18), Vector3(x, 1.45, -1.3), POST)
					if x != 0.0:
						put.call(Vector3(0.18, 2.95, 0.18), Vector3(x, 1.55, 1.2), POST)
			for k in 7:
				if up.call(0.3 + 0.05 * float(k)):
					put.call(Vector3(4.9, 0.27, 0.07), Vector3(0, 0.35 + 0.29 * float(k), -1.22), BOARD.lightened(0.05 * float(k % 2)), k == 3)
			if up.call(0.7):
				put.call(Vector3(4.2, 0.1, 0.55), Vector3(0, 0.62, -0.85), BOARD)
				for x: float in [-1.8, 1.8]:
					put.call(Vector3(0.1, 0.5, 0.5), Vector3(x, 0.35, -0.85), POST, false)
			if up.call(0.98):
				g.stuff = Greeble.Stuff.SHEET
				put.call(Vector3(5.8, 0.09, 3.6), Vector3(0, 3.02, 0), TIN, true, -0.1)
				g.stuff = Greeble.Stuff.AUTO
		&"stall":
			if up.call(0.15):
				for x: float in [-1.7, 1.7]:
					for z: float in [-0.9, 0.9]:
						put.call(Vector3(0.14, 3.2, 0.14), Vector3(x, 0.9, z), POST)
			if up.call(0.45):
				put.call(Vector3(3.6, 0.1, 0.9), Vector3(0, 0.98, 0.7), BOARD)
				put.call(Vector3(3.4, 0.85, 0.08), Vector3(0, 0.5, 1.05), BOARD.darkened(0.1), false)
			if up.call(0.7):
				put.call(Vector3(3.5, 0.08, 0.5), Vector3(0, 1.5, -0.85), BOARD)
			if up.call(0.98):
				g.stuff = Greeble.Stuff.CLOTH
				for k in 8:
					put.call(Vector3(0.52, 0.05, 2.7), Vector3(-1.82 + 0.52 * float(k), 2.62, 0), Color(0.72, 0.26, 0.17) if k % 2 == 0 else Color(0.92, 0.87, 0.74), false, 0.16)
				g.stuff = Greeble.Stuff.AUTO
				for k in 5:
					g.box(Vector3(0.5, 0.28, 0.4), Transform3D(Basis(), at + Vector3(-1.4 + 0.7 * float(k), 1.17, 0.7)),
						[Color(0.80, 0.30, 0.20), Color(0.86, 0.66, 0.24), Color(0.38, 0.56, 0.26)][k % 3])
		&"logstore":
			if up.call(0.1):
				for x: float in [-2.6, 2.6]:
					for z: float in [-0.9, 0.9]:
						put.call(Vector3(0.2, 3.1, 0.2), Vector3(x, 0.85, z), POST)
			for row in 5:
				if up.call(0.2 + 0.14 * float(row)):
					for k in 9:
						var p := at + Vector3(-2.2 + 0.55 * float(k) + (0.12 if row % 2 == 1 else 0.0), 0.32 + 0.4 * float(row), 0)
						g.pipe(p - Vector3(0, 0, 0.9), p + Vector3(0, 0, 0.9), 0.22, Color(0.50, 0.36, 0.22).lightened(0.05 * float((k + row) % 3)), 8)
			if up.call(0.3) and body != null:
				put.call(Vector3(5.0, 0.4 + 2.0 * share * 0.8, 1.7), Vector3(0, 0.2 + share * 0.8, 0), POST)
			if up.call(0.98):
				g.stuff = Greeble.Stuff.SHEET
				put.call(Vector3(6.2, 0.09, 2.8), Vector3(0, 2.55, 0), TIN, true, -0.12)
				g.stuff = Greeble.Stuff.AUTO
		&"crates":
			var spots := [Vector3(-0.9, 0.4, 0), Vector3(0.05, 0.4, 0.1), Vector3(1.0, 0.4, -0.05), Vector3(-0.45, 1.2, 0), Vector3(0.5, 1.2, 0.05), Vector3(0.0, 2.0, 0)]
			for k in int(ceil(share * spots.size())):
				put.call(Vector3(0.8, 0.8, 0.8), spots[k], BOARD.lightened(0.06 * float(k % 2)))
				g.frame(Vector3(0.8, 0.8, 0.8), Transform3D(Basis(), at + spots[k]), 0.07, POST)
		&"logs":
			var laid := int(ceil(share * 10.0))
			var n := 0
			for row in 4:
				for k in 4 - row:
					if n >= laid:
						break
					n += 1
					var p := at + Vector3(-0.84 + 0.56 * float(k) + 0.28 * float(row), 0.28 + 0.48 * float(row), 0)
					g.pipe(p - Vector3(0, 0, 1.7), p + Vector3(0, 0, 1.7), 0.27, Color(0.48, 0.34, 0.21).lightened(0.05 * float(k % 3)), 9)
			if n > 0 and body != null:
				var cs := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(2.2, 0.55 if n <= 4 else 1.5, 3.4)
				cs.shape = box
				cs.position = at + Vector3(0, box.size.y * 0.5, 0)
				body.add_child(cs)
		&"roadsign":
			for x: float in [-0.8, 0.8]:
				put.call(Vector3(0.12, 2.5, 0.12), Vector3(x, 0.55, 0), POST)
			put.call(Vector3(2.2, 0.9, 0.08), Vector3(0, 1.55, 0.08), Color(0.24, 0.42, 0.30))
