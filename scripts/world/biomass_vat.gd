class_name BiomassVat
extends Node3D
## The only way to get help down here: grow it. Every helper takes 6 pieces, organs and rusted
## machine parts (see "parts" in UpgradeDB). Drop them into this glass vat of red fluid. When
## the last piece goes in, the mass inside starts to beat, and a few seconds later something
## climbs out and goes to work. E on the vat picks what it grows next.
## Anything the recipe doesn't need is spat back out.

const RADIUS := 0.8
const TOP := 1.3              # rim height: drop things in from the edge (G) or throw them
const GESTATION := 8.0
const ROLES := ["collectors", "feeders", "sorters", "mechanics"]
const ROLE_WORDS := {"collectors": "COLLECTOR - digs and hauls finds to storage",
	"feeders": "LOADER - carries storage to the shredder", "sorters": "SORTER - works the sorting table",
	"mechanics": "MECHANIC - fixes jams and generators"}

var _mass: MeshInstance3D
var _fluid: MeshInstance3D
var _glow: OmniLight3D
var _label: Label3D
var _mouth: Area3D
var _gestating := -1.0
var _beat_t := 0.0
var _check_t := 0.0
var _bubble_t := 0.0
var _reject_t := 0.0
var _time := 0.0

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("vat")
	var steel := MF.metal()
	var dark := MF.mat(Color("1a1a18"), 0.6, 0.4)
	# base, hazard band, feet, pipes
	add_child(MF.cyl(RADIUS + 0.12, RADIUS + 0.18, 0.32, steel, Vector3(0, 0.16, 0), 20))
	add_child(MF.cyl(RADIUS + 0.19, RADIUS + 0.19, 0.08, MF.hazard(), Vector3(0, 0.26, 0), 20))
	for a in [0.4, 2.5, 4.6]:
		var pipe := MF.cyl(0.06, 0.06, 1.3, dark, Vector3(cos(a) * (RADIUS + 0.12), 0.95, sin(a) * (RADIUS + 0.12)), 8)
		add_child(pipe)
	var hose := MF.cyl(0.07, 0.07, 2.2, MF.rust(), Vector3(-RADIUS - 0.4, 0.07, 0.3), 8)
	hose.rotation.z = PI / 2
	add_child(hose)
	# the tank: glass walls, red fluid, and the thing growing in it
	add_child(MF.cyl(RADIUS, RADIUS, TOP - 0.32, MF.glass(Color("e0c0b8"), 0.12, 0.0), Vector3(0, 0.32 + (TOP - 0.32) / 2.0, 0), 24))
	_fluid = MF.cyl(RADIUS - 0.04, RADIUS - 0.04, 0.8, MF.glass(Color("8a0c08"), 0.62, 0.9), Vector3(0, 0.72, 0), 24)
	add_child(_fluid)
	_mass = MF.lumpy(0.45, 0.4, 913, MF.wet(Color("9a4a44"), 0.25), 0.5)
	_mass.position = Vector3(0, 0.45, 0)
	_mass.scale = Vector3.ONE * 0.2
	add_child(_mass)
	# steel rim, in segments so it stays open on top
	for i in 16:
		var a := TAU * i / 16.0
		var seg := MF.box(Vector3(0.1, 0.08, 0.34), steel, Vector3(cos(a) * RADIUS, TOP, sin(a) * RADIUS))
		seg.rotation.y = -a
		add_child(seg)
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ff3020")
	_glow.light_energy = 0.8
	_glow.omni_range = 4.5
	_glow.position = Vector3(0, 0.9, 0)
	add_child(_glow)
	var sign := Node3D.new()
	sign.position = Vector3(0, 2.05, -0.2)
	sign.add_child(MF.box(Vector3(1.3, 0.5, 0.04), MF.mat(Color("6a1a14"), 0.85, 0.2)))
	var txt := MF.label("BIOMASS VAT\nFLESH ONLY", 26, Color("e8d8c0"), 0)
	txt.position.z = 0.03
	sign.add_child(txt)
	add_child(sign)
	add_child(MF.box(Vector3(0.06, 1.0, 0.06), steel, Vector3(-0.5, 1.55, -0.25)))
	add_child(MF.box(Vector3(0.06, 1.0, 0.06), steel, Vector3(0.5, 1.55, -0.25)))
	_label = MF.label("", 18, Color("ffb0a0"), 6)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.position = Vector3(0, 1.5, RADIUS + 0.15)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(_label)
	# walls you can't walk through, open on top; a floor at the bottom of the tank
	var body := StaticBody3D.new()
	add_child(body)
	for i in 12:
		var a := TAU * i / 12.0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.12, TOP, 0.46)
		cs.shape = bs
		cs.position = Vector3(cos(a) * RADIUS, TOP / 2.0, sin(a) * RADIUS)
		cs.rotation.y = -a
		body.add_child(cs)
	var fl := CollisionShape3D.new()
	var fb := BoxShape3D.new()
	fb.size = Vector3(RADIUS * 2.0, 0.32, RADIUS * 2.0)
	fl.shape = fb
	fl.position.y = 0.16
	body.add_child(fl)
	# anything that falls into the fluid
	_mouth = Area3D.new()
	_mouth.collision_layer = 0
	_mouth.collision_mask = 4
	var ms := CollisionShape3D.new()
	var mc := CylinderShape3D.new()
	mc.radius = RADIUS - 0.08
	mc.height = TOP - 0.3
	ms.shape = mc
	ms.position.y = 0.3 + (TOP - 0.3) / 2.0
	_mouth.add_child(ms)
	add_child(_mouth)
	_mouth.body_entered.connect(_take)
	if not ROLES.has(recipe()):
		Game.state["vat_recipe"] = "collectors"

func recipe() -> String:
	return str(Game.state.get("vat_recipe", "collectors"))

## Pieces already in the vat.
func parts() -> Array:
	if not Game.state.has("vat_parts"):
		Game.state["vat_parts"] = []
	return Game.state["vat_parts"]

## Pieces the current recipe still needs (repeats included).
func missing() -> Array:
	var need: Array = UpgradeDB.recipe(recipe()).duplicate()
	for p in parts():
		need.erase(p)
	return need

func progress() -> float:
	return float(parts().size()) / maxf(1.0, UpgradeDB.recipe(recipe()).size())

func full(id: String) -> bool:
	return Game.level(id) >= int(UpgradeDB.get_upgrade(id)["max"])

## Does this item go into any helper at all?
static func is_part(id: String) -> bool:
	for r in ROLES:
		if UpgradeDB.recipe(r).has(id):
			return true
	return false

static func role_name(r: String) -> String:
	return ROLE_WORDS[r].split(" - ")[0]

func _take(body: Node) -> void:
	if not (body is LooseItem) or body.is_queued_for_deletion() or body.has_meta("held") or body.has_meta("dissolving"):
		return
	var id: String = body.item_id
	if _gestating >= 0.0 or not missing().has(id):
		body.linear_velocity = Vector3(randf_range(-1, 1), 6.0, 0) + (body.global_position - global_position).normalized() * 2.0
		if _reject_t <= 0.0:
			_reject_t = 2.0
			var why := "Something is already forming."
			if _gestating < 0.0:
				why = ("It already has enough of those for a %s." if UpgradeDB.recipe(recipe()).has(id) else "A %s doesn't need one.") % role_name(recipe()).to_lower()
			Game.say("The vat spits out the %s. %s Still needed: %s" % [Game.item_name(id), why, _missing_text()], Color("c0a060"))
		Sfx.play_at("bubble", global_position + Vector3(0, 1, 0), -6.0, 0.3)
		return
	feed(id)
	body.set_meta("dissolving", true)
	body.remove_from_group("loose_items")
	# it sinks, dissolving
	body.freeze = true
	body.collision_layer = 0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(body, "global_position", global_position + Vector3(randf_range(-0.3, 0.3), 0.4, randf_range(-0.3, 0.3)), 1.4)
	tw.tween_property(body, "scale", Vector3.ONE * 0.05, 1.4)
	tw.chain().tween_callback(body.queue_free)

## Put one piece into the vat (also used by tests and tools). Returns false if not needed.
func feed(id: String) -> bool:
	if not missing().has(id):
		return false
	parts().append(id)
	var left := missing().size()
	if left > 0:
		Game.say("%s into the vat. %d more piece(s): %s" % [Game.item_name(id), left, _missing_text()], Color("c08070"))
	Sfx.play_at("squelch", global_position + Vector3(0, 1, 0), -4.0, 0.2)
	Sfx.play_at("bubble", global_position + Vector3(0, 1, 0), -8.0, 0.3)
	return true

func _missing_text() -> String:
	var counts := {}
	for p in missing():
		counts[p] = counts.get(p, 0) + 1
	var out: Array = []
	for p in counts:
		out.append(("%d x %s" % [counts[p], Game.item_name(p)]) if counts[p] > 1 else Game.item_name(p))
	return ", ".join(out) if not out.is_empty() else "nothing"

func _process(delta: float) -> void:
	if Game.paused_world:
		return
	_time += delta
	_reject_t -= delta
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.5
		for b in _mouth.get_overlapping_bodies():
			_take(b)
	var r := recipe()
	var f := progress()
	# the mass grows with every piece, and beats while something is forming
	var s := 0.2 + f * 0.85
	var beat := 0.0
	if _gestating >= 0.0:
		_gestating += delta
		_beat_t -= delta
		var rate := lerpf(1.1, 0.35, _gestating / GESTATION)
		if _beat_t <= 0.0:
			_beat_t = rate
			Sfx.play_at("heartbeat", global_position + Vector3(0, 1, 0), -2.0 + _gestating, 0.0, 25.0)
		beat = maxf(0.0, 1.0 - (rate - _beat_t) * 6.0) * 0.12
		if _gestating >= GESTATION:
			_birth()
	_mass.scale = Vector3(s * (1.0 + beat), s * (1.0 + beat * 0.6), s * (1.0 + beat))
	_mass.rotation.y += delta * 0.1
	_glow.light_energy = 0.6 + f * 0.6 + beat * 6.0 + sin(_time * 1.3) * 0.1
	_bubble_t -= delta
	if _bubble_t <= 0.0:
		_bubble_t = randf_range(2.0, 6.0) * (0.3 if _gestating >= 0.0 else 1.0)
		Sfx.play_at("bubble", global_position + Vector3(0, 1, 0), -16.0, 0.4, 12.0)
	# start growing when there is enough
	if _gestating < 0.0 and not full(r) and missing().is_empty():
		_gestating = 0.0
		_beat_t = 0.0
		Game.say("The mass in the vat twitches. Then it starts to beat.", Color("ff7060"))
	if full(r):
		_label.text = "%s\n[FULL - E to choose another]" % role_name(r)
	elif _gestating >= 0.0:
		_label.text = "%s\nFORMING... %d%%" % [role_name(r), int(_gestating / GESTATION * 100.0)]
	else:
		_label.text = _checklist()

## "COLLECTOR 4/6" and one line per piece: [x] in the vat, [ ] still needed.
func _checklist() -> String:
	var r := recipe()
	var have: Array = parts().duplicate()
	var lines: Array = ["%s  %d/6" % [role_name(r), parts().size()]]
	for p in UpgradeDB.recipe(r):
		var got: bool = have.has(p)
		if got:
			have.erase(p)
		lines.append("%s %s" % ["[x]" if got else "[ ]", Game.item_name(p)])
	return "\n".join(lines)

func _birth() -> void:
	_gestating = -1.0
	var r := recipe()
	Game.state["vat_parts"] = []
	if not Game.grow(r):
		return
	Sfx.play_at("squelch", global_position + Vector3(0, 1, 0), 4.0, 0.0, 30.0)
	Sfx.play_at("crunch", global_position + Vector3(0, 1, 0), -2.0, 0.2)
	Game.say("Something climbs out of the vat, dripping. A %s. It is yours now." % ROLE_WORDS[r].split(" - ")[0].to_lower(), Color("ff7060"))
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 40
	p.lifetime = 1.2
	p.explosiveness = 0.95
	p.direction = Vector3(0, 1, 0)
	p.spread = 50.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -12, 0)
	var bm := SphereMesh.new()
	bm.radius = 0.03
	bm.height = 0.06
	bm.material = MF.wet(Color("6a0a08"), 0.1)
	p.mesh = bm
	p.position = Vector3(0, TOP, 0)
	add_child(p)
	p.emitting = true
	get_tree().create_timer(1.6).timeout.connect(p.queue_free)
	# move on to something it can still grow, if this kind is now full
	if full(r):
		_next_recipe()

func _next_recipe() -> void:
	var i := ROLES.find(recipe())
	for k in range(1, ROLES.size() + 1):
		var id: String = ROLES[(i + k) % ROLES.size()]
		if not full(id):
			Game.state["vat_recipe"] = id
			break
	# pieces the new recipe can't use float back up out of the vat
	var keep: Array = []
	var need: Array = UpgradeDB.recipe(recipe()).duplicate()
	for p in parts():
		if need.has(p):
			need.erase(p)
			keep.append(p)
		else:
			var li := LooseItem.spawn(get_tree().current_scene, p, global_position + Vector3(randf_range(-0.3, 0.3), TOP + 0.4, RADIUS + 0.5))
			li.linear_velocity = Vector3(randf_range(-1, 1), 3.0, 2.5)
	Game.state["vat_parts"] = keep

# ---- interactable: E picks what grows next ----
func interact_prompt(_player) -> String:
	var r := recipe()
	if _gestating >= 0.0:
		return "[color=#ff7060]Something is forming in the vat...[/color]"
	if full(r):
		return "[E] Grow something else  [color=#807060](no room for more %ss)[/color]" % role_name(r).to_lower()
	return "[E] Change recipe   Growing: [color=#ffb0a0]%s[/color] %d/6   Still needs: [color=#ffb0a0]%s[/color]" % [ROLE_WORDS[r], parts().size(), _missing_text()]

func interact_hold_time(_player) -> float:
	return -1.0 if _gestating >= 0.0 else 0.0

func interact(_player) -> void:
	_next_recipe()
	Sfx.play("click", -6.0)
