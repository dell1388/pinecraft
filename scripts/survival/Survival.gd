class_name Survival
extends RefCounted

## Heat, cold and hunger for one player: works out how the place feels to them
## (climate, shade, roof, what they wear, what they sit in) and moves their
## Vitals on. The host runs one for every player in the game.

static var SHADE: float = Balance.num("survival.shade", 0.6)
static var SHELTER: float = Balance.num("survival.shelter", 0.45)
const LOOK_EVERY := 0.4          ## seconds between looks at the surroundings
const DOWN := 0.75               ## how far the eyes drop, sitting

var player: Player
var air: float = 0.0             ## how it feels here, clothes aside
var wet: bool = false
var _look: float = 0.0
var _sit: float = 0.0            ## 0 standing .. 1 sat down
var _said := {}
var _meal: float = 0.0

func _init(p: Player) -> void:
	player = p

func vitals() -> Vitals:
	return player.kit_of().get("vitals") as Vitals

func step(delta: float) -> void:
	# Behind the title screen no time passes.
	var world := player.get_parent()
	if world != null and world.get("playing") == false:
		return
	if player.fainted():
		return
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_EVERY
		sense()
	var v := vitals()
	var kit: Object = player.kit_of()
	var was := v.resting
	v.tick(delta, air, kit.call("stat", &"sun_gear", "cool"), kit.call("stat", &"warm_gear", "warm"),
		wet, player.driving())
	if v.resting and not was:
		player._release_dragged()
		player.interacted.emit("too hot to go on - sit down until you cool off")
	elif was and not v.resting:
		player.interacted.emit("cooled off - back on your feet")
	_warn(&"hot", v.heat > 0.6 and not v.resting, v.heat < 0.3,
		"you are overheating - find shade or water, or have a drink [N]")
	_warn(&"cold", v.cold > 0.35, v.cold < 0.1, "the cold is slowing you down - get to a fire, a roof or a warm jacket")
	_warn(&"peckish", v.fed < Vitals.WELL_FED + 0.12, v.fed > 0.5, "getting hungry - eat something [N]")
	_warn(&"hungry", not v.well_fed(), v.fed > Vitals.WELL_FED + 0.05, "hungry enough to slow you down - eat something [N]")

	var left := (1.0 - v.starving) * Vitals.STARVE_SECONDS / 60.0
	_warn(&"starving", v.starving > 0.0, v.fed > 0.0, "you are STARVING - eat within %d minutes or you will die [N]" % maxi(1, ceili(left)))
	_warn(&"dying", v.starving > 0.7, v.fed > 0.0, "you are about to starve to death - eat now! [N]")
	if _meal > 0.0 and v.meal_left <= 0.0:
		player.interacted.emit("that meal has worn off")
	_meal = v.meal_left
	if v.starved():
		player.starve()

## Says a thing once, and not again until it has properly passed.
func _warn(key: StringName, now: bool, over: bool, text: String) -> void:
	if now and not _said.has(key):
		_said[key] = true
		player.interacted.emit(text)
	elif over:
		_said.erase(key)

func sense() -> void:
	var at := player.global_position
	wet = not player.driving() and player.water_depth() > 0.15
	if wet:
		var full := int(player.kit_of().call("stat", &"canteen", "sips"))
		if vitals().sips < full:
			vitals().sips = full
			player.interacted.emit("canteen filled")
	var t := Climate.at(at)
	var truck := player.vehicle as Hauler if player.driving() else null
	if truck != null and truck.closed_cab():
		air = 0.0
		return
	if absf(t) > 0.05:
		var skip: Array[RID] = [player.get_rid()]
		if truck != null:
			skip.append_array(truck.train_rids())
		var head := at + Vector3(0, 1.7, 0)
		if t > 0.0 and Climate.shaded(player.get_world_3d(), head, skip):
			t = maxf(0.0, t - SHADE)
		elif t < 0.0 and Climate.roofed(player.get_world_3d(), head, skip):
			t = minf(0.0, t + SHELTER)
	air = t

## Sat down in first person, the view comes down with you, and back up after.
## Leaves the camera alone at any other time.
func ease_view(delta: float) -> void:
	var goal := 1.0 if vitals().resting else 0.0
	if _sit == 0.0 and goal == 0.0:
		return
	_sit = move_toward(_sit, goal, delta * 2.5)
	if not player.third_person and not player.driving() and not player.camera.top_level:
		player.camera.position.y = 1.65 - DOWN * smoothstep(0.0, 1.0, _sit)
