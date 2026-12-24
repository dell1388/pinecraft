class_name EventMarket
extends EventScene

## Prices going up or down for a while: a wood everybody wants, stone nobody
## does, a sale at the shops. The numbers are in events.json; EventEffects
## applies them, so there is nothing to do here but pick the wood.

## The railway's own two. It has no trains yet, so these only ever set
## EventEffects.train_late and train_bonus, and WorldEvents never picks them
## until EventEffects.trains_running says there is a railway to be late.
class Trains extends EventScene:
	func choose(_places: EventPlaces) -> bool:
		return EventEffects.trains_running

## Woods a player on any map can get at, from cheap to dear.
const WOODS := ["pine", "birch", "oak", "maple", "redwood", "willow", "spruce", "cherry", "ironwood"]

func choose(_places: EventPlaces) -> bool:
	if String(def.get("pick", "")) == "wood":
		var can: Array = []
		var standing_now := {}
		for c in world.census():
			standing_now[String(Economy.market_key(c.what))] = true
		for w: String in WOODS:
			if standing_now.has(w):
				can.append(w)
		if can.is_empty():
			can = ["pine"]
		var pick: String = can[rng.randi() % can.size()]
		d["prices"] = {pick: float(def.factor)}
		d["label"] = GameData.item_name(StringName("wood_" + pick)).to_lower()
	return true
