class_name Vitals
extends RefCounted

## How one player is doing: heat, cold and food, and what is in their pack to
## eat and drink. Only the numbers live here; Survival works out where they are
## and what they are wearing. Nothing here kills: it slows or stops you.

static var HUNGRY_WORK: float = Balance.num("survival.hungry_work", 0.2)
static var WELL_FED: float = Balance.num("survival.well_fed", 0.25)
static var HUNGER_SECONDS: float = Balance.num("survival.hunger_minutes", 30.0) * 60.0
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
var resting: bool = false        ## sat down until cooled off
var sips: int = 0                ## drinks left in the canteen
var pack: Dictionary = {}        ## food id -> how many

func reset() -> void:
	heat = 0.0
	cold = 0.0
	fed = 1.0
	resting = false
	sips = 0
	pack.clear()

func well_fed() -> bool:
	return fed >= WELL_FED

## How fast work goes: 1, or a fifth of it on an empty stomach.
func work_rate() -> float:
	return 1.0 if well_fed() else HUNGRY_WORK

## How fast you walk: slower the colder you are.
func pace() -> float:
	return lerpf(1.0, COLD_PACE, cold)

## One step of time. `air` is the climate as felt; `cool_gear` and `warm_gear`
## are what clothes add to what you can take; `wet` is standing in water.
## Riding, the wind keeps you from dropping, so nobody sits down at the wheel.
func tick(delta: float, air: float, cool_gear: float = 0.0, warm_gear: float = 0.0,
		wet: bool = false, riding: bool = false) -> void:
	fed = maxf(0.0, fed - delta / HUNGER_SECONDS)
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
	var n := 0
	for id in pack:
		n += int(pack[id])
	return n

## Has whatever helps most right now: a drink when hot, something warm when
## cold, otherwise the smallest meal that fills you. Returns what to say.
func consume() -> String:
	if heat > 0.15:
		if sips > 0:
			sips -= 1
			_cool(SIP)
			return "a long drink from the canteen (%d left)" % sips
		var water := _best("cools")
		if water != &"":
			return _have(water)
	if cold > 0.15:
		var warm := _best("warms")
		if warm != &"":
			return _have(warm)
	if fed > 0.9:
		return "you are not hungry"
	var pick := &""
	var pick_fills := 0.0
	for id: StringName in pack:
		var fills := float(GameData.food(id).get("fills", 0.0))
		if fills < 0.1:
			continue
		# Enough to fill up beats not enough; then the less wasted the better.
		var better := fills > pick_fills if pick_fills < 1.0 - fed else (fills >= 1.0 - fed and fills < pick_fills)
		if pick == &"" or better:
			pick = id
			pick_fills = fills
	if pick == &"":
		return "nothing to eat - the grocery in town sells food"
	return _have(pick)

func _best(what: String) -> StringName:
	var best := &""
	var most := 0.0
	for id: StringName in pack:
		var v := float(GameData.food(id).get(what, 0.0))
		if v > most:
			most = v
			best = id
	return best

func _have(id: StringName) -> String:
	var f := GameData.food(id)
	pack[id] = int(pack[id]) - 1
	if int(pack[id]) <= 0:
		pack.erase(id)
	fed = minf(1.0, fed + float(f.get("fills", 0.0)))
	_cool(float(f.get("cools", 0.0)))
	cold = maxf(0.0, cold - float(f.get("warms", 0.0)))
	return "had: %s" % String(f.get("display_name", id)).to_lower()

func _cool(by: float) -> void:
	heat = maxf(0.0, heat - by)
	if resting and heat <= REST_UNTIL:
		resting = false

# --- Saving, and telling a co-op guest ----------------------------------------------

func to_dict() -> Dictionary:
	var food := {}
	for id in pack:
		food[String(id)] = int(pack[id])
	return {"heat": snappedf(heat, 0.01), "cold": snappedf(cold, 0.01), "fed": snappedf(fed, 0.001),
		"resting": resting, "sips": sips, "pack": food}

func from_dict(d: Dictionary) -> void:
	reset()
	heat = clampf(float(d.get("heat", 0.0)), 0.0, 1.0)
	cold = clampf(float(d.get("cold", 0.0)), 0.0, 1.0)
	fed = clampf(float(d.get("fed", 1.0)), 0.0, 1.0)
	resting = bool(d.get("resting", false))
	sips = maxi(0, int(d.get("sips", 0)))
	var food: Dictionary = d.get("pack", {})
	for id in food:
		if not GameData.food(StringName(id)).is_empty() and int(food[id]) > 0:
			pack[StringName(id)] = int(food[id])
