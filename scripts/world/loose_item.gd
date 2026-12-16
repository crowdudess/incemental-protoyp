class_name LooseItem
extends RigidBody3D
## A physical item lying in the world. Look at it and press E to pick it up.

var item_id := ""
var _age := 0.0

static func spawn(parent: Node, id: String, pos: Vector3, impulse := Vector3.ZERO) -> LooseItem:
	var li := LooseItem.new()
	li.item_id = id
	parent.add_child(li)
	li.global_position = pos
	if impulse != Vector3.ZERO:
		li.apply_central_impulse(impulse * li.mass)
		li.apply_torque_impulse(Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.05)
	return li

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("loose_items")
	collision_layer = 4
	collision_mask = 1 | 4
	var d: Dictionary = ItemDB.ITEMS[item_id]
	mass = maxf(0.2, float(d["weight"]))
	linear_damp = 0.4
	angular_damp = 1.5
	var m := MF.item_mesh(item_id)
	add_child(m)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.3, 0.16, 0.24) * m.scale.x
	cs.shape = bs
	add_child(cs)
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.15
	pm.friction = 0.9
	physics_material_override = pm

func _physics_process(delta: float) -> void:
	_age += delta
	if not freeze and global_position.y < -40.0:
		queue_free()
	if global_position.y < -36.0:
		global_position.y = 2.0
		linear_velocity = Vector3.ZERO

func interact_prompt(_player) -> String:
	var d: Dictionary = ItemDB.ITEMS[item_id]
	if not Game.can_carry(item_id):
		return "[LMB] Grab  [color=#c06040](bag full)[/color]  %s  %.1f kg" % [Game.item_name(item_id), d["weight"]]
	return "[LMB] Grab  [E] Bag  [color=%s]%s[/color]  %.1f kg" % [ItemDB.rarity_color(item_id).to_html(false), Game.item_name(item_id), d["weight"]]

func interact_hold_time(_player) -> float:
	return 0.0

func interact(player) -> void:
	if _age < 0.15:
		return
	player.pick_up(self)
