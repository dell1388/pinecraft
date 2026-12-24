class_name FuelPump
extends StaticBody3D

## A pump by the gate of every buyer's yard. Pull up, [E]: the tank filled,
## the tires changed and the dents knocked out, for what they cost - or as
## much of it as you can pay for, fuel first.

const REACH := 11.0

func _ready() -> void:
	collision_layer = Layers.MACHINE
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.7, 1.9, 0.5)
	cs.shape = box
	cs.position = Vector3(0, 0.95, 0)
	add_child(cs)
	var g := Greeble.new()
	var red := Color(0.62, 0.20, 0.14)
	var cream := Color(0.86, 0.80, 0.66)
	var dark := Color(0.16, 0.16, 0.17)
	g.block(Vector3(1.0, 0.16, 0.8), Vector3(0, 0.08, 0), Color(0.44, 0.43, 0.41))
	g.block(Vector3(0.6, 1.2, 0.42), Vector3(0, 0.76, 0), red)
	g.block(Vector3(0.64, 0.42, 0.46), Vector3(0, 1.57, 0), cream)
	g.block(Vector3(0.44, 0.24, 0.02), Vector3(0, 1.58, 0.24), dark)
	g.prism(10, 0.2, 0.2, 0.16, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.98, -0.08)), cream)
	g.pipe(Vector3(0.32, 1.2, 0.05), Vector3(0.42, 0.55, 0.12), 0.025, dark, 5)
	g.pipe(Vector3(0.42, 0.55, 0.12), Vector3(0.36, 1.0, 0.2), 0.025, dark, 5)
	# Two old tires leaned on it.
	for k in 2:
		g.prism(12, 0.34, 0.34, 0.2, Transform3D(Basis(Vector3.BACK, 1.3), Vector3(-0.5 - 0.22 * k, 0.36, 0.05)), dark)
	add_child(g.instance("Pump"))

## The vehicle that has pulled up, the nearest first.
func _here() -> Hauler:
	var best: Hauler = null
	var d := REACH
	for node in get_tree().get_nodes_in_group(&"vehicles"):
		var v := node as Hauler
		if v == null or v.is_trailer or v.upkeep.per_km() <= 0.0:
			continue
		var off := v.global_position.distance_to(global_position)
		if off < d:
			d = off
			best = v
	return best

func interact_prompt() -> String:
	var v := _here()
	if v == null:
		return "Fuel, tires and repairs\npull a truck up to the pump"
	var u := v.upkeep
	if u.bill() <= 0:
		return "Fuel, tires and repairs\nthe %s wants for nothing" % v.display_name
	return "[E] put the %s right for %s\nfuel %s   ·   tires %s   ·   bodywork %s" % [v.display_name, UIKit.money(u.bill()),
		UIKit.money(int(round(u.fuel_bill()))), UIKit.money(int(round(u.tire_bill()))), UIKit.money(int(round(u.body_bill())))]

func interact(_p: Node) -> String:
	var v := _here()
	if v == null:
		return "pull a truck up to the pump first"
	var bill := v.upkeep.bill()
	if bill <= 0:
		return "the %s wants for nothing" % v.display_name
	var pays := bill if Economy.unlimited() else mini(bill, Economy.money)
	if pays <= 0:
		return "it would be %s, and you have nothing" % UIKit.money(bill)
	var spent := v.upkeep.put_right(pays)
	Economy.try_spend(spent)
	Sfx.play(&"cash", global_position)
	return "%s: %s spent%s" % [v.display_name, UIKit.money(spent), "" if spent >= bill else " - fuel first, the rest still to do"]
