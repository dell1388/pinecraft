class_name Races
extends Node3D

## The race tracks together: made here, shown to this machine's driver, and in
## co-op what a guest is told about them.

var world: World
var tracks: Array[RaceTrack] = []
var hud: RaceHud

static func build(p_world: World) -> Races:
	var out := Races.new()
	out.name = "Races"
	out.world = p_world
	for n: String in p_world.terrain.works_done:
		var w: Dictionary = p_world.terrain.works_done[n]
		if not _is_track(n, w):
			continue
		var t := RaceTrack.new()
		t.name = n.replace(" ", "").validate_node_name()
		t.setup_track(n, p_world.terrain, w)
		t.mirror = Net.is_client()
		t.trucks = p_world.vehicles
		t.name_of = out.driver_name
		t.tell = p_world._tell
		t.give_ghost = out.give_ghost
		out.tracks.append(t)
		out.add_child(t)
		p_world.outposts.append(t)
	p_world.add_child(out)
	out.hud = RaceHud.new()
	out.hud.name = "RaceHud"
	out.add_child(out.hud)
	return out

static func _is_track(_name: String, w: Dictionary) -> bool:
	return w.get("race", false)

## Before anything is planted: the paddock, the posts and the tyres stand clear.
static func keep_clear(t: Terrain) -> void:
	for n: String in t.works_done:
		var w: Dictionary = t.works_done[n]
		if not _is_track(n, w):
			continue
		for p: Vector3 in w.path:
			t.mark_blocked(p, 10.5)
		var plan := RaceTrack.new()
		plan.setup_track(n, t, w)
		for z in [-8.0, 0.0, 8.0]:
			t.mark_blocked(plan.transform * Vector3(RaceTrack.HALF + 6.0, 0, z), 7.0)
		plan.free()

func driver_name(p: Player) -> String:
	if p == world.player:
		return Net.player_name if Net.player_name != "" else "Player"
	var peer: Variant = world.guests.find_key(p)
	return world.guest_name(int(peer)) if peer != null else "Player"

func track(n: String) -> RaceTrack:
	for t in tracks:
		if t.place_name == n:
			return t
	return null

## A driver's own best lap, to the machine they are at.
func give_ghost(p: Player, lap: Dictionary) -> void:
	var on := ""
	for t in tracks:
		for r in t.racers:
			if r.get("who") == p:
				on = t.place_name
	if p == world.player:
		if track(on) != null:
			track(on).my_ghost = lap
	elif world.net_host != null:
		var peer: Variant = world.guests.find_key(p)
		if peer != null:
			world.net_host._post(int(peer), {"t": "ghost", "on": on, "lap": lap})

func _process(_delta: float) -> void:
	var p := world.player
	var truck: Hauler = p.vehicle as Hauler if p != null and p.driving() and not p.passenger else null
	for t in tracks:
		t.show_for(truck)
	hud.show_for(tracks, truck)

# --- Co-op --------------------------------------------------------------------------

func state(id_of: Callable) -> Dictionary:
	var out := {}
	for t in tracks:
		out[t.place_name] = t.state(id_of)
	return out

static func signature(s: Dictionary) -> int:
	var out: Array = []
	for n in s:
		out.append(RaceTrack.signature(s[n]))
	return hash(out)

func apply(s: Dictionary, node_of: Callable) -> void:
	for n in s:
		var t := track(String(n))
		if t != null:
			t.apply(s[n], node_of)
