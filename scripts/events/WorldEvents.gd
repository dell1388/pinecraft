class_name WorldEvents
extends Node3D

## Things that happen out in the world: weather, trouble on the roads, what the
## towns want, people passing through and finds. The list is data/events.json;
## this picks one every few minutes, keeps those going on, ends them, tells the
## HUD and the map, and hands the save and the co-op guests what they need.
## Each event is an EventScene, by its `kind`.

const PATH := "res://data/events.json"
static var FIRST: float = Balance.num("events.first_seconds", 240.0)
static var GAP_MIN: float = Balance.num("events.gap_min_seconds", 200.0)
static var GAP_MAX: float = Balance.num("events.gap_max_seconds", 420.0)
static var MOST: int = int(Balance.num("events.most_at_once", 3.0))
static var CLEAR: float = Balance.num("events.clear_metres", 90.0)
const COLORS := {"nature": Color(0.55, 0.82, 0.92), "town": Color(0.98, 0.80, 0.36), "people": Color(0.98, 0.62, 0.42), "find": Color(0.80, 0.66, 1.0)}
const RECENT := 5
const STAND_CLEAR := 45.0

static var _table: Array = []

var world: World
## A co-op guest's copy: told, not deciding.
var mirror: bool = false
var active: Array[Dictionary] = []
var scenes: Dictionary = {}              ## n -> EventScene
var sky: EventSky
var wait: float = FIRST
var recent: Array = []
var camps: Array = []                    ## settlers who stayed: [x, y, z, yaw]
var rng := RandomNumberGenerator.new()

var _next: int = 1
var _seen: int = -1
var _note: float = 0.0
var _camp_nodes: Array[Node3D] = []

static func table() -> Array:
	if _table.is_empty():
		var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if doc is Dictionary:
			_table = doc.events
			# What each one pays is with the rest of the money.
			var pays: Dictionary = GameData.money.get("event_rewards", {})
			for r: Dictionary in _table:
				if pays.has(r.id):
					r["prizes" if pays[r.id] is Array else "reward"] = pays[r.id]
	return _table

static func row(id: String) -> Dictionary:
	for r: Dictionary in table():
		if r.id == id:
			return r
	return {}

static func build(p_world: World) -> WorldEvents:
	var out := WorldEvents.new()
	out.name = "Events"
	out.world = p_world
	out.mirror = Net.is_client()
	p_world.add_child(out)
	return out

func _ready() -> void:
	rng.randomize()
	EventEffects.clear()
	EventEffects.terrain = world.terrain
	sky = EventSky.new()
	sky.name = "Sky"
	sky.world = world
	add_child(sky)
	if not mirror:
		_read_book()

func _exit_tree() -> void:
	EventEffects.clear()

# --- Which and when ---------------------------------------------------------------------

func scene_for(kind: String) -> EventScene:
	match kind:
		"road": return EventRoads.new()
		"bridge": return EventRoads.Collapse.new()
		"flood": return EventWaters.Flood.new()
		"drought": return EventWaters.Drought.new()
		"ice": return EventWaters.Ice.new()
		"storm": return EventStorm.new()
		"fire": return EventFinds.Fire.new()
		"mine": return EventFinds.Mine.new()
		"meteor": return EventFinds.Meteor.new()
		"ancient": return EventFinds.Ancient.new()
		"wreck": return EventFinds.Wreck.new()
		"rush": return EventFinds.Rush.new()
		"site": return EventSites.new()
		"market": return EventMarket.new()
		"train": return EventMarket.Trains.new()
		"rival": return EventPeople.Rival.new()
		"stranded": return EventPeople.Stranded.new()
		"hiker": return EventPeople.Hiker.new()
		"inspector": return EventPeople.Inspector.new()
		"trader": return EventPeople.Trader.new()
		"contest": return EventPeople.Contest.new()
		"race": return EventPeople.RaceDay.new()
		"thief": return EventPeople.Thief.new()
	return EventSky.Weather.new()

func running(id: String) -> bool:
	return not of(id).is_empty()

func of(id: String) -> Dictionary:
	for e in active:
		if e.id == id:
			return e
	return {}

func scene_of(id: String) -> EventScene:
	var e := of(id)
	return scenes.get(int(e.n), null) if not e.is_empty() else null

## The ones that come by themselves. A row with "on": false is kept but rests.
static func in_play() -> Array:
	return table().filter(func(r: Dictionary) -> bool: return bool(r.get("on", true)))

## Could this one come now? (Whether there is a place for it is found out by
## trying.)
func may(r: Dictionary) -> bool:
	if running(r.id):
		return false
	if r.kind == "train" and not EventEffects.trains_running:
		return false
	if r.has("hours"):
		var h := Economy.hour()
		if h < float(r.hours[0]) or h > float(r.hours[1]):
			return false
	# One kind of weather at a time, and one thing wrong with prices.
	for e in active:
		var other := row(e.id)
		if r.has("zone") and other.has("zone"):
			return false
		if r.kind == "market" and other.kind == "market":
			return false
	return true

func start_any() -> bool:
	var bag: Array = []
	var tries := 0
	for r: Dictionary in in_play():
		if may(r) and not recent.has(r.id):
			bag.append(r)
	while not bag.is_empty():
		var total := 0.0
		for r: Dictionary in bag:
			total += float(r.weight)
		var pick := rng.randf() * total
		var chosen: Dictionary = bag[bag.size() - 1]
		for r: Dictionary in bag:
			pick -= float(r.weight)
			if pick <= 0.0:
				chosen = r
				break
		if start(chosen.id, true):
			return true
		bag.erase(chosen)
		# Looking for a place takes a moment: a few tries, then wait a while.
		tries += 1
		if tries >= 6:
			break
	return false

## Starts one. False if it is on already or has nowhere to happen here.
## `warned`: with its warning first, if it has one, and the thing itself after.
func start(id: String, warned: bool = false) -> bool:
	var r := row(id)
	if mirror or r.is_empty() or running(id):
		return false
	var e := {"id": id, "n": _next, "left": float(r.seconds), "got": 0.0, "d": {}, "crew": maxi(1, world.players().size())}
	var scene := scene_for(r.kind).setup(self, e, r)
	var places := EventPlaces.new(world, rng)
	for other: EventScene in scenes.values():
		if other.where() != Vector3.INF:
			places.taken.append({"at": other.where(), "r": 60.0})
	for c: Array in camps:
		places.taken.append({"at": EventScene.vec(c), "r": 40.0})
	if not scene.choose(places):
		scene.free()
		return false
	_next += 1
	active.append(e)
	if warned and r.has("warn"):
		e["soon"] = float(r.warn)
		scene.free()
		scene = _scene(e)
	_raise(scene)
	recent.append(id)
	while recent.size() > RECENT:
		recent.pop_front()
	_announce(scene)
	return true

## The scene for what is saved or sent: the thing itself, or the word of it.
func _scene(e: Dictionary) -> EventScene:
	var r := row(e.id)
	var scene: EventScene = EventScene.Soon.new() if e.has("soon") else scene_for(r.kind)
	return scene.setup(self, e, r)

## What was coming is here.
func _arrive(e: Dictionary) -> void:
	e.erase("soon")
	var was: EventScene = scenes.get(int(e.n), null)
	if was != null:
		was.name = "Was"
		was.queue_free()
	var scene := _scene(e)
	_raise(scene)
	_announce(scene)

func _raise(scene: EventScene) -> void:
	scenes[int(scene.e.n)] = scene
	add_child(scene)
	if scene.e.has("at"):
		scene.stand()
	scene.build()
	if not mirror:
		scene.begin()
	scene.changed()
	refresh()

func _announce(scene: EventScene) -> void:
	if world.hud != null and world.playing:
		world.hud.show_banner(scene.title(), scene.line())
		world.hud.log_message("%s: %s" % [scene.title(), scene.line()])

## Ends one. `won`: somebody did what it asked.
func stop(e: Dictionary, won: bool = false) -> void:
	var scene: EventScene = scenes.get(int(e.n), null)
	active.erase(e)
	scenes.erase(int(e.n))
	if scene != null:
		if not mirror:
			scene.finish(won)
			scene.clean_up()
			if not won:
				tell_all("%s: over" % scene.def.name)
		scene.queue_free()
	refresh()

func stop_all() -> void:
	for e in active.duplicate():
		var scene: EventScene = scenes.get(int(e.n), null)
		if scene != null:
			scene.clean_up()
			scene.queue_free()
	active.clear()
	scenes.clear()
	refresh()

## Something in an event changed: drawn here, and sent on by NetHost.
func touch(scene: EventScene) -> void:
	scene.changed()
	refresh()

func pay(amount: int, why: String) -> void:
	if amount > 0:
		Economy.add_money(amount)
	tell_all("%s: +%s" % [why, UIKit.money(amount)] if amount > 0 else why)
	Sfx.play(&"cash")

func tell_all(message: String) -> void:
	for p in world.players():
		world._tell(p, message)

func vehicles() -> Array[Hauler]:
	var out: Array[Hauler] = []
	for scene: EventScene in scenes.values():
		out.append_array(scene.vehicles())
	return out

# --- The clock ------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if mirror:
		for e in active:
			var key := "soon" if e.has("soon") else "left"
			e[key] = maxf(0.0, float(e[key]) - delta)
		return
	if EventBook.version != _seen:
		_read_book()
	for e in active.duplicate():
		var scene: EventScene = scenes[int(e.n)]
		if e.has("soon"):
			e.soon = float(e.soon) - delta
			if float(e.soon) <= 0.0:
				# Not on top of anybody.
				if scene.where() != Vector3.INF and scene.nearest(scene.where()) < STAND_CLEAR:
					e.soon = 5.0
				else:
					_arrive(e)
			continue
		e.left = float(e.left) - delta
		scene.tick(delta)
		if scene.over:
			stop(e, true)
		elif float(e.left) <= 0.0:
			stop(e, false)
	# `autosave` is off in the harnesses that run a world to measure it.
	if world.playing and world.autosave and active.size() < MOST:
		wait -= delta
		if wait <= 0.0:
			wait = rng.randf_range(GAP_MIN, GAP_MAX) if start_any() else 20.0
	_note -= delta
	if _note <= 0.0:
		_note = 1.0
		_write_book()

func _process(delta: float) -> void:
	for scene: EventScene in scenes.values():
		scene.show_tick(delta)
	# Weather comes on and goes off over a few seconds.
	for i in range(EventEffects.zones.size() - 1, -1, -1):
		var z := EventEffects.zones[i]
		z.k = move_toward(float(z.k), float(z.target), delta / float(z.get("ease", 9.0)))
		if float(z.target) <= 0.0 and float(z.k) <= 0.0:
			EventEffects.zones.remove_at(i)

## Works out what everything going on adds up to (see EventEffects).
func refresh() -> void:
	var prices := {}
	var shop := {}
	var late := 0.0
	var bonus := 1.0
	var live := {}
	for e in active:
		if e.has("soon"):
			continue
		var r := row(e.id)
		for key in r.get("prices", {}):
			prices[key] = float(prices.get(key, 1.0)) * float(r.prices[key])
		for key in (e.d as Dictionary).get("prices", {}):
			prices[key] = float(prices.get(key, 1.0)) * float(e.d.prices[key])
		for key in r.get("shop", {}):
			shop[key] = float(shop.get(key, 1.0)) * float(r.shop[key])
		late = maxf(late, float(r.get("late", 0.0)))
		bonus = maxf(bonus, float(r.get("bonus", 1.0)))
		if r.has("zone") and not (r.zone.has("short") and float(r.seconds) - float(e.left) > float(r.zone.short)):
			var z: Dictionary = r.zone.duplicate(true)
			if e.has("at"):
				z["at"] = Vector2(float(e.at[0]), float(e.at[2]))
			else:
				z.erase("radius")
			live["%d" % int(e.n)] = z
		var scene: EventScene = scenes.get(int(e.n), null)
		if scene != null:
			var own := scene.zones()
			for k in own.size():
				live["%d.%d" % [int(e.n), k]] = own[k]
	for z in EventEffects.zones:
		z.target = 1.0 if live.has(z.key) else 0.0
		if live.has(z.key):
			z.merge(live[z.key], true)
			live.erase(z.key)
	for key: String in live:
		var z: Dictionary = live[key]
		z.merge({"key": key, "k": 0.0, "target": 1.0}, true)
		EventEffects.zones.append(z)
	if hash(prices) != hash(EventEffects.prices) or hash(shop) != hash(EventEffects.shop):
		EventEffects.version += 1
	EventEffects.prices = prices
	EventEffects.train_late = late
	EventEffects.train_bonus = bonus
	if hash(shop) != hash(EventEffects.shop):
		EventEffects.shop = shop
		for s in world.all_stores():
			s.reprice()

# --- Shown ------------------------------------------------------------------------------------

func color_of(e: Dictionary) -> Color:
	return COLORS.get(String(row(e.id).group), Color.WHITE)

## For the map and the minimap.
func points() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in active:
		var scene: EventScene = scenes.get(int(e.n), null)
		if scene != null:
			for m: Array in scene.marks():
				out.append({"name": m[0], "kind": "event", "pos": m[1], "color": color_of(e), "known": true})
	return out

## The k-th thing with a place, for the compass: its position, or null.
func mark(k: int) -> Variant:
	var all := points()
	return all[k].pos if k < all.size() else null

func mark_name(k: int) -> String:
	var all := points()
	return all[k].name if k < all.size() else ""

## Changes when what the HUD and the journal show would.
func signature() -> String:
	var s := ""
	for e in active:
		var scene: EventScene = scenes.get(int(e.n), null)
		if scene != null:
			s += "%d:%s:%.2f:%d;" % [int(e.n), scene.line(), scene.share(), int(float(e.get("soon", e.left)))]
	return s

# --- Save and co-op ------------------------------------------------------------------------------

func _write_book() -> void:
	EventBook.data = {"active": active.duplicate(true), "wait": wait, "next": _next, "recent": recent.duplicate(), "camps": camps.duplicate(true)}

func _read_book() -> void:
	_seen = EventBook.version
	var b := EventBook.data
	stop_all()
	wait = float(b.get("wait", FIRST))
	_next = int(b.get("next", 1))
	recent = (b.get("recent", []) as Array).duplicate()
	camps = (b.get("camps", []) as Array).duplicate(true)
	_show_camps()
	for saved: Variant in b.get("active", []):
		# One from a newer game, or damaged, is let go.
		if saved is Dictionary and saved.has("d") and not row(String(saved.get("id", ""))).is_empty():
			var e: Dictionary = (saved as Dictionary).duplicate(true)
			active.append(e)
			_raise(_scene(e))

func settle_camp(at: Vector3, yaw: float) -> void:
	camps.append([snappedf(at.x, 0.01), snappedf(at.y, 0.01), snappedf(at.z, 0.01), snappedf(yaw, 0.001)])
	while camps.size() > 4:
		camps.pop_front()
	_show_camps()

func _show_camps() -> void:
	for n in _camp_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_camp_nodes.clear()
	for c: Array in camps:
		var camp := EventSites.hamlet(self, EventScene.vec(c), float(c[3]))
		camp.clear_ground(camp.place(), 19.0)
		_camp_nodes.append(camp)

## For guests: everything but the seconds, which each counts down for itself.
func net_state() -> Dictionary:
	var list: Array = []
	for e in active:
		list.append(e.duplicate(true))
	return {"on": list, "camps": camps.duplicate(true)}

static func net_signature(s: Dictionary) -> int:
	var parts: Array = [s.camps]
	for e: Dictionary in s.on:
		var copy := e.duplicate()
		copy.erase("left")
		if copy.has("soon"):
			copy.soon = true
		parts.append(copy)
	return hash(parts)

func apply(s: Dictionary) -> void:
	if hash(s.camps) != hash(camps):
		camps = (s.camps as Array).duplicate(true)
		_show_camps()
	var still := {}
	for sent: Dictionary in s.on:
		still[int(sent.n)] = true
		var scene: EventScene = scenes.get(int(sent.n), null)
		if scene == null:
			var e := sent.duplicate(true)
			active.append(e)
			scene = _scene(e)
			_raise(scene)
			_announce(scene)
		else:
			# The scene holds on to `e` and `d`: filled in, not replaced.
			var d: Dictionary = scene.d
			d.clear()
			d.merge(sent.d, true)
			for key in sent:
				if key != "d":
					scene.e[key] = sent[key]
			if scene is EventScene.Soon and not sent.has("soon"):
				_arrive(scene.e)
			else:
				scene.changed()
	for e in active.duplicate():
		if not still.has(int(e.n)):
			stop(e)
	refresh()
