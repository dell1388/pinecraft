class_name Upkeep
extends RefCounted

## What driving costs a vehicle: fuel burned, tires worn, bodywork shaken and
## dented. All of it is put right at a pump (FuelPump), for money.
##
## In good order nothing here touches how a vehicle drives. Badly worn it
## grips and pulls a little less, and out of fuel it crawls - it never strands
## anybody. The numbers are in economy.json (upkeep, upkeep_per_km).

static var FUEL_SHARE: float = Balance.num("upkeep.fuel_share", 0.6)
static var TIRE_SHARE: float = Balance.num("upkeep.tire_share", 0.25)
static var BODY_SHARE: float = Balance.num("upkeep.body_share", 0.15)
static var LOAD_MOST: float = Balance.num("upkeep.load_most", 3.0)
static var ROUGH: float = Balance.num("upkeep.rough", 1.3)
static var TANK_KM: float = Balance.num("upkeep.tank_km", 12.0)
static var TIRE_KM: float = Balance.num("upkeep.tire_km", 40.0)
static var BODY_KM: float = Balance.num("upkeep.body_km", 60.0)
static var CRASH: float = Balance.num("upkeep.crash_speed", 6.0)
static var DENT: float = Balance.num("upkeep.crash_dent", 0.025)
static var EMPTY_SPEED: float = Balance.num("upkeep.empty_speed", 0.3)
static var WORN: float = Balance.num("upkeep.worn_from", 0.35)
static var GRIP_LOSS: float = Balance.num("upkeep.tire_grip_loss", 0.15)
static var PULL_LOSS: float = Balance.num("upkeep.engine_loss", 0.25)
static var CRACK_JOLT: float = Balance.num("gems.crack_jolt", 3.5)
static var CRACK_PER: float = Balance.num("gems.crack_per_ms", 0.05)
static var CRACK_MOST: float = Balance.num("gems.crack_most", 0.5)
## How often it looks at how it is moving, and past what a move is a jump
## (recovered, lifted, put on a pad) and not driving.
const LOOK := 0.1
const JUMP := 60.0

var truck: Hauler
## 1 is full, new or sound; 0 is empty, bald or wrecked.
var fuel: float = 1.0
var tires: float = 1.0
var body: float = 1.0
var speed: float = 1.0
var grip: float = 1.0
var pull: float = 1.0
## Kilometres driven, for the tests.
var km: float = 0.0

var _t: float = 0.0
var _at := Vector3.INF
var _was := Vector3.INF

func _init(t: Hauler) -> void:
	truck = t

func per_km() -> float:
	return Balance.num("upkeep_per_km.%s" % truck.vehicle_id, 0.0)

## Runs where the game is decided: a guest's copy is told (from_net).
func step(delta: float) -> void:
	if truck.is_trailer:
		return
	_t += delta
	if _t < LOOK:
		return
	var here := truck.global_position
	if _at == Vector3.INF or here.distance_to(_at) / _t > JUMP:
		_at = here
		_was = Vector3.INF
		_t = 0.0
		return
	var v := (here - _at) / _t
	var gone := here.distance_to(_at)
	_at = here
	_t = 0.0
	if truck.driver == null and not truck.autopilot:
		_was = Vector3.INF
		return
	if gone > 0.03:
		_burn(gone / 1000.0)
	if _was != Vector3.INF:
		_jolt((v - _was).length())
	_was = v
	apply()

func _burn(d_km: float) -> void:
	km += d_km
	var hard := minf(LOAD_MOST, 1.0 + _aboard() / maxf(1.0, truck.mass)) * (1.0 if truck.on_road() else ROUGH)
	fuel = maxf(0.0, fuel - d_km * hard / TANK_KM)
	tires = maxf(0.0, tires - d_km * hard / TIRE_KM)
	body = maxf(0.0, body - d_km * hard / BODY_KM)

## Everything it is moving besides itself, kg.
func _aboard() -> float:
	var kg := 0.0
	for v: Hauler in [truck, truck.towing]:
		if v == null or not is_instance_valid(v):
			continue
		if v != truck:
			kg += v.mass
		for item in v.cargo_list():
			if is_instance_valid(item):
				kg += item.mass
	return kg

## A sudden change of speed: over a drop, or into something.
func _jolt(dv: float) -> void:
	if dv > CRASH:
		body = maxf(0.0, body - (dv - CRASH) * DENT)
	if dv <= CRACK_JOLT:
		return
	for v: Hauler in [truck, truck.towing]:
		if v == null or not is_instance_valid(v):
			continue
		for item in v.cargo_list():
			if is_instance_valid(item):
				_crack(item, (dv - CRACK_JOLT) * CRACK_PER)

## A whole stone takes the knocks; pieces ride them out.
func _crack(item: LooseItem, by: float) -> void:
	var def := GameData.item(item.item_id)
	if def == null or not def.is_gem() or def.gem_kg(item.dims) < ItemDef.GEM_WHOLE_KG:
		return
	var had := Solid.cracked(item.dims)
	var now := minf(CRACK_MOST, had + by)
	if now - had < 0.005:
		return
	item.dims["cracked"] = snappedf(now, 0.005)
	Sfx.play(&"crack", item.global_position)
	var who := truck.driver as Player
	if who != null and is_instance_valid(who):
		who.interacted.emit("%s cracked: worth %d%% less. Take it gently, or split it" % [GameData.item_name(item.item_id), int(round(now * 100.0))])

## What the state it is in does to it.
func apply() -> void:
	speed = EMPTY_SPEED if fuel <= 0.0 else 1.0
	pull = 1.0 - PULL_LOSS * (1.0 - minf(1.0, body / maxf(0.01, WORN)))
	var g := snappedf(1.0 - GRIP_LOSS * (1.0 - minf(1.0, tires / maxf(0.01, WORN))), 0.01)
	if g != grip:
		grip = g
		truck._refresh_grip()

# --- Putting it right ------------------------------------------------------------

func fuel_bill() -> float:
	return (1.0 - fuel) * per_km() * FUEL_SHARE * TANK_KM

func tire_bill() -> float:
	return (1.0 - tires) * per_km() * TIRE_SHARE * TIRE_KM

func body_bill() -> float:
	return (1.0 - body) * per_km() * BODY_SHARE * BODY_KM

func bill() -> int:
	return int(ceil(fuel_bill() + tire_bill() + body_bill() - 0.01))

## Fuel first, then tires, then the bodywork, as far as the money goes.
## Returns what was spent.
func put_right(money: int) -> int:
	var left := float(money)
	var spent := 0.0
	var costs := {"fuel": fuel_bill(), "tires": tire_bill(), "body": body_bill()}
	for what: String in costs:
		var cost: float = costs[what]
		if cost <= 0.0:
			continue
		var share := minf(1.0, left / cost)
		set(what, minf(1.0, float(get(what)) + (1.0 - float(get(what))) * share))
		left -= cost * share
		spent += cost * share
	apply()
	return mini(money, int(ceil(spent - 0.01)))

func line() -> String:
	if per_km() <= 0.0:
		return ""
	var out := "OUT OF FUEL" if fuel <= 0.0 else "fuel %d%%" % int(ceil(fuel * 100.0))
	if tires < 0.5:
		out += "   ·   tires %d%%" % int(round(tires * 100.0))
	if body < 0.5:
		out += "   ·   body %d%%" % int(round(body * 100.0))
	return out

func to_net() -> Array:
	return [snappedf(fuel, 0.01), snappedf(tires, 0.01), snappedf(body, 0.01)]

func from_net(a: Variant) -> void:
	if a is Array and (a as Array).size() >= 3:
		fuel = clampf(float(a[0]), 0.0, 1.0)
		tires = clampf(float(a[1]), 0.0, 1.0)
		body = clampf(float(a[2]), 0.0, 1.0)
		apply()

func to_save() -> Array:
	return [fuel, tires, body]
