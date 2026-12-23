class_name RaceHud
extends CanvasLayer

## The race on the screen: the count down, then the clock, the lap, and how
## far up or down on your best lap you were at the last checkpoint.

const GO_FOR := 1.2             ## seconds GO stays up

var _panel: PanelContainer
var _title: Label
var _clock: Label
var _line: Label
var _big: Label
var _last_count: int = -1

func _ready() -> void:
	layer = 2
	var root := Control.new()
	root.theme = UITheme.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_panel = UIKit.panel()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.offset_top = 96.0
	root.add_child(_panel)
	var rows := UIKit.vbox(0)
	_panel.add_child(rows)
	_title = UIKit.label("", "", 15, UITheme.MUTED)
	_clock = UIKit.label("", "", 38)
	_line = UIKit.label("", "", 17)
	for l: Label in [_title, _clock, _line]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rows.add_child(l)
	_big = UIKit.label("", "", 110, UITheme.ACCENT)
	_big.add_theme_constant_override("outline_size", 14)
	_big.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_big.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_big.offset_top = 200.0
	root.add_child(_big)
	_panel.visible = false
	_big.visible = false

func show_for(tracks: Array[RaceTrack], truck: Hauler) -> void:
	var on: RaceTrack = null
	var r: Dictionary = {}
	var counting: RaceTrack = null
	if truck != null:
		for t in tracks:
			var mine := t.racer_of(truck)
			if not mine.is_empty():
				on = t
				r = mine
			elif t.count_left >= 0.0 and t.on_grid.has(truck):
				counting = t
	_panel.visible = on != null
	var big := ""
	if counting != null:
		big = str(maxi(1, ceili(counting.count_left)))
	elif on != null and on.now - float(r.t0) < GO_FOR:
		big = "GO"
	if big != _big.text:
		_big.text = big
		if big != "":
			Sfx.play(&"click", null, 0.0, 1.5 if big == "GO" else 1.0)
	_big.visible = big != ""
	if on == null:
		return
	_title.text = "%s   %s" % [on.place_name.to_upper(), RaceTrack.bracket_text(r.key)]
	_clock.text = RaceBook.clock(on.now - float(r.t0))
	var line := "checkpoint %d of %d" % [int(r.gate), on.gates.size()]
	if int(r.laps) > 1:
		line = "lap %d of %d   %s" % [r.lap, r.laps, line]
	var place := standing(on, r)
	if place != "":
		line = place + "   " + line
	var gap := split_gap(on.my_ghost, r.splits)
	_line.add_theme_color_override("font_color", UITheme.INK)
	if is_finite(gap):
		line += "   %+.2f" % gap
		_line.add_theme_color_override("font_color", UITheme.GOOD if gap <= 0.0 else UITheme.BAD)
	_line.text = line

## Behind (over 0) or ahead of the best lap at the last checkpoint passed.
static func split_gap(ghost: Dictionary, splits: Array) -> float:
	var best: Array = ghost.get("s", [])
	var n := splits.size()
	return float(splits[n - 1]) - float(best[n - 1]) if n > 0 and best.size() >= n else INF

## Which place of those out on the track together, "" when alone.
static func standing(on: RaceTrack, r: Dictionary) -> String:
	if on.racers.size() < 2:
		return ""
	var ahead := 1
	for o in on.racers:
		if o != r and int(o.lap) * 1000 + int(o.gate) > int(r.lap) * 1000 + int(r.gate):
			ahead += 1
	return "%d of %d" % [ahead, on.racers.size()]
