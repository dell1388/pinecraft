class_name QuestLog
extends Node

## Orders from the towns.
##
## Every day each town puts up a few: so much of one material, or of one kind
## of thing. A player takes on up to three. What they sell that fits is paid
## for as usual and counted towards ONE of their orders, and when the order is
## full its bonus - a share of what those goods sold for - is paid on top.
##
## An order's id is used once and never again, new ones only come with a new
## day, and goods bought over a counter do not count, so there is no doing the
## same order over and over. The host keeps the log; a guest asks (NetHost).

signal changed(log: QuestLog)
signal completed(quest: Dictionary, reward: int)

static var CAP: float = Balance.num("orders.bonus_cap", 0.6)
static var PER_DAY: int = int(Balance.num("orders.per_town_a_day", 2.0))
static var PER_TOWN: int = int(Balance.num("orders.most_per_town", 4.0))

## Taken on: {id, kind, town, title, item, category, volume, delivered, bonus
## (share of the sale), owed (what it has earned so far), by (whose it is)}.
var active: Array[Dictionary] = []
## Waiting to be taken, the same but nobody's.
var offers: Array[Dictionary] = []
## Who puts orders up. The world says.
var towns: Array[String] = ["Home Yard"]
## A guest's copy: told by the host, makes nothing up.
var mirror: bool = false
var version: int = 0

var _pool: Array[Dictionary] = []
var _most: int = 3
var _next: int = 1
var _day: int = 0
var _heard: int = 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	if _pool.is_empty():
		setup(GameData.quest_pool(), GameData.quest_slots())
	_rng.randomize()
	Economy.day_changed.connect(func(_d: int) -> void: new_day())

func setup(pool: Array, most: int) -> void:
	_pool.clear()
	for entry in pool:
		_pool.append(entry)
	_most = maxi(1, most)

func most_active() -> int:
	return _most

## Puts up the day's orders, once a day. The oldest nobody wanted make room.
func new_day() -> void:
	if mirror or _pool.is_empty() or _day == Economy.day:
		return
	_day = Economy.day
	for town in towns:
		for i in PER_DAY:
			var made := _make(town)
			if not made.is_empty():
				offers.append(made)
		var here := offers.filter(func(o: Dictionary) -> bool: return o.town == town)
		while here.size() > PER_TOWN:
			offers.erase(here.pop_front())
	_touch()

func _make(town: String) -> Dictionary:
	var steps: Array = (GameData.money.get("orders", {}) as Dictionary).get("level_earned", [0])
	var fits := _pool.filter(func(e: Dictionary) -> bool:
		var need := int(steps[clampi(int(e.get("level", 1)) - 1, 0, steps.size() - 1)])
		if Economy.total_earned < need:
			return false
		# One of each at a time from a town.
		return not offers.any(func(o: Dictionary) -> bool: return o.town == town and o.kind == e.id))
	if fits.is_empty():
		return {}
	var entry: Dictionary = fits[_rng.randi_range(0, fits.size() - 1)]
	_next += 1
	return {"id": _next - 1, "kind": String(entry.id), "town": town, "title": "%s for %s" % [entry.title, town],
		"item": StringName(entry.get("item", "")), "category": StringName(entry.get("category", "")),
		"volume": maxf(0.1, snappedf(float(entry.volume) * _rng.randf_range(0.8, 1.25), 0.1)),
		"delivered": 0.0, "bonus": minf(CAP, float(entry.bonus)), "owed": 0.0, "by": ""}

static func _find(list: Array[Dictionary], id: int) -> Dictionary:
	for q in list:
		if int(q.id) == id:
			return q
	return {}

func of(who: String) -> Array[Dictionary]:
	return active.filter(func(q: Dictionary) -> bool: return String(q.get("by", "")) == who)

## Asked for by any player, on the host. Returns what to tell them.
func take(id: int, who: String) -> String:
	var q := _find(offers, id)
	if q.is_empty():
		return "that order has gone"
	if of(who).size() >= _most:
		return "you have %d orders on already - fill one first" % _most
	offers.erase(q)
	q.by = who
	active.append(q)
	_touch()
	return "order taken: %s" % q.title

## Given up, for good: it does not go back on the board.
func drop(id: int, who: String) -> String:
	var q := _find(active, id)
	if q.is_empty() or String(q.by) != who:
		return ""
	active.erase(q)
	_touch()
	return "order given up: %s" % q.title

## An order for a material takes it in any form: a pine order takes pine
## logs and pine planks alike, cubic metre for cubic metre.
func _matches(quest: Dictionary, item_id: StringName, category: StringName) -> bool:
	if quest.item != &"":
		if quest.item == item_id:
			return true
		var wanted: StringName = GameData.material_of.get(quest.item, &"")
		return wanted != &"" and GameData.material_of.get(item_id, &"") == wanted
	return quest.category != &"" and quest.category == category

## A piece of `who`'s, just sold for `value`. `premium` is what the buyer paid
## over the odds already: that and the order's bonus together stop at the cap.
## It counts once, towards the first order it fits. Returns what was paid.
func deliver(item_id: StringName, category: StringName, volume: float, value: float = 0.0, premium: float = 0.0,
		who: String = "") -> int:
	for quest in active:
		if String(quest.get("by", "")) != who or not _matches(quest, item_id, category):
			continue
		var room := float(quest.volume) - float(quest.delivered)
		if room <= 0.0 or volume <= 0.0:
			continue
		var used := minf(room, volume)
		quest.delivered = float(quest.delivered) + used
		quest.owed = float(quest.owed) + value * (used / volume) * maxf(0.0, minf(CAP, premium + float(quest.bonus)) - premium)
		if float(quest.delivered) + 0.0001 < float(quest.volume):
			_touch()
			return 0
		active.erase(quest)
		var reward := int(round(float(quest.owed)))
		Economy.add_money(reward)
		completed.emit(quest, reward)
		_touch()
		return reward
	return 0

func _touch() -> void:
	version += 1
	changed.emit(self)

## About what an order's bonus comes to, sold as cheap as it can be.
static func worth(quest: Dictionary) -> int:
	var rate := 0.0
	if quest.item != &"":
		rate = Economy.rate_of(quest.item)
	else:
		for def: ItemDef in GameData.items.values():
			if def.category == quest.category and def.sellable:
				var r := Economy.rate_of(def.id)
				if def.fixed_value > 0:
					r /= maxf(0.0001, Solid.volume(def.default_dims()))
				rate = r if rate == 0.0 else minf(rate, r)
	return int(float(quest.owed) + rate * maxf(0.0, float(quest.volume) - float(quest.delivered)) * float(quest.bonus))

## What an order wants, in words: the item and the other forms that count.
static func wanted_label(quest: Dictionary) -> String:
	if quest.item == &"":
		return String({"lumber": "planks of any wood", "metal": "metal bars of any kind"}.get(String(quest.category), String(quest.category)))
	var name := GameData.item_name(quest.item)
	match String(GameData.material_for(quest.item).get("path", "")):
		"wood":
			return "%s - logs or planks" % name
		"metal":
			return "%s - ore or bars" % name
		"gem":
			return "%s - rough or cut" % name
	return name

func lines() -> Array[String]:
	var out: Array[String] = []
	for quest in active:
		out.append("%s: %.2f / %.2f m3 %s  ->  +%d%%" % [
			quest.title, float(quest.delivered), float(quest.volume), wanted_label(quest), int(round(float(quest.bonus) * 100.0))])
	return out

func to_dict() -> Dictionary:
	return {"active": active.duplicate(true), "offers": offers.duplicate(true), "next": _next, "day": _day, "host": Net.player_name}

func from_dict(d: Dictionary) -> void:
	if mirror:
		# Told every second: only news is news.
		var said := hash(str(d))
		if said == _heard:
			return
		_heard = said
	active = _read(d.get("active", []))
	offers = _read(d.get("offers", []))
	_next = int(d.get("next", 1))
	# A log from before orders came from towns starts afresh.
	_day = int(d.get("day", 0))
	if not mirror:
		# The host may go by another name now; its orders are still its own.
		for q in active:
			if String(q.by) == String(d.get("host", "")):
				q.by = Net.player_name
	_touch()

static func _read(list: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Variant in list if list is Array else []:
		if not e is Dictionary or not (e as Dictionary).has("bonus") or not (e as Dictionary).has("town"):
			continue
		var q: Dictionary = (e as Dictionary).duplicate(true)
		q.id = int(q.id)
		q.item = StringName(String(q.get("item", "")))
		q.category = StringName(String(q.get("category", "")))
		q.bonus = clampf(float(q.bonus), 0.0, CAP)
		for k in ["volume", "delivered", "owed"]:
			q[k] = float(q.get(k, 0.0))
		q.by = String(q.get("by", ""))
		out.append(q)
	return out
