extends Node3D
## How far each vehicle's wheels come up into its body, standing, driven,
## loaded and over bumps, and how far they can before they show through it.
##   godot --headless --path . scenes/ride_probe.tscn

const IDS := ["pickup", "hauler", "log_truck", "dump_truck", "crane_truck", "loader", "forklift", "quad", "buggy", "dirtbike", "trailer", "mower_trailer", "log_trailer", "dump_trailer", "low_loader"]
var manager: LooseItemManager

func _ready() -> void:
	StressWorld.build_ground(self, 400.0)
	manager = LooseItemManager.new()
	add_child(manager)
	manager.register_plot(0, Vector3(0, 6, 0))
	for i in 10:
		var bump := StaticBody3D.new()
		bump.collision_layer = Layers.WORLD
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(300, 0.24, 0.5)
		cs.shape = b
		bump.add_child(cs)
		add_child(bump)
		bump.position = Vector3(0, 0, -30.0 - 9.0 * i)
	var x := -100.0
	for id: String in IDS:
		if GameData.vehicle(StringName(id)).is_empty():
			continue
		_one(id, x)
		x += 14.0
	await get_tree().create_timer(30.0).timeout
	get_tree().quit()

func _rise(v: Hauler) -> float:
	var up := -INF
	for i in v.wheel_bodies.size():
		up = maxf(up, (v.global_transform.affine_inverse() * v.wheel_bodies[i].global_position).y - v.wheel_offsets[i].y)
	return up

## The most a wheel can rise from where it is drawn with nothing of the body
## inside the tyre, turned as far as it steers.
static func room(v: Hauler) -> Array:
	var body: Mesh = AssetLook.part(String(v.vehicle_id), "Body", v.paint).mesh
	var pts := PackedVector3Array()
	var f := body.get_faces()
	for i in range(0, f.size(), 3):
		var n := clampi(int(maxf(f[i].distance_to(f[i + 1]), f[i].distance_to(f[i + 2])) / 0.04), 1, 60)
		for a in n + 1:
			for b in n + 1 - a:
				pts.append(f[i] + (f[i + 1] - f[i]) * (float(a) / n) + (f[i + 2] - f[i]) * (float(b) / n))
	var best := 0.6
	var where := Vector3.ZERO
	for i in v.wheel_offsets.size():
		var o: Vector3 = v.wheel_offsets[i]
		var c := Vector3(o.x + signf(o.x) * 0.12, o.y, o.z)
		for turn: float in ([-1.0, 0.0, 1.0] if v._is_front(i) else [0.0]):
			var inv := Transform3D(Basis(Vector3.UP, turn * float(v.spec.get("steer", 0.5))), c).affine_inverse()
			for p in pts:
				var q := inv * p
				if absf(q.x) < v.wheel_width * 0.5 - 0.02 and absf(q.z) < v.wheel_radius - 0.02 and q.y > v.wheel_radius * 0.8:
					var gap := q.y - sqrt(v.wheel_radius * v.wheel_radius - q.z * q.z)
					if gap < best:
						best = gap
						where = Vector3(q.x, q.y, q.z).snappedf(0.01) + Vector3(0, 0, 100.0 * i) + Vector3(100.0 * turn, 0, 0)
	return [best, where]

func _one(id: String, x: float) -> void:
	var v := Hauler.new()
	v.setup(manager, 0, StringName(id))
	add_child(v)
	v.global_position = Vector3(x, v.spawn_height(), 0)
	await get_tree().create_timer(2.5).timeout
	var line := "RIDE %-13s room %.3f %s empty %.3f" % ([id] + room(v) + [_rise(v)])
	# Loose, then settled as part of the truck.
	if float(v.spec.get("capacity", 0)) > 0.0:
		var peak := 0.0
		for i in 14:
			manager.spawn(&"wood_oak", v.global_transform * Transform3D(LooseItem.lying_basis(), Vector3(-0.3 + 0.3 * (i % 3), 1.6 + 0.35 * (i / 3), 0.6)), 0, Vector3.ZERO, Solid.cylinder(0.16, 0.16, 1.4), true)
			for k in 8:
				await get_tree().physics_frame
				peak = maxf(peak, _rise(v))
		for k in 200:
			await get_tree().physics_frame
			peak = maxf(peak, _rise(v))
		line += "  loading peak %.3f  loaded %.3f (%d aboard, %.0f kg)" % [peak, _rise(v), v.cargo_count(), v._load.reduce(func(a, i): return a + i.mass, 0.0)]
	if not v.is_trailer:
		v.autopilot = true
		var top := -INF
		var sum := 0.0
		var n := 0
		for k in 700:
			v.input_throttle = 1.0 if -v.global_position.z < 125.0 else 0.0
			await get_tree().physics_frame
			if v.global_position.z < -28.0:
				var r := _rise(v)
				top = maxf(top, r); sum += r; n += 1
		line += "  bumps max %.3f mean %.3f z %.0f" % [top, sum / maxf(1, n), v.global_position.z]
	print(line)
