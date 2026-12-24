class_name HandPredict
extends RefCounted

## On a co-op guest's machine: the piece this player has hold of. The host does
## the real holding, but its word takes a round trip to come, so the piece is
## moved here at once the way a hand would move it, and drawn gently back to
## wherever the host says it really was - against a wall, or behind a heavy
## swing. Letting go hands it straight back to the host.

const RECORD := 1.0          ## s of where it has been, to compare with the host
const PULL_BACK := 9.0       ## 1/s: how fast a disagreement is taken out
const TOO_FAR := 1.5         ## m: past this the host is simply believed
## What the sending itself adds to the round trip: half a turn of each clock.
const POSTAGE := 0.05

var client: NetClient
var spot: Variant = null     ## where it will be set down, by the host's reckoning
var _hold: Array = []
var _id: int = -1
var _at := Transform3D()
var _been: Array = []        ## [time, pose], oldest first
var _clock: float = 0.0
var _last_goal: Variant = null
var _off := Vector3.ZERO     ## still to be taken out
var _off_turn := Quaternion.IDENTITY

func _init(p_client: NetClient = null) -> void:
	client = p_client

func item() -> LooseItem:
	if _hold.is_empty():
		return null
	var node: Variant = client._nodes.get(int(_hold[0]), null)
	return node as LooseItem if node != null and is_instance_valid(node) else null

## Whether `id` is moved from here rather than by the host's poses.
func moves(id: int) -> bool:
	return id == _id and _id >= 0

## The host's word on what is in hand, a few times a second.
func told(hold: Array, p_spot: Variant) -> void:
	_hold = hold
	spot = NetHost._unpose(p_spot) if p_spot != null else null

func step(delta: float) -> void:
	_clock += delta
	var it := item()
	var p := client.world.get("player") as Player
	# The button is up: it is let go of here too, without waiting to be told.
	var let_go := p == null or (p._mouse_captured and not Controls.held(&"primary"))
	if it == null or let_go or not bool(_hold[5]) or client._rel.has(int(_hold[0])):
		_id = -1
		return
	if _id != int(_hold[0]):
		_id = int(_hold[0])
		_at = it.global_transform
		_been.clear()
		_off = Vector3.ZERO
		_off_turn = Quaternion.IDENTITY
		_last_goal = client._goal.get(_id, null)
	_at = follow(_at, _hold, p.eye() - p.camera.global_transform.basis.z * float(_hold[2]), p._facing(), delta)
	var goal: Variant = client._goal.get(_id, null)
	if goal != null and goal != _last_goal:
		_last_goal = goal
		_compare(goal)
	var k := 1.0 - exp(-PULL_BACK * delta)
	var bit := _off * k
	_off -= bit
	var turn := Quaternion.IDENTITY.slerp(_off_turn, k)
	_off_turn = (turn.inverse() * _off_turn).normalized()
	_at = Transform3D(Basis(turn) * _at.basis, _at.origin + bit).orthonormalized()
	# What has been put right is put right for the past too, or the host's next
	# word, from before it was, would ask for the same again.
	for was in _been:
		var old: Transform3D = was[1]
		was[1] = Transform3D(Basis(turn) * old.basis, old.origin + bit)
	_been.append([_clock, _at])
	while _been.size() > 2 and _clock - float(_been[0][0]) > RECORD:
		_been.pop_front()
	it.global_transform = _at

## The piece one moment on, taken toward the hand no faster than it can be.
static func follow(at: Transform3D, hold: Array, hand: Vector3, facing: Basis, delta: float) -> Transform3D:
	var mass := float(hold[4])
	var want := (facing * Basis(hold[3] as Quaternion)).orthonormalized().get_rotation_quaternion()
	var now := at.basis.get_rotation_quaternion()
	var angle := now.angle_to(want)
	var most := minf(angle * HandGrip.TURN_FOLLOW, HandGrip.top_spin(mass)) * delta
	var turned := Basis(now.slerp(want, clampf(most / angle, 0.0, 1.0))) if angle > 0.0001 else at.basis
	var grip: Vector3 = hold[1]
	var held := at.origin + at.basis * grip
	held += ((hand - held) * HandGrip.FOLLOW).limit_length(HandGrip.top_speed(mass)) * delta
	return Transform3D(turned, held - turned * grip)

## The host's pose is from a while ago: set against where it was here then.
func _compare(goal: Transform3D) -> void:
	var when := _clock - _round_trip()
	var then: Variant = null
	for i in range(_been.size() - 1, -1, -1):
		if float(_been[i][0]) <= when:
			then = _been[i][1]
			break
	if then == null:
		return
	var was: Transform3D = then
	_off = goal.origin - was.origin
	_off_turn = (goal.basis.get_rotation_quaternion() * was.basis.get_rotation_quaternion().inverse()).normalized()
	if _off.length() > TOO_FAR:
		_at = goal
		_been.clear()
		_off = Vector3.ZERO
		_off_turn = Quaternion.IDENTITY

func _round_trip() -> float:
	var enet := client.multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var peer := enet.get_peer(1) if enet != null else null
	return (peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) / 1000.0 if peer != null else 0.0) + POSTAGE
