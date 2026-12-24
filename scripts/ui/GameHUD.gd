class_name GameHUD
extends CanvasLayer

## Everything drawn over play.
##
##   top left      money, the day, the carry rack
##   top middle    compass with the places worth going
##   top right     orders, and the getting-started checklist
##   middle        crosshair, and what [E] would do here
##   bottom left   what just happened
##   bottom right  the keys that matter right now
##   bottom middle the build bar in build mode, the gauges when driving
##
## And the journal window over the top of it on Tab / M / U / F1.

const TOAST_SECONDS := 6.0
const TOAST_MAX := 6

var player: Player
var plot: Plot
var manager: LooseItemManager
var world: Node
var minimap: Minimap
var _status_card: Control
var build_system: BuildSystem
var quests: QuestLog
var tutorial: Tutorial

var _root: Control
var _money: Label
var _money_shown: float = 0.0
var _money_pop: Control
var _day: Label
var _day_left: Label
var _day_bar: ProgressBar
var _rack: Label
var _rack_bar: ProgressBar
var _tools: Label
var _compass: Compass
var _orders_box: VBoxContainer
var _orders_card: PanelContainer
var _tutorial_card: PanelContainer
var _tutorial_title: Label
var _tutorial_hint: VBoxContainer
var _tutorial_count: Label
var _crosshair: Crosshair
var _prompt_card: PanelContainer
var _prompt_rows: VBoxContainer
var _prompt_text: String = "<unset>"
var _toasts: VBoxContainer
var _hints_card: PanelContainer
var _hints_box: VBoxContainer
var _hints_state: String = ""
var _build_panel: VBoxContainer
var _build_slots: HBoxContainer
var _build_name: Label
var _build_blurb: Label
var _build_error: Label
var _build_sig: String = ""
var _drive_panel: PanelContainer
var _speed: Label
var _tacho: Tachometer
var _cargo: Label
var _cargo_bar: ProgressBar
var _drive_state: Label
var _debug: Label
var _saved: Label
var _banner: Label
var journal: Journal
## Finished jobs as last seen, to notice one more; -1 until the game is read in.
var _jobs_done: int = -1
var inventory: InventoryPanel
var machine_config: MachineConfigPanel
var order_panel: OrderPanel
var sign_panel: SignPanel
var pad_panel: PadPanel
var filter_panel: FilterPanel
var build_menu: BuildMenu
var _build_menu_holder: CenterContainer
## The crane / winch / loader controls, over the gauges while driving.
var _rig_card: PanelContainer
var _rig_rows: VBoxContainer
var _rig_text: String = "<unset>"
var _hotbar: HBoxContainer
var _hotbar_sig: String = ""
var _hotbar_name: Label

var _refresh: float = 0.0
var _orders_sig: String = ""
var _events_card: PanelContainer
var _events_box: VBoxContainer
var _events_sig: String = ""
## Sales and money moves arrive an item at a time - a yard of fifty logs is
## fifty signals in one frame - so they are summed and shown once per frame.
var _sold_count: int = 0
var _sold_value: int = 0
var _sold_name: String = ""
var _money_delta: int = 0
var show_debug: bool = false

func setup(p_player: Player, p_plot: Plot, p_manager: LooseItemManager, p_world: Node) -> void:
	player = p_player
	plot = p_plot
	manager = p_manager
	world = p_world
	build_system = p_world.get("build_system") as BuildSystem
	quests = p_world.get("quests") as QuestLog
	player.interacted.connect(func(msg: String): if msg != "": log_message(msg))
	PlayerState.inventory_changed.connect(func(): _hotbar_sig = "")
	Economy.item_sold.connect(_on_item_sold)
	Economy.day_changed.connect(func(day: int):
		# Not while a save is being read in: that is not a new day.
		if day > 1 and bool(world.get("playing")):
			if Economy.day_of_week() == 1:
				show_banner("Week %d" % (Economy.week() + 1), "The market has moved - check prices with [P]")
			else:
				show_banner("Day %d" % day, "%d day%s until the market moves" % [
					Economy.WEEK - Economy.day_of_week() + 1, "" if Economy.WEEK - Economy.day_of_week() == 0 else "s"]))
	Economy.money_changed.connect(_on_money_changed)
	PlayerState.upgraded.connect(func(track: StringName, _level: int):
		toast("Upgraded: %s" % PlayerState.label(track), UITheme.ACCENT))
	PlayerState.unlocked.connect(func(id: StringName):
		# Store-bought copies say what they are when the box is opened.
		if GameData.sold_copy(id, 1):
			return
		var def := GameData.building(id)
		toast("Unlocked %s - find it in the build menu [B, then E]" % (def.display_name if def else String(id)), UITheme.ACCENT))
	if quests != null:
		quests.completed.connect(func(quest: Dictionary, reward: int):
			show_banner("Order filled", "%s  +%s" % [quest.title, UIKit.money(reward)]))
	if build_system != null:
		build_system.selection_changed.connect(func(_d): _build_sig = "")
	_money_shown = Economy.money

func bind_tutorial(t: Tutorial) -> void:
	tutorial = t
	if journal != null:
		journal.tutorial = t
	t.advanced.connect(_on_tutorial_advanced)
	_update_tutorial()

func _init() -> void:
	layer = 10

func _ready() -> void:
	_root = UIKit.fill(Control.new())
	_root.theme = UITheme.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_status()
	_build_compass()
	_build_orders()
	_build_center()
	_build_toasts()
	_build_hints()
	_build_build_bar()
	_build_drive()
	_build_misc()
	_build_hotbar()
	journal = Journal.new()
	_root.add_child(journal)
	journal.quests = quests
	journal.plot = plot
	journal.world = world
	journal.visibility_changed.connect(_on_journal_visibility)
	_ignore_mouse(_root)
	journal.mouse_filter = Control.MOUSE_FILTER_STOP
	inventory = InventoryPanel.new()
	_root.add_child(inventory)
	inventory.mouse_filter = Control.MOUSE_FILTER_STOP
	machine_config = MachineConfigPanel.new()
	machine_config.player = player
	_root.add_child(machine_config)
	machine_config.mouse_filter = Control.MOUSE_FILTER_STOP
	player.machine_config_requested.connect(func(m: InlineMachine): machine_config.open(m))
	pad_panel = PadPanel.new()
	pad_panel.player = player
	_root.add_child(pad_panel)
	pad_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	player.pad_config_requested.connect(func(p: VehiclePad): pad_panel.open(p))
	filter_panel = FilterPanel.new()
	filter_panel.player = player
	_root.add_child(filter_panel)
	filter_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	player.filter_config_requested.connect(func(f: Filter): filter_panel.open(f))
	sign_panel = SignPanel.new()
	sign_panel.player = player
	_root.add_child(sign_panel)
	sign_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	player.sign_edit_requested.connect(func(s: Schematic): sign_panel.open(s))
	order_panel = OrderPanel.new()
	order_panel.player = player
	_root.add_child(order_panel)
	order_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	player.order_requested.connect(func(c: Node): order_panel.open(c as TradeCounter))
	_build_menu_holder = CenterContainer.new()
	UIKit.fill(_build_menu_holder)
	_build_menu_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_build_menu_holder)
	build_menu = BuildMenu.new()
	build_menu.build_system = build_system
	_build_menu_holder.add_child(build_menu)
	build_menu.chosen.connect(func(def: BuildingDef):
		build_system.choose(def)
		close_build_menu())
	build_menu.closed.connect(close_build_menu)
	if build_system != null:
		build_system.menu_toggled.connect(func(open: bool):
			if open:
				build_menu.open()
				player.set_ui_blocking(true)
			else:
				build_menu.visible = false
				player.set_ui_blocking(journal.visible)
			_build_sig = "")
	Settings.changed.connect(func(_k): _apply_settings())
	# Rebound keys: every keycap on screen is drawn again.
	Settings.controls_changed.connect(func():
		_hints_state = ""
		_prompt_text = "<unset>"
		_rig_text = "<unset>"
		_build_sig = "")
	_apply_settings()

## Nothing on the HUD should eat a click meant for the world.
func _ignore_mouse(node: Node) -> void:
	for child in node.get_children():
		if child is Control and child != journal:
			(child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			_ignore_mouse(child)

## Pins a box to a corner or edge a margin in from it, growing away from the
## edge as its contents grow.
func _pin(c: Control, preset: int, margin: int = 18) -> void:
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, margin)
	match preset:
		Control.PRESET_BOTTOM_RIGHT:
			c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
		Control.PRESET_CENTER_BOTTOM:
			c.grow_horizontal = Control.GROW_DIRECTION_BOTH
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN

# --- Construction ----------------------------------------------------------

func _build_status() -> void:
	var card := UIKit.panel("Card")
	card.custom_minimum_size.x = 290
	_root.add_child(card)
	card.position = Vector2(18, 16)
	_status_card = card
	# The minimap sits under the status card, kept there as the card grows.
	minimap = Minimap.new()
	minimap.world = world
	_root.add_child(minimap)
	minimap.position = Vector2(18, 150)
	card.resized.connect(func() -> void:
		minimap.position = Vector2(18, card.position.y + card.size.y + 10))
	var col := UIKit.vbox(4)
	card.add_child(col)

	var money_row := UIKit.hbox(10)
	_money = UIKit.label(UIKit.money(Economy.money), "Money")
	money_row.add_child(_money)
	_money_pop = Control.new()
	_money_pop.custom_minimum_size = Vector2(80, 10)
	money_row.add_child(_money_pop)
	col.add_child(money_row)

	var day_row := UIKit.hbox(8)
	_day = UIKit.label("DAY 1", "Subheader", 14)
	day_row.add_child(_day)
	day_row.add_child(UIKit.spacer())
	_day_left = UIKit.label("", "Small")
	day_row.add_child(_day_left)
	col.add_child(day_row)
	_day_bar = UIKit.bar(0.0, UITheme.ACCENT, 5)
	col.add_child(_day_bar)

	col.add_child(UIKit.spacer(false, 6))
	var rack_row := UIKit.hbox(8)
	rack_row.add_child(UIKit.label("RACK", "Subheader", 14))
	rack_row.add_child(UIKit.spacer())
	_rack = UIKit.label("", "Small")
	rack_row.add_child(_rack)
	col.add_child(rack_row)
	_rack_bar = UIKit.bar(0.0, UITheme.INFO, 5)
	col.add_child(_rack_bar)
	_tools = UIKit.label("", "Small")
	col.add_child(_tools)
	col.add_child(VitalsRow.new(player))

func _build_compass() -> void:
	_compass = Compass.new()
	_root.add_child(_compass)
	_compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_compass.offset_left = -310
	_compass.offset_right = 310
	_compass.offset_top = 14
	_compass.offset_bottom = 64
	if player != null:
		_compass.camera = player.camera
	if world != null and world.has_method("compass_markers"):
		_compass.markers = world.call("compass_markers")

func _build_orders() -> void:
	var right := UIKit.vbox(10)
	right.custom_minimum_size.x = 330
	_root.add_child(right)
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -348
	right.offset_right = -18
	right.offset_top = 16

	_orders_card = UIKit.panel("Card")
	var col := UIKit.vbox(8)
	_orders_card.add_child(col)
	var head := UIKit.hbox(6)
	var title := UIKit.label("ORDERS", "Subheader", 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(UIKit.keycap("Tab", 11))
	col.add_child(head)
	_orders_box = UIKit.vbox(9)
	col.add_child(_orders_box)
	right.add_child(_orders_card)

	_events_card = UIKit.panel("Card")
	var ecol := UIKit.vbox(8)
	_events_card.add_child(ecol)
	ecol.add_child(UIKit.label("GOING ON NOW", "Subheader", 14))
	_events_box = UIKit.vbox(9)
	ecol.add_child(_events_box)
	_events_card.visible = false
	right.add_child(_events_card)

	_tutorial_card = UIKit.panel("Card")
	var tcol := UIKit.vbox(6)
	_tutorial_card.add_child(tcol)
	var thead := UIKit.hbox(6)
	var ttitle := UIKit.label("GETTING STARTED", "Subheader", 14)
	ttitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thead.add_child(ttitle)
	_tutorial_count = UIKit.label("", "Small")
	thead.add_child(_tutorial_count)
	tcol.add_child(thead)
	_tutorial_title = UIKit.label("", "", 19)
	_tutorial_title.add_theme_font_override("font", UITheme.font(600))
	tcol.add_child(_tutorial_title)
	_tutorial_hint = UIKit.vbox(3)
	tcol.add_child(_tutorial_hint)
	_tutorial_card.visible = false
	right.add_child(_tutorial_card)

func _build_center() -> void:
	_crosshair = Crosshair.new()
	_root.add_child(_crosshair)
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -16
	_crosshair.offset_top = -16
	_crosshair.offset_right = 16
	_crosshair.offset_bottom = 16

	var holder := CenterContainer.new()
	_root.add_child(holder)
	holder.set_anchors_preset(Control.PRESET_CENTER)
	holder.offset_left = -500
	holder.offset_right = 500
	holder.offset_top = 46
	holder.offset_bottom = 150
	holder.use_top_left = false
	_prompt_card = UIKit.panel("Pill")
	_prompt_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_prompt_rows = UIKit.vbox(4)
	_prompt_card.add_child(_prompt_rows)
	_prompt_card.visible = false
	var top := VBoxContainer.new()
	top.add_child(_prompt_card)
	holder.add_child(top)

func _build_toasts() -> void:
	_toasts = UIKit.vbox(6)
	_toasts.alignment = BoxContainer.ALIGNMENT_END
	_root.add_child(_toasts)
	_toasts.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_toasts.offset_left = 18
	_toasts.offset_right = 560
	_toasts.offset_top = -330
	_toasts.offset_bottom = -18

func _build_hints() -> void:
	_hints_card = UIKit.panel("Card")
	_root.add_child(_hints_card)
	_hints_box = UIKit.vbox(6)
	_hints_card.add_child(_hints_box)
	_pin(_hints_card, Control.PRESET_BOTTOM_RIGHT)

func _build_build_bar() -> void:
	_build_panel = UIKit.vbox(8)
	_root.add_child(_build_panel)
	_build_panel.alignment = BoxContainer.ALIGNMENT_END

	var info := UIKit.panel("Card")
	info.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var icol := UIKit.vbox(2)
	info.add_child(icol)
	var head := UIKit.hbox(10)
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(UIKit.label("BUILD MODE", "Subheader", 14))
	_build_name = UIKit.label("", "", 20)
	_build_name.add_theme_font_override("font", UITheme.font(600))
	head.add_child(_build_name)
	icol.add_child(head)
	_build_blurb = UIKit.label("", "Muted", 15)
	_build_blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icol.add_child(_build_blurb)
	_build_error = UIKit.label("", "", 15, UITheme.BAD)
	_build_error.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icol.add_child(_build_error)
	_build_panel.add_child(info)

	_build_slots = UIKit.hbox(8)
	_build_slots.alignment = BoxContainer.ALIGNMENT_CENTER
	_build_panel.add_child(_build_slots)
	_pin(_build_panel, Control.PRESET_CENTER_BOTTOM)
	_build_panel.visible = false

func _build_drive() -> void:
	var col := UIKit.vbox(8)
	col.alignment = BoxContainer.ALIGNMENT_END
	_root.add_child(col)
	# The rig's controls sit over the gauges, out of the way of the view, and
	# can be hidden (Settings > Interface, or the hints key).
	_rig_card = UIKit.panel("Card")
	_rig_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_rig_rows = UIKit.vbox(3)
	_rig_card.add_child(_rig_rows)
	_rig_card.visible = false
	col.add_child(_rig_card)
	_drive_panel = UIKit.panel("Card")
	_drive_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_drive_panel)
	var row := UIKit.hbox(22)
	_drive_panel.add_child(row)
	var speed_col := UIKit.vbox(0)
	_speed = UIKit.label("0", "Money", 46)
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speed.custom_minimum_size.x = 90
	speed_col.add_child(_speed)
	var unit := UIKit.label("KM/H", "Subheader", 12)
	unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_col.add_child(unit)
	row.add_child(speed_col)
	_tacho = Tachometer.new()
	_tacho.visible = false
	row.add_child(_tacho)
	var cargo_col := UIKit.vbox(5)
	cargo_col.custom_minimum_size.x = 220
	cargo_col.alignment = BoxContainer.ALIGNMENT_CENTER
	var ch := UIKit.hbox(6)
	ch.add_child(UIKit.label("CARGO", "Subheader", 14))
	ch.add_child(UIKit.spacer())
	_cargo = UIKit.label("", "Small")
	ch.add_child(_cargo)
	cargo_col.add_child(ch)
	_cargo_bar = UIKit.bar(0.0, UITheme.ACCENT, 7)
	cargo_col.add_child(_cargo_bar)
	_drive_state = UIKit.label("", "Small")
	cargo_col.add_child(_drive_state)
	row.add_child(cargo_col)
	_pin(col, Control.PRESET_CENTER_BOTTOM)
	_drive_panel.visible = false

func _build_misc() -> void:
	_debug = UIKit.label("", "Small", 13)
	_root.add_child(_debug)
	_debug.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_debug.offset_left = -300
	_debug.offset_right = 300
	_debug.offset_top = 70
	_debug.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_debug.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_debug.add_theme_constant_override("outline_size", 4)

	_saved = UIKit.label("Saved", "Subheader", 13)
	_root.add_child(_saved)
	_saved.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_saved.offset_left = -100
	_saved.offset_right = 100
	_saved.offset_top = 92
	_saved.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_saved.modulate.a = 0.0

	_banner = Label.new()
	_banner.theme_type_variation = "Header"
	_banner.add_theme_font_size_override("font_size", 46)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_banner)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -500
	_banner.offset_right = 500
	_banner.offset_top = 150
	_banner.modulate.a = 0.0

func _apply_settings() -> void:
	_compass.visible = Settings.flag(&"show_compass")
	_hints_card.visible = Settings.flag(&"show_hints")
	minimap.visible = Settings.flag(&"minimap")
	_update_tutorial()

# --- Messages --------------------------------------------------------------

## Kept for the callers that just want a line on screen.
func log_message(text: String) -> void:
	var color := UITheme.INK
	var lower := text.to_lower()
	if lower.contains("too ") or lower.contains("can't") or lower.contains("cannot") \
			or lower.contains("not ") or lower.contains("no ") or lower.contains("failed"):
		color = UITheme.BAD
	elif lower.begins_with("sold") or lower.contains("paid") or lower.contains("bought"):
		color = UITheme.GOOD
	toast(text, color)

func toast(text: String, color: Color = UITheme.INK) -> void:
	if _toasts == null:
		return
	# The same line twice in a row counts up rather than stacking.
	var last := _toasts.get_child(_toasts.get_child_count() - 1) if _toasts.get_child_count() > 0 else null
	if last != null and last.get_meta("text", "") == text and not last.is_queued_for_deletion():
		var n: int = int(last.get_meta("count", 1)) + 1
		last.set_meta("count", n)
		(last.get_meta("label") as Label).text = "%s  x%d" % [text, n]
		_restart_fade(last)
		return
	var card := UIKit.panel("Toast")
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var row := UIKit.hbox(10)
	var stripe := ColorRect.new()
	stripe.color = color
	stripe.custom_minimum_size = Vector2(3, 0)
	row.add_child(stripe)
	var l := UIKit.label(text, "", 15)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 0
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	card.add_child(row)
	card.set_meta("text", text)
	card.set_meta("label", l)
	card.custom_minimum_size.x = minf(520.0, 40.0 + l.get_theme_font("font").get_string_size(
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
	_toasts.add_child(card)
	_ignore_mouse(card)
	while _toasts.get_child_count() > TOAST_MAX:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	_restart_fade(card)

func _restart_fade(card: Control) -> void:
	if card.has_meta("tween"):
		(card.get_meta("tween") as Tween).kill()
	card.modulate.a = 1.0
	var tween := card.create_tween()
	tween.tween_interval(TOAST_SECONDS)
	tween.tween_property(card, "modulate:a", 0.0, 0.8)
	tween.tween_callback(card.queue_free)
	card.set_meta("tween", tween)

## A big line across the upper middle: a new day, an order filled.
func show_banner(title: String, subtitle: String = "") -> void:
	_banner.text = title if subtitle == "" else "%s\n%s" % [title, subtitle.replace("[P]", "(P)")]
	var tween := _banner.create_tween()
	_banner.modulate.a = 0.0
	tween.tween_property(_banner, "modulate:a", 1.0, 0.25)
	tween.tween_interval(2.4)
	tween.tween_property(_banner, "modulate:a", 0.0, 0.6)

func flash_saved() -> void:
	var tween := _saved.create_tween()
	_saved.modulate.a = 1.0
	tween.tween_interval(1.2)
	tween.tween_property(_saved, "modulate:a", 0.0, 0.6)

func _on_item_sold(id: StringName, value: int) -> void:
	var name := GameData.item_name(id)
	_sold_name = name if _sold_count == 0 or _sold_name == name else ""
	_sold_count += 1
	_sold_value += value

func _on_money_changed(amount: int, delta: int) -> void:
	if delta == 0:
		_money_shown = amount
		_money.text = UIKit.money(amount)
		return
	_money_delta += delta

func _flush_events() -> void:
	if _sold_count > 0:
		var what := _sold_name if _sold_name != "" else "items"
		if _sold_count == 1:
			toast("Sold %s for %s" % [what, UIKit.money(_sold_value)], UITheme.GOOD)
		else:
			toast("Sold %d %s for %s" % [_sold_count, what, UIKit.money(_sold_value)], UITheme.GOOD)
		_sold_count = 0
		_sold_value = 0
	if _money_delta != 0:
		_pop_money(_money_delta)
		_money_delta = 0

func _pop_money(delta: int) -> void:
	var pop := UIKit.label(("+" if delta > 0 else "") + UIKit.money(delta), "", 20,
		UITheme.GOOD if delta > 0 else UITheme.BAD)
	pop.add_theme_font_override("font", UITheme.display_font())
	pop.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	pop.add_theme_constant_override("outline_size", 5)
	pop.position = Vector2(0, 10)
	_money_pop.add_child(pop)
	var tween := pop.create_tween().set_parallel()
	tween.tween_property(pop, "position:y", -14.0, 1.4).set_ease(Tween.EASE_OUT)
	tween.tween_property(pop, "modulate:a", 0.0, 1.4).set_delay(0.5)
	tween.chain().tween_callback(pop.queue_free)

func _on_tutorial_advanced() -> void:
	var i := tutorial.current_index()
	if i < 0:
		show_banner("You're up and running", "Everything else is in the journal [Tab]".replace("[Tab]", "(Tab)"))
	else:
		var last: Dictionary = tutorial.steps[i - 1] if i > 0 else {}
		if not last.is_empty():
			toast("Done: %s" % last.title, UITheme.GOOD)
	_update_tutorial()

func _update_tutorial() -> void:
	if _tutorial_card == null:
		return
	if tutorial == null or tutorial.finished() or not Settings.flag(&"show_tutorial"):
		_tutorial_card.visible = false
		return
	var step := tutorial.current()
	_tutorial_card.visible = true
	_tutorial_count.text = "%d / %d" % [tutorial.done_count() + 1, tutorial.steps.size()]
	_tutorial_title.text = step.title
	for child in _tutorial_hint.get_children():
		child.queue_free()
	_tutorial_hint.add_child(_wrapped_key_text(step.hint, 294))

## Keycaps inline in a paragraph: an HFlowContainer of words and caps, so a long
## hint wraps where a label would.
static func _wrapped_key_text(text: String, width: float, size: int = 15) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.custom_minimum_size.x = width
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 3)
	for part in UIKit.parse_keys(text):
		if part[0] == "key":
			flow.add_child(UIKit.keycap(part[1], 11))
		else:
			for word in String(part[1]).split(" ", false):
				flow.add_child(UIKit.label(word, "Muted", size))
	return flow

# --- Journal ---------------------------------------------------------------

func journal_open() -> bool:
	return (journal != null and journal.visible) or (inventory != null and inventory.visible) \
		or (build_menu != null and build_menu.visible)

func close_build_menu() -> void:
	if build_system != null:
		build_system.set_menu(false)
	if build_menu != null:
		build_menu.visible = false

func open_journal(tab: String) -> void:
	var i := journal.tab_index(tab)
	if journal.visible and journal.current_tab() == tab:
		journal.visible = false
		return
	journal.show_tab(i)
	journal.visible = true

func _on_journal_visibility() -> void:
	if player != null:
		player.set_ui_blocking(journal.visible)

func _unhandled_input(event: InputEvent) -> void:
	var press := (event is InputEventKey or event is InputEventMouseButton) \
		and event.is_pressed() and not event.is_echo()
	if not press:
		return
	var key := event as InputEventKey
	var escape := key != null and key.keycode == KEY_ESCAPE
	if build_menu != null and build_menu.visible and Controls.pressed(event, &"build_menu"):
		close_build_menu()
	elif Controls.pressed(event, &"journal"):
		open_journal("Orders")
	elif Controls.pressed(event, &"map"):
		open_journal("Map")
	elif Controls.pressed(event, &"market"):
		open_journal("Market")
	elif Controls.pressed(event, &"upgrades"):
		open_journal("Upgrades")
	elif Controls.pressed(event, &"help"):
		open_journal("Controls")
	elif Controls.pressed(event, &"inventory"):
		if journal.visible:
			journal.visible = false
		inventory.player = player
		inventory.toggle()
	elif Controls.pressed(event, &"map_zoom_in") or Controls.pressed(event, &"map_zoom_out"):
		var step := -1 if Controls.pressed(event, &"map_zoom_in") else 1
		Settings.set_value(&"minimap_zoom", clampi(int(Settings.value(&"minimap_zoom")) + step, 0, Minimap.SPANS.size() - 1))
	elif Controls.pressed(event, &"toggle_hints"):
		var on := not Settings.flag(&"show_hints")
		Settings.set_value(&"show_hints", on)
		Settings.set_value(&"show_rig_banner", on)
	elif Controls.pressed(event, &"debug"):
		show_debug = not show_debug
	elif escape or Controls.pressed(event, &"pause"):
		if build_menu != null and build_menu.visible:
			close_build_menu()
		elif inventory.visible:
			inventory.visible = false
		elif journal.visible:
			journal.visible = false
		elif build_system != null and build_system.editing():
			build_system.deselect()
		elif build_system != null and build_system.active:
			build_system.set_active(false)
		elif world != null and world.has_method("pause_game"):
			world.call("pause_game")
	else:
		return
	get_viewport().set_input_as_handled()

# --- Per frame -------------------------------------------------------------

func _process(delta: float) -> void:
	if player == null:
		return
	_flush_events()
	# Money counts up to its value rather than jumping.
	var target := float(Economy.money)
	if Economy.unlimited():
		if _money.text != "∞":
			_money.text = "∞"
			_money.tooltip_text = "Unlimited money is on (Settings > Game > Debug)"
	elif _money_shown != target or _money.text == "∞":
		_money_shown = lerpf(_money_shown, target, clampf(delta * 8.0, 0.0, 1.0))
		if absf(_money_shown - target) < 1.0:
			_money_shown = target
		_money.text = UIKit.money(int(round(_money_shown)))

	var building := build_system != null and build_system.active
	var driving := player.driving()
	_crosshair.hot = player.last_prompt != "" and not building and not driving
	_crosshair.visible = not driving or player.steering_load()
	_set_prompt(_current_prompt(building, driving))
	_set_rig_text(_rig_prompt(driving) if Settings.flag(&"show_rig_banner") else "")

	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.1
	_update_status()
	_update_orders()
	_update_events()
	_update_hints(building, driving)
	_build_panel.visible = building
	# The build bar takes the bottom of the screen; the messages step up over it.
	var lift := 60.0 if building else 0.0
	_toasts.offset_bottom = -18.0 - lift
	_toasts.offset_top = -330.0 - lift
	if building:
		_update_build_bar()
	_drive_panel.visible = driving and not building
	_hotbar.visible = not building and not driving
	if _hotbar.visible:
		_update_hotbar()
	if driving:
		_update_drive()
	_update_debug()

func _set_prompt(text: String) -> void:
	if text == _prompt_text:
		return
	_prompt_text = text
	_prompt_card.visible = text != ""
	if text != "":
		UIKit.fill_key_text(_prompt_rows, text, 17)
		_ignore_mouse(_prompt_rows)

## Build mode says what it needs to on the build bar. In the truck the rig's
## controls go over the gauges instead (see _rig_prompt).
func _current_prompt(building: bool, driving: bool) -> String:
	if building or driving:
		return ""
	return player.last_prompt

## The crane, winch or loader's controls while they are in use.
func _rig_prompt(driving: bool) -> String:
	if not driving:
		return ""
	if player.loader() != null:
		return player.loader().status_line()
	var r := player.rig()
	if r != null and (r.operating or r.anchored or r.outriggers_down):
		return r.status_line()
	return ""

func _set_rig_text(text: String) -> void:
	if text == _rig_text:
		return
	_rig_text = text
	_rig_card.visible = text != ""
	if text != "":
		UIKit.fill_key_text(_rig_rows, text, 14)
		_ignore_mouse(_rig_rows)

## "07:30" from an hour of the day.
static func _clock_text(hour: float) -> String:
	var h := int(hour)
	var m := int((hour - float(h)) * 60.0)
	return "%02d:%02d" % [h, m]

func _update_status() -> void:
	_day.text = "DAY %d  ·  %s" % [Economy.day, _clock_text(Economy.hour())]
	var days_left := Economy.WEEK - Economy.day_of_week()
	_day_left.text = ("prices change tonight" if days_left == 0 else "prices change in %d day%s" % [
		days_left, "" if days_left == 1 else "s"])
	_day_bar.value = Economy.day_progress()
	var cap := maxf(0.001, player.capacity_m3())
	var used := player.carried_volume()
	_rack.text = "%.2f / %.2f m³   ·   %d piece%s" % [used, cap, player.carried_count(),
		"" if player.carried_count() == 1 else "s"]
	_rack_bar.value = used / cap
	UIKit.tint_bar(_rack_bar, UITheme.BAD if used / cap > 0.95 else UITheme.INFO)
	_tools.text = "%s   ·   %s" % [PlayerState.label(&"carry"), PlayerState.label(&"boots")]

## What is going on out in the world: its name, how long it has left, and how
## far along it is where there is something to do.
func _update_events() -> void:
	var events: WorldEvents = world.get("events") if world != null else null
	var sig := events.signature() if events != null else ""
	if sig == _events_sig:
		return
	_events_sig = sig
	for child in _events_box.get_children():
		child.queue_free()
	_events_card.visible = events != null and not events.active.is_empty()
	if not _events_card.visible:
		return
	for e in events.active:
		var scene: EventScene = events.scenes.get(int(e.n), null)
		if scene == null:
			continue
		var col := UIKit.vbox(3)
		var top := UIKit.hbox(6)
		var t := UIKit.label(scene.title(), "", 16, events.color_of(e))
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		top.add_child(t)
		top.add_child(UIKit.label(UIKit.clock(float(e.get("soon", e.left))), "Small"))
		col.add_child(top)
		if scene.share() >= 0.0:
			col.add_child(UIKit.bar(scene.share(), events.color_of(e), 5))
		_events_box.add_child(col)
	_ignore_mouse(_events_box)

func _update_orders() -> void:
	if quests == null:
		_orders_card.visible = false
		return
	if JobBook.finished > _jobs_done and _jobs_done >= 0:
		show_banner("Job done", "You are %s: %d reputation" % [JobBook.rank_name().to_lower(), JobBook.rep])
	_jobs_done = JobBook.finished
	var sig := "j%d;" % JobBook.version
	var mine := quests.of(player.known_as()) if player != null else quests.active
	for q in mine:
		sig += "%s:%.3f;" % [q.id, float(q.delivered)]
	if sig == _orders_sig:
		return
	_orders_sig = sig
	for child in _orders_box.get_children():
		child.queue_free()
	_orders_card.visible = not mine.is_empty() or not JobBook.taken.is_empty()
	for j: Dictionary in JobBook.taken:
		var row := UIKit.vbox(3)
		var line := UIKit.hbox(6)
		var called := UIKit.label(String(j.title), "", 16, Color(1.0, 0.70, 0.42))
		called.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		called.clip_text = true
		line.add_child(called)
		line.add_child(UIKit.label("+" + UIKit.money(int(j.pay)), "", 16, UITheme.GOOD))
		row.add_child(line)
		row.add_child(UIKit.bar(JobBook.share(j), Color(1.0, 0.55, 0.25), 5))
		row.add_child(UIKit.label(JobBook.progress(j), "Small"))
		_orders_box.add_child(row)
	for q in mine:
		var col := UIKit.vbox(3)
		var top := UIKit.hbox(6)
		var t := UIKit.label(String(q.title), "", 16)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.clip_text = true
		top.add_child(t)
		top.add_child(UIKit.label("+%d%%" % int(round(float(q.bonus) * 100.0)), "", 16, UITheme.GOOD))
		col.add_child(top)
		var need := maxf(0.001, float(q.volume))
		col.add_child(UIKit.bar(float(q.delivered) / need, UITheme.ACCENT, 5))
		var want: String = QuestLog.wanted_label(q)
		col.add_child(UIKit.label("%.2f / %.2f m³  %s" % [float(q.delivered), need, want], "Small"))
		_orders_box.add_child(col)
	_ignore_mouse(_orders_box)

func _hint_state(building: bool, driving: bool) -> String:
	if building:
		return "build"
	if driving:
		if player.loader() != null:
			return "loader"
		if player.steering_load():
			return "crane"
		var truck := player.vehicle as Hauler
		return "drive_manual" if truck != null and truck.manual_gearbox() else "drive"
	if player.dragged != null:
		return "dragging"
	if player.carried_count() > 0:
		return "carrying"
	return "foot"

func _update_hints(building: bool, driving: bool) -> void:
	var state := _hint_state(building, driving)
	if state == _hints_state:
		return
	_hints_state = state
	for child in _hints_box.get_children():
		child.queue_free()
	for row in KeyGuide.hints_for(state):
		_hints_box.add_child(UIKit.binding_row(row[0], row[1], 14, false))
	var foot := UIKit.hbox(5)
	foot.add_child(UIKit.keycap("H", 10))
	foot.add_child(UIKit.label("hide", "Small", 12))
	foot.alignment = BoxContainer.ALIGNMENT_END
	_hints_box.add_child(foot)
	for row in _hints_box.get_children():
		for caps in row.get_children():
			if caps is HBoxContainer:
				caps.custom_minimum_size.x = 84
	_ignore_mouse(_hints_box)

# --- Hotbar ------------------------------------------------------------------

func _build_hotbar() -> void:
	var col := UIKit.vbox(4)
	_root.add_child(col)
	col.alignment = BoxContainer.ALIGNMENT_END
	_hotbar_name = UIKit.label("", "", 15)
	_hotbar_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hotbar_name.add_theme_font_override("font", UITheme.font(600))
	col.add_child(_hotbar_name)
	_hotbar = UIKit.hbox(6)
	_hotbar.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(_hotbar)
	_pin(col, Control.PRESET_CENTER_BOTTOM)
	# The label rides with the bar.
	_hotbar.visibility_changed.connect(func(): _hotbar_name.visible = _hotbar.visible)

func _update_hotbar() -> void:
	var sig := "%s|%d" % [",".join(PlayerState.hotbar), player.selected_slot]
	if sig == _hotbar_sig:
		return
	_hotbar_sig = sig
	for c in _hotbar.get_children():
		c.queue_free()
	for i in PlayerState.HOTBAR_SLOTS:
		var id := PlayerState.hotbar_tool(i)
		var held := player.selected_slot == i
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.box(
			Color(0.10, 0.13, 0.11, 0.92) if held else Color(UITheme.PANEL, 0.75), 9,
			Vector4(4, 3, 4, 3), UITheme.ACCENT if held else UITheme.EDGE, 2 if held else 1))
		card.custom_minimum_size = Vector2(58, 60)
		var box := Control.new()
		card.add_child(box)
		var icon := ToolIcon.new()
		icon.tool_id = id
		UIKit.fill(icon)
		box.add_child(icon)
		var num := UIKit.label(str(i + 1), "Small", 11, UITheme.ACCENT if held else UITheme.MUTED)
		num.position = Vector2(2, 0)
		box.add_child(num)
		_hotbar.add_child(card)
	var tool := player.selected_tool()
	_hotbar_name.text = GameData.tool_name(tool) if tool != &"" else "Empty hand - left mouse drags"
	_ignore_mouse(_hotbar)

func _update_build_bar() -> void:
	if build_system.editing():
		var rec := build_system.selected_record()
		_build_name.text = "Editing: %s" % (rec.def as BuildingDef).display_name
		_build_blurb.text = build_system.edit_hint()
		_build_error.text = build_system.edit_error
		_build_error.visible = build_system.edit_error != ""
		_build_slots.visible = false
		_build_sig = ""
		return
	# No bar of buildings: the build menu is where things are chosen.
	_build_slots.visible = false
	var def := build_system.current()
	_build_name.text = ("%s  ·  %s" % [def.display_name, PlayerState.build_note(def)]) if def != null else "Nothing in hand"
	_build_blurb.text = ("%s  ·  %s empties your hand" % [def.blurb, Controls.key(&"drop_one")]) if def != null \
		else "%s opens the build menu  ·  %s copies the building you aim at" % [
		Controls.key(&"build_menu"), Controls.key(&"pick_block")]
	var err := build_system.last_error
	_build_error.text = "" if err == "" or err == "no target" else err[0].to_upper() + err.substr(1)
	_build_error.visible = _build_error.text != ""

func _update_drive() -> void:
	var truck := player.vehicle as Hauler
	if truck == null:
		return
	_speed.text = str(int(round(truck.linear_velocity.length() * 3.6)))
	var cap := maxf(0.001, truck.cargo_capacity_m3)
	if truck.has_bed():
		# No limit: the bar just shows how full the bed looks.
		_cargo.text = "%s   ·   %.1f m³   ·   %d" % [truck.display_name, truck.cargo_volume(), truck.cargo_count()]
		_cargo_bar.value = minf(1.0, truck.cargo_volume() / cap)
	else:
		_cargo.text = "%s   ·   no load space" % truck.display_name
		_cargo_bar.value = 0.0
	_tacho.visible = truck.manual_gearbox()
	if _tacho.visible:
		_tacho.set_reading(truck.engine_rpm(), Hauler.REDLINE_RPM, str(truck.gear + 1))
	var bits: Array[String] = []
	if truck.upkeep.line() != "":
		bits.append(truck.upkeep.line())
	if truck.trail.line() != "":
		bits.append(truck.trail.line())
	if not truck.is_trailer and truck.gears.size() > 1:
		bits.append("gear %s" % truck.gear_label())
	if truck.input_brake:
		bits.append("braking")
	var rg := player.rig()
	if rg != null and rg.operating:
		bits.append("on outriggers" + (" - load on the hook" if rg.held != null else ""))
	if rg != null and rg.anchored:
		bits.append("winch %.0f kg" % rg.winch_load_kg())
	_drive_state.text = "   ·   ".join(bits) if not bits.is_empty() else "the load rides loose - mind the corners"

func _update_debug() -> void:
	var lines: Array[String] = []
	if Settings.flag(&"show_fps") or show_debug:
		lines.append("%d fps" % Engine.get_frames_per_second())
	_perf_measure(show_debug)
	if show_debug:
		var perf := _perf_sample()
		lines.append("frame %.1f ms   cpu %.1f ms (scripts %.1f, physics %.1f)   gpu %.1f ms" % [
			perf.frame_ms, perf.cpu_ms, perf.process_ms, perf.physics_ms, perf.gpu_ms])
		lines.append("draws %d   objects %d   triangles %dk   nodes %d" % [perf.draws, perf.objects, perf.prims / 1000, perf.nodes])
		_perf_log(perf)
		var p := player.global_position
		lines.append("pos %.0f, %.0f, %.0f   loose %d / %d   buildings %d" % [p.x, p.y, p.z,
			manager.active_count(), manager.per_plot_cap, plot.placed.size()])
		var terrain: Terrain = player.terrain
		if terrain != null:
			lines.append("biome %s   water %.1f m" % [
				Terrain.Biome.keys()[terrain.biome_at(p.x, p.z)].to_lower(), player.water_depth()])
	_debug.text = "\n".join(lines)
	_debug.visible = not lines.is_empty()


# --- Performance log -----------------------------------------------------------
# With the debug readout on (F3), what each frame costs is shown, and every two
# seconds a line goes into perf_log.txt: in the project folder when run from
# the editor, otherwise in the user folder. The first lines say what the
# machine is, so a slow game can be diagnosed from the file alone.

var _perf_on: bool = false
var _perf_next: float = 0.0
var _perf_path: String = ""

func _perf_measure(on: bool) -> void:
	if on == _perf_on:
		return
	_perf_on = on
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), on)

func _perf_sample() -> Dictionary:
	var vp := get_viewport().get_viewport_rid()
	var process_ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var physics_ms := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	return {
		"fps": Engine.get_frames_per_second(),
		"frame_ms": 1000.0 / maxf(1.0, Engine.get_frames_per_second()),
		"process_ms": process_ms,
		"physics_ms": physics_ms,
		"cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu() + process_ms,
		"gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(vp),
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"prims": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
	}

func _perf_log(perf: Dictionary) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now < _perf_next:
		return
	_perf_next = now + 2.0
	var first := _perf_path == ""
	if first:
		_perf_path = ProjectSettings.globalize_path("res://perf_log.txt") if OS.has_feature("editor") \
			else ProjectSettings.globalize_path("user://perf_log.txt")
	var f := FileAccess.open(_perf_path, FileAccess.READ_WRITE if FileAccess.file_exists(_perf_path) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	if first:
		var win := get_window()
		f.store_line("=== %s   Godot %s   %s" % [Time.get_datetime_string_from_system(), Engine.get_version_info().string,
			RenderingServer.get_current_rendering_method()])
		f.store_line("gpu: %s (%s)   driver %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor(),
			" ".join(OS.get_video_adapter_driver_info())])
		f.store_line("cpu: %s, %d threads   ram %d MB   os %s" % [OS.get_processor_name(), OS.get_processor_count(),
			int(OS.get_memory_info().get("physical", 0) / 1048576), OS.get_name()])
		f.store_line("window %dx%d   render scale %.2f   fullscreen %s   vsync %s" % [win.size.x, win.size.y,
			win.scaling_3d_scale, Settings.flag(&"fullscreen"), Settings.flag(&"vsync")])
		var keys := [&"quality", &"shadows", &"ambient_occlusion", &"bloom", &"anti_aliasing", &"view_distance", &"minimap", &"show_hints"]
		var set_bits: Array[String] = []
		for k in keys:
			set_bits.append("%s=%s" % [k, Settings.value(k)])
		f.store_line("settings: " + "  ".join(set_bits))
	var p := player.global_position
	f.store_line("%s  fps %3d  frame %5.1f  cpu %5.1f (scripts %4.1f physics %4.1f)  gpu %5.1f  draws %4d  obj %4d  tris %5dk  nodes %d  at %.0f,%.0f,%.0f%s" % [
		Time.get_time_string_from_system(), perf.fps, perf.frame_ms, perf.cpu_ms, perf.process_ms, perf.physics_ms, perf.gpu_ms,
		perf.draws, perf.objects, perf.prims / 1000, perf.nodes, p.x, p.y, p.z, "  driving" if player.driving() else ""])
	f.close()

## The centre of the screen: a dot, with a ring round it when there is
## something here to use.
class Crosshair extends Control:
	var hot: bool = false:
		set(v):
			if v != hot:
				hot = v
				queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 3.6, Color(0, 0, 0, 0.55))
		draw_circle(c, 2.3, Color(1, 1, 1, 0.95))
		if hot:
			draw_arc(c, 10.0, 0.0, TAU, 40, Color(0, 0, 0, 0.45), 4.0, true)
			draw_arc(c, 10.0, 0.0, TAU, 40, UITheme.ACCENT, 2.0, true)
