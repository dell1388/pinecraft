class_name EventEffects
extends RefCounted

## What the world events going on now do to everything else: prices, shops, the
## air, the grip of a road, engines. The rest of the game only asks here, and
## with nothing going on every answer is "no change". WorldEvents fills it in,
## on the host and on each co-op guest. Plain data only.

## Market key, or "@" and a category -> factor.
static var prices: Dictionary = {}
## Kind of shop box ("part", "food") -> factor.
static var shop: Dictionary = {}
## Each: {n, k, target, at (Vector2), radius (0 for anywhere), biomes, low,
## climate, grip, heat, speed, fog, color, dim, fall, ...}. k eases 0 to 1.
static var zones: Array[Dictionary] = []
static var terrain: Terrain
## For the railway: seconds the next train is late, and what a fast load pays.
static var train_late: float = 0.0
static var train_bonus: float = 1.0
## The railway sets this once there are trains; until then no train event comes.
static var trains_running: bool = false
## Goes up when a price or a shop factor changes.
static var version: int = 0

static func clear() -> void:
	prices = {}
	shop = {}
	zones = []
	terrain = null
	train_late = 0.0
	train_bonus = 1.0
	version += 1

static func price(item_id: StringName) -> float:
	if prices.is_empty():
		return 1.0
	var f := float(prices.get(String(Economy.market_key(item_id)), 1.0))
	var def := GameData.item(item_id)
	if def != null:
		f *= float(prices.get("@" + String(def.category), 1.0))
	return f

static func shop_price(kind: StringName) -> float:
	return float(shop.get(String(kind), 1.0)) if not shop.is_empty() else 1.0

## How much of a zone is felt at a point, 0 to 1.
static func strength(z: Dictionary, p: Vector3) -> float:
	var s := float(z.get("k", 1.0))
	if s <= 0.0:
		return 0.0
	var radius := float(z.get("radius", 0.0))
	if radius > 0.0:
		s *= 1.0 - smoothstep(radius * 0.7, radius, Vector2(p.x, p.z).distance_to(z.at))
	if s <= 0.0 or terrain == null or not is_instance_valid(terrain):
		return s
	if z.has("low"):
		# Down by the water, or in the country named.
		var low := 1.0 - smoothstep(float(z.low), float(z.low) + 5.0, p.y)
		s *= maxf(low, _share(p, z.get("biomes_too", [])))
	elif z.has("biomes"):
		s *= _share(p, z.biomes)
	return s

## How much of the country round a point is one of these.
static func _share(p: Vector3, biomes: Array) -> float:
	if biomes.is_empty():
		return 0.0
	var n := 0
	for off in [Vector2.ZERO, Vector2(22, 0), Vector2(-22, 0), Vector2(0, 22), Vector2(0, -22)]:
		for b in biomes:
			if int(b) == int(terrain.biome_at(p.x + off.x, p.z + off.y)):
				n += 1
				break
	return float(n) / 5.0

## Added to how hot or cold a place is.
static func climate(p: Vector3) -> float:
	var out := 0.0
	for z in zones:
		if z.has("climate"):
			out += float(z.climate) * strength(z, p)
	return out

## A factor from the zones: 1 where none reaches.
static func _factor(key: String, p: Vector3) -> float:
	var out := 1.0
	for z in zones:
		if z.has(key):
			out *= lerpf(1.0, float(z[key]), strength(z, p))
	return out

static func grip(p: Vector3) -> float:
	return _factor("grip", p)

static func engine_heat(p: Vector3) -> float:
	return _factor("heat", p)

static func speed(p: Vector3) -> float:
	return _factor("speed", p)
