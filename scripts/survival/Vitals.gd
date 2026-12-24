class_name Vitals
extends RefCounted

## How one player is doing: heat, cold and food, and what is in their pack to
## eat and drink. Only the numbers live here; Survival works out where they are
## and what they are wearing. Heat and cold slow or stop you. A meal does you good
## for a while - which one is worth thinking about before a trip - and going
## without slows you a little, then a lot, and in the end kills you.

static var HUNGRY_WORK: float = Balance.num("survival.hungry_work", 0.7)
static var EMPTY_WORK: float = Balance.num("survival.empty_work", 0.2)
static var WELL_FED: float = Balance.num("survival.well_fed", 0.25)
static var HUNGER_SECONDS: float = Balance.num("survival.hunger_minutes", 40.0) * 60.0
## Seconds alive on an empty stomach.
static var STARVE_SECONDS: float = Balance.num("survival.starve_minutes", 10.0) * 60.0
## How full you are when you come round at base after starving.
static var WAKE_FED: float = Balance.num("survival.wake_fed", 0.5)
static var HEAT_COMFORT: float = Balance.num("survival.heat_comfort", 0.25)
static var COLD_COMFORT: float = Balance.num("survival.cold_comfort", 0.3)
static var HEAT_RATE: float = Balance.num("survival.heat_rate", 0.02)
static var CHILL_RATE: float = Balance.num("survival.chill_rate", 0.025)
static var COOL_RATE: float = Balance.num("survival.cool_rate", 0.04)
static var WARM_RATE: float = Balance.num("survival.warm_rate", 0.06)
static var REST_RATE: float = Balance.num("survival.rest_rate", 0.065)
static var REST_UNTIL: float = Balance.num("survival.rest_until", 0.35)
static var COLD_PACE: float = Balance.num("survival.cold_pace", 0.45)
static var SIP: float = Balance.num("survival.sip", 0.5)

var heat: float = 0.0            ## 0 fine .. 1 overheated
var cold: float = 0.0            ## 0 fine .. 1 frozen through
var fed: float = 1.0             ## 1 full .. 0 empty
var starving: float = 0.0        ## 0 not .. 1 starved to death; only runs with nothing left in you
var resting: bool = false        ## sat down until cooled off
var sips: int = 0                ## drinks left in the canteen
var pack: Dictionary = {}        ## food id -> how many
var meal: StringName = &""       ## the last thing eaten that does you good
var meal_left: float = 0.0       ## seconds it still does

func reset() -> void:
	heat = 0.0
	cold = 0.0
	fed = 1.0
	starving = 0.0
	resting = false
	sips = 0
	pack.clear()
	meal = &""
	meal_left = 0.0

func well_fed() -> bool:
	return fed >= WELL_FED

func starved() -> bool:
	return starving >= 1.0

## Come round after starving: something in you, and neither hot nor cold. What
## was in the pack is still there.
func wake() -> void:
	fed = maxf(fed, WAKE_FED)
	starving = 0.0
	heat = 0.0
	cold = 0.0
	resting = false

## What the last meal is doing for you: "work", "pace", "warm" or "cool".
func boost(what: String) -> float:
	return float(GameData.food(meal).get("meal", {}).get(what, 0.0)) if meal_left > 0.0 else 0.0

## "Wide awake: +12% walking, 4 min", or "".
func meal_line() -> String:
	if meal_left <= 0.0:
		return ""
	return "%s, %d min" % [describe_meal(meal), ceili(meal_left / 60.0)]

static func describe_meal(id: StringName) -> String:
	var m: Dictionary = GameData.food(id).get("meal", {})
	if m.is_empty():
		return ""
	var bits: Array[String] = []
	if m.has("work"):
		bits.append("+%d%% work" % roundi(float(m.work) * 100.0))
	if m.has("pace"):
		bits.append("+%d%% walking" % roundi(float(m.pace) * 100.0))
	if m.has("warm"):
		bits.append("keeps out cold")
	if m.has("cool"):
		bits.append("keeps off heat")
	return "%s: %s" % [m.name, ", ".join(bits)]

## How fast work goes: 1 and what the last meal adds, less when hungry, and a
## fifth on an empty stomach.
func work_rate() -> float:
	if fed <= 0.0:
		return EMPTY_WORK
	return (1.0 if well_fed() else HUNGRY_WORK) * (1.0 + boost("work"))

## How fast you walk: slower the colder you are.
func pace() -> float:
	return lerpf(1.0, COLD_PACE, cold) * (1.0 + boost("pace"))

## One step of time. `air` is the climate as felt; `cool_gear` and `warm_gear`
## are what clothes add to what you can take; `wet` is standing in water.
## Riding, the wind keeps you from dropping, so nobody sits down at the wheel.
func tick(delta: float, air: float, cool_gear: float = 0.0, warm_gear: float = 0.0,
		wet: bool = false, riding: bool = false) -> void:
	fed = maxf(0.0, fed - delta / HUNGER_SECONDS)
	cool_gear += boost("cool")
	warm_gear += boost("warm")
	meal_left = maxf(0.0, meal_left - delta)
	starving = minf(1.0, starving + delta / STARVE_SECONDS) if fed <= 0.0 else 0.0
	var hot := air - HEAT_COMFORT - cool_gear
	if resting:
		heat = maxf(0.0, heat - REST_RATE * delta)
	elif wet:
		heat = maxf(0.0, heat - COOL_RATE * 4.0 * delta)
	elif hot > 0.0:
		heat = minf(1.0, heat + hot * HEAT_RATE * delta)
	else:
		heat = maxf(0.0, heat - COOL_RATE * delta)
	var chill := -air - COLD_COMFORT - warm_gear
	if chill > 0.0:
		cold = minf(1.0, cold + chill * CHILL_RATE * delta)
	else:
		cold = maxf(0.0, cold - WARM_RATE * delta)
	if heat >= 1.0 and not riding:
		resting = true
	elif resting and heat <= REST_UNTIL:
		resting = false

# --- Eating and drinking -------------------------------------------------------

func add_food(id: StringName, count: int = 1) -> void:
	pack[id] = int(pack.get(id, 0)) + count

func food_count() -> int:
	return count(pack)

## Has whatever helps most right now: a drink when hot, something warm when
## cold, otherwise the smallest meal that fills you. Your own pack first, then
## `box`, the food box of the truck you are at. In hard country (`air`) a meal
## for the weather goes before the others, once the last has worn off. Returns
## what to say.
func consume(box: Dictionary = {}, air: float = 0.0) -> String:
	if heat > 0.15:
		if sips > 0:
			sips -= 1
			_cool(SIP)
			return "a long drink from the canteen (%d left)" % sips
		for from: Dictionary in [pack, box]:
			var water := _best("cools", from)
			if water != &"":
				return _have(water, from)
	if cold > 0.15:
		for from: Dictionary in [pack, box]:
			var warm := _best("warms", from)
			if warm != &"":
				return _have(warm, from)
	if meal_left <= 0.0 and absf(air) > 0.2:
		for from: Dictionary in [pack, box]:
			var fit := _suited("cool" if air > 0.0 else "warm", from)
			if fit != &"":
				return _have(fit, from)
	if fed > 0.9:
		# Room for something small that does you good, if nothing is.
		if meal_left <= 0.0:
			for from: Dictionary in [pack, box]:
				var small := _suited("", from)
				if small != &"":
					return _have(small, from)
		return "you are not hungry"
	for from: Dictionary in [pack, box]:
		var meal := _meal(from)
		if meal != &"":
			return _have(meal, from)
	return "nothing to eat - the grocery in town sells food"

func _meal(from: Dictionary) -> StringName:
	var pick := &""
	var pick_fills := 0.0
	for id: StringName in from:
		var fills := float(GameData.food(id).get("fills", 0.0))
		if fills < 0.1:
			continue
		# Enough to fill up beats not enough; then the less wasted the better.
		var better := fills > pick_fills if pick_fills < 1.0 - fed else (fills >= 1.0 - fed and fills < pick_fills)
		if pick == &"" or better:
			pick = id
			pick_fills = fills
	return pick

func _suited(what: String, from: Dictionary) -> StringName:
	for id: StringName in from:
		var f := GameData.food(id)
		if f.has("meal") and (f.meal.has(what) if what != "" else float(f.get("fills", 0.0)) <= 0.3):
			return id
	return &""

func _best(what: String, from: Dictionary) -> StringName:
	var best := &""
	var most := 0.0
	for id: StringName in from:
		var v := float(GameData.food(id).get(what, 0.0))
		if v > most:
			most = v
			best = id
	return best

func _have(id: StringName, from: Dictionary) -> String:
	var f := GameData.food(id)
	from[id] = int(from[id]) - 1
	if int(from[id]) <= 0:
		from.erase(id)
	fed = minf(1.0, fed + float(f.get("fills", 0.0)))
	if fed > 0.0:
		starving = 0.0
	_cool(float(f.get("cools", 0.0)))
	cold = maxf(0.0, cold - float(f.get("warms", 0.0)))
	var said := "had: %s" % String(f.get("display_name", id)).to_lower()
	if f.has("meal"):
		meal = id
		meal_left = float(f.meal.minutes) * 60.0
		said += " - %s for %d min" % [describe_meal(id), int(f.meal.minutes)]
	return said if is_same(from, pack) else said + " (from the truck)"

func _cool(by: float) -> void:
	heat = maxf(0.0, heat - by)
	if resting and heat <= REST_UNTIL:
		resting = false

# --- Saving, and telling a co-op guest ----------------------------------------------

func to_dict() -> Dictionary:
	var food := food_to_dict(pack)
	return {"heat": snappedf(heat, 0.01), "cold": snappedf(cold, 0.01), "fed": snappedf(fed, 0.001), "starving": snappedf(starving, 0.001),
		"resting": resting, "sips": sips, "pack": food, "meal": String(meal), "meal_left": snappedf(meal_left, 1.0)}

func from_dict(d: Dictionary) -> void:
	reset()
	heat = clampf(float(d.get("heat", 0.0)), 0.0, 1.0)
	cold = clampf(float(d.get("cold", 0.0)), 0.0, 1.0)
	fed = clampf(float(d.get("fed", 1.0)), 0.0, 1.0)
	starving = clampf(float(d.get("starving", 0.0)), 0.0, 1.0)
	resting = bool(d.get("resting", false))
	sips = maxi(0, int(d.get("sips", 0)))
	pack.assign(food_from_dict(d.get("pack", {})))
	meal = StringName(d.get("meal", ""))
	meal_left = maxf(0.0, float(d.get("meal_left", 0.0))) if not GameData.food(meal).is_empty() else 0.0

## A pack or a truck's food box, as saved.
static func food_to_dict(from: Dictionary) -> Dictionary:
	var out := {}
	for id in from:
		out[String(id)] = int(from[id])
	return out

static func food_from_dict(food: Dictionary) -> Dictionary:
	var out := {}
	for id in food:
		if not GameData.food(StringName(id)).is_empty() and int(food[id]) > 0:
			out[StringName(id)] = int(food[id])
	return out

static func count(from: Dictionary) -> int:
	var n := 0
	for id in from:
		n += int(from[id])
	return n
