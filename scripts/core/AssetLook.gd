class_name AssetLook
extends RefCounted

## The look 3 models: made by the scripts in assets/models/source/look3, saved
## as .glb with no materials of their own. Every surface carries the name of a
## material, and this is the one place that says what each name looks like, so
## the wood on a truck and the wood on a wall are the same wood.

const MODELS := "res://assets/models/look3/%s.glb"
const TEXTURES := "res://assets/textures/look3/%s.webp"

static var _materials: Dictionary = {}
static var _models: Dictionary = {}
static var _marks: Dictionary = {}

static func has(id: String) -> bool:
	return ResourceLoader.exists(MODELS % id)

## The parts of a model by name ("Body", "Wheel"): plain meshes, shared.
static func parts(id: String) -> Dictionary:
	if _models.has(id):
		return _models[id]
	var out := {}
	var scene := load(MODELS % id) as PackedScene
	if scene != null:
		var root := scene.instantiate()
		for node in root.find_children("*", "MeshInstance3D", true, false):
			out[String(node.name)] = (node as MeshInstance3D).mesh
		root.free()
	_models[id] = out
	return out

## One part as a node, with its materials on. `paint` colours the paintwork.
static func part(id: String, name: String, paint := Color.WHITE) -> MeshInstance3D:
	var mesh: Mesh = parts(id).get(name)
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	for i in mesh.get_surface_count():
		mi.set_surface_override_material(i, material((mesh as ArrayMesh).surface_get_name(i), paint))
	return mi

static func has_mark(id: String, name: String) -> bool:
	return mark(id, name, Vector3.INF) != Vector3.INF

## A named point on a model, such as where its smoke comes out.
static func mark(id: String, name: String, fallback := Vector3.ZERO) -> Vector3:
	if _marks.is_empty():
		var all: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/models/look3/marks.json"))
		_marks = all if all is Dictionary else {"": {}}
	var at: Variant = (_marks.get(id, {}) as Dictionary).get(name)
	return Vector3(at[0], at[1], at[2]) if at is Array else fallback

## What a thing without a model of its own is made of (see piece.gdshader).
enum Piece { STONE, WOOD, METAL, EARTH, CLOTH, LEATHER, HAIR, PLAID, PLAIN }

const PIECE_MAPS := {"wood": "wood_new", "wood_n": "wood_new_n", "iron": "iron", "iron_n": "iron_n",
	"rock": "land/rock", "rock_n": "land/rock_n", "dirt": "land/dirt", "canvas_n": "canvas_n", "leather_n": "leather_n"}

static var _piece_shader: Shader

static func piece(kind: Piece, color := Color.WHITE) -> ShaderMaterial:
	if _piece_shader == null:
		_piece_shader = load("res://scripts/core/piece.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _piece_shader
	m.set_shader_parameter(&"color", color)
	m.set_shader_parameter(&"kind", kind)
	for t: String in PIECE_MAPS:
		m.set_shader_parameter(t, _texture(PIECE_MAPS[t]))
	return m

## What people wear, by the name of the material in their model. Anything not
## here (a lens, a lamp, an eye) keeps the plain material it came with.
const WORN := {
	"Plaid": Piece.PLAID, "N_GreenPlaid": Piece.PLAID,
	"PlaidDark": Piece.CLOTH, "Denim": Piece.CLOTH, "Beanie": Piece.CLOTH, "N_Dress": Piece.CLOTH, "N_DressDark": Piece.CLOTH,
	"N_Slipper": Piece.CLOTH, "N_Apron": Piece.CLOTH, "N_Stocking": Piece.CLOTH, "N_Shawl": Piece.CLOTH, "N_ShawlDark": Piece.CLOTH,
	"N_Cushion": Piece.CLOTH, "N_Yarn": Piece.CLOTH, "N_Tee": Piece.CLOTH, "N_Work": Piece.CLOTH, "N_Canvas": Piece.CLOTH,
	"N_Cap": Piece.CLOTH, "N_Vis": Piece.CLOTH, "N_GreenDark": Piece.CLOTH, "N_Shirt": Piece.CLOTH, "N_Overall": Piece.CLOTH, "N_OverallDark": Piece.CLOTH,
	"Mitten": Piece.LEATHER, "Boot": Piece.LEATHER, "Belt": Piece.LEATHER, "N_Yellow": Piece.LEATHER, "N_BootBlack": Piece.LEATHER,
	"N_BootBrown": Piece.LEATHER, "N_Tan": Piece.LEATHER, "N_Leather": Piece.LEATHER, "N_Gauntlet": Piece.LEATHER,
	"Beard": Piece.HAIR, "N_Hair": Piece.HAIR, "N_Ginger": Piece.HAIR, "N_GreyBeard": Piece.HAIR, "N_DarkHair": Piece.HAIR, "N_Fur": Piece.HAIR,
	"Brass": Piece.METAL, "N_Steel": Piece.METAL, "N_Iron": Piece.METAL, "N_Wood": Piece.WOOD, "N_WoodDark": Piece.WOOD,
	"Skin": Piece.PLAIN, "SkinOld": Piece.PLAIN,
}

static var _worn: Dictionary = {}

## Gives everything under `root` its cloth, leather, hair and so on.
static func dress(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var was := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if was == null or not WORN.has(was.resource_name):
				continue
			var m := _worn.get(was.resource_name) as ShaderMaterial
			if m == null:
				m = piece(WORN[was.resource_name], was.albedo_color)
				m.resource_name = was.resource_name
				_worn[was.resource_name] = m
			mi.set_surface_override_material(i, m)

static func _texture(name: String) -> Texture2D:
	return load(TEXTURES % name) as Texture2D

static func material(name: String, paint := Color.WHITE) -> StandardMaterial3D:
	var key := name if name != "paint" else "paint" + paint.to_html()
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	match name:
		"glass":
			m.albedo_color = Color(0.5, 0.6, 0.6, 0.12)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.05
			m.metallic_specular = 0.8
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"glow":
			m.albedo_color = Color("#ffd9a0")
			m.emission_enabled = true
			m.emission = Color("#ffb45a")
			m.emission_energy_multiplier = 1.5
		"steel":
			m.albedo_color = Color("#a9adb0")
			m.metallic = 0.7
			m.roughness = 0.36
			_bump(m, "iron_n", 0.5)
		"chrome":
			m.albedo_color = Color("#d9dcdd")
			m.metallic = 1.0
			m.roughness = 0.16
			_bump(m, "iron_n", 0.12)
		"glassy":
			m.albedo_color = Color("#8fa3ad")
			m.metallic = 0.9
			m.roughness = 0.06
		"rubber":
			m.albedo_color = Color("#23211f")
			m.roughness = 0.88
			_bump(m, "leather_n", 1.0)
		_:
			# paint, paint_w, paint_roof: one texture, coloured differently.
			var painted := name.begins_with("paint")
			var tex := "paint" if painted else name
			m.albedo_texture = _texture(tex)
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			m.roughness = 0.86
			_bump(m, tex + "_n", 0.3 if painted else 1.0)
			if painted:
				m.roughness = 0.4
				m.metallic_specular = 0.55
				m.vertex_color_is_srgb = true
				if name == "paint":
					m.albedo_color = paint
			elif name == "iron":
				m.metallic = 0.75
				m.roughness = 0.5
			elif name == "brass":
				m.metallic = 0.9
				m.roughness = 0.34
	_materials[key] = m
	return m

static func _bump(m: StandardMaterial3D, texture: String, strength: float) -> void:
	m.normal_enabled = true
	m.normal_texture = _texture(texture)
	m.normal_scale = strength
