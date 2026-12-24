class_name Store
extends Node3D

## A shop you walk around in.
##
## The floor is laid out in sections - Tools, Vehicles, Conveyors, Machinery,
## Gear, Doodads - each a bay with a big sign over it and a stepped shelf of
## boxes. Every box has a picture of what is inside printed on its front, and
## machine tiers wear a T1 / T2 / T3 badge. You carry what you want to the
## counter, the till charges for everything standing on it, and a paid box is
## yours to carry off and open wherever you like. Walk out holding something
## you have not paid for and it goes back on its shelf.
##
## There are two: the general store in town, and Summit Outfitters up in the
## high country, which sells the best tools, the heavy trucks and the top tier
## of every machine. Land is sold at the general store's desk.

signal purchased(box_id: StringName, price: int)
signal opened(box_id: StringName, what: String)

## Footprint of the shop floor. Unpaid stock may not leave it.
@export var extents: Vector3 = Vector3(30.0, 5.0, 22.0)

var manager: LooseItemManager
var plot: Plot
var plot_id: int = 0
var store_id: StringName = &"general"
var store_name: String = "GENERAL STORE"

## One shelf slot per product:
## {box, kind, target, tier, section, color, spot, basis, item}
var slots: Array[Dictionary] = []

var _g: Greeble
var _counter_area: Area3D
var _counter_shape: CollisionShape3D
var _till: Node3D
var _desk: Node3D
var _poll: float = 0.0
var _art: BoxArt

const WALL_HEIGHT := 5.0
const BAY_DEPTH := 2.8

func setup(p_manager: LooseItemManager, p_plot: Plot = null, p_plot_id: int = 0,
		p_store: StringName = &"general") -> void:
	manager = p_manager
	plot = p_plot
	plot_id = p_plot_id
	store_id = p_store
	var def := GameData.store_def(p_store)
	store_name = String(def.get("name", "STORE"))
	if p_store != &"general":
		extents = Vector3(26.0, 5.0, 18.0)

func _ready() -> void:
	_art = BoxArt.new()
	add_child(_art)
	_build()
	restock()
	set_physics_process(true)

func has_land_desk() -> bool:
	return store_id == &"general"

func contains(point: Vector3) -> bool:
	var local := to_local(point)
	return absf(local.x) <= extents.x * 0.5 and absf(local.z) <= extents.z * 0.5 \
		and local.y >= -2.0 and local.y <= extents.y

func till_position() -> Vector3:
	return _till.global_position

func desk_position() -> Vector3:
	return _desk.global_position if _desk != null else Vector3(INF, INF, INF)

## Which part of the shop the player is aiming at.
func role_at(point: Vector3) -> StringName:
	if point.distance_to(till_position()) <= 2.6:
		return &"till"
	if _desk != null and point.distance_to(desk_position()) <= 2.2:
		return &"desk"
	return &""

# --- Stock -----------------------------------------------------------------

## What this box costs. Nothing is priced in two places: tools cost what
## tools.json says, a building costs its unit price (a machine above its
## first tier, that level of its track), gear costs its next level.
func price_of(slot: Dictionary) -> int:
	var list := _list_price(slot)
	# A sale or a shortage (see EventEffects) changes it for a while.
	return int(round(float(list) * EventEffects.shop_price(slot.kind))) if list > 0 else list

## The planks and bars it takes as well, for the big things.
func needs_of(slot: Dictionary) -> Dictionary:
	return GameData.materials_needed(slot.target, int(slot.get("tier", 1))) if slot.kind in [&"unlock", &"tier"] else {}

func _list_price(slot: Dictionary) -> int:
	var target: StringName = slot.target
	match slot.kind:
		&"tool":
			return int(GameData.tool(target).get("cost", -1))
		&"upgrade":
			if not PlayerKit.personal(target):
				return PlayerState.next_cost(target) if _next_fits(PlayerState, slot) else -1
			# Priced for whoever is furthest behind: that is who it is for.
			var cost := -1
			for k in kits():
				if not _next_fits(k, slot):
					continue
				var c: int = k.next_cost(target)
				if c >= 0 and (cost < 0 or c < cost):
					cost = c
			return cost
		&"part":
			return int(GameData.upgrade_level(target, int(slot.get("level", 2))).get("cost", -1))
		&"item":
			var def := GameData.item(target)
			return def.cost if def != null and def.cost > 0 else -1
		&"food":
			return int(GameData.food(target).get("cost", -1))
		&"tier":
			var tier: int = int(slot.tier)
			if tier <= 1:
				var def := GameData.building(target)
				return def.cost if def != null else -1
			return int(GameData.upgrade_level(target, tier).get("cost", -1))
	var b := GameData.building(target)
	return b.cost if b != null else -1

## Whether the shop still has a reason to stock this: a tool you have or a
## maxed track is gone. Buildings are always on the shelf - each box is one
## copy to build, so you buy as many as you want to put up.
func available(slot: Dictionary) -> bool:
	var target: StringName = slot.target
	match slot.kind:
		&"tool":
			for k in kits():
				if not k.owns_tool(target):
					return true
			return false
		&"upgrade":
			if not PlayerKit.personal(target):
				return not PlayerState.at_max(target) and _next_fits(PlayerState, slot)
			for k in kits():
				if not k.at_max(target) and _next_fits(k, slot):
					return true
			return false
	return true

## A gear box can be for only some of a track's levels (`min_next`,
## `max_next`: the level it raises you to): the ordinary levels in town, the
## top one up at the summit.
static func _next_fits(kit: Object, slot: Dictionary) -> bool:
	var next: int = int(kit.call("level", slot.target)) + 1
	return next >= int(slot.get("min_next", 0)) and next <= int(slot.get("max_next", 999))

## Whose tools and gear the shelf stocks for: this machine's player and, in
## co-op, every guest. Set by World.
var kit_source: Callable

func kits() -> Array:
	if kit_source.is_valid():
		return kit_source.call()
	return [PlayerState]

## Why a box cannot be bought yet, or "" if it can. Nothing is: buy in any
## order you like - a higher tier bought first brings the machine with it.
func blocked(_slot: Dictionary) -> String:
	return ""

## Puts a box back on every shelf slot that should have one.
func restock() -> int:
	var placed := 0
	for slot in slots:
		var live := slot.item as LooseItem
		if live != null and is_instance_valid(live) and live.state != LooseItem.State.POOLED:
			if available(slot) or live.owned:
				continue
			# No longer for sale: take it back off the shelf.
			manager.despawn(live)
			slot.item = null
			continue
		slot.item = null
		if not available(slot) or _clock < float(slot.get("back_at", 0.0)):
			continue
		var box := manager.spawn(slot.box, Transform3D(slot.basis, slot.spot), plot_id)
		if box == null:
			continue
		# Shop stock is kept however busy the world gets (see LooseItemManager).
		box.shop_stock = true
		_dress_box(box, slot)
		box.sleeping = true
		slot.item = box
		placed += 1
	return placed

## The box's printed front: the product's picture, its name, a price, and a
## tier badge where there is one.
func _dress_box(box: LooseItem, slot: Dictionary) -> void:
	var size: Vector3 = box.dims.size
	var face := size.z * 0.5 + 0.004
	var flat := size.y < 0.6
	# The picture: on the front of a tall box, on the lid of a flat one.
	var sticker := MeshInstance3D.new()
	var quad := QuadMesh.new()
	if flat:
		var side := minf(size.x, size.z) * 0.92
		quad.size = Vector2(side, side)
		sticker.rotation = Vector3(-PI * 0.5, 0, 0)
		sticker.position = Vector3(0, size.y * 0.5 + 0.004, 0)
	else:
		var side := minf(size.x * 0.9, size.y * 0.66)
		quad.size = Vector2(side, side)
		sticker.position = Vector3(0, size.y * 0.5 - side * 0.5 - 0.04, face)
	sticker.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_color = (slot.color as Color).lightened(0.3)
	mat.roughness = 0.8
	sticker.material_override = mat
	box.add_extra_node(sticker)
	_art.request(slot, func(tex: Texture2D):
		if is_instance_valid(sticker):
			mat.albedo_color = Color.WHITE
			mat.albedo_texture = tex)
	# Name and price along the bottom of the front.
	var px := 0.0026
	var label := Label3D.new()
	label.text = "%s   %s" % [GameData.product_name(slot), UIKit.money(price_of(slot)) if price_of(slot) >= 0 else ""]
	label.font = UITheme.font(800)
	label.font_size = 48
	label.pixel_size = px
	label.width = (size.x - 0.08) / px
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.outline_size = 10
	label.outline_modulate = Color(0, 0, 0, 0.6)
	label.modulate = Color.WHITE
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	label.position = Vector3(0, -size.y * 0.5 + 0.05, face + 0.002)
	box.add_extra_node(label)
	slot["tag"] = label
	if slot.kind == &"tier" or slot.kind == &"part":
		var badge := Label3D.new()
		badge.text = ("T%d" % int(slot.tier)) if slot.kind == &"tier" else ("L%d" % int(slot.get("level", 2)))
		badge.font = UITheme.font(800)
		badge.font_size = 96
		badge.pixel_size = 0.003
		badge.outline_size = 18
		badge.outline_modulate = (slot.color as Color).darkened(0.5)
		badge.modulate = Color(1, 1, 1)
		badge.position = Vector3(size.x * 0.5 - 0.14, size.y * 0.5 - 0.12, face + 0.004)
		box.add_extra_node(badge)

## Writes the prices on the shelf again, for a sale or the end of one.
func reprice() -> void:
	for slot in slots:
		var tag: Variant = slot.get("tag", null)
		if is_instance_valid(tag) and slot.item != null:
			var cost := price_of(slot)
			(tag as Label3D).text = "%s   %s" % [GameData.product_name(slot), UIKit.money(cost) if cost >= 0 else ""]

## Everything standing on the counter right now.
func on_counter() -> Array[LooseItem]:
	var out: Array[LooseItem] = []
	if manager == null:
		return out
	for body in Trigger.bodies_inside(_counter_area, _counter_shape, 0.3):
		var item := body as LooseItem
		if item != null and item.state == LooseItem.State.FREE:
			out.append(item)
	return out

func _slot_for(box_id: StringName) -> Dictionary:
	for slot in slots:
		if slot.box == box_id:
			return slot
	return {}

## Spec: an interaction at the counter buys the objects on it. `carried` is
## whatever the player is holding as they ask.
func buy(carried: Array[LooseItem] = []) -> Dictionary:
	var items := on_counter()
	for item in carried:
		if is_instance_valid(item) and not items.has(item):
			items.append(item)
	var bought := 0
	var spent := 0
	var refused: Array[String] = []
	for item in items:
		if item.owned:
			continue        # already paid for, just sitting there
		var slot := _slot_for(item.item_id)
		if slot.is_empty():
			continue
		var price := price_of(slot)
		if price < 0:
			refused.append("%s is not for sale" % GameData.item_name(item.item_id))
			continue
		var why := blocked(slot)
		if why != "":
			refused.append(why)
			continue
		var needs := needs_of(slot)
		if not needs.is_empty():
			var lacking := BulkGoods.short(manager, global_position, needs)
			if lacking != "":
				refused.append("%s: %s" % [GameData.product_name(slot), lacking])
				continue
		if not Economy.try_spend(price):
			refused.append("%s costs $%d" % [GameData.product_name(slot), price])
			continue
		if not needs.is_empty():
			BulkGoods.use(manager, global_position, needs)
		item.owned = true
		if slot.item == item:
			slot.item = null
		bought += 1
		spent += price
		purchased.emit(item.item_id, price)
	restock()
	return {"bought": bought, "spent": spent, "refused": refused}

## Spec: once purchased, the box can be carried and moved like any other object.
## Opening one is what actually delivers what is inside.
func open_box(item: LooseItem, kit: Object = null) -> String:
	if kit == null:
		kit = PlayerState
	if item == null or not is_instance_valid(item):
		return "nothing to open"
	var slot := _slot_for(item.item_id)
	if slot.is_empty():
		return "that is not a box"
	if not item.owned:
		return "that one has not been paid for"
	var target: StringName = slot.target
	var what := ""
	match slot.kind:
		&"item":
			# The box holds one of the thing itself (a stick of TNT), set down
			# where the box was, yours.
			var inside := manager.spawn(target, item.global_transform, item.plot_id, Vector3.ZERO, {}, true)
			if inside == null:
				return "no room to unpack it"
			inside.owned = true
			inside.claim = item.claim
			what = "%s unpacked%s" % [GameData.item_name(target),
				" - [E] on it lights the fuse, then throw it" if target == &"tnt_stick" else ""]
		&"food":
			kit.vitals.add_food(target)
			what = "%s in your pack - [N] to eat or drink" % String(GameData.food(target).get("display_name", target)).to_lower()
		&"tool":
			if not kit.give_tool(target):
				return "you already have a %s" % GameData.tool_name(target)
			what = "%s added to your inventory - it is on the hotbar [I]" % GameData.tool_name(target)
		&"part":
			var lvl: int = int(slot.get("level", 2))
			PlayerState.add_part(target, lvl)
			what = "%s added to your parts - fit it to a vehicle at its pad [R]" % GameData.part_name(target, lvl)
		&"upgrade":
			if kit is PlayerKit and PlayerKit.personal(target):
				if not (kit as PlayerKit).level_up(target):
					return "your %s is as good as it gets" % String(target)
				what = "%s is now %s" % [String(target).replace("_", " "), kit.label(target)]
			elif kit.at_max(target):
				return "your %s is as good as it gets" % String(target)
			else:
				what = _level_up(target)
		_:
			# One copy of the building, at the box's tier, to put up in build
			# mode for free. A higher tier is its own machine: it does not
			# bring the lower one with it.
			var tier: int = int(slot.get("tier", 1))
			_unlock(target)
			PlayerState.add_copy(target, tier)
			var def := PlayerState.def_at_tier(target, tier)
			what = "%s added - build it in build mode (%d to build)" % [
				def.display_name if def != null else String(target), PlayerState.spare_count(target, tier)]
	manager.despawn(item)
	restock()
	opened.emit(item.item_id, what)
	return what

func _unlock(target: StringName) -> void:
	if not PlayerState.is_unlocked(target):
		PlayerState.unlocked_buildings.append(target)
		PlayerState.unlocked.emit(target)

func _level_up(track: StringName) -> String:
	PlayerState.levels[track] = PlayerState.level(track) + 1
	PlayerState.upgraded.emit(track, PlayerState.level(track))
	return "%s is now %s" % [String(track).replace("_", " "), PlayerState.label(track)]

## Spec: the store also sells land.
func buy_land() -> String:
	if plot == null or not has_land_desk():
		return "no land for sale here"
	var cost := plot.next_expansion_cost()
	if cost < 0:
		return "your plot is already as big as it gets"
	if not Economy.can_afford(cost):
		return "the next parcel costs $%d" % cost
	var needs := GameData.materials_needed(&"land", plot.tier + 1) if plot.tier > 0 else {}
	var lacking := BulkGoods.short(manager, global_position, needs)
	if lacking != "":
		return "the next parcel: %s" % lacking
	if not plot.try_expand():
		return "the sale fell through"
	BulkGoods.use(manager, global_position, needs)
	return "plot expanded to %.0f m across" % (plot.half_extent * 2.0)

## Spec: unpaid stock carried out of the store disappears - and reappears on
## the shelf it came from.
func _physics_process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.4
	_clock += 0.4
	var lost := false
	var counter := on_counter()
	var in_hand := _in_hands()
	for slot in slots:
		var item := slot.item as LooseItem
		if item == null or not is_instance_valid(item):
			continue
		if item.item_id != slot.box or not item.shop_stock:
			# The piece that was here is something else now (recycled by an
			# older version): forget it and put the box back.
			slot.item = null
			slot["back_at"] = 0.0
			lost = true
			continue
		if item.state == LooseItem.State.POOLED and not item.owned:
			# Gone from under the shop (put away by something else): back on
			# the shelf now, not left empty until the next load.
			slot.item = null
			slot["back_at"] = 0.0
			lost = true
			continue
		if item.owned or item.state == LooseItem.State.POOLED:
			continue
		# Unpaid stock that has been off its place for a minute - not on the
		# way to the till in someone's hands or on the counter - is cleared
		# away, and a fresh box goes straight back on the shelf.
		var outside := not contains(item.global_position)
		# Off its spot, or knocked over where it stood.
		var off_place := item.global_position.distance_to(slot.spot) > MISPLACED_BY \
			or (item.global_transform.basis.y.normalized()).dot((slot.basis as Basis).y.normalized()) < cos(MISPLACED_TILT)
		var busy := counter.has(item) or in_hand.has(item) or item.state != LooseItem.State.FREE
		if outside or (off_place and not busy):
			slot["away"] = float(slot.get("away", 0.0)) + 0.4
		else:
			slot["away"] = 0.0
		if float(slot.away) >= MISPLACED_GRACE:
			manager.despawn(item)
			slot.item = null
			slot["away"] = 0.0
			slot["back_at"] = _clock + RESTOCK_DELAY
			lost = true
	# Spots whose wait is over get their box back.
	for slot in slots:
		if slot.item == null and float(slot.get("back_at", 0.0)) > 0.0 and _clock >= float(slot.back_at):
			slot["back_at"] = 0.0
			lost = true
	if lost:
		restock()

## Unpaid boxes moved from their places are cleared after this long (s), and
## restocked this long after (s): at once.
const MISPLACED_BY := 0.8
const MISPLACED_TILT := deg_to_rad(35.0)
const MISPLACED_GRACE := 60.0
const RESTOCK_DELAY := 0.0
var _clock: float = 0.0

## What players are dragging or carrying right now.
func _in_hands() -> Array:
	var out: Array = []
	for p in get_tree().get_nodes_in_group(&"players"):
		var d: Variant = p.get("dragged")
		if d != null:
			out.append(d)
		var h: Variant = p.get("held")
		if h is Array:
			out.append_array(h)
	return out

func status_line(role: StringName) -> String:
	if role == &"desk":
		var cost := plot.next_expansion_cost() if plot != null else -1
		if cost < 0:
			return "Land desk: nothing left to sell you"
		var takes := BulkGoods.text(GameData.materials_needed(&"land", plot.tier + 1)) if plot.tier > 0 else ""
		return "Land desk: [E] buy the next parcel for $%d%s" % [cost, " and " + takes if takes != "" else ""]
	var items := on_counter()
	if items.is_empty():
		return "Till: put boxes on the counter and [E] to pay"
	var total := 0
	for item in items:
		if item.owned:
			continue
		var slot := _slot_for(item.item_id)
		if not slot.is_empty():
			total += maxi(0, price_of(slot))
	return "Till: [E] pay $%d for %d box(es)" % [total, items.size()]

## What the player sees aiming at a box on a shelf.
func box_line(item: LooseItem) -> String:
	var slot := _slot_for(item.item_id)
	if slot.is_empty():
		return ""
	if item.owned:
		return "%s - paid for. [E] open it" % GameData.product_name(slot)
	var line := "%s   %s   [E] buy   ·   or drag it to the counter" % [GameData.product_name(slot), UIKit.money(price_of(slot))]
	var needs := needs_of(slot)
	if not needs.is_empty():
		line += "\nand %s, by the door" % BulkGoods.text(needs)
	var why := blocked(slot)
	return line + ("\n" + why if why != "" else "")

# --- Geometry --------------------------------------------------------------

func _palette() -> Dictionary:
	if store_id == &"general":
		return {"wall": Color(0.80, 0.70, 0.52), "trim": Color(0.34, 0.24, 0.17), "floor": Color(0.62, 0.52, 0.38),
			"tile": Color(0.56, 0.46, 0.33), "sign": Color(0.20, 0.34, 0.24), "sign_text": Color(0.98, 0.88, 0.55),
			"awning": Color(0.82, 0.22, 0.18), "shelf": Color(0.84, 0.84, 0.82), "brick": Color(0.80, 0.70, 0.52)}
	return {"wall": Color(0.36, 0.50, 0.52) if store_id != &"works" else Color(0.62, 0.42, 0.24), "trim": Color(0.18, 0.18, 0.22), "floor": Color(0.55, 0.54, 0.52),
		"tile": Color(0.30, 0.25, 0.22), "sign": Color(0.12, 0.16, 0.30), "sign_text": Color(0.98, 0.80, 0.35),
		"awning": Color(0.16, 0.26, 0.52), "shelf": Color(0.72, 0.74, 0.78), "brick": Color(0.36, 0.50, 0.52) if store_id != &"works" else Color(0.62, 0.42, 0.24)}

func _build() -> void:
	_g = Greeble.new()
	var pal := _palette()
	var half_x := extents.x * 0.5
	var half_z := extents.z * 0.5
	# The hardware store is a clapboard building; the others are iron sheds on
	# a concrete floor.
	var timber := store_id == &"general"
	_g.stuff = Greeble.Stuff.WOOD if timber else Greeble.Stuff.STONE
	_slab(Vector3(extents.x, 0.2, extents.z), Vector3(0, 0.1, 0), pal.floor, true)
	_g.stuff = Greeble.Stuff.WOOD if timber else Greeble.Stuff.SHEET
	# Three walls and a wide doorway on the +Z side, so the shop is a room you
	# walk into rather than a pad you walk over.
	_slab(Vector3(extents.x, WALL_HEIGHT, 0.3), Vector3(0, WALL_HEIGHT * 0.5, -half_z), pal.brick, true)
	_slab(Vector3(0.3, WALL_HEIGHT, extents.z), Vector3(-half_x, WALL_HEIGHT * 0.5, 0), pal.brick, true)
	_slab(Vector3(0.3, WALL_HEIGHT, extents.z), Vector3(half_x, WALL_HEIGHT * 0.5, 0), pal.brick, true)
	var door := 6.0
	var side_w := (extents.x - door) * 0.5
	# A shallow ramp up to the floor across the whole doorway, so there is no
	# lip to stub a toe on or catch a dragged box: you walk (or drag) straight in.
	# It starts a little under the ground outside, so wherever the land is a
	# touch low there is still no edge to catch.
	var run := 2.2
	var rise := 0.3
	var slope := atan2(rise, run)
	var thick := 0.3
	var ramp_len := sqrt(run * run + rise * rise)
	var ramp_basis := Basis(Vector3.RIGHT, slope)
	var ramp_at := Vector3(0, 0.2 - rise * 0.5, half_z + run * 0.5) - ramp_basis.y * thick * 0.5
	_g.stuff = Greeble.Stuff.WOOD if timber else Greeble.Stuff.STONE
	_slab_at(Vector3(door + 0.4, thick, ramp_len), Transform3D(ramp_basis, ramp_at), pal.floor.darkened(0.08))
	_g.stuff = Greeble.Stuff.WOOD if timber else Greeble.Stuff.SHEET
	for side in [-1.0, 1.0]:
		_slab(Vector3(side_w, WALL_HEIGHT, 0.3), Vector3(side * (half_x - side_w * 0.5), WALL_HEIGHT * 0.5, half_z), pal.wall, true)
	_g.stuff = Greeble.Stuff.WOOD
	_slab(Vector3(extents.x, 0.3, extents.z), Vector3(0, WALL_HEIGHT + 0.15, 0), pal.trim.lightened(0.15), true)
	_g.stuff = Greeble.Stuff.AUTO
	# Studs up the inside walls, and a timber beam round the top.
	var stud := Color(0.62, 0.46, 0.28)
	var bays_x := int(extents.x / 2.4)
	var bays_z := int(extents.z / 2.4)
	for k in bays_x + 1:
		_g.block(Vector3(0.10, WALL_HEIGHT, 0.06), Vector3(-half_x + 0.3 + float(k) * (extents.x - 0.6) / float(bays_x), WALL_HEIGHT * 0.5, -half_z + 0.17), stud)
	for k in bays_z + 1:
		for side in [-1.0, 1.0]:
			_g.block(Vector3(0.06, WALL_HEIGHT, 0.10), Vector3(side * (half_x - 0.17), WALL_HEIGHT * 0.5, -half_z + 0.3 + float(k) * (extents.z - 0.6) / float(bays_z)), stud)
	_g.frame(Vector3(extents.x - 0.3, 0.3, extents.z - 0.3), Transform3D(Basis(), Vector3(0, WALL_HEIGHT - 0.15, 0)), 0.3, Color(0.62, 0.46, 0.28))

	_lay_out_sections()
	_put_out_displays()
	# Shop lights: warm lamps down the middle of the ceiling.
	for k in 4:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.92, 0.78)
		lamp.light_energy = 1.4
		lamp.omni_range = extents.x * 0.45
		lamp.position = Vector3(-extents.x * 0.3 + float(k % 2) * extents.x * 0.6, WALL_HEIGHT - 0.6, -extents.z * 0.22 + float(k / 2) * extents.z * 0.4)
		add_child(lamp)
		_g.block(Vector3(1.2, 0.08, 0.4), lamp.position + Vector3(0, 0.45, 0), Color(1.0, 0.95, 0.8), true)

	# The counter, near the door, with a till on it.
	var counter_z := half_z - 3.4
	_slab(Vector3(6.0, 1.0, 1.4), Vector3(-2.0, 0.5, counter_z), Color(0.50, 0.38, 0.26), true)
	_g.block(Vector3(6.1, 0.08, 1.5), Vector3(-2.0, 1.02, counter_z), Color(0.86, 0.84, 0.8))
	_till = Node3D.new()
	_till.position = Vector3(-2.0, 1.05, counter_z)
	add_child(_till)
	_slab(Vector3(0.7, 0.45, 0.5), Vector3(-4.2, 1.25, counter_z), Color(0.24, 0.26, 0.30), false)
	_g.block(Vector3(0.5, 0.25, 0.04), Vector3(-4.2, 1.55, counter_z + 0.2), Color(0.4, 0.9, 0.5), true)

	_counter_area = Area3D.new()
	_counter_area.collision_layer = Layers.TRIGGER
	_counter_area.collision_mask = Layers.LOOSE
	_counter_shape = CollisionShape3D.new()
	var cb := BoxShape3D.new()
	cb.size = Vector3(6.0, 1.4, 1.4)
	_counter_shape.shape = cb
	_counter_shape.position = Vector3(-2.0, 1.7, counter_z)
	_counter_area.add_child(_counter_shape)
	add_child(_counter_area)

	if has_land_desk():
		_desk = Node3D.new()
		_desk.position = Vector3(4.0, 1.05, counter_z)
		add_child(_desk)
		_slab(Vector3(2.4, 1.0, 1.2), Vector3(4.0, 0.5, counter_z), Color(0.34, 0.40, 0.46), true)
		_slab(Vector3(1.6, 0.9, 0.08), Vector3(4.0, 2.0, counter_z - 0.5), Color(0.80, 0.78, 0.70), false)
		_label("LAND", Vector3(4.0, 2.0, counter_z - 0.44), Basis(), 64, Color(0.2, 0.3, 0.2), 0)
	_storefront(half_x, half_z, pal)
	add_child(_g.instance("StoreMesh"))

## Where each section's bay goes: along the back wall first, then down the
## sides, each facing into the room.
func _bay_frames(count: int) -> Array[Transform3D]:
	var half_x := extents.x * 0.5
	var half_z := extents.z * 0.5
	var out: Array[Transform3D] = []
	var back := mini(3, count)
	var bay_w := (extents.x - 1.0) / float(back)
	for i in back:
		var x := -half_x + 0.5 + bay_w * (float(i) + 0.5)
		out.append(Transform3D(Basis(), Vector3(x, 0.2, -half_z + 0.15)))
	var rest := count - back
	var per_side := int(ceil(float(rest) / 2.0))
	var run := extents.z - 2.0 * BAY_DEPTH - 5.5
	for i in rest:
		var side := -1.0 if i % 2 == 0 else 1.0
		var k := i / 2
		var z := -half_z + BAY_DEPTH + 0.4 + run * (float(k) + 0.5) / float(maxi(1, per_side))
		var basis := Basis(Vector3.UP, -side * PI * 0.5)
		out.append(Transform3D(basis, Vector3(side * (half_x - 0.15), 0.2, z)))
	return out

func _bay_width(index: int, count: int) -> float:
	if index < mini(3, count):
		return (extents.x - 1.0) / float(mini(3, count)) - 0.6
	var rest := count - mini(3, count)
	var per_side := int(ceil(float(rest) / 2.0))
	return minf(7.5, (extents.z - 2.0 * BAY_DEPTH - 5.5) / float(maxi(1, per_side)) - 0.4)

## Each section: a coloured back panel, a stepped shelf two boxes deep, and a
## sign over it in the section's colour.
func _lay_out_sections() -> void:
	slots.clear()
	var def := GameData.store_def(store_id)
	var sections: Array = def.get("sections", [])
	var frames := _bay_frames(sections.size())
	var products := GameData.store_products(store_id)
	var pal := _palette()
	for i in sections.size():
		var section: Dictionary = sections[i]
		var frame := frames[i]
		var width := _bay_width(i, sections.size())
		var color := BoxArt._color(section.get("color", [0.5, 0.5, 0.5]))
		# Back panel and the sign.
		_g.stuff = Greeble.Stuff.PLAIN
		_g.box(Vector3(width, 3.2, 0.05), frame * Transform3D(Basis(), Vector3(0, 1.8, 0.03)), color.lerp(Color.WHITE, 0.75))
		_g.stuff = Greeble.Stuff.AUTO
		_g.box(Vector3(width * 0.8 + 0.24, 1.25, 0.12), frame * Transform3D(Basis(), Vector3(0, 3.9, 0.25)), color)
		_g.stuff = Greeble.Stuff.PLAIN
		_g.box(Vector3(width * 0.8, 1.05, 0.14), frame * Transform3D(Basis(), Vector3(0, 3.9, 0.26)), Color(0.95, 0.93, 0.87))
		_g.stuff = Greeble.Stuff.AUTO
		var title := String(section.get("title", ""))
		var fit := int(minf(210.0, width * 0.8 * 0.92 / (float(maxi(1, title.length())) * 0.62 * 0.0045)))
		_label(title, frame * Vector3(0, 3.9, 0.34), frame.basis, fit, color, 0)
		# Stepped shelf: a low front step and a high back step.
		var steps := [[Vector3(width, 0.45, 1.3), Vector3(0, 0.225, 2.0)],
			[Vector3(width, 1.05, 1.3), Vector3(0, 0.525, 0.7)]]
		for st in steps:
			var size: Vector3 = st[0]
			var at: Vector3 = st[1]
			_slab_at(size, frame * Transform3D(Basis(), at), pal.shelf)
			_g.box(Vector3(size.x + 0.02, 0.06, size.z + 0.02), frame * Transform3D(Basis(), at + Vector3(0, size.y * 0.5, 0)), Color(0.62, 0.46, 0.28))
		var mine: Array = products.filter(func(p): return p.section == section.get("title", ""))
		var per_row := int(ceil(float(mine.size()) / 2.0))
		for k in mine.size():
			var p: Dictionary = mine[k]
			var row := 0 if k < per_row else 1          # back row first, then front
			var col := k if row == 0 else k - per_row
			var n := per_row if row == 0 else mine.size() - per_row
			var bs: Array = p.box_size
			var x := -width * 0.5 + width * (float(col) + 0.5) / float(maxi(1, n))
			var y := 0.2 + (1.05 if row == 0 else 0.45) + float(bs[1]) * 0.5 + 0.03
			var z := 0.7 if row == 0 else 2.0
			# Beside each box, a model of what is in it: the box shifts over
			# to make room when the column is wide enough.
			var col_w := width / float(maxi(1, n))
			var show_w := clampf(col_w - float(bs[0]) - 0.25, 0.0, 1.2)
			var shelf_top := 0.2 + (1.05 if row == 0 else 0.45)
			var show_at := Vector3.INF
			if show_w >= 0.35:
				x -= (show_w + 0.1) * 0.5
				show_at = frame * Vector3(x + float(bs[0]) * 0.5 + 0.1 + show_w * 0.5, shelf_top - 0.2 + 0.03, z)
			var spot := frame * Vector3(x, y - 0.2, z)
			slots.append({
				"box": p.box, "kind": StringName(p.kind), "target": StringName(p.target),
				"tier": int(p.get("tier", 0)), "level": int(p.get("level", 0)), "section": p.section, "color": BoxArt._color(p.color),
				"min_next": int(p.get("min_next", 0)), "max_next": int(p.get("max_next", 999)),
				"spot": to_global(spot), "basis": global_transform.basis * frame.basis, "item": null,
				"show_at": show_at, "show_w": show_w})

## The display models beside the boxes, made once as the shop opens.
func _put_out_displays() -> void:
	for si in slots.size():
		var slot: Dictionary = slots[si]
		var at: Vector3 = slot.show_at
		if at == Vector3.INF:
			continue
		var display_name := "Display%d" % si
		var product := {"box": slot.box, "kind": String(slot.kind), "target": slot.target,
			"tier": slot.tier, "level": slot.level}
		var basis: Basis = (slot.basis as Basis)
		_art.request_display(product, float(slot.show_w), func(model: Node3D):
			if not is_instance_valid(self):
				model.free()
				return
			model.name = display_name
			add_child(model)
			model.transform = Transform3D(global_transform.basis.inverse() * basis * Basis(Vector3.UP, 0.5), at))

func _label(text: String, at: Vector3, basis: Basis, size: int, color: Color, outline: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.display_font()
	l.font_size = size
	l.pixel_size = 0.0045
	l.outline_size = outline
	l.modulate = color
	l.transform = Transform3D(basis, at)
	l.double_sided = false
	add_child(l)
	return l

## The outside: a parapet, a striped awning over the door, lit windows, the
## sign board, lamps and some stock stacked by the door.
func _storefront(half_x: float, half_z: float, pal: Dictionary) -> void:
	var wall: Color = pal.wall
	var trim: Color = pal.trim
	_g.frame(Vector3(extents.x + 0.3, 0.5, extents.z + 0.3), Transform3D(Basis(), Vector3(0, WALL_HEIGHT + 0.45, 0)), 0.3, trim)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_g.block(Vector3(0.5, WALL_HEIGHT + 0.3, 0.5), Vector3(sx * half_x, (WALL_HEIGHT + 0.3) * 0.5, sz * half_z), trim.lightened(0.1))
	_g.frame(Vector3(extents.x + 0.1, 0.6, extents.z + 0.1), Transform3D(Basis(), Vector3(0, 0.3, 0)), 0.2, wall.darkened(0.3))
	var door_w := 6.0
	var stripes := 8
	for i in stripes:
		var x := -door_w * 0.5 - 0.5 + (float(i) + 0.5) * (door_w + 1.0) / float(stripes)
		var color: Color = pal.awning if i % 2 == 0 else Color(0.95, 0.92, 0.86)
		_g.box(Vector3((door_w + 1.0) / float(stripes), 0.08, 1.8), Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(x, 3.95, half_z + 0.85)), color)
	_g.block(Vector3(door_w + 1.2, 0.12, 0.12), Vector3(0, 3.68, half_z + 1.7), trim)
	var board_w := door_w + 4.0
	_g.box(Vector3(board_w, 1.0, 0.15), Transform3D(Basis(), Vector3(0, WALL_HEIGHT - 0.2, half_z + 0.25)), pal.sign)
	_g.frame(Vector3(board_w, 1.0, 0.15), Transform3D(Basis(), Vector3(0, WALL_HEIGHT - 0.2, half_z + 0.25)), 0.08, Color(0.92, 0.76, 0.30))
	var sign := Label3D.new()
	sign.text = store_name
	sign.font = UITheme.display_font()
	sign.font_size = 96
	sign.pixel_size = 0.008
	sign.outline_size = 0
	sign.modulate = pal.sign_text
	sign.position = Vector3(0, WALL_HEIGHT - 0.2, half_z + 0.34)
	add_child(sign)
	for sx in [-1.0, 1.0]:
		for k in 2:
			var z := -half_z * 0.5 + float(k) * half_z
			_g.box(Vector3(0.1, 1.4, 2.2), Transform3D(Basis(), Vector3(sx * (half_x + 0.1), 2.6, z)), Color(0.95, 0.85, 0.55), true)
			_g.frame(Vector3(0.12, 1.5, 2.3), Transform3D(Basis(), Vector3(sx * (half_x + 0.12), 2.6, z)), 0.1, trim)
	for sx in [-1.0, 1.0]:
		_g.lamp(Transform3D(Basis(), Vector3(sx * (door_w * 0.5 + 0.5), 3.1, half_z + 0.25)))
	for i in 3:
		var at := Vector3(-half_x + 1.2 + float(i % 2) * 0.9, 0.4 + float(i / 2) * 0.8, half_z + 0.9)
		_g.box(Vector3(0.8, 0.8, 0.8), Transform3D(Basis(Vector3.UP, 0.2 * float(i)), at), Color(0.58, 0.44, 0.26))
		_g.frame(Vector3(0.8, 0.8, 0.8), Transform3D(Basis(Vector3.UP, 0.2 * float(i)), at), 0.06, Color(0.38, 0.27, 0.15))
	_roof(half_x, half_z, pal)

## A low pitched roof of iron sheet over the lot, its gables, the windows
## either side of the door, and what hangs on the walls of a building that is
## used. Looks only: the shop is solid just where it was.
func _roof(half_x: float, half_z: float, pal: Dictionary) -> void:
	var over := 0.7
	var foot := WALL_HEIGHT + 0.62
	var rise := half_z * 0.30
	var run := half_z + over
	var tilt := atan2(rise, run)
	var iron: Color = Color(0.50, 0.24, 0.17) if store_id == &"general" else Color(0.56, 0.60, 0.62)
	_g.stuff = Greeble.Stuff.SHEET
	for s: float in [-1.0, 1.0]:
		_g.box(Vector3(extents.x + over * 2.0, 0.10, run / cos(tilt) + 0.1),
			Transform3D(Basis(Vector3.RIGHT, s * tilt), Vector3(0, foot + rise * 0.5, s * run * 0.5)), iron)
	_g.stuff = Greeble.Stuff.AUTO
	_g.pipe(Vector3(-half_x - over, foot + rise + 0.05, 0), Vector3(half_x + over, foot + rise + 0.05, 0), 0.13, iron.darkened(0.2), 8)
	for s: float in [-1.0, 1.0]:
		# Gable boards, their edge, and a louvred vent.
		_g.stuff = Greeble.Stuff.WOOD
		var gable: Color = (pal.wall as Color).darkened(0.05)
		_g.tri(Vector3(s * half_x, foot - 0.05, -half_z), Vector3(s * half_x, foot - 0.05, half_z), Vector3(s * half_x, foot + rise * 0.93, 0), Vector3(s, 0, 0), gable)
		for e: float in [-1.0, 1.0]:
			_g.box(Vector3(0.07, 0.3, run / cos(tilt)), Transform3D(Basis(Vector3.RIGHT, e * tilt), Vector3(s * (half_x + over), foot + rise * 0.5 - 0.12, e * run * 0.5)), pal.trim)
		_g.stuff = Greeble.Stuff.AUTO
		_g.vent(1.5, 0.9, Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * (half_x + 0.01), foot + rise * 0.36, 0)), pal.trim, 6)
		# Gutters along the eaves, and a pipe down from each.
		var gutter := Color(0.52, 0.54, 0.54)
		var out := s * (half_z + 0.26)
		_g.pipe(Vector3(-half_x - over, foot - 0.02, s * (run + 0.05)), Vector3(half_x + over, foot - 0.02, s * (run + 0.05)), 0.09, gutter, 6)
		_g.pipe(Vector3(half_x - 0.45, foot - 0.02, s * (run + 0.05)), Vector3(half_x - 0.45, foot - 0.55, out), 0.06, gutter, 6)
		_g.pipe(Vector3(half_x - 0.45, foot - 0.55, out), Vector3(half_x - 0.45, 0.1, out), 0.06, gutter, 6)
	# Shop windows on the front, in white frames with a sill, and three small
	# ones high in the back wall.
	var wide := minf(half_x - 3.0 - 2.2, 5.0)
	for s: float in [-1.0, 1.0]:
		_window(Transform3D(Basis(), Vector3(s * (3.0 + (half_x - 3.0) * 0.5 + 0.3), 2.35, half_z + 0.16)), Vector2(wide, 1.9), 3)
	for k in 3:
		_window(Transform3D(Basis(Vector3.UP, PI), Vector3((float(k) - 1.0) * half_x * 0.6, 3.2, -half_z - 0.16)), Vector2(1.8, 1.1), 2)
	# The meter, an extractor fan, and a stove pipe through the roof.
	var box := Color(0.46, 0.49, 0.48)
	_g.block(Vector3(0.14, 0.7, 0.45), Vector3(half_x + 0.22, 1.7, half_z * 0.8), box)
	_g.pipe(Vector3(half_x + 0.22, 2.05, half_z * 0.8), Vector3(half_x + 0.22, foot - 0.1, half_z * 0.8), 0.03, box, 6)
	_g.block(Vector3(0.2, 1.0, 1.0), Vector3(-half_x - 0.24, 3.6, -half_z * 0.75), box)
	_g.vent(0.8, 0.8, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-half_x - 0.35, 3.6, -half_z * 0.75)), box, 5)
	var chimney := Vector3(-half_x * 0.55, foot + rise * 0.55, -half_z * 0.4)
	_g.pipe(chimney - Vector3(0, 0.4, 0), chimney + Vector3(0, 1.7, 0), 0.17, Color(0.36, 0.36, 0.36), 10)
	_g.prism(10, 0.34, 0.03, 0.22, Transform3D(Basis(), chimney + Vector3(0, 1.8, 0)), Color(0.36, 0.36, 0.36))

func _window(at: Transform3D, size: Vector2, panes: int) -> void:
	var white := Color(0.86, 0.84, 0.77)
	_g.stuff = Greeble.Stuff.GLASS
	_g.box(Vector3(size.x, size.y, 0.05), at, Color(0.2, 0.26, 0.3))
	_g.stuff = Greeble.Stuff.WOOD
	for s: float in [-1.0, 1.0]:
		_g.box(Vector3(size.x + 0.24, 0.13, 0.14), at * Transform3D(Basis(), Vector3(0, s * size.y * 0.5, 0.03)), white)
		_g.box(Vector3(0.13, size.y + 0.1, 0.12), at * Transform3D(Basis(), Vector3(s * size.x * 0.5, 0, 0.03)), white)
	_g.box(Vector3(size.x + 0.4, 0.07, 0.30), at * Transform3D(Basis(), Vector3(0, -size.y * 0.5 - 0.09, 0.09)), white)
	for k in range(1, panes):
		_g.box(Vector3(0.06, size.y, 0.08), at * Transform3D(Basis(), Vector3(-size.x * 0.5 + size.x * float(k) / float(panes), 0, 0.03)), white)
	_g.box(Vector3(size.x, 0.05, 0.07), at * Transform3D(Basis(), Vector3(0, size.y * 0.18, 0.03)), white)
	_g.stuff = Greeble.Stuff.AUTO

func _slab(size: Vector3, pos: Vector3, color: Color, collide: bool) -> void:
	if collide:
		_collider(Transform3D(Basis(), pos), size)
	_g.block(size, pos, color)

func _slab_at(size: Vector3, xform: Transform3D, color: Color) -> void:
	_collider(xform, size)
	_g.box(size, xform, color)

func _collider(xform: Transform3D, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Layers.MACHINE
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.transform = xform
	body.add_child(cs)
	add_child(body)
