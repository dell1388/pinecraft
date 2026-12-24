class_name StrapHands
extends RefCounted

## One player working the straps: holding the key down by a truck or trailer,
## or in the seat, for long enough. What the hold will do is settled when it
## starts, so two players at the same truck do not undo each other's work.

const REACH := 3.0

var _for: float = 0.0
var _fasten: bool = false
var _trucks: Array[Hauler] = []
var _done: bool = false

## A line for the prompt while it is going on.
func note() -> String:
	if _trucks.is_empty() or _done:
		return ""
	return "%s the load... %d%%" % ["strapping down" if _fasten else "unstrapping", int(clampf(_for / maxf(0.01, Straps.HOLD), 0.0, 1.0) * 100.0)]

## Not theirs to work on. True the first time this hold of the key is told so.
func shut_out() -> bool:
	var first := not _done
	_trucks.clear()
	_done = true
	return first

## One step: `held` is the key, `near` the truck to work on. Returns what to
## tell the player, "" for nothing.
func step(held: bool, near: Hauler, delta: float) -> String:
	if not held:
		var short := not _trucks.is_empty() and not _done
		_trucks.clear()
		_done = false
		_for = 0.0
		return "hold [~] to work the straps" if short else ""
	if _done:
		return ""
	if _trucks.is_empty():
		if near == null:
			_done = true
			return "stand by a loaded truck or trailer to strap it down"
		_trucks = _train(near)
		if _trucks.is_empty():
			_done = true
			return near.straps.fasten()
		_fasten = _trucks.any(func(t: Hauler) -> bool: return not t.straps.on)
		_for = 0.0
	_for += delta
	if _for < Straps.HOLD:
		return ""
	_done = true
	var said: Array[String] = []
	for t in _trucks:
		if not is_instance_valid(t) or t.straps.on == _fasten:
			continue
		var line := t.straps.fasten() if _fasten else t.straps.undo()
		said.append(line if _trucks.size() == 1 else "%s: %s" % [t.display_name.to_lower(), line])
	return "\n".join(said)

## What there is to strap: that one alone when stood by it; from the seat, all
## that is loaded behind the driver.
static func _train(near: Hauler) -> Array[Hauler]:
	var out: Array[Hauler] = []
	var v := near
	while v != null and is_instance_valid(v) and out.size() < 8:
		if v.has_bed() and (v.cargo_count() > 0 or v.straps.on):
			out.append(v)
		if near.driver == null:
			break
		v = v.towing
	return out
