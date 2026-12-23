extends Node

## Draws the islands from above into a picture, headless: height shading, a
## 200 m grid, roads, bridges, sites and cave mouths, for laying things out.
##   LAND_MAP=/tmp/map.png godot --headless --path . scenes/land_map.tscn
## LAND_BOX=x0,z0,x1,z1 draws that part, LAND_PX=pixels per metre.

func _ready() -> void:
	var world: World = load("res://scenes/world.tscn").instantiate()
	world.autosave = false
	add_child(world)
	if world.player == null:
		await world.finished_loading
	var t: Terrain = world.terrain
	var box := [-2400.0, -2400.0, 2400.0, 2400.0]
	if OS.has_environment("LAND_BOX"):
		box = Array(OS.get_environment("LAND_BOX").split(",")).map(func(s): return float(s))
	var px := float(OS.get_environment("LAND_PX")) if OS.has_environment("LAND_PX") else 0.4
	var w := int((box[2] - box[0]) * px)
	var h := int((box[3] - box[1]) * px)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var wx: float = box[0] + float(x) / px
			var wz: float = box[1] + float(y) / px
			var g := t.height_at(wx, wz)
			var c: Color = Terrain.BIOME_COLORS[t.biome_at(wx, wz)]
			if t.water_depth(wx, wz) > 0.0:
				c = Color(0.2, 0.4, 0.7).lerp(Color(0.05, 0.1, 0.3), clampf(t.water_depth(wx, wz) / 6.0, 0.0, 1.0))
			elif t.is_road(wx, wz):
				c = Color(0.55, 0.55, 0.6)
			else:
				var dx := t.height_at(wx + 4.0, wz) - g
				var dz := t.height_at(wx, wz + 4.0) - g
				c = c.darkened(clampf((dx + dz) * 0.09, 0.0, 0.8)).lightened(clampf(-(dx + dz) * 0.09, 0.0, 0.7))
				# A line every ten metres up.
				if int(floor(g / 10.0)) != int(floor(t.height_at(wx + 1.0 / px, wz) / 10.0)) \
						or int(floor(g / 10.0)) != int(floor(t.height_at(wx, wz + 1.0 / px) / 10.0)):
					c = c.darkened(0.45)
			if fposmod(wx, 200.0) < 1.0 / px or fposmod(wz, 200.0) < 1.0 / px:
				c = c.lerp(Color.WHITE, 0.35)
			if absf(wx) < 1.0 / px or absf(wz) < 1.0 / px:
				c = Color.WHITE
			img.set_pixel(x, y, c)
	var mark := func(p: Vector3, c: Color, r: int) -> void:
		var q := Vector2i(int((p.x - box[0]) * px), int((p.z - box[1]) * px))
		img.fill_rect(Rect2i(q - Vector2i(r, r), Vector2i(r * 2, r * 2)), c)
	for place in world.outposts:
		print("place %s %s" % [place.place_name, place.global_position.snapped(Vector3.ONE * 0.1)])
		mark.call(place.global_position, Color.YELLOW, 4)
	for cave in t.caves:
		print("cave %s %s dir %s" % [cave.name, cave.entrance, cave.dir])
		mark.call(cave.entrance, Color.MAGENTA, 4)
	for b in t.bridges:
		print("bridge %s -> %s" % [b.a, b.b])
		mark.call(b.a, Color.RED, 2)
		mark.call(b.b, Color.RED, 2)
	for n in t.works_done:
		var wk: Dictionary = t.works_done[n]
		print("work %s %s reach %.0f%s" % [n, (wk.at as Vector3).snapped(Vector3.ONE * 0.1), wk.reach,
			" span %.0f top %.1f" % [wk.span, (wk.path as Array).map(func(q): return q.y).max()] if wk.has("span") else ""])
		mark.call(wk.at, Color.CYAN, 3)
	# The caves near the surface, which nothing may be dug down into.
	var rooms: Array = world.network.rooms
	print("rooms %d hash %d" % [rooms.size(), hash(rooms.map(func(r): return [r.centre, r.rx, r.rz]))])
	img.save_png(OS.get_environment("LAND_MAP"))
	print("map drawn")
	get_tree().quit()
