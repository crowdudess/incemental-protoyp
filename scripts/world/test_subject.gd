class_name TestSubject
extends Node3D
## Observation cell with a restrained test subject. Hold E to inject an untested
## syringe from your bag and see what it does: research payouts, damage, sedation,
## mutation, whispered secrets, lab buffs... or the cure.
## The subject can die. A replacement is wheeled in after a while (active play time only).

const REPLACE_TIME := 45.0

var health := 100.0
var status := "calm"      # calm, agitated, sleep, convulse, mutate, whisper, dead, cured
var _react_t := 0.0
var _sleep_t := 0.0
var _replace_t := 0.0
var _rig: Dictionary
var _body_root: Node3D
var _vitals: Label3D
var _monitor_glow: MeshInstance3D
var _lamp: OmniLight3D
var _mutation := 1.0
var _t := 0.0
var _beep_t := 0.0

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("test_subject")
	_build()

func _build() -> void:
	var c := MF.concrete()
	add_child(MF.box(Vector3(5.0, 0.15, 5.0), c, Vector3(0, 0.07, 0)))
	# chain-link cell walls on three sides, open toward +x
	var cm: StandardMaterial3D = MF.chainlink().duplicate()
	cm.uv1_triplanar = false
	cm.uv1_scale = Vector3(12, 7, 1)
	for w in [[Vector3(0, 1.4, -2.5), 0.0], [Vector3(0, 1.4, 2.5), 0.0], [Vector3(-2.5, 1.4, 0), PI / 2]]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(5.0, 2.8)
		q.mesh = qm
		q.material_override = cm
		q.position = w[0]
		q.rotation.y = w[1]
		add_child(q)
	for p in [Vector3(-2.5, 1.5, -2.5), Vector3(-2.5, 1.5, 2.5), Vector3(2.5, 1.5, -2.5), Vector3(2.5, 1.5, 2.5)]:
		add_child(MF.box(Vector3(0.12, 3.0, 0.12), MF.rust(), p))
	add_child(MF.box(Vector3(5.1, 0.1, 5.1), MF.metal(), Vector3(0, 3.0, 0)))
	var sign := MF.sign_board("OBSERVATION CELL\nSUBJECT 0417\nDO NOT FEED", 1.8, 0.9, Color("8a1a14"), Color("e8d8b0"))
	sign.position = Vector3(-2.4, 2.3, 0)
	sign.rotation.y = PI / 2
	add_child(sign)
	# restraint chair
	var chair := Node3D.new()
	chair.position = Vector3(-0.6, 0.15, 0)
	chair.rotation.y = PI / 2  # faces +x (toward the open side)
	add_child(chair)
	var steel := MF.mat(Color("6a6e70"), 0.4, 0.7)
	chair.add_child(MF.box(Vector3(0.7, 0.1, 0.65), steel, Vector3(0, 0.5, 0)))
	chair.add_child(MF.box(Vector3(0.7, 1.1, 0.1), steel, Vector3(0, 1.05, -0.32)))
	for x in [-0.3, 0.3]:
		for z in [-0.28, 0.28]:
			chair.add_child(MF.box(Vector3(0.06, 0.5, 0.06), steel, Vector3(x, 0.25, z)))
		chair.add_child(MF.box(Vector3(0.08, 0.08, 0.55), steel, Vector3(x * 1.25, 0.8, 0.0)))
	# the subject: pale, grey-green, in a hospital gown, strapped down
	_body_root = Node3D.new()
	chair.add_child(_body_root)
	_rig = MF.worker(Color("8a9a8c"))
	var r: Node3D = _rig["root"]
	_body_root.add_child(r)
	r.position = Vector3(0, -0.35, 0.05)
	# remove the hazmat visor & mask: this is a patient, not a worker
	for ch in r.get_children():
		if ch is MeshInstance3D and ch.position.y > 1.5 and ch.position.z > 0.1:
			ch.visible = false
	var skin := MF.mat(Color("7a8a72"), 0.9)
	var head := MF.sphere(0.16, skin, Vector3(0, 1.62, 0.02))
	r.add_child(head)
	for ex in [-0.06, 0.06]:
		r.add_child(MF.sphere(0.025, MF.mat(Color("d0d8a0"), 0.3, 0.0, Color("a0b060"), 0.6), Vector3(ex, 1.65, 0.15)))
	_rig["leg_l"].rotation.x = -PI / 2
	_rig["leg_r"].rotation.x = -PI / 2
	for strap_y in [0.95, 1.25]:
		r.add_child(MF.box(Vector3(0.5, 0.06, 0.5), MF.mat(Color("3a2a1a"), 0.9), Vector3(0, strap_y, 0)))
	# vitals monitor
	var mon := Node3D.new()
	mon.position = Vector3(0.5, 0.15, -1.6)
	mon.rotation.y = -0.3
	add_child(mon)
	mon.add_child(MF.box(Vector3(0.08, 1.3, 0.08), steel, Vector3(0, 0.65, 0)))
	mon.add_child(MF.box(Vector3(0.7, 0.5, 0.15), MF.mat(Color("2a2a26"), 0.6), Vector3(0, 1.5, 0)))
	_monitor_glow = MF.box(Vector3(0.6, 0.4, 0.02), MF.mat(Color("041a0a"), 0.3, 0.0, Color("1a8a3a"), 0.8), Vector3(0, 1.5, 0.08))
	mon.add_child(_monitor_glow)
	_vitals = MF.label("", 22, Color("6aff9a"), 0)
	_vitals.position = Vector3(0, 1.5, 0.1)
	_vitals.pixel_size = 0.004
	mon.add_child(_vitals)
	# cart of syringes
	add_child(MF.box(Vector3(0.6, 0.05, 0.4), steel, Vector3(0.9, 0.95, 1.4)))
	add_child(MF.box(Vector3(0.05, 0.8, 0.05), steel, Vector3(0.9, 0.55, 1.4)))
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color("c8e8d0")
	_lamp.light_energy = 1.4
	_lamp.omni_range = 6.0
	_lamp.position = Vector3(0, 2.8, 0)
	add_child(_lamp)
	add_child(MF.box(Vector3(1.0, 0.06, 0.1), MF.mat(Color("d0e0d8"), 0.2, 0.0, Color("c0e8d0"), 2.0), Vector3(0, 2.92, 0)))
	# colliders: walls + chair block
	var body := StaticBody3D.new()
	add_child(body)
	for b in [[Vector3(5, 3, 0.2), Vector3(0, 1.5, -2.5)], [Vector3(5, 3, 0.2), Vector3(0, 1.5, 2.5)],
			[Vector3(0.2, 3, 5), Vector3(-2.5, 1.5, 0)], [Vector3(1.0, 1.6, 1.0), Vector3(-0.6, 0.8, 0)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[0]
		cs.shape = bs
		cs.position = b[1]
		body.add_child(cs)

# ---------------- interaction ----------------
func _next_serum() -> String:
	var best := ""
	var best_r := -1
	for id in Game.state["inventory"]:
		if SerumDB.is_testable(id):
			var r := ItemDB.rarity_index(id)
			if r > best_r:
				best_r = r
				best = id
	return best

func _serum_count() -> int:
	return Game.state["inventory"].filter(func(i): return SerumDB.is_testable(i)).size()

func interact_prompt(_player) -> String:
	if status == "dead":
		return "[color=#c06040]Subject deceased. Replacement arrives in %ds.[/color]" % int(REPLACE_TIME - _replace_t)
	if status == "cured":
		return "[color=#40ffb0]Subject 0417 - recovered.[/color]"
	if _sleep_t > 0.0:
		return "[color=#807060]Subject sedated (%ds). Health %d%%[/color]" % [int(_sleep_t), int(health)]
	var id := _next_serum()
	if id == "":
		return "Test subject 0417  [color=#807060](health %d%%) - bring syringes to test[/color]" % int(health)
	return "[Hold E] Inject [color=%s]%s[/color]  [color=#807060](%d syringe(s), health %d%%)[/color]" % [
		ItemDB.rarity_color(id).to_html(false), Game.item_name(id), _serum_count(), int(health)]

func interact_hold_time(_player) -> float:
	if status in ["dead", "cured"] or _sleep_t > 0.0 or _next_serum() == "":
		return -1.0
	return 1.2

func interact(player) -> void:
	var id := _next_serum()
	if id == "":
		return
	Game.state["inventory"].erase(id)
	Game.inventory_changed.emit()
	if player and player.has_method("play_throw"):
		player._play("reach")
	inject(id)

## Applies a serum's effect. Public so the smoke test can drive it.
func inject(id: String) -> Dictionary:
	var fx: Dictionary = SerumDB.EFFECTS[id]
	var was_known := Game.is_known(id)
	Game.state["tests"] += 1
	Game.identify(id)
	Sfx.play_at("pickup", global_position + Vector3(0, 1.2, 0), -2.0)
	var col := ItemDB.rarity_color(id)
	if not was_known and not ItemDB.ITEMS[id].get("always_unknown", false):
		Game.say("Identified: %s is %s" % [ItemDB.ITEMS[id]["unknown"], ItemDB.ITEMS[id]["name"]], col)
	Game.say(fx["text"], Color("d8cfa8"))
	health = clampf(health - float(fx.get("dmg", 0)) + float(fx.get("heal", 0)), 0.0, 100.0)
	status = fx["reaction"]
	_react_t = 6.0
	var pay: float = float(fx.get("pay", 0.0)) * Game.stats["value_mult"] * (2.0 if Game.value_buff > 0.0 else 1.0)
	if pay > 0.0:
		Game.add_money(pay)
		Game.say("Research payout: +%s" % Game.money_str(pay), Color("9ad070"))
		Sfx.play("cash", -4.0, 0.0)
	if fx.has("sleep"):
		_sleep_t = fx["sleep"]
	if fx.has("buff"):
		Game.value_buff = maxf(Game.value_buff, fx["buff"])
	if fx.has("signal"):
		Game.state["restricted_searches"] += int(fx["signal"])
		Game.say("Cure signal strengthened.", Color("40ffb0"))
	if fx.get("note", false):
		var n := Game.reveal_next_note()
		if n >= 0:
			Game.say("The subject whispers: \"%s...\"" % LoreDB.NOTES[n]["title"], Color("c0a0ff"))
			Game.say("Recovered document: %s (see terminal > RECORDS)" % LoreDB.NOTES[n]["title"], Color("40ffb0"))
		else:
			Game.say("The subject whispers nothing you haven't heard before.", Color("807060"))
	if status == "mutate":
		_mutation = minf(1.8, _mutation + 0.15)
		_rig["arm_r"].scale = Vector3(1.0, _mutation, 1.0)
	if status in ["convulse", "mutate"]:
		Sfx.play_at("creak", global_position + Vector3(0, 1, 0), 0.0, 0.3)
		Sfx.play("heartbeat", -4.0, 0.0)
	if fx.get("cure", false):
		status = "cured"
		health = 100.0
		Sfx.play("discover3", 0.0, 0.0)
		Game.confirm_cure()
	elif health <= 0.0:
		_die()
	return fx

func _die() -> void:
	status = "dead"
	_replace_t = 0.0
	Game.state["subjects_lost"] += 1
	Sfx.play_at("drop", global_position + Vector3(0, 1, 0), 0.0, 0.0)
	Game.say("Subject 0417 has flatlined. A replacement will be wheeled in.", Color("d06040"))

# ---------------- animation ----------------
func _process(delta: float) -> void:
	if Game.paused_world:
		return
	_t += delta
	if _sleep_t > 0.0:
		_sleep_t -= delta
		if _sleep_t <= 0.0 and status == "sleep":
			status = "calm"
	if _react_t > 0.0:
		_react_t -= delta
		if _react_t <= 0.0 and status in ["agitated", "convulse", "mutate", "whisper"]:
			status = "calm"
	if status == "dead":
		_replace_t += delta
		if _replace_t >= REPLACE_TIME:
			health = 100.0
			status = "calm"
			_mutation = 1.0
			_rig["arm_r"].scale = Vector3.ONE
			Game.say("A new test subject has been strapped into the chair.", Color("a09070"))
	elif status != "cured":
		health = minf(100.0, health + delta * 0.3)  # slow recovery
	_animate(delta)
	_update_vitals(delta)

func _animate(delta: float) -> void:
	var root: Node3D = _rig["root"]
	var shake := Vector3.ZERO
	var head_tilt := 0.0
	var arms := 0.0
	match status:
		"agitated":
			shake = Vector3(sin(_t * 31.0), 0, cos(_t * 23.0)) * 0.03
			arms = sin(_t * 18.0) * 0.4
		"convulse", "mutate":
			shake = Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)) * 0.05
			arms = randf_range(-0.6, 0.6)
			head_tilt = randf_range(-0.4, 0.4)
		"sleep":
			head_tilt = 0.6
		"dead":
			head_tilt = 0.9
		"whisper":
			head_tilt = sin(_t * 2.0) * 0.15
		"cured":
			head_tilt = -0.1
		_:
			head_tilt = sin(_t * 0.7) * 0.08  # breathing, watching you
			shake = Vector3(0, sin(_t * 1.4) * 0.006, 0)
	root.position = root.position.lerp(Vector3(0, -0.35, 0.05) + shake, minf(1.0, delta * 20.0))
	root.rotation.x = lerpf(root.rotation.x, head_tilt * 0.3, delta * 6.0)
	_rig["arm_l"].rotation.x = -0.9 + arms
	_rig["arm_r"].rotation.x = -0.9 - arms
	_lamp.light_color = Color("ff5040") if status in ["convulse", "mutate", "dead"] and fmod(_t, 0.6) < 0.3 else (Color("80ffc0") if status == "cured" else Color("c8e8d0"))
	_lamp.light_energy = 0.0 if not Game.power_on else 1.4

func _update_vitals(delta: float) -> void:
	var bpm := 72
	match status:
		"agitated": bpm = 165
		"convulse", "mutate": bpm = 190 + randi() % 30
		"sleep": bpm = 48
		"dead": bpm = 0
		"cured": bpm = 64
	_vitals.text = "SUBJECT 0417\nHR %s\nHEALTH %d%%\n%s" % ["---" if bpm == 0 else str(bpm), int(health), status.to_upper()]
	_vitals.modulate = Color("ff4a3a") if health < 30.0 or status == "dead" else (Color("40ffb0") if status == "cured" else Color("6aff9a"))
	if bpm > 0:
		_beep_t -= delta
		if _beep_t <= 0.0:
			_beep_t = 60.0 / bpm
			if Game.state.get("play_time", 0.0) > 0.0 and get_viewport().get_camera_3d() and get_viewport().get_camera_3d().global_position.distance_to(global_position) < 9.0:
				Sfx.play_at("beep", global_position + Vector3(0.5, 1.5, -1.6), -22.0, 0.0, 10.0)
