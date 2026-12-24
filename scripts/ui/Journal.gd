class_name Journal
extends Control

## The in-game book: orders, today's prices, upgrades and land, and the
## controls. Opens over play without pausing it - the belts keep running while
## you read the market.

const TABS := ["Orders", "Jobs", "Events", "Map", "Market", "Upgrades", "Controls"]

var quests: QuestLog
var plot: Plot
var tutorial: Tutorial
var world: Node
var _map: MapView
var _tab_buttons: Array[Button] = []
var _body: VBoxContainer
var _tab: int = 0
var _refresh: float = 0.0
var _built_sig: String = ""
var _clock_label: Label
var _title: Label

func _ready() -> void:
	UIKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	UIKit.fill(shade)
	add_child(shade)
	var center := CenterContainer.new()
	UIKit.fill(center)
	add_child(center)
	var card := UIKit.panel("WindowPanel")
	card.custom_minimum_size = Vector2(860, 600)
	center.add_child(card)
	var col := UIKit.vbox(14)
	card.add_child(col)

	var head := UIKit.hbox(8)
	_title = UIKit.label("Journal", "Header")
	head.add_child(_title)
	head.add_child(UIKit.spacer(false, 18))
	for i in TABS.size():
		var tab := UIKit.button(TABS[i], show_tab.bind(i), "Tab")
		tab.toggle_mode = true
		# Tab closes the journal; a focused button would take it for focus.
		tab.focus_mode = Control.FOCUS_NONE
		_tab_buttons.append(tab)
		head.add_child(tab)
	head.add_child(UIKit.spacer())
	var close := UIKit.button("Close", func(): visible = false, "Ghost")
	close.focus_mode = Control.FOCUS_NONE
	head.add_child(close)
	col.add_child(head)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body = UIKit.vbox(8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	col.add_child(scroll)
	visible = false

func tab_index(name: String) -> int:
	return TABS.find(name)

func current_tab() -> String:
	return TABS[_tab]

func show_tab(i: int) -> void:
	_tab = clampi(i, 0, TABS.size() - 1)
	for j in _tab_buttons.size():
		_tab_buttons[j].set_pressed_no_signal(j == _tab)
	_rebuild()

## Rebuilding a page is tens of milliseconds of UI, so a page is rebuilt only
## when what it shows has changed - not once a second while it is open, which
## is a stutter you can feel.
func _process(delta: float) -> void:
	if not visible:
		return
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.5
	if _clock_label != null and is_instance_valid(_clock_label):
		_clock_label.text = _market_note()
	var sig := _signature()
	if sig != _built_sig:
		_rebuild()

func _signature() -> String:
	match TABS[_tab]:
		"Events":
			var events: WorldEvents = world.get("events") if world != null else null
			return events.signature() if events != null else ""
		"Orders":
			var sig := ""
			if quests != null:
				for q in quests.active:
					sig += "%s:%.3f;" % [q.id, float(q.delivered)]
			if tutorial != null:
				sig += "t%d" % tutorial.done_count()
			return sig + str(Economy.brought) + str(Economy.lent) + str(_others())
		"Jobs":
			return "j%d" % JobBook.version
		"Market":
			return "day%d" % Economy.day
		"Upgrades":
			var sig := "m%d;" % Economy.money
			for track in GameData.upgrade_tracks:
				sig += "%d" % PlayerState.level(track)
			return sig + "u%d%s" % [PlayerState.unlocked_buildings.size(), str(PlayerState.spare)]
		"Controls":
			# Rebinding a key redraws the sheet.
			return "c" + str(Controls.bindings.hash())
	return TABS[_tab]

func _market_note() -> String:
	return "Day %d  ·  the market moves once a week, next in %s. Everything is priced by volume. The guide below shows what a cubic metre of each raw material is worth at each step of its processing - most gain, some do not. A material's price moves as one: logs, sanded wood and lumber of it all share the week's rise or fall. Cheap materials swing a lot; the dear ones hardly move." % [
		Economy.day, UIKit.clock(Economy.seconds_left_this_week())]

func _rebuild() -> void:
	_built_sig = _signature()
	_clock_label = null
	for child in _body.get_children():
		child.queue_free()
	match TABS[_tab]:
		"Orders":
			_orders()
			_crew()
		"Jobs":
			_jobs()
		"Events":
			_events_page()
		"Map":
			_map_page()
		"Market":
			_market()
		"Upgrades":
			_upgrades()
		"Controls":
			_body.add_child(KeyGuide.sheet())

## In co-op: one purse, and who brought in what.
func _crew() -> void:
	_permissions()
	if Economy.brought.size() < 2:
		return
	_section("Who brought in what")
	var names := Economy.brought.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return int(Economy.brought[a]) > int(Economy.brought[b]))
	for who: String in names:
		var row := UIKit.hbox(8)
		var title := UIKit.label(who)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		row.add_child(UIKit.label(UIKit.money(int(Economy.brought[who]))))
		_body.add_child(row)
	_note("It all goes in the one purse. A log is to the credit of whoever felled it or took hold of it first.")

func _others() -> Array:
	return world.call("crew_names") if world != null and world.has_method("crew_names") else []

## Who may take this player's logs, each with a button to change it.
func _permissions() -> void:
	var others := _others()
	if others.is_empty():
		return
	_section("Who may take your logs")
	var me: String = (world.get("player") as Player).known_as()
	for who: String in others:
		var row := UIKit.hbox(8)
		var may := Crew.allows(me, who)
		var title := UIKit.label("%s   ·   %s" % [who, "may take yours" if may else "may not"])
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		row.add_child(UIKit.button("Take back" if may else "Give permission", func() -> void: world.call("set_lent", who, not may)))
		_body.add_child(row)
	_note("What you cut or first take hold of is yours. [F6] while looking at a player does the same as the button.")

## What is going on in the world. With unlimited money on (Settings > Debug)
## there is a button for every event, to try them.
func _events_page() -> void:
	_note("Things happen out in the world every few minutes. Whatever has a place is marked on the map and the compass.")
	var events: WorldEvents = world.get("events") if world != null else null
	if events == null:
		return
	if events.active.is_empty():
		_note("All quiet just now.")
	for e in events.active:
		var scene: EventScene = events.scenes.get(int(e.n), null)
		if scene == null:
			continue
		var shell := UIKit.panel("Row")
		var col := UIKit.vbox(5)
		shell.add_child(col)
		var top := UIKit.hbox(8)
		var title := UIKit.label(scene.title(), "", 18, events.color_of(e))
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(title)
		top.add_child(UIKit.label("in %s" % UIKit.clock(float(e.soon)) if e.has("soon") else "%s left" % UIKit.clock(float(e.left)), "Small"))
		col.add_child(top)
		if scene.share() >= 0.0:
			col.add_child(UIKit.bar(scene.share(), events.color_of(e), 7))
		var text := UIKit.label(scene.line(), "Small")
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(text)
		_body.add_child(shell)
	if not Settings.flag(&"unlimited_money") or events.mirror:
		return
	_section("Try one")
	var grid := GridContainer.new()
	grid.columns = 4
	for r: Dictionary in WorldEvents.table():
		var id := String(r.id)
		var b := UIKit.button(String(r.name) + ("" if r.get("on", true) else " (resting)"), func() -> void:
			if events.running(id):
				events.stop(events.of(id))
			elif not events.start(id):
				_note("There is nowhere for that on this map just now.")
			_built_sig = "")
		b.custom_minimum_size.x = 190
		grid.add_child(b)
	_body.add_child(grid)

func _map_page() -> void:
	var row := UIKit.hbox(18)
	_map = MapView.new()
	_map.world = world
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_map)
	var side := UIKit.vbox(6)
	side.custom_minimum_size.x = 230
	side.add_child(UIKit.label("PLACES", "Subheader"))
	if world != null:
		var found := 0
		var pois: Array = world.call("points_of_interest")
		for poi in pois:
			var known: bool = world.call("discovered", poi.name)
			if known:
				found += 1
			var line := UIKit.hbox(8)
			var dot := ColorRect.new()
			dot.custom_minimum_size = Vector2(10, 10)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dot.color = poi.color if known else UITheme.FAINT
			line.add_child(dot)
			line.add_child(UIKit.label(poi.name if known else "undiscovered", "", 15,
				UITheme.INK if known else UITheme.FAINT))
			side.add_child(line)
		side.add_child(UIKit.spacer(false, 8))
		side.add_child(UIKit.label("%d of %d found" % [found, pois.size()], "Small"))
	var note := UIKit.label("Traders pay over the day's rate for what they are short of. Supply caches restock every market day. Caves are dark - and where most of the gold is.", "Small")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(note)
	row.add_child(side)
	_body.add_child(row)

func _note(text: String) -> void:
	var l := UIKit.label(text, "Muted", 15)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(l)

func _section(text: String) -> void:
	_body.add_child(UIKit.spacer(false, 4))
	_body.add_child(UIKit.label(text.to_upper(), "Subheader"))

func _orders() -> void:
	_note("Orders are bought at the Sell Yard. Deliver the material and the bonus is paid on top of the sale price.")
	if quests == null or quests.active.is_empty():
		_note("No orders right now.")
	else:
		for quest in quests.active:
			_body.add_child(_order_row(quest))
	if tutorial != null and Settings.flag(&"show_tutorial"):
		_section("Getting started  %d / %d" % [tutorial.done_count(), tutorial.steps.size()])
		for step in tutorial.steps:
			var row := UIKit.hbox(10)
			var is_done := tutorial.done(step.id)
			var mark := UIKit.label("DONE" if is_done else "  -  ", "Small",
				12, UITheme.GOOD if is_done else UITheme.FAINT)
			mark.custom_minimum_size.x = 44
			row.add_child(mark)
			row.add_child(UIKit.label(step.title, "", 16,
				UITheme.MUTED if is_done else UITheme.INK))
			_body.add_child(row)

static func _order_row(quest: Dictionary) -> Control:
	var shell := UIKit.panel("Row")
	var col := UIKit.vbox(5)
	shell.add_child(col)
	var top := UIKit.hbox(8)
	var title := UIKit.label(String(quest.title), "", 18)
	title.add_theme_font_override("font", UITheme.font(600))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(UIKit.label("+" + UIKit.money(int(quest.reward)), "", 18, UITheme.GOOD))
	col.add_child(top)
	var want: String = GameData.item_name(quest.item) if quest.item != &"" \
		else String(quest.category).capitalize()
	var got := float(quest.delivered)
	var need := maxf(0.001, float(quest.volume))
	col.add_child(UIKit.bar(got / need, UITheme.ACCENT, 7))
	col.add_child(UIKit.label("%.2f of %.2f m³ %s delivered" % [got, need, want], "Small"))
	return shell

## Work wanted out on the map: what is on, what is going, and your name.
func _jobs() -> void:
	var next := JobBook.next_rank_at()
	_note("People out on the map want things done, and what you do there stays. A job you take is marked on your compass and map. New jobs go up every day.")
	_section("%s  ·  %d reputation%s" % [JobBook.rank_name(), JobBook.rep, "" if next < 0 else "  ·  %d to the next step up" % (next - JobBook.rep)])
	_note("A better name brings bigger jobs and better pay. %d done so far." % JobBook.finished)
	_section("Taken on  %d / %d" % [JobBook.taken.size(), Commissions.MOST_TAKEN])
	if JobBook.taken.is_empty():
		_note("Nothing yet - take one below.")
	for j: Dictionary in JobBook.taken:
		_body.add_child(_job_row(j, true))
	_section("Going")
	if JobBook.offers.is_empty():
		_note("Nothing going just now.")
	for j: Dictionary in JobBook.offers:
		_body.add_child(_job_row(j, false))

func _job_row(j: Dictionary, on: bool) -> Control:
	var shell := UIKit.panel("Row")
	var row := UIKit.hbox(14)
	shell.add_child(row)
	var col := UIKit.vbox(5)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var title := UIKit.label(String(j.title), "", 18)
	title.add_theme_font_override("font", UITheme.font(600))
	col.add_child(title)
	var text := UIKit.label(String(j.text), "Small")
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(text)
	if on:
		col.add_child(UIKit.bar(JobBook.share(j), UITheme.ACCENT, 7))
		col.add_child(UIKit.label(JobBook.progress(j), "Small"))
	else:
		var here: Node3D = world.get("player") if world != null else null
		if here != null:
			var first: Array = j.to if (j.from as Array).is_empty() else j.from
			col.add_child(UIKit.label("%d m from here" % int(here.global_position.distance_to(JobBook.point(first))), "Small"))
	var side := UIKit.vbox(5)
	side.custom_minimum_size.x = 130
	row.add_child(side)
	for part: Array in [["+" + UIKit.money(int(j.pay)), 18], ["+%d reputation" % int(j.rep), 14]]:
		var l := UIKit.label(part[0], "", part[1], UITheme.GOOD)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		side.add_child(l)
	var id := int(j.id)
	var b := UIKit.button("Give up" if on else "Take it", func() -> void: _ask_job("drop" if on else "take", id), "Ghost" if on else "")
	b.focus_mode = Control.FOCUS_NONE
	side.add_child(b)
	return shell

## A guest asks the host; the host's own player just does it.
func _ask_job(what: String, id: int) -> void:
	var client: Variant = world.get("net_client")
	if Net.is_client() and client != null:
		(client as NetClient).send_event({"t": "job", "do": what, "id": id})
		return
	var jobs: Commissions = world.get("commissions")
	if jobs != null:
		var said := jobs.take(id) if what == "take" else jobs.drop(id)
		(world.get("hud") as GameHUD).log_message(said)
		_rebuild()

func _market() -> void:
	_note(_market_note())
	_clock_label = _body.get_child(_body.get_child_count() - 1) as Label
	_price_guide()
	_section("Today's rates")
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 6)
	for h in ["Material (all its forms)", "Raw price", "This week", "Swings"]:
		grid.add_child(UIKit.label(h.to_upper(), "Subheader"))
	var rows: Array = Economy.market_rows()
	rows.reverse()
	for row in rows:
		var name_label := UIKit.label(String(row.name))
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_label)
		grid.add_child(UIKit.label("%s / %s" % [UIKit.money(int(round(float(row.rate)))),
			"m³" if row.unit == "m3" else row.unit]))
		var m := float(row.multiplier)
		var pct := int(round((m - 1.0) * 100.0))
		var tint := UITheme.GOOD if pct > 2 else (UITheme.BAD if pct < -2 else UITheme.MUTED)
		grid.add_child(UIKit.label("%+d%%" % pct, "", 17, tint))
		# How far it moves week to week: cheap stuff a lot, dear stuff little.
		var swing := UIKit.label("up to ±%d%%" % int(round(float(row.get("swing", 0.0)) * 100.0)), "Small")
		grid.add_child(swing)
	_body.add_child(grid)

## Every material's worth along its processing path, per cubic metre of what
## was dug or felled, with the change at each step - so the oddities (a wood
## that is worth less as planks, a crystal worth less smelted) are there to see.
func _price_guide() -> void:
	for path in ["wood", "metal", "gem", "stone"]:
		var stages: Array = GameData.stage_names(path)
		_section({"wood": "Price guide: timber", "metal": "Price guide: metals",
			"gem": "Price guide: gemstones", "stone": "Price guide: building stone"}[path])
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 22)
		grid.add_theme_constant_override("v_separation", 4)
		for h in ["Material"] + stages + [""]:
			grid.add_child(UIKit.label(String(h).to_upper(), "Subheader"))
		var rows: Array = []
		for id in GameData.materials:
			var m: Dictionary = GameData.materials[id]
			if String(m.get("path", "")) == path:
				rows.append(m)
		rows.sort_custom(func(a, b): return float(a.raw) < float(b.raw))
		for m in rows:
			grid.add_child(UIKit.label(GameData.item_name(StringName(m.raw_item)).replace(" Wood", "")
				.replace(" Ore", "").replace("Rough ", "")))
			var prev := 0.0
			for key in ["raw", "pre", "final"]:
				var v := float(m[key])
				var text := UIKit.money(int(round(v)))
				var tint := UITheme.INK
				if prev > 0.0:
					var pct := int(round((v / prev - 1.0) * 100.0))
					text += "  %+d%%" % pct
					tint = UITheme.GOOD if pct > 5 else (UITheme.BAD if pct < -2 else UITheme.MUTED)
				grid.add_child(UIKit.label(text, "", 15, tint))
				prev = v
			grid.add_child(UIKit.label(String(m.get("note", "")), "Small"))
		_body.add_child(grid)

func _upgrades() -> void:
	_note("Upgrades and machines are bought at the Store: carry the box to the till and press [E]. Each machine box is one machine, at its tier, to put up in build mode for free. Land is sold at the desk by the door.")
	_section("Gear")
	for track_id in GameData.upgrade_tracks:
		# Machine tiers are per machine now, bought one copy at a time.
		if GameData.building(StringName(track_id)) != null:
			continue
		var track: Dictionary = GameData.upgrade_tracks[track_id]
		var shell := UIKit.panel("Row")
		var row := UIKit.hbox(12)
		shell.add_child(row)
		var what := UIKit.vbox(2)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.add_child(UIKit.label(String(track.get("display_name", track_id)), "Small"))
		what.add_child(UIKit.label(PlayerState.label(track_id), "", 18))
		row.add_child(what)
		var lv := PlayerState.level(track_id)
		var top := GameData.max_upgrade_level(track_id)
		var pips := UIKit.hbox(4)
		for i in top:
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(16, 6)
			pip.color = UITheme.ACCENT if i < lv else Color(1, 1, 1, 0.12)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pips.add_child(pip)
		row.add_child(pips)
		var cost := PlayerState.next_cost(track_id)
		var price := UIKit.label("MAX" if cost < 0 else "next " + UIKit.money(cost), "", 16,
			UITheme.FAINT if cost < 0 else (UITheme.GOOD if Economy.can_afford(cost) else UITheme.MUTED))
		price.custom_minimum_size.x = 120
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(price)
		_body.add_child(shell)

	if plot != null:
		_section("Land")
		var expand_cost := plot.next_expansion_cost()
		_note("Tier %d, %.0f m across. Next parcel: %s." % [plot.tier, plot.half_extent * 2.0,
			"none left" if expand_cost < 0 else UIKit.money(expand_cost)])

	_section("Bought, not yet built")
	var keys := PlayerState.spare.keys()
	keys.sort()
	var any := false
	for key: String in keys:
		var count := int(PlayerState.spare[key])
		if count <= 0:
			continue
		var parts := key.split(":")
		var def := PlayerState.def_at_tier(StringName(parts[0]), int(parts[1]))
		if def == null:
			continue
		any = true
		var row := UIKit.hbox(12)
		var n := UIKit.label(def.display_name)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(n)
		row.add_child(UIKit.label("x%d" % count, "", 16, UITheme.GOOD))
		_body.add_child(row)
	if not any:
		_note("Nothing waiting - buy machines at the Store, one box per machine.")
