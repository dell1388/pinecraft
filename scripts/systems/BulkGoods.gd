class_name BulkGoods
extends RefCounted

## The planks and bars a big purchase takes besides money: whatever of the
## players' is lying near enough, on the ground or in a truck.

const REACH := 32.0

static func _pieces(manager: LooseItemManager, at: Vector3, category: StringName) -> Array[LooseItem]:
	var out: Array[LooseItem] = []
	if manager == null:
		return out
	for item in manager.owned_items(at, REACH):
		if item.category == category and item.state == LooseItem.State.FREE:
			out.append(item)
	# The small ones first, so as little as can be is wasted on the last.
	out.sort_custom(func(a: LooseItem, b: LooseItem) -> bool: return a.volume() < b.volume())
	return out

static func have(manager: LooseItemManager, at: Vector3, category: StringName) -> float:
	var v := 0.0
	for item in _pieces(manager, at, category):
		v += item.volume()
	return v

## "3.0 m³ of planks and 0.5 m³ of metal bars", or "" for nothing.
static func text(needs: Dictionary) -> String:
	var parts: Array[String] = []
	for c in needs:
		parts.append("%.1f m³ of %s" % [float(needs[c]), {"lumber": "planks", "metal": "metal bars"}.get(String(c), String(c))])
	return " and ".join(parts)

## "" when it is all here, or what is short.
static func short(manager: LooseItemManager, at: Vector3, needs: Dictionary) -> String:
	for c in needs:
		var got := have(manager, at, StringName(c))
		if got + 0.001 < float(needs[c]):
			return "it also takes %s, set down here or left in a truck by the door (%.1f of the %.1f m³ of %s is here)" % [text(needs), got,
				float(needs[c]), {"lumber": "planks", "metal": "bars"}.get(String(c), String(c))]
	return ""

## Uses it up. What is over on the last piece is left as an offcut.
static func use(manager: LooseItemManager, at: Vector3, needs: Dictionary) -> void:
	for c in needs:
		var left := float(needs[c])
		for item in _pieces(manager, at, StringName(c)):
			if left <= 0.001:
				break
			var v := item.volume()
			if v > left + 0.01:
				var share := 1.0 - left / v
				var id := item.item_id
				var where := item.global_transform
				var plot := item.plot_id
				var whose := item.claim
				var dims := item.dims.duplicate(true)
				if dims.get("shape", Solid.BOX) == Solid.CYLINDER:
					dims.length = float(dims.length) * share
				else:
					dims.size = Vector3(dims.size.x, dims.size.y * share, dims.size.z)
				manager.despawn(item)
				var rest := manager.spawn(id, where, plot, Vector3.ZERO, dims, true)
				if rest != null:
					rest.owned = true
					rest.claim = whose
				left = 0.0
			else:
				left -= v
				manager.despawn(item)
