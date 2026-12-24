class_name EventPost
extends StaticBody3D

## Something in a world event to press [E] on: a notice board, a stall, a
## person, a heap of snow. The event answers for it. It can also take what the
## player is carrying (see Player.deposit_into).

var scene: EventScene
var key: StringName = &""

func setup(p_scene: EventScene, p_key: StringName, size: Vector3, lift: float = -1.0) -> EventPost:
	scene = p_scene
	key = p_key
	name = "Post_%s" % key
	collision_layer = Layers.MACHINE
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = Vector3(0, size.y * 0.5 if lift < 0.0 else lift, 0)
	add_child(cs)
	return self

func interact_prompt() -> String:
	return scene.prompt(key) if is_instance_valid(scene) else ""

func interact(player: Node) -> String:
	return scene.use(key, player as Player, self) if is_instance_valid(scene) else ""

func can_accept(item_id: StringName) -> bool:
	return scene.wants(item_id)

func accept_item(item: LooseItem) -> bool:
	return scene.take(item)
