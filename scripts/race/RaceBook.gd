class_name RaceBook
extends RefCounted

## Times set on the race tracks: for each bracket the best of everyone who has
## raced in it, and each driver's best lap to race against as a ghost.
##
## A bracket is a track, a number of laps, a kind of vehicle and the gearbox
## fitted, so a time only ever ranks against the same car with the same
## gearbox. Saved with the game under `races`; in co-op the host's book is the
## one kept, and guests are sent the times.

## How many drivers a bracket lists.
const KEPT := 10

static var times: Dictionary = {}       ## bracket -> [[driver, seconds], ...], best first
static var ghosts: Dictionary = {}      ## bracket|driver -> {t: lap seconds, s: [gate times], x: base64 poses}
static var version: int = 0

static func reset() -> void:
	times = {}
	ghosts = {}
	version += 1

static func bracket(track: String, laps: int, vehicle: String, gearbox: int) -> String:
	return "%s|%d|%s|%d" % [track, laps, vehicle, gearbox]

## The parts of a bracket again: {track, laps, vehicle, gearbox}.
static func parts(key: String) -> Dictionary:
	var p := key.split("|")
	if p.size() != 4:
		return {}
	return {"track": p[0], "laps": int(p[1]), "vehicle": p[2], "gearbox": int(p[3])}

static func board(key: String) -> Array:
	return times.get(key, [])

## Brackets of this track and number of laps somebody has a time in, in order.
static func brackets(track: String, laps: int) -> Array[String]:
	var out: Array[String] = []
	var start := "%s|%d|" % [track, laps]
	for key: String in times:
		if key.begins_with(start):
			out.append(key)
	out.sort()
	return out

static func best(key: String, driver: String) -> float:
	for row in board(key):
		if String(row[0]) == driver:
			return float(row[1])
	return INF

## Enters a time. Returns {rank (from 1, 0 if off the list), improved, before}.
static func enter(key: String, driver: String, seconds: float) -> Dictionary:
	var before := best(key, driver)
	if seconds >= before:
		return {"rank": rank(key, driver), "improved": false, "before": before}
	var rows: Array = board(key).filter(func(r: Array) -> bool: return String(r[0]) != driver)
	rows.append([driver, seconds])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]))
	times[key] = rows.slice(0, KEPT)
	version += 1
	return {"rank": rank(key, driver), "improved": true, "before": before}

static func rank(key: String, driver: String) -> int:
	var rows := board(key)
	for i in rows.size():
		if String(rows[i][0]) == driver:
			return i + 1
	return 0

static func ghost(key: String, driver: String) -> Dictionary:
	return ghosts.get(key + "|" + driver, {})

## Keeps a lap if it is this driver's best in the bracket. True if it was.
static func keep_lap(key: String, driver: String, seconds: float, splits: Array, poses: PackedFloat32Array) -> bool:
	var old := ghost(key, driver)
	if not old.is_empty() and float(old.t) <= seconds:
		return false
	ghosts[key + "|" + driver] = {"t": seconds, "s": splits.duplicate(), "x": Marshalls.raw_to_base64(poses.to_byte_array())}
	return true

static func to_dict() -> Dictionary:
	return {"times": times.duplicate(true), "ghosts": ghosts.duplicate(true)}

## A save without races, or with nonsense in it, is an empty book.
static func from_dict(d: Variant) -> void:
	times = {}
	ghosts = {}
	version += 1
	if not d is Dictionary:
		return
	var t: Variant = (d as Dictionary).get("times", {})
	if t is Dictionary:
		for key in t:
			if parts(String(key)).is_empty() or not t[key] is Array:
				continue
			times[String(key)] = (t[key] as Array).filter(func(r: Variant) -> bool: return r is Array and r.size() == 2)
	var g: Variant = (d as Dictionary).get("ghosts", {})
	if g is Dictionary:
		for key in g:
			if g[key] is Dictionary and (g[key] as Dictionary).has_all(["t", "s", "x"]):
				ghosts[String(key)] = g[key]

static func clock(seconds: float) -> String:
	if not is_finite(seconds):
		return "-"
	var cents := int(round(seconds * 100.0))
	return "%d:%02d.%02d" % [cents / 6000, (cents / 100) % 60, cents % 100]
