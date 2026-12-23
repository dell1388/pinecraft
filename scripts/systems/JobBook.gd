class_name JobBook
extends RefCounted

## The commissions of the game being played: what is offered, what has been
## taken on, the name the player has made, and what finished jobs left standing
## out in the country. Plain data only: saved under `jobs`, and in co-op the
## host's is sent to every guest. (Commissions does the work.)
##
## A job: {id, kind, title, text, from, from_name, to, to_name, yaw, item,
## what, place, need, have, pay, rep, rank}. Points are [x, y, z].

const RANKS := [[0, "New in these parts"], [6, "Reliable"], [16, "Trusted"], [32, "Respected"], [60, "Known everywhere"]]
const KEEP := 40                ## finished places remembered

static var offers: Array = []
static var taken: Array = []
static var left: Array = []     ## {what, at, yaw, name}
static var board: Array = []    ## where the board at home stands: [x, y, z, yaw]
static var rep: int = 0
static var finished: int = 0
static var next_id: int = 1
static var day: int = -1        ## when offers were last made up
## Goes up whenever anything here changes, so what is drawn knows to look.
static var version: int = 0
## Goes up when a game is read in: what lay on a road before is gone.
static var loads: int = 0

static func reset() -> void:
	from_dict({})

static func rank() -> int:
	var r := 0
	for i in RANKS.size():
		if rep >= int(RANKS[i][0]):
			r = i
	return r

static func rank_name() -> String:
	return RANKS[rank()][1]

## The name wanted for the next rank, or -1 at the top.
static func next_rank_at() -> int:
	return int(RANKS[rank() + 1][0]) if rank() + 1 < RANKS.size() else -1

static func find(list: Array, id: int) -> Dictionary:
	for j: Dictionary in list:
		if int(j.id) == id:
			return j
	return {}

static func point(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and (a as Array).size() >= 3 else Vector3.INF

static func list(p: Vector3) -> Array:
	return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]

## Where a job is worked now: the grove or the crates first, then where to.
static func share(j: Dictionary) -> float:
	return clampf(float(j.have) / maxf(0.001, float(j.need)), 0.0, 1.0)

static func progress(j: Dictionary) -> String:
	match String(j.kind):
		"clear":
			return "%d of %d pieces hauled off" % [int(j.have), int(j.need)]
		"supply":
			return "%d of %d crates delivered" % [int(j.have), int(j.need)]
	return "%.1f of %.1f m³" % [float(j.have), float(j.need)]

static func to_dict() -> Dictionary:
	return {"offers": offers, "taken": taken, "left": left, "board": board, "rep": rep, "finished": finished,
		"next": next_id, "day": day}.duplicate(true)

static func from_dict(v: Variant) -> void:
	var d: Dictionary = (v as Dictionary).duplicate(true) if v is Dictionary else {}
	offers = d.get("offers", [])
	taken = d.get("taken", [])
	left = d.get("left", [])
	board = d.get("board", [])
	rep = int(d.get("rep", 0))
	finished = int(d.get("finished", 0))
	next_id = int(d.get("next", 1))
	day = int(d.get("day", -1))
	version += 1
	loads += 1
