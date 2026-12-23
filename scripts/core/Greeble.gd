class_name Greeble
extends RefCounted

## Detail for models, built as one merged mesh.
##
## Every model used to be a handful of BoxMeshes, each with its own material:
## plain, and a draw call apiece. This builds the same kind of shapes - boxes,
## prisms, wedges - plus the small stuff that makes a box read as a machine
## (bolts, plates, vents, stripes, frames, pipes) into a single flat-shaded mesh
## coloured per vertex. One mesh, one shared material, however busy the model.
##
## Emissive parts (lamps, furnace mouths, crystals) go in a second surface
## with a glowing material, so a model is still one MeshInstance.
##
## Faces are wound by an outward hint rather than by bookkeeping: each quad is
## flipped if its normal points the wrong way, so nothing here can be built
## inside-out.

var _solid: SurfaceTool
var _glow: SurfaceTool
var _solid_count: int = 0
var _glow_count: int = 0
## Set above zero, each box is grown by a few of these steps more than the
## last, round a small cycle: two boxes built flush - a panel on a body, a
## stripe on a panel - then never share a face exactly, which flickers
## (z-fights). The later part sits a hair proud of the one it was laid on.
var layer_step: float = 0.0
## Added to every box's growth: a separately built part (a tailgate on its
## hinge) given a half step can never land on the body's planes.
var layer_base: float = 0.0
var _parts: int = 0
var _planes: Dictionary = {}

## What a face is made of; see kit.gdshader. AUTO goes by its colour, which is
## what tells timber from paint in most of what is built here.
enum Stuff { PLAIN, WOOD, METAL, PAINT, STONE, CLOTH, RUBBER, SHEET, END, MOSS, GLASS, AUTO }

## What to make the parts that follow of. AUTO unless something is wrong.
var stuff: Stuff = Stuff.AUTO
## What plain grey means here: steel on a machine, stone at a ruin.
var greys: Stuff = Stuff.METAL
var _grain := Vector3.ZERO
var _slab := Vector3.ZERO
var _faces: int = 0

static var _solid_material: ShaderMaterial
static var _glow_material: ShaderMaterial

func _init() -> void:
	_solid = SurfaceTool.new()
	_solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_solid.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_HALF)
	_glow = SurfaceTool.new()
	_glow.begin(Mesh.PRIMITIVE_TRIANGLES)

static func solid_material() -> Material:
	if _solid_material == null:
		_solid_material = ShaderMaterial.new()
		_solid_material.shader = load("res://scripts/core/kit.gdshader")
		var maps := {"wood": "wood_new", "wood_n": "wood_new_n", "iron": "iron", "iron_n": "iron_n", "paint": "paint",
				"rock": "land/rock", "rock_n": "land/rock_n", "canvas_n": "canvas_n"}
		for t: String in maps:
			_solid_material.set_shader_parameter(t, load("res://assets/textures/look3/%s.webp" % maps[t]))
	return _solid_material

static func glow_material() -> ShaderMaterial:
	if _glow_material == null:
		var shader := Shader.new()
		shader.code = """
shader_type spatial;
void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * 2.2;
	ROUGHNESS = 0.4;
}
"""
		_glow_material = ShaderMaterial.new()
		_glow_material.shader = shader
	return _glow_material

## What a part of this colour is made of.
func _made_of(c: Color) -> Stuff:
	if stuff != Stuff.AUTO:
		return stuff
	var h := c.h
	var s := c.s
	var v := c.v
	if v < 0.2:
		return Stuff.RUBBER
	if greys == Stuff.STONE and s < 0.06 and v > 0.56 and v < 0.8 and h > 0.2 and h < 0.64:
		return Stuff.METAL                    # tin and steel are never quite grey
	if greys == Stuff.STONE and h > 0.055 and h < 0.088 and s > 0.3 and s < 0.62 and v > 0.66:
		return Stuff.STONE                    # sandstone
	if s < 0.14:
		return Stuff.PAINT if v > 0.82 else greys
	if h > 0.03 and h < 0.135:
		if s < 0.20 and v < 0.75:
			return Stuff.STONE
		if s < 0.30 and v > 0.7:
			return Stuff.CLOTH if s > 0.22 else Stuff.PAINT
		if s > 0.62 and h < 0.062 and v < 0.6:
			return Stuff.METAL                # rust
		return Stuff.PAINT if s > 0.70 and v > 0.62 else Stuff.WOOD
	if h > 0.2 and h < 0.4 and s > 0.35 and greys == Stuff.STONE:
		return Stuff.MOSS
	return Stuff.PAINT

# --- Primitives ------------------------------------------------------------

func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	# Godot's front face is (C-A)x(B-A) pointing out; callers pass a, b, c
	# counter-clockwise seen from outside, so they are emitted a, c, b.
	var n := (b - a).cross(c - a).normalized()
	st.set_color(color)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(c)
	st.set_normal(n)
	st.add_vertex(b)

## One corner of a solid face: where it is, on the face and in the model.
func _corner(p: Vector3, n: Vector3, uv: Vector2, about: Color, color: Color) -> void:
	_solid.set_color(color)
	_solid.set_normal(n)
	_solid.set_uv(uv)
	_solid.set_custom(0, about)
	_solid.add_vertex(p)

## A flat face with its own directions: V along the grain, U across it, both in
## metres from the middle. `normals` round it off, for the side of a pipe.
func _face(ring: Array, color: Color, normals: Array = []) -> void:
	var a: Vector3 = ring[0]
	var b: Vector3 = ring[1]
	var c: Vector3 = ring[2]
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-14:
		n = (c - a).cross((ring[ring.size() - 1] as Vector3) - a)
	n = n.normalized()
	var kind := _made_of(color)
	var along := _grain
	if along != Vector3.ZERO and absf(along.dot(n)) > 0.8:
		if kind == Stuff.WOOD:
			kind = Stuff.END
		along = Vector3.ZERO
	if along == Vector3.ZERO:
		along = b - a if ring.size() < 4 or (b - a).length() > (c - b).length() else c - b
	# A big thin painted thing on a slope is a roof: iron sheet.
	if kind == Stuff.PAINT and _slab != Vector3.ZERO and n.y > 0.4 and n.y < 0.995 and absf(n.dot(_slab)) > 0.9:
		kind = Stuff.SHEET
		along = Vector3.UP
	elif kind == Stuff.SHEET and absf(n.y) < 0.995:
		along = Vector3.UP
	var v := (along - n * along.dot(n)).normalized()
	if v == Vector3.ZERO:
		v = n.cross(Vector3.RIGHT).normalized()
	var u := v.cross(n)
	var mid := Vector3.ZERO
	for p: Vector3 in ring:
		mid += p
	mid /= float(ring.size())
	var half := Vector2.ZERO
	var uvs: Array[Vector2] = []
	for p: Vector3 in ring:
		var q := Vector2((p - mid).dot(u), (p - mid).dot(v))
		uvs.append(q)
		half = Vector2(maxf(half.x, absf(q.x)), maxf(half.y, absf(q.y)))
	# Only a true rectangle has edges the shader can find.
	var square := ring.size() == 4 and normals.is_empty()
	if square:
		for q in uvs:
			square = square and absf(absf(q.x) - half.x) < 0.002 and absf(absf(q.y) - half.y) < 0.002
	_faces += 1
	var about := Color(half.x, half.y, float(kind), fmod(float(_faces) * 0.6180339, 1.0)) if square \
		else Color(0, 0, float(kind), fmod(float(_faces) * 0.6180339, 1.0))
	for k in range(1, ring.size() - 1):
		for i in [0, k + 1, k]:
			_corner(ring[i], n if normals.is_empty() else normals[i], uvs[i], about, color)

## A quad from four corners in order round its edge; `outward` says which side
## is the outside, and the quad is turned to face it.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, color: Color,
		glow: bool = false) -> void:
	var st := _glow if glow else _solid
	if (b - a).cross(c - a).dot(outward) < 0.0:
		var t := b
		b = d
		d = t
	if not glow:
		_face([a, b, c, d], color)
	else:
		_tri(st, a, b, c, color)
		_tri(st, a, c, d, color)
	if glow:
		_glow_count += 1
	else:
		_solid_count += 1

func tri(a: Vector3, b: Vector3, c: Vector3, outward: Vector3, color: Color, glow: bool = false) -> void:
	var st := _glow if glow else _solid
	if (b - a).cross(c - a).dot(outward) < 0.0:
		var t := b
		b = c
		c = t
	if glow:
		_tri(st, a, b, c, color)
	else:
		_face([a, b, c], color)
	if glow:
		_glow_count += 1
	else:
		_solid_count += 1

## A box of `size` centred on `xform`'s origin.
func box(size: Vector3, xform: Transform3D, color: Color, glow: bool = false) -> void:
	if layer_step > 0.0:
		# Grown in the box's own frame, whatever it is scaled by - by the
		# first step that puts none of its faces on a plane some earlier box
		# already has a face on.
		var scale := xform.basis.get_scale()
		var grow := layer_step
		var keys: Array[String] = []
		for attempt in 32:
			grow = layer_base + layer_step * float(1 + (_parts + attempt) % 32)
			keys = _face_keys(size, xform, grow)
			var clash := false
			for k in keys:
				if _planes.has(k):
					clash = true
					break
				# And the plane either side: a hair apart is as bad.
				var parts := k.rsplit(",", true, 1)
				var d := int(parts[1])
				if _planes.has("%s,%d" % [parts[0], d - 1]) or _planes.has("%s,%d" % [parts[0], d + 1]):
					clash = true
					break
			if not clash:
				break
		for k in keys:
			_planes[k] = true
		size += Vector3(grow / maxf(scale.x, 0.0001), grow / maxf(scale.y, 0.0001), grow / maxf(scale.z, 0.0001))
		_parts += 1
	if greys == Stuff.STONE and not glow and size.x * size.y * size.z > 0.3 and size[size.min_axis_index()] > 0.42 \
			and _made_of(color) == Stuff.STONE:
		_rough(size, xform, color, false)
		return
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for i in 8:
		corners.append(xform * Vector3(
			h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	var centre := xform.origin
	# Grain runs the long way; a thin broad box is a slab, which way up it lies.
	var real := (size * xform.basis.get_scale()).abs()
	var long := real.max_axis_index()
	var thin := real.min_axis_index()
	_grain = xform.basis[long].normalized()
	_slab = xform.basis[thin].normalized() if long != thin and real[thin] < 0.3 and real[3 - long - thin] > 0.9 else Vector3.ZERO
	# Each face as four corner indices round its edge.
	for f in [[1, 3, 7, 5], [0, 4, 6, 2], [2, 6, 7, 3], [0, 1, 5, 4], [4, 5, 7, 6], [0, 2, 3, 1]]:
		var a: Vector3 = corners[f[0]]
		var b: Vector3 = corners[f[1]]
		var c: Vector3 = corners[f[2]]
		var d: Vector3 = corners[f[3]]
		var face_centre := (a + b + c + d) * 0.25
		# Top faces a touch lighter and undersides darker: a cheap bevel of
		# light that keeps flat colours from looking flat.
		var n := (face_centre - centre)
		var shade := color
		if n.normalized().dot(xform.basis.y.normalized()) > 0.7:
			shade = color.lightened(0.06)
		elif n.normalized().dot(xform.basis.y.normalized()) < -0.7:
			shade = color.darkened(0.12)
		quad(a, b, c, d, n, shade, glow)
	_grain = Vector3.ZERO
	_slab = Vector3.ZERO

## The planes a box's six faces would lie on, grown by `grow`, as keys fine
## enough (0.2 mm) to tell flush faces from ones already apart.
func _face_keys(size: Vector3, xform: Transform3D, grow: float) -> Array[String]:
	var out: Array[String] = []
	for axis in 3:
		var along: Vector3 = xform.basis[axis]
		var n := along.normalized()
		var half := size[axis] * along.length() * 0.5 + grow * 0.5
		var centre := n.dot(xform.origin)
		for side in [-1.0, 1.0]:
			var nn: Vector3 = n * side
			var d: float = centre * side + half
			out.append("%d,%d,%d,%d" % [roundi(nn.x * 200), roundi(nn.y * 200), roundi(nn.z * 200), roundi(d * 5000)])
	return out

## Shorthand: a box at a position, unrotated.
func block(size: Vector3, pos: Vector3, color: Color, glow: bool = false) -> void:
	box(size, Transform3D(Basis(), pos), color, glow)

## An n-sided prism standing on `xform`'s origin, up its Y axis. Different
## radii make a frustum, a zero top radius a pyramid.
func prism(sides: int, r_bottom: float, r_top: float, height: float, xform: Transform3D,
		color: Color, glow: bool = false, caps: bool = true) -> void:
	sides = maxi(3, sides)
	# Six sides or more means round: drawn round, with enough sides to pass.
	var smooth := not (greys == Stuff.STONE and _made_of(color) in [Stuff.STONE, Stuff.MOSS]) and sides >= 6 and not glow and r_top > 0.001
	if smooth and maxf(r_bottom, r_top) * xform.basis.x.length() > 0.05:
		sides = maxi(sides, 12)
	var bottom: Array[Vector3] = []
	var top: Array[Vector3] = []
	for i in sides:
		var a := TAU * (float(i) + 0.5) / float(sides)
		bottom.append(xform * Vector3(cos(a) * r_bottom, 0.0, sin(a) * r_bottom))
		top.append(xform * Vector3(cos(a) * r_top, height, sin(a) * r_top))
	var axis_bottom := xform * Vector3.ZERO
	var axis_top := xform * Vector3(0, height, 0)
	for i in sides:
		var j := (i + 1) % sides
		var mid := (bottom[i] + bottom[j] + top[i] + top[j]) * 0.25
		var out := mid - (axis_bottom + axis_top) * 0.5
		if smooth:
			_grain = (axis_top - axis_bottom).normalized()
			var lean := (r_bottom - r_top) / maxf(height, 0.001)
			var na := (xform.basis * Vector3(cos(TAU * (i + 0.5) / sides), lean, sin(TAU * (i + 0.5) / sides))).normalized()
			var nb := (xform.basis * Vector3(cos(TAU * (i + 1.5) / sides), lean, sin(TAU * (i + 1.5) / sides))).normalized()
			_around(bottom[i], bottom[j], top[j], top[i], na, nb, out, color, float(i) / sides * TAU * (r_bottom + r_top) * 0.5)
			_grain = Vector3.ZERO
		elif r_top <= 0.001:
			tri(bottom[i], bottom[j], axis_top, out, color, glow)
		else:
			quad(bottom[i], bottom[j], top[j], top[i], out, color, glow)
	if caps:
		var up := axis_top - axis_bottom
		for i in sides:
			var j := (i + 1) % sides
			tri(axis_bottom, bottom[i], bottom[j], -up, color.darkened(0.12), glow)
			if r_top > 0.001:
				tri(axis_top, top[i], top[j], up, color.lightened(0.06), glow)

## One stave of a round thing: lit as a curve, its grain carried on round.
func _around(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, outward: Vector3, color: Color, u0: float) -> void:
	var u1 := u0 + (b - a).length()
	var tall := (d - a).length()
	var kind := _made_of(color)
	var about := Color(0, 0, float(kind), 0.37)
	var ps := [a, b, c, d]
	var ns := [na, nb, nb, na]
	var uvs := [Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, tall), Vector2(u0, tall)]
	var order := [0, 2, 1, 0, 3, 2]
	if (b - a).cross(c - a).dot(outward) < 0.0:
		order = [0, 1, 2, 0, 2, 3]
	for i: int in order:
		_corner(ps[i], ns[i], uvs[i], about, color)
	_solid_count += 1

## Natural stone, filling a box: the box (or a ball in it) broken into facets,
## worn in at the edges and never standing out past it.
func _rough(size: Vector3, xform: Transform3D, color: Color, ball: bool) -> void:
	var h := size * 0.5
	var small := size[size.min_axis_index()]
	var deep := minf(small * 0.2, 0.3)
	var salt := xform.origin * 1.7
	var where := func(p: Vector3) -> Vector3:
		# p on the unit cube. The same p gives the same corner on every face.
		var q := p
		if ball:
			q = p.normalized() * lerpf(0.82, 1.0, _rand(p * 7.0 + salt))
		else:
			# Corners rounded off, as weather does.
			var out := p.abs()
			var edge := (out.x + out.y + out.z - out[out.max_axis_index()]) * 0.5
			q = p * (1.0 - 0.10 * edge * edge)
			var pull := Vector3(_rand(p * 5.0 + salt), _rand(p * 5.0 + salt + Vector3.ONE * 3.1), _rand(p * 5.0 + salt - Vector3.ONE * 5.3))
			q -= p.sign() * pull * Vector3(deep / h.x, deep / h.y, deep / h.z) * Vector3(absf(p.x), absf(p.y), absf(p.z))
		return xform * (q * h)
	for axis in 3:
		var a := (axis + 1) % 3
		var b := (axis + 2) % 3
		var na := 4 if ball else clampi(roundi(size[a] / 0.55), 3, 6)
		var nb := 4 if ball else clampi(roundi(size[b] / 0.55), 3, 6)
		for side: float in [-1.0, 1.0]:
			for i in na:
				for j in nb:
					var c: Array[Vector3] = []
					for d in [[0, 0], [1, 0], [1, 1], [0, 1]]:
						var p := Vector3.ZERO
						p[axis] = side
						p[a] = snappedf(-1.0 + 2.0 * float(i + d[0]) / float(na), 0.001)
						p[b] = snappedf(-1.0 + 2.0 * float(j + d[1]) / float(nb), 0.001)
						c.append(where.call(p))
					var out: Vector3 = (c[0] + c[2]) * 0.5 - xform.origin
					if not ball:
						# Of a tall stone, the middle is no guide to which way is out.
						out = xform.basis[axis] * side
					var tone := color.lightened(0.07 * _rand(c[0])) if (i + j) % 2 == 0 else color.darkened(0.09 * _rand(c[2]))
					if (i + j) % 2 == 0:
						tri(c[0], c[1], c[2], out, tone)
						tri(c[0], c[2], c[3], out, tone)
					else:
						tri(c[1], c[2], c[3], out, tone)
						tri(c[1], c[3], c[0], out, tone)

static func _rand(p: Vector3) -> float:
	var s := sin(p.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453
	return s - floorf(s)

## The corners of a dodecahedron with circumradius 1: twelve pentagons, the
## shape rough gemstone comes out of the ground in here.
static func dodecahedron_points() -> PackedVector3Array:
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var inv := 1.0 / phi
	var pts := PackedVector3Array()
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				pts.append(Vector3(x, y, z))
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			pts.append(Vector3(0, a * inv, b * phi))
			pts.append(Vector3(a * inv, b * phi, 0))
			pts.append(Vector3(a * phi, 0, b * inv))
	for i in pts.size():
		pts[i] = pts[i] / sqrt(3.0)
	return pts

## A dodecahedron of circumradius `radius` about `xform`'s origin (which may
## be scaled to stretch it). Each face gets a slightly different shade so the
## facets read.
func dodecahedron(radius: float, xform: Transform3D, color: Color, glow: bool = false) -> void:
	if not glow and greys == Stuff.STONE and _made_of(color) == Stuff.STONE:
		_rough(Vector3.ONE * radius * 1.9, xform, color, true)
		return
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var pts := dodecahedron_points()
	var normals: Array[Vector3] = []
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			normals.append(Vector3(0, a * phi, b).normalized())
			normals.append(Vector3(a, 0, b * phi).normalized())
			normals.append(Vector3(a * phi, b, 0).normalized())
	var centre := xform * Vector3.ZERO
	for fi in normals.size():
		var n: Vector3 = normals[fi]
		var best := -INF
		for p in pts:
			best = maxf(best, p.dot(n))
		var face: Array[Vector3] = []
		for p in pts:
			if p.dot(n) > best - 0.01:
				face.append(p)
		var mid := Vector3.ZERO
		for p in face:
			mid += p
		mid /= float(face.size())
		var u := (face[0] - mid).normalized()
		var v := n.cross(u)
		face.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return atan2((a - mid).dot(v), (a - mid).dot(u)) < atan2((b - mid).dot(v), (b - mid).dot(u)))
		var shade := color.lightened(0.08) if fi % 3 == 0 else (color.darkened(0.08) if fi % 3 == 1 else color)
		var c0 := xform * (mid * radius)
		for k in face.size():
			var a := xform * (face[k] * radius)
			var b := xform * (face[(k + 1) % face.size()] * radius)
			tri(c0, a, b, c0 - centre, shade, glow)

## A prism lying from `from` to `to`: pipes, rollers, rails, beams.
func pipe(from: Vector3, to: Vector3, radius: float, color: Color, sides: int = 6,
		glow: bool = false) -> void:
	var along := to - from
	if along.length() < 0.001:
		return
	var y := along.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	prism(sides, radius, radius, along.length(), Transform3D(Basis(x, y, z), from), color, glow)

## A wedge: a box whose top slopes down from the back (-Z) to the front (+Z).
func wedge(size: Vector3, xform: Transform3D, color: Color) -> void:
	var h := size * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return xform * Vector3(x, y, z)
	var bl: Vector3 = p.call(-h.x, -h.y, h.z)
	var br: Vector3 = p.call(h.x, -h.y, h.z)
	var bbl: Vector3 = p.call(-h.x, -h.y, -h.z)
	var bbr: Vector3 = p.call(h.x, -h.y, -h.z)
	var tl: Vector3 = p.call(-h.x, h.y, -h.z)
	var tr: Vector3 = p.call(h.x, h.y, -h.z)
	var c := xform.origin
	quad(bl, br, bbr, bbl, (bl + bbr) * 0.5 - c - xform.basis.y, color.darkened(0.12))
	quad(bbl, bbr, tr, tl, (bbl + tr) * 0.5 - c, color)
	quad(bl, br, tr, tl, (bl + tr) * 0.5 - c + xform.basis.y * 0.01, color.lightened(0.06))
	tri(bl, bbl, tl, -xform.basis.x, color)
	tri(br, bbr, tr, xform.basis.x, color)

# --- Detail ----------------------------------------------------------------

## The edges of a box as square beams: a frame that makes a panel read as a
## built thing with corners, rather than a block.
func frame(size: Vector3, xform: Transform3D, beam: float, color: Color) -> void:
	var h := size * 0.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			box(Vector3(beam, size.y, beam), xform * Transform3D(Basis(), Vector3(sx * h.x, 0, sz * h.z)), color)
	for sy in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			box(Vector3(beam, beam, size.z), xform * Transform3D(Basis(), Vector3(sx * h.x, sy * h.y, 0)), color)
		for sz in [-1.0, 1.0]:
			box(Vector3(size.x, beam, beam), xform * Transform3D(Basis(), Vector3(0, sy * h.y, sz * h.z)), color)

## A raised plate on a face, with a bolt at each corner. `xform` sits on the
## face with +Z pointing out of it.
func plate(width: float, height: float, xform: Transform3D, color: Color,
		bolt_color: Color = Color(0.72, 0.72, 0.70)) -> void:
	box(Vector3(width, height, 0.05), xform * Transform3D(Basis(), Vector3(0, 0, 0.025)), color)
	var inset := minf(0.12, minf(width, height) * 0.2)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			box(Vector3(0.06, 0.06, 0.04), xform * Transform3D(Basis(),
				Vector3(sx * (width * 0.5 - inset), sy * (height * 0.5 - inset), 0.07)), bolt_color)

## Horizontal slats on a face: a vent or a grille.
func vent(width: float, height: float, xform: Transform3D, color: Color, slats: int = 4) -> void:
	box(Vector3(width, height, 0.03), xform * Transform3D(Basis(), Vector3(0, 0, 0.015)), color.darkened(0.45))
	for i in slats:
		var y := -height * 0.5 + height * (float(i) + 0.5) / float(slats)
		box(Vector3(width * 0.94, height / float(slats) * 0.45, 0.06),
			xform * Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, y, 0.05)), color)

## Diagonal warning stripes along a strip lying on a face.
func stripes(length: float, width: float, xform: Transform3D, a: Color = Color(0.95, 0.74, 0.16),
		b: Color = Color(0.10, 0.10, 0.09)) -> void:
	var count := maxi(2, int(length / (width * 1.2)))
	var seg := length / float(count)
	for i in count:
		var x := -length * 0.5 + seg * (float(i) + 0.5)
		box(Vector3(seg, width, 0.04), xform * Transform3D(Basis(), Vector3(x, 0, 0.02)),
			a if i % 2 == 0 else b)

## A lamp: a small housing and a glowing lens.
func lamp(xform: Transform3D, color: Color = Color(1.0, 0.82, 0.45), size: float = 0.22) -> void:
	box(Vector3(size * 1.4, size * 1.4, size * 0.6), xform, Color(0.16, 0.16, 0.15))
	box(Vector3(size, size, size * 0.4), xform * Transform3D(Basis(), Vector3(0, 0, size * 0.4)), color, true)

## Scatters rivets along a line.
func rivets(from: Vector3, to: Vector3, count: int, color: Color = Color(0.7, 0.7, 0.68),
		size: float = 0.05) -> void:
	for i in count:
		var t := (float(i) + 0.5) / float(count)
		block(Vector3(size, size, size), from.lerp(to, t), color)

# --- Output ----------------------------------------------------------------

func is_empty() -> bool:
	return _solid_count == 0 and _glow_count == 0

func commit() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if _solid_count > 0:
		_solid.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, solid_material())
	if _glow_count > 0:
		_glow.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, glow_material())
	return mesh

## The mesh as a MeshInstance3D, ready to add.
func instance(name: String = "Greeble", cast_shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = commit()
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
