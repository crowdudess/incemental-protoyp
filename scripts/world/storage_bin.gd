class_name StorageBin
extends Node3D
## A big industrial dumpster. Players and workers drop finds here; the conveyor
## and loaders feed the grinder from it. Capacity grows with Storage Facilities.

var _fill: MeshInstance3D
var _label: Label3D
var _extra: Array = []

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("storage")
	var g := MF.green_metal()
	add_child(MF.box(Vector3(3.0, 0.15, 2.0), g, Vector3(0, 0.15, 0)))
	add_child(MF.box(Vector3(3.0, 1.4, 0.12), g, Vector3(0, 0.8, 0.95)))
	add_child(MF.box(Vector3(3.0, 1.4, 0.12), g, Vector3(0, 0.8, -0.95)))
	add_child(MF.box(Vector3(0.12, 1.4, 2.0), g, Vector3(1.45, 0.8, 0)))
	add_child(MF.box(Vector3(0.12, 1.4, 2.0), g, Vector3(-1.45, 0.8, 0)))
	var lid := MF.box(Vector3(1.5, 0.08, 2.1), g, Vector3(-0.75, 1.9, -1.0))
	lid.rotation.x = -1.1
	add_child(lid)
	add_child(MF.box(Vector3(3.05, 0.25, 0.14), MF.hazard(), Vector3(0, 1.3, 1.0)))
	_fill = MF.lumpy(1.3, 0.8, 77, MF.junk(), 0.35)
	_fill.scale = Vector3(1.05, 0.01, 0.7)
	_fill.position.y = 0.2
	add_child(_fill)
	_label = MF.label("STORAGE 0/20", 60)
	_label.position = Vector3(0, 1.75, 1.05)
	add_child(_label)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.0, 1.5, 2.0)
	cs.shape = bs
	cs.position.y = 0.75
	body.add_child(cs)
	add_child(body)
	Game.stats_changed.connect(_refresh_extra)
	_refresh_extra()

func _refresh_extra() -> void:
	# extra stacked crates show storage upgrades physically
	var want := mini(10, int(Game.level("storage") / 3.0))
	while _extra.size() < want:
		var k := _extra.size()
		var c := MF.box(Vector3(1.2, 1.0, 1.2), MF.mat(Color("5a4a30"), 0.9), Vector3(-2.4 - (k % 5) * 1.3, 0.5 + floor(k / 5.0) * 1.0, 0.0))
		add_child(c)
		_extra.append(c)

var _intake_acc := 0.0

func _process(delta: float) -> void:
	_intake(delta)
	var n: int = Game.state["storage"].size()
	var cap: int = Game.stats["storage_cap"]
	_label.text = "STORAGE %d/%d" % [n, cap]
	var f := clampf(float(n) / cap, 0.0, 1.0)
	_fill.scale.y = lerpf(_fill.scale.y, maxf(0.01, f), 0.1)
	_fill.visible = n > 0

## Waste Intake Chute: contract trucks dump straight into storage (only while playing).
func _intake(delta: float) -> void:
	var rate: float = Game.stats["intake_rate"]
	if rate <= 0.0 or Game.paused_world or not Game.power_on:
		return
	_intake_acc += rate * delta
	while _intake_acc >= 1.0:
		_intake_acc -= 1.0
		var id := Game.roll_loot(0, 1.0, false)
		Game.register_find(id)
		if Game.grindable(id) and ItemDB.rarity_index(id) < 2:
			if space_left() > 0:
				Game.state["storage"].append(id)
		else:
			LooseItem.spawn(get_tree().current_scene, id, global_position + Vector3(randf_range(-1.2, 1.2), 2.2, 2.0), Vector3(0, 1, 1.5))

func space_left() -> int:
	return maxi(0, int(Game.stats["storage_cap"]) - Game.state["storage"].size())

func deposit(ids: Array) -> int:
	var n := mini(ids.size(), space_left())
	for i in n:
		Game.state["storage"].append(ids[i])
	return n

func take(n: int) -> Array:
	var out: Array = []
	var st: Array = Game.state["storage"]
	for i in mini(n, st.size()):
		out.append(st.pop_front())
	return out

func interact_prompt(_player) -> String:
	var inv: int = Game.state["inventory"].filter(func(i): return Game.grindable(i)).size()
	if inv > 0:
		if space_left() == 0:
			return "[color=#c06040]Storage full[/color]"
		return "[E] Store %d item(s)  [color=#807060](%d/%d)[/color]" % [inv, Game.state["storage"].size(), Game.stats["storage_cap"]]
	if Game.state["storage"].size() > 0:
		return "[Hold E] Load your bag from storage"
	return "Storage bin (empty)"

func interact_hold_time(_player) -> float:
	if Game.state["inventory"].filter(func(i): return Game.grindable(i)).size() > 0:
		return 0.0
	if Game.state["storage"].size() > 0:
		return 0.8
	return -1.0

func interact(player) -> void:
	var inv: Array = Game.state["inventory"].filter(func(i): return Game.grindable(i))
	var kept: Array = Game.state["inventory"].filter(func(i): return not Game.grindable(i))
	if inv.size() > 0 or Game.state["inventory"].size() > 0:
		if inv.is_empty():
			return
		var n := deposit(inv)
		Game.state["inventory"] = inv.slice(n) + kept
		Game.inventory_changed.emit()
		player.play_throw()
		Sfx.play_at("drop", global_position + Vector3(0, 1, 0), -4.0)
	else:
		# pull as much as you can carry
		var st: Array = Game.state["storage"]
		var i := 0
		while i < st.size():
			if Game.can_carry(st[i]):
				Game.state["inventory"].append(st[i])
				st.remove_at(i)
			else:
				i += 1
		Game.inventory_changed.emit()
		Sfx.play("rustle", -4.0)
