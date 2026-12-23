class_name RockSlide
extends Node3D

## A stretch of road under a loose slope: while somebody is on it, every few
## seconds a boulder lets go up the hill and comes down across the road. The
## rumble comes first. A rock shoves a truck, and bowls over anybody on foot.

static var EVERY: float = Balance.num("frontier.rock_every_seconds", 7.0)
static var KNOCK_SPEED: float = Balance.num("frontier.rock_knock_speed", 4.0)
const MOST := 6
const LIFE := 22.0
const WARNING := 1.4
const ABOVE := 20.0             ## metres up the slope from the road

var manager: LooseItemManager
var terrain: Terrain
## The road, a point every few metres.
var path: Array = []
## Everybody there is, on the host: () -> Array[Player].
var people: Callable = Callable()

## How hard the rocks set off: more where a flat verge lies under the cliff.
var push: float = 1.0

var _rng := RandomNumberGenerator.new()
var _wait: float = 2.0
var _due: Dictionary = {}
var _rocks: Array = []          ## [item, age, {player: true once hit}]

func setup(p_manager: LooseItemManager, p_terrain: Terrain, p_path: Array, p_people: Callable) -> void:
	manager = p_manager
	terrain = p_terrain
	path = p_path
	people = p_people

func rocks() -> int:
	return _rocks.size()

func _physics_process(delta: float) -> void:
	if manager == null or manager.mirror or path.size() < 3:
		return
	_roll(delta)
	if not _due.is_empty():
		_due.t = float(_due.t) - delta
		if float(_due.t) <= 0.0:
			_let_go(_due.at, _due.dir)
			_due = {}
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.5
	var who := _somebody()
	if who.is_empty() or _rocks.size() >= MOST:
		return
	_wait = EVERY * _rng.randf_range(0.7, 1.4)
	# Not on top of them: a little way ahead, up or down the road.
	var k := clampi(int(who.k) + _rng.randi_range(-3, 4), 1, path.size() - 2)
	var road: Vector3 = path[k]
	var dir := _uphill(k)
	_due = {"at": road + dir * ABOVE, "dir": -dir, "t": WARNING}
	Sfx.play(&"fall", road + dir * ABOVE, 2.0, 0.6)

## Who is on the stretch, and by which point of it.
func _somebody() -> Dictionary:
	if not people.is_valid():
		return {}
	for p: Node3D in people.call():
		for k in range(2, path.size() - 1):
			if p.global_position.distance_squared_to(path[k]) < 100.0:
				return {"who": p, "k": k}
	return {}

## The way up the slope from the road at a point: whichever side is higher.
func _uphill(k: int) -> Vector3:
	var along: Vector3 = (path[k + 1] - path[k - 1])
	var side := Vector3.UP.cross(Vector3(along.x, 0, along.z)).normalized()
	var p: Vector3 = path[k]
	var l := terrain.height_at(p.x + side.x * ABOVE, p.z + side.z * ABOVE)
	var r := terrain.height_at(p.x - side.x * ABOVE, p.z - side.z * ABOVE)
	return side if l >= r else -side

func _let_go(at: Vector3, dir: Vector3) -> void:
	var size := _rng.randf_range(0.5, 0.75)
	var y := terrain.height_at(at.x, at.z) + size + 0.4
	var rock := manager.spawn(&"stone_granite", Transform3D(Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU),
		Vector3(at.x, y, at.z)), 0, Vector3.ZERO, Solid.cube(size * size * size))
	if rock == null:
		return
	rock.linear_velocity = dir * _rng.randf_range(5.0, 7.5) * push + Vector3(0, 0.5, 0)
	rock.angular_velocity = Vector3.UP.cross(dir) * 9.0
	_rocks.append([rock, 0.0, {}])
	Sfx.play(&"crack", at)

func _roll(delta: float) -> void:
	for i in range(_rocks.size() - 1, -1, -1):
		var entry: Array = _rocks[i]
		var rock := entry[0] as LooseItem
		if not is_instance_valid(rock) or rock.state == LooseItem.State.POOLED or rock.owned:
			_rocks.remove_at(i)
			continue
		entry[1] = float(entry[1]) + delta
		if float(entry[1]) > LIFE:
			_rocks.remove_at(i)
			manager.despawn(rock)
			continue
		if rock.linear_velocity.length() < KNOCK_SPEED or not people.is_valid():
			continue
		for p: Node3D in people.call():
			if (entry[2] as Dictionary).has(p) or not p.has_method("knock"):
				continue
			if p.global_position.distance_to(rock.global_position) < 1.7:
				entry[2][p] = true
				p.call("knock", rock.linear_velocity * 0.9 + Vector3(0, 3.0, 0))
