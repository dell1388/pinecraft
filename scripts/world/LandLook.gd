class_name LandLook
extends RefCounted

## The look of the land (golden light, painted ground): its textures, models
## and materials, and the map the ground shader reads. Only how things are
## drawn; the land's shape, and what is solid, are Terrain's as before.
##
## The textures and models are made by scripts, kept in
## assets/models/source/look3_land; tools/LandModels.gd brings the models in.

const TEX := "res://assets/textures/look3/land/%s.webp"
const MODEL := "res://assets/models/look3/land/%s.res"
const SHADERS := "res://scripts/world/land/%s.gdshader"
const Workers := preload("res://scripts/core/Workers.gd")

## Whatever changes its material with the Shaders setting: `set_fancy(on)`.
const GROUP := &"land_look"

static var _cache: Dictionary = {}
## Shaders on (Terrain.set_fancy keeps it).
static var on: bool = true

static func tex(name: String) -> Texture2D:
	var key := "t:" + name
	if not _cache.has(key):
		_cache[key] = load(TEX % name)
	return _cache[key]

static func model(name: String) -> Mesh:
	var key := "m:" + name
	if not _cache.has(key):
		var mesh: Mesh = load(MODEL % name)
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, material(String(mesh.get_meta("materials")[i])))
		_cache[key] = mesh
	return _cache[key]

static func _shaded(shader: String, textures: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS % shader)
	for t: String in textures:
		m.set_shader_parameter(t, tex(t))
	return m

static func material(name: String) -> Material:
	var key := "mat:" + name
	if _cache.has(key):
		return _cache[key]
	var made: Material
	match name:
		"water":
			made = _shaded("water", [])
			(made as ShaderMaterial).set_shader_parameter(&"ripple", tex("snow_n"))
		"stone":
			made = _shaded("stone", ["rock", "rock_n"])
		"cloth":
			var c := StandardMaterial3D.new()
			c.vertex_color_use_as_albedo = true
			c.vertex_color_is_srgb = true
			c.roughness = 0.8
			made = c
		_:
			var m := StandardMaterial3D.new()
			m.vertex_color_use_as_albedo = true
			m.albedo_texture = tex(name)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			m.roughness = 0.86
			if name in ["bush", "dry", "tuft", "flowers"]:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.42
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.backlight_enabled = true
				m.backlight = Color(0.5, 0.36, 0.14) if name == "dry" else Color(0.30, 0.34, 0.09)
				m.metallic_specular = 0.25
			else:
				m.normal_enabled = true
				m.normal_texture = tex("rock_n")
			made = m
	_cache[key] = made
	return made

## The ground's material for a map, or with `road_half` over 0 the same for a
## road of that half width laid on it.
static func ground(terrain: Terrain, road_half: float = 0.0) -> ShaderMaterial:
	var m := _shaded("ground", ["grass", "dirt", "sand", "snow", "rock", "rock_red",
		"grass_n", "dirt_n", "sand_n", "snow_n", "rock_n"])
	give_map(m, terrain)
	m.set_shader_parameter(&"road", 1.0 if road_half > 0.0 else 0.0)
	m.set_shader_parameter(&"road_half", road_half)
	return m

## The map, as ground.gdshaderinc wants it.
static func give_map(m: ShaderMaterial, terrain: Terrain) -> void:
	var map: Dictionary = terrain.look_map
	if map.is_empty():
		return
	for k: String in map:
		m.set_shader_parameter(k, map[k])

## A map's grids as textures. The heights and biomes go over as they are; the
## painted map (red: sand by the water, green: worn earth, blue: scorched) is
## worked out across the worker threads.
static func make_map(terrain: Terrain, tree: SceneTree = null) -> Dictionary:
	var n := terrain._cells + 1
	if n < 2 or terrain._heights.size() != n * n:
		return {}
	var rows: Array = []
	rows.resize(n)
	# Worn earth where a road just stops, so it fades out instead of being cut off.
	var ends: Array = []
	for i in terrain.road_paths.size():
		for last in [false, true]:
			if terrain.road_stops(i, last):
				var p: Vector3 = terrain.road_paths[i].path[-1 if last else 0]
				if not terrain.in_clear_zone(p.x, p.z):
					ends.append([p.x, p.z, 11.0])
	await Workers.group(_paint_row.bind(terrain, n, rows, ends), n, "land paint", tree)
	var painted := PackedByteArray()
	for r: PackedByteArray in rows:
		painted.append_array(r)
	return {
		"heights": ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RF, terrain._heights.to_byte_array())),
		"biomes": ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_R8, terrain._biomes)),
		"painted": ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RGB8, painted)),
		"drift": tex("cloud"), "map_half": terrain.half_extent, "cell": Terrain.CELL, "points": float(n)}

static func _paint_row(iz: int, terrain: Terrain, n: int, rows: Array, ends: Array) -> void:
	var row := PackedByteArray()
	row.resize(n * 3)
	var z := -terrain.half_extent + float(iz) * Terrain.CELL
	# What reaches this row: yards, and scorched craters.
	var yards: Array = ends.filter(func(e: Array) -> bool: return absf(float(e[1]) - z) < float(e[2]))
	for site in terrain.build_sites:
		var c: Vector3 = site.centre
		var r := float(site.radius)
		if absf(c.z - z) < r and r < 45.0 and not terrain.in_clear_zone(c.x, c.z):
			yards.append([c.x, c.z, r])
	var craters: Array = []
	for f in terrain.features:
		if String(f.kind) == "crater":
			var r := float(f.radius) * 1.35
			if absf((f.centre as Vector2).y - z) < r:
				craters.append([(f.centre as Vector2).x, (f.centre as Vector2).y, r])
	for ix in n:
		var i := iz * n + ix
		var h := terrain._heights[i]
		var x := -terrain.half_extent + float(ix) * Terrain.CELL
		if h < terrain.level_of(i) - 0.3:
			row[ix * 3] = 255
		elif h < 1.4 and terrain._biomes[i] != Terrain.Biome.SWAMP \
				and terrain._near_water(mini(ix, n - 2), mini(iz, n - 2)):
			row[ix * 3] = 255
		var wear := 0.0
		for y in yards:
			var d := Vector2(x - y[0], z - y[1]).length() / float(y[2])
			wear = maxf(wear, 1.0 - smoothstep(0.45, 0.95, d))
		if terrain._biomes[i] == Terrain.Biome.ASH:
			row[ix * 3 + 2] = 215
		row[ix * 3 + 1] = int(wear * 200.0)
		for c in craters:
			var d := Vector2(x - c[0], z - c[1]).length() / float(c[2])
			row[ix * 3 + 2] = maxi(row[ix * 3 + 2], int(255.0 * (1.0 - smoothstep(0.5, 1.0, d))))
	rows[iz] = row
