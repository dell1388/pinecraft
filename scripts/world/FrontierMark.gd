class_name FrontierMark
extends Outpost

## A place that is only a name: the thing itself is built by something else
## (the collapsed bridge is a Crossing), and this puts it on the map.

func _ready() -> void:
	Nameplate.landmark(self, place_name.to_upper(), 7.0, Color(0.98, 0.84, 0.52))
