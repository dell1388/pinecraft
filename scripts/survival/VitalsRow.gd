class_name VitalsRow
extends VBoxContainer

## Food, and heat or cold when there is any, under the carry rack.

var player: Player
var _fed: ProgressBar
var _pack: Label
var _meal: Label
var _temp_row: Control
var _temp_name: Label
var _temp: ProgressBar
var _poll: float = 0.0

func _init(p: Player) -> void:
	player = p
	add_theme_constant_override("separation", 4)

func _ready() -> void:
	var row := UIKit.hbox(8)
	row.add_child(UIKit.label("FOOD", "Subheader", 14))
	row.add_child(UIKit.spacer())
	_pack = UIKit.label("", "Small")
	row.add_child(_pack)
	add_child(row)
	_fed = UIKit.bar(1.0, UITheme.GOOD, 5)
	add_child(_fed)
	_meal = UIKit.label("", "Small")
	add_child(_meal)
	_temp_row = UIKit.vbox(4)
	_temp_name = UIKit.label("", "Subheader", 14)
	_temp_row.add_child(_temp_name)
	_temp = UIKit.bar(0.0, Color.WHITE, 5)
	_temp_row.add_child(_temp)
	add_child(_temp_row)
	refresh()

func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.2
		refresh()

func refresh() -> void:
	if player == null or not is_instance_valid(player):
		return
	var v: Vitals = player.kit_of().vitals
	# Nothing left in you, the bar turns round: it fills as you starve.
	_fed.value = v.fed if v.starving <= 0.0 else v.starving
	_fed.modulate = Color.WHITE if v.well_fed() else UITheme.BAD
	_meal.text = v.meal_line()
	_meal.visible = _meal.text != ""
	var bits: Array[String] = []
	if v.starving > 0.0:
		bits.append("STARVING - %d min left" % maxi(1, ceili((1.0 - v.starving) * Vitals.STARVE_SECONDS / 60.0)))
	elif not v.well_fed():
		bits.append("HUNGRY")
	if v.food_count() > 0:
		bits.append("%d in pack" % v.food_count())
	if v.sips > 0:
		bits.append("%d drinks" % v.sips)
	_pack.text = "  ·  ".join(bits)
	var hot := v.heat >= v.cold
	var much := v.heat if hot else v.cold
	_temp_row.visible = much > 0.02
	_temp.value = much
	_temp.modulate = Color(1.0, 0.45, 0.2) if hot else Color(0.45, 0.75, 1.0)
	_temp_name.text = "OVERHEATED - RESTING" if v.resting else ("HEAT" if hot else "COLD")
