class_name EventBook
extends RefCounted

## What a save remembers of the world events: those going on, how long until
## the next, and the settlers who stayed. WorldEvents keeps it up to date, and
## starts over from it when `version` says a save has been read.

static var data: Dictionary = {}
static var version: int = 0

static func to_dict() -> Dictionary:
	return data.duplicate(true)

static func from_dict(d: Variant) -> void:
	data = (d as Dictionary).duplicate(true) if d is Dictionary else {}
	version += 1
