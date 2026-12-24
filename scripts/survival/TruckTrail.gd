class_name TruckTrail
extends RefCounted

## What rough country does to a truck, laid over the driving in Hauler rather
## than changing it: sand, snow, desert heat and deep water, and the parts that
## deal with each. On ordinary ground every factor here is exactly 1, so the
## truck drives just as it does without this.

static var SAND_SPEED: float = Balance.num("trail.sand_speed", 0.45)
static var SAND_GRIP: float = Balance.num("trail.sand_grip", 0.8)
static var BOG_EVERY := Vector2(Balance.num("trail.bog_every_min", 14.0), Balance.num("trail.bog_every_max", 32.0))
static var BOG_FOR := Vector2(Balance.num("trail.bog_min", 1.0), Balance.num("trail.bog_max", 2.0))
static var SNOW_GRIP: float = Balance.num("trail.snow_grip", 0.6)
static var ICE_GRIP: float = Balance.num("trail.ice_grip", 0.4)
static var ICE_ROAD_GRIP: float = Balance.num("trail.ice_road_grip", 0.22)
static var ENGINE_COMFORT: float = Balance.num("trail.engine_comfort", 0.35)
static var ENGINE_HEAT_RATE: float = Balance.num("trail.engine_heat_rate", 0.03)
static var ENGINE_COOL_RATE: float = Balance.num("trail.engine_cool_rate", 0.04)
static var ENGINE_RESTART: float = Balance.num("trail.engine_restart", 0.4)
static var FLOOD_DRY: float = Balance.num("trail.flood_dry", 4.0)
const LOOK_EVERY := 0.1
const BOG_GRIP := 0.06           ## what the spinning wheels have, stuck
const BOG_DRAG := 3.0            ## how hard the sand holds, per second
const WATER_DRAG := 0.9          ## and deep water
## The engine breathes at least this far up, metres: a ford is 0.45 m deep, and
## a low truck bouncing through one must not drown.
const INTAKE := 0.65
const SWALLOW := 0.4             ## seconds under before it takes water in

var truck: Hauler
var ground: StringName = &""     ## &"" firm, or &"sand", &"snow", &"ice", &"ice_road", &"mountain"
var speed: float = 1.0           ## on top speed
var grip: float = 1.0            ## on tyre grip
var serviced: float = 0.0        ## seconds a looking-over in a garage still helps
var heat: float = 0.0            ## engine: 0 cool .. 1 boiling over
var boiled: bool = false         ## stopped until it cools
var flooded: bool = false        ## water in the engine
var stuck: float = 0.0           ## seconds of wheelspin left
var rng := RandomNumberGenerator.new()

var _air: float = 0.0
## What a world event does to the ground and the engine here (see EventEffects).
var _slick: float = 1.0
var _drag: float = 1.0
var _hot: float = 1.0
var _look: float = 0.0
var _next_bog: float = 0.0
var _slide: float = 0.0
var _into: float = 1.0           ## which way it was driven into the water
var _dry: float = 0.0
var _under: bool = false
var _gulp: float = 0.0

func _init(t: Hauler) -> void:
	truck = t
	rng.randomize()
	_next_bog = rng.randf_range(BOG_EVERY.x, BOG_EVERY.y)

## The engine will not pull this way: boiled over, or flooded and being asked
## for deeper water. Flooded, it still coughs back the way it came.
func cuts(throttle: float) -> bool:
	if boiled:
		return true
	return flooded and (not _under or throttle * _into >= 0.0)

func dead() -> bool:
	return boiled or flooded

func step(delta: float) -> void:
	if truck.is_trailer or truck.terrain == null:
		return
	var running := truck.driver != null or truck.autopilot
	if running:
		serviced = maxf(0.0, serviced - delta)
	_look -= delta
	if _look <= 0.0:
		_look = LOOK_EVERY
		if running or heat > 0.0 or flooded:
			_sense(running)
	_engine(delta, running)
	_water(delta, running)
	_bog(delta, running)
	var sand := ground == &"sand" and not _has(&"dune_tires", "sand")
	speed = (SAND_SPEED if sand else 1.0) * _drag
	var g := 1.0
	if stuck > 0.0:
		g = BOG_GRIP
	elif sand:
		g = SAND_GRIP
	elif ground == &"mountain":
		g = truck.part_stat(&"snow_chains", "mountain_grip", 1.0)
	elif ground == &"snow" or ground == &"ice" or ground == &"ice_road":
		var chains := truck.part_stat(&"snow_chains", "snow_grip", 0.0)
		var bare := SNOW_GRIP if ground == &"snow" else (ICE_GRIP if ground == &"ice" else ICE_ROAD_GRIP)
		g = chains if chains > 0.0 else bare
	g *= _slick
	if g != grip:
		grip = g
		truck._refresh_grip()

func _has(track: StringName, key: String) -> bool:
	return truck.part_stat(track, key, 0.0) > 0.0

func _sense(running: bool) -> void:
	var at := truck.global_position
	var land := truck.terrain
	_air = Climate.at(at) if running else 0.0
	_slick = EventEffects.grip(at)
	_drag = EventEffects.speed(at)
	_hot = EventEffects.engine_heat(at)
	ground = &""
	var floor_y := land.height_at(at.x, at.z)
	# Up on a bridge or down a cave, the country's ground is not under it.
	if absf(at.y - floor_y) < 4.0 and not truck.on_bridge() and land.is_sheer_ice(at.x, at.z):
		ground = &"ice_road"
	elif absf(at.y - floor_y) < 4.0 and not truck.on_road() and not truck.on_bridge() \
			and not land.in_clear_zone(at.x, at.z):
		match land.biome_at(at.x, at.z):
			Terrain.Biome.DESERT:
				ground = &"sand"
			Terrain.Biome.SNOW:
				ground = &"snow"
			Terrain.Biome.ICE:
				ground = &"ice"
			Terrain.Biome.MOUNTAIN:
				ground = &"mountain"
	# The water is where the land says it is, so a dammed stream is a dry one.
	var intake := truck.global_transform * Vector3(0, maxf(0.0, INTAKE - (truck.spawn_height() - 0.3 - Hauler.SAG)), truck._front_z)
	var deep := land.water_depth(intake.x, intake.z)
	_under = deep > 0.0 and intake.y < land.height_at(intake.x, intake.z) + deep \
		and not (CaveNetwork.active != null and CaveNetwork.active.contains(intake, 1.0))

func _engine(delta: float, running: bool) -> void:
	var over := _air - ENGINE_COMFORT - truck.part_stat(&"cooling", "cool", 0.0)
	if running and not dead() and over > 0.0:
		heat = minf(1.0, heat + over * (0.3 + 0.7 * absf(truck.input_throttle)) * ENGINE_HEAT_RATE * _hot * (Garage.HEAT if serviced > 0.0 else 1.0) * delta)
	elif heat > 0.0:
		heat = maxf(0.0, heat - ENGINE_COOL_RATE * delta)
	if heat >= 1.0 and not boiled:
		boiled = true
		_say("the engine has boiled over - it needs a moment to cool")
	elif boiled and heat <= ENGINE_RESTART:
		boiled = false
		_say("the engine has cooled - off you go")

## Slows the truck and whatever it tows, by this share of its speed a second.
func _hold_back(drag: float) -> void:
	var kg := 0.0
	var v := truck
	var guard := 0
	while v != null and is_instance_valid(v) and guard < 8:
		kg += v.lift_mass()
		v = v.towing
		guard += 1
	truck.apply_central_force(-truck.linear_velocity * Vector3(1, 0, 1) * kg * drag)

func _water(delta: float, running: bool) -> void:
	if _under and truck.linear_velocity.length() > 0.5:
		_hold_back(WATER_DRAG)
	_gulp = _gulp + delta if _under else 0.0
	if _under and running:
		_dry = FLOOD_DRY
		if not flooded and _gulp > SWALLOW:
			flooded = true
			var v := truck.linear_velocity.dot(-truck.global_transform.basis.z)
			_into = signf(v) if absf(v) > 0.3 else (signf(truck.input_throttle) if truck.input_throttle != 0.0 else 1.0)
			_say("the engine is flooded - back out the way you came")
	elif flooded and not _under:
		_dry -= delta
		if _dry <= 0.0:
			flooded = false
			_say("the engine has dried out")

## Now and then on sand, on the wrong tyres: the wheels spin, it slews a
## little, and a second or two later it digs itself out.
func _bog(delta: float, running: bool) -> void:
	if stuck > 0.0:
		stuck -= delta
		_hold_back(BOG_DRAG)
		truck.apply_central_force(truck.global_transform.basis.x * _slide * truck.mass)
		if stuck <= 0.0:
			stuck = 0.0
			_next_bog = rng.randf_range(BOG_EVERY.x, BOG_EVERY.y)
		return
	if not running or ground != &"sand" or _has(&"dune_tires", "sand"):
		return
	if absf(truck.input_throttle) > 0.2 and truck.linear_velocity.length() > 1.5:
		_next_bog -= delta
		if _next_bog <= 0.0:
			bog()

func bog() -> void:
	stuck = rng.randf_range(BOG_FOR.x, BOG_FOR.y)
	_slide = rng.randf_range(0.8, 1.6) * (1.0 if rng.randf() < 0.5 else -1.0)
	_say("bogged down in the sand")

func _say(text: String) -> void:
	if truck.driver != null and truck.driver.has_signal(&"interacted"):
		truck.driver.emit_signal(&"interacted", text)

## What the gauges say, "" when there is nothing to say.
func line() -> String:
	if flooded:
		return "ENGINE FLOODED"
	if boiled:
		return "OVERHEATED - cooling %d%%" % int((1.0 - heat) / (1.0 - ENGINE_RESTART) * 100.0)
	if stuck > 0.0:
		return "STUCK"
	if heat > 0.25:
		return "engine heat %d%%" % int(heat * 100.0)
	return ""

## Carried over when a co-op truck changes hands.
func to_net() -> Array:
	return [snappedf(heat, 0.05), boiled, flooded, _into, snappedf(serviced, 30.0)]

func from_net(a: Array) -> void:
	if a.size() < 4:
		return
	heat = float(a[0])
	boiled = bool(a[1])
	flooded = bool(a[2])
	_into = float(a[3])
	if a.size() > 4:
		serviced = float(a[4])
