class_name WorldBuilt
extends RefCounted

## What the player has built out on the map - bridges mended, streams dammed,
## the old shaft propped - by place: {units, mix: [[item id, units], ...]}.
## One for the game being played: saved under `world_built`, and in co-op the
## host's is sent to every guest.

static var sites: Dictionary = {}
## Goes up whenever anything here changes, so what is drawn knows to look.
static var version: int = 0

static func reset() -> void:
	sites = {}
	version += 1

static func units(place: String) -> float:
	return float((sites.get(place, {}) as Dictionary).get("units", 0.0))

static func mix(place: String) -> Array:
	return (sites.get(place, {}) as Dictionary).get("mix", [])

static func add(place: String, item_id: StringName, amount: float) -> void:
	var entry: Dictionary = sites.get(place, {"units": 0.0, "mix": []})
	entry.units = float(entry.units) + amount
	var parts: Array = entry.mix
	if not parts.is_empty() and String(parts[-1][0]) == String(item_id):
		parts[-1][1] = float(parts[-1][1]) + amount
	else:
		parts.append([String(item_id), amount])
	sites[place] = entry
	version += 1

static func to_dict() -> Dictionary:
	return sites.duplicate(true)

static func from_dict(d: Variant) -> void:
	sites = (d as Dictionary).duplicate(true) if d is Dictionary else {}
	version += 1
