extends Node

## Autoload. Money, the day clock and the weekly price table.
##
## A day is a full turn of the sun, dawn to dawn. The market moves once a
## week, so there is time to go out, gather and come back to the same prices.
## Prices are deterministic: the multiplier for (week, item) is derived from a
## hash, so a save reloaded on day 12 sees exactly the prices it saw before, and
## no price history needs to be stored.

signal money_changed(amount: int, delta: int)
signal day_changed(day: int)
signal week_changed(week: int)
signal item_sold(item_id: StringName, amount: int)

var money: int = 0
var day: int = 1
var day_time: float = 0.0
var total_earned: int = 0
var items_sold: int = 0

var _day_length: float = 900.0
## Days between price changes.
static var WEEK: int = int(Balance.num("economy.week_days", 7))
var _seed: int = 20260921
var _trend_strength: float = 0.35
var _price_cache: Dictionary = {}
var _cached_day: int = -1

func _ready() -> void:
	_day_length = Balance.num("economy.day_length_seconds", 900.0)
	_seed = int(Balance.num("economy.seed", 20260921))
	_trend_strength = Balance.num("economy.trend_strength", 0.35)

func _process(delta: float) -> void:
	day_time += delta
	if day_time >= _day_length:
		day_time -= _day_length
		advance_day()

func advance_day() -> void:
	var was := week()
	day += 1
	_price_cache.clear()
	_cached_day = -1
	day_changed.emit(day)
	if week() != was:
		week_changed.emit(week())

## Which market week it is, from 0; day 1 to 7 is the first.
func week() -> int:
	return (day - 1) / WEEK

## Day of the market week, 1 to 7.
func day_of_week() -> int:
	return (day - 1) % WEEK + 1

## Until the market next moves: what is left of today and the rest of the week.
func seconds_left_this_week() -> float:
	return seconds_left_today() + float(WEEK - day_of_week()) * _day_length

## The hour of the day, 0 to 24. A day begins at six in the morning.
func hour() -> float:
	return fposmod(6.0 + day_progress() * 24.0, 24.0)

func day_length() -> float:
	return _day_length

func day_progress() -> float:
	return clampf(day_time / maxf(0.001, _day_length), 0.0, 1.0)

func seconds_left_today() -> float:
	return maxf(0.0, _day_length - day_time)

# --- Money -----------------------------------------------------------------

func add_money(amount: int) -> void:
	if amount == 0:
		return
	money += amount
	if amount > 0:
		total_earned += amount
	money_changed.emit(money, amount)

## Debug setting: everything is affordable and nothing is ever taken off
## you. Earnings still count, so the rest of the game behaves as normal.
func unlimited() -> bool:
	return Settings.flag(&"unlimited_money")

func can_afford(amount: int) -> bool:
	return unlimited() or money >= amount

## Spends `amount` if affordable; returns whether the purchase went through.
func try_spend(amount: int) -> bool:
	if unlimited():
		money_changed.emit(money, 0)
		return true
	if amount > money:
		return false
	money -= amount
	money_changed.emit(money, -amount)
	return true

# --- Prices ----------------------------------------------------------------

## Deterministic pseudo-random value in [-1, 1] for a (day, key) pair.
func _noise(day_index: int, key: String) -> float:
	var h: int = hash("%d:%d:%s" % [_seed, day_index, key])
	# Two mixes so neighbouring keys do not produce visibly similar values.
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h % 20001 - 10000) / 10000.0

## The market moves by material, not by item: mahogany logs, sanded mahogany
## and mahogany lumber all rise and fall together, so a good week for
## mahogany is a good week whatever state you sell it in. Anything that is not
## a material (crates, toolkits) moves on its own.
func market_key(item_id: StringName) -> StringName:
	var mat: Variant = GameData.material_of.get(item_id, null)
	return StringName(mat) if mat != null else item_id

## What a market key is worth per cubic metre as found - the yardstick for how
## much its price swings.
func base_value(key: StringName) -> float:
	var m: Dictionary = GameData.materials.get(key, {})
	if not m.is_empty():
		return float(m.get("raw", 0.0))
	var def: ItemDef = GameData.item(key)
	if def == null:
		return 100.0
	return float(def.fixed_value) if def.fixed_value > 0 else def.value_per_m3

## How far a market key's price swings week to week: cheap stuff is all over
## the place, the dear materials hardly move. Log-scaled between the two ends
## set in balance.json.
static var VOL_CHEAP: float = Balance.num("economy.volatility_cheap", 0.1)
static var VOL_DEAR: float = Balance.num("economy.volatility_dear", 0.05)
static var CHEAP_VALUE: float = Balance.num("economy.cheap_value", 15.0)
static var DEAR_VALUE: float = Balance.num("economy.dear_value", 800.0)
## Every sale price times this.
static var PRICE_SCALE: float = Balance.num("economy.price_multiplier", 1.0)

func volatility(key: StringName) -> float:
	var v := maxf(1.0, base_value(key))
	var t := clampf(log(v / CHEAP_VALUE) / log(DEAR_VALUE / CHEAP_VALUE), 0.0, 1.0)
	return lerpf(VOL_CHEAP, VOL_DEAR, t)

func _rebuild_prices() -> void:
	_price_cache.clear()
	var category_trend: Dictionary = {}
	for def: ItemDef in GameData.items.values():
		var key := market_key(def.id)
		if _price_cache.has(key):
			continue
		var cat := def.category
		if not category_trend.has(cat):
			category_trend[cat] = _noise(week(), "cat:" + String(cat))
		var swing := volatility(key)
		var mult: float = 1.0 + swing * (0.8 * _noise(week(), String(key)) + _trend_strength * float(category_trend[cat]))
		_price_cache[key] = clampf(mult, 0.35, 2.4)
	_cached_day = day

func price_multiplier(item_id: StringName) -> float:
	if _cached_day != day:
		_rebuild_prices()
	return float(_price_cache.get(market_key(item_id), 1.0)) * EventEffects.price(item_id) * demand(item_id)

# --- Selling a lot of one thing ----------------------------------------------

## Every full load of a material sold takes this much off its price, down to
## the floor, and it climbs back over the minutes given (see economy.json).
static var GLUT: float = Balance.num("economy.glut_per_load", 0.05)
static var GLUT_FLOOR: float = Balance.num("economy.glut_floor", 0.5)
static var GLUT_SECONDS: float = Balance.num("economy.glut_recovery_minutes", 30.0) * 60.0
static var LOAD_M3: float = Balance.num("economy.load_m3", 1.0)
static var LOAD_GEM_KG: float = Balance.num("economy.load_gem_kg", 50.0)

## market key -> [how far down it was, 0 to 1; when, on the game's clock].
## Kept as a moment rather than a running number, so it only changes on a sale.
var _glut: Dictionary = {}

func clock() -> float:
	return float(day - 1) * _day_length + day_time

func _glut_now(key: StringName) -> float:
	var g: Array = _glut.get(String(key), [])
	if g.size() < 2:
		return 0.0
	var healed := maxf(0.0, clock() - float(g[1])) / maxf(1.0, GLUT_SECONDS) * (1.0 - GLUT_FLOOR)
	return maxf(0.0, float(g[0]) - healed)

## What the buyers still want of a material: 1 in full, down to the floor.
func demand(item_id: StringName) -> float:
	return 1.0 - _glut_now(market_key(item_id)) if not _glut.is_empty() else 1.0

## How much of a full load this is.
static func load_share(def: ItemDef, dims: Dictionary) -> float:
	if def == null:
		return 0.0
	return def.gem_kg(dims) / maxf(0.001, LOAD_GEM_KG) if def.is_gem() else Solid.volume(dims) / maxf(0.001, LOAD_M3)

## One sale, over: `loads` is market key -> how many loads' worth of it went.
## Paid at the old price; the next one feels it. One sale is one load at most.
func note_sale(loads: Dictionary) -> void:
	for key in loads:
		var down := _glut_now(StringName(key)) + GLUT * minf(1.0, float(loads[key]))
		_glut[String(key)] = [snappedf(minf(1.0 - GLUT_FLOOR, down), 0.0001), snappedf(clock(), 0.1)]

## Price of one piece at today's rate. Variable items (wood, lumber, billets)
## are priced by volume, so milling a trunk into boards is worth exactly what
## the boards are worth - never more or less because of how it was cut.
func price_of(item_id: StringName, dims: Dictionary = {}) -> int:
	var def: ItemDef = GameData.item(item_id)
	if def == null:
		return 0
	var d := dims if not dims.is_empty() else def.default_dims()
	if Solid.bought(d):
		# Out of a shop: worth less than was paid whatever is done to it and
		# whatever the market does, so there is nothing in buying to sell.
		return maxi(1, int(def.base_value_of(def.default_dims()) * Solid.volume(d) / maxf(0.0001, Solid.volume(def.default_dims())) \
			* ItemDef.BOUGHT_RESALE * PRICE_SCALE))
	return maxi(1, int(round(def.base_value_of(d) * size_bonus(def, d) * price_multiplier(item_id) * PRICE_SCALE)))

static var PIECE_BONUS: float = Balance.num("economy.big_piece_bonus", 0.25)
static var PIECE_DOUBLINGS: float = Balance.num("economy.big_piece_doublings", 3.0)

## Big pieces sell for more per cubic metre: +25% for each doubling past the
## item's usual size, up to +75%. Smaller pieces pay the plain rate.
## Gemstones are by weight: the bonus grows evenly from nothing to +50% at
## 100 kg and stops there (the numbers are in economy.json).
static func size_bonus(def: ItemDef, dims: Dictionary) -> float:
	if def.fixed_value > 0:
		return 1.0
	var usual := Solid.volume(def.default_dims())
	if usual <= 0.0:
		return 1.0
	var ratio := Solid.volume(dims) / usual
	if def.is_gem():
		return 1.0 + ItemDef.GEM_BONUS * clampf(def.gem_kg(dims) / maxf(0.001, ItemDef.GEM_BONUS_KG), 0.0, 1.0)
	if ratio <= 1.0:
		return 1.0
	return 1.0 + PIECE_BONUS * minf(log(ratio) / log(2.0), PIECE_DOUBLINGS)

## Rate per cubic metre, for the market board.
func rate_of(item_id: StringName) -> float:
	var def: ItemDef = GameData.item(item_id)
	if def == null:
		return 0.0
	if def.fixed_value > 0:
		return float(def.fixed_value) * price_multiplier(item_id) * PRICE_SCALE
	return def.value_per_m3 * price_multiplier(item_id) * PRICE_SCALE

func sell(item_id: StringName, dims: Dictionary = {}) -> int:
	var value := price_of(item_id, dims)
	add_money(value)
	items_sold += 1
	item_sold.emit(item_id, value)
	return value

## Sorted market board rows, one per material (every form of it moves
## together) and one per thing that is not a material:
## [{id, name, rate, unit, typical, multiplier, swing}]. `rate` is the raw
## form's price today.
func market_rows() -> Array:
	var rows: Array = []
	var seen: Dictionary = {}
	for def: ItemDef in GameData.items.values():
		if not def.sellable:
			continue            # store boxes: nobody buys those back
		var key := market_key(def.id)
		if seen.has(key):
			continue
		seen[key] = true
		var m: Dictionary = GameData.materials.get(key, {})
		var raw_id: StringName = StringName(m.raw_item) if not m.is_empty() else def.id
		var raw_def := GameData.item(raw_id)
		rows.append({
			"id": key,
			"name": String(key).capitalize() if not m.is_empty() else def.display_name,
			"rate": rate_of(raw_id),
			"unit": "each" if raw_def != null and raw_def.fixed_value > 0 else "m3",
			"typical": price_of(raw_id),
			"multiplier": price_multiplier(raw_id),
			"swing": volatility(key),
		})
	rows.sort_custom(func(a, b): return a.rate < b.rate)
	return rows

## Who brought in what: name -> dollars. It all goes in the one purse; this is
## only so everybody gets the credit.
var brought: Dictionary = {}

## Whose pieces others may take: owner -> the names they have given permission.
## Kept by the host (see Crew).
var lent: Dictionary = {}

func credit(who: String, amount: int) -> void:
	if who != "" and amount > 0:
		brought[who] = int(brought.get(who, 0)) + amount

# --- Money made under the old prices -----------------------------------------

## Which price list a save was made under. Saves from before it was written
## down are 1: one big gem could make millions then.
const PRICES := 2
## A purse this small was made much as it would be now: nothing to ask.
const ASK_OVER := 2000
## A purse filled under the old prices, still to be decided about. Nothing is
## ever taken from it without the player saying so (Journal, Market).
var old_money: bool = false

## What a purse from the old prices comes to at the new ones: small sums stay
## as they are, big ones shrink the way the prices did, never past the price
## of the biggest thing but one there is to buy.
static func at_new_prices(was: int) -> int:
	if was <= 500:
		return was
	return mini(54000, maxi(500, int(round(70.0 * pow(float(was) / 150.0, 0.747) / 100.0)) * 100))

func rebalance() -> int:
	if old_money:
		old_money = false
		money = mini(money, at_new_prices(money))
		money_changed.emit(money, 0)
	return money

func keep_old_money() -> void:
	old_money = false

func to_dict() -> Dictionary:
	return {"prices": PRICES, "old_money": old_money, "glut": _glut.duplicate(true), "money": money, "day": day, "day_time": day_time,
		"total_earned": total_earned, "items_sold": items_sold, "brought": brought.duplicate(),
		"lent": lent.duplicate(true)}

## A co-op guest told the shared purse and clock by the host: only what
## has actually changed is announced, so the new-day banner shows once a day.
func apply_remote(d: Dictionary) -> void:
	var old_money := money
	var old_day := day
	_glut = (d.get("glut", _glut) as Dictionary).duplicate(true)
	money = int(d.get("money", money))
	day = int(d.get("day", day))
	day_time = float(d.get("day_time", day_time))
	total_earned = int(d.get("total_earned", total_earned))
	items_sold = int(d.get("items_sold", items_sold))
	brought = (d.get("brought", brought) as Dictionary).duplicate()
	lent = (d.get("lent", lent) as Dictionary).duplicate(true)
	if money != old_money:
		money_changed.emit(money, money - old_money)
	if day != old_day:
		var was_week := (old_day - 1) / WEEK
		_price_cache.clear()
		_cached_day = -1
		day_changed.emit(day)
		if week() != was_week:
			week_changed.emit(week())

func from_dict(d: Dictionary) -> void:
	money = int(d.get("money", 0))
	old_money = bool(d.get("old_money", d.has("total_earned") and int(d.get("prices", 1)) < PRICES and money > ASK_OVER))
	_glut = (d.get("glut", {}) as Dictionary).duplicate(true)
	day = int(d.get("day", 1))
	day_time = float(d.get("day_time", 0.0))
	total_earned = int(d.get("total_earned", 0))
	items_sold = int(d.get("items_sold", 0))
	brought = (d.get("brought", {}) as Dictionary).duplicate()
	lent = (d.get("lent", {}) as Dictionary).duplicate(true)
	_cached_day = -1
	money_changed.emit(money, 0)
	day_changed.emit(day)
