class_name BiomassVat
extends Node3D
## Where the monsters you buy at the terminal come from. A glass vat of red fluid with
## something always growing in it. Buy a helper and the mass beats, the fluid sprays, and the
## monster crawls out next to it and goes to work.

const RADIUS := 0.8
const TOP := 1.3              # rim height: drop things in from the edge (G) or throw them

var _mass: MeshInstance3D
var _fluid: MeshInstance3D
var _glow: OmniLight3D
var _birth_t := -1.0
var _bubble_t := 0.0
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
	var txt := MF.label("BIOMASS VAT\nDO NOT TOUCH", 26, Color("e8d8c0"), 0)
	txt.position.z = 0.03
	sign.add_child(txt)
	add_child(sign)
	add_child(MF.box(Vector3(0.06, 1.0, 0.06), steel, Vector3(-0.5, 1.55, -0.25)))
	add_child(MF.box(Vector3(0.06, 1.0, 0.06), steel, Vector3(0.5, 1.55, -0.25)))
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
	Game.upgrade_bought.connect(_on_bought)

const MONSTERS := {"collectors": "collector", "feeders": "loader", "sorters": "sorter", "mechanics": "mechanic"}

func _on_bought(id: String, _level: int) -> void:
	if not MONSTERS.has(id):
		return
	_birth_t = 0.0
	Sfx.play_at("heartbeat", global_position + Vector3(0, 1, 0), 2.0, 0.0, 25.0)
	Sfx.play_at("squelch", global_position + Vector3(0, 1, 0), 4.0, 0.0, 30.0)
	Sfx.play_at("crunch", global_position + Vector3(0, 1, 0), -2.0, 0.2)
	Game.say("Something climbs out of the vat, dripping. A flesh %s. It's yours now." % MONSTERS[id], Color("ff7060"))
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

func _process(delta: float) -> void:
	if Game.paused_world:
		return
	_time += delta
	# the mass breathes slowly, and convulses for a moment when something is born
	var beat := 0.0
	if _birth_t >= 0.0:
		_birth_t += delta
		beat = maxf(0.0, 1.0 - _birth_t) * 0.35 * absf(sin(_birth_t * 14.0))
		if _birth_t > 1.5:
			_birth_t = -1.0
	var breath := sin(_time * 0.9) * 0.04
	var s := 0.75 + breath
	_mass.scale = Vector3(s * (1.0 + beat), s * (1.0 + beat * 0.6), s * (1.0 + beat))
	_mass.rotation.y += delta * 0.1
	_glow.light_energy = 0.9 + beat * 8.0 + sin(_time * 1.3) * 0.15
	_bubble_t -= delta
	if _bubble_t <= 0.0:
		_bubble_t = randf_range(2.0, 6.0)
		Sfx.play_at("bubble", global_position + Vector3(0, 1, 0), -16.0, 0.4, 12.0)

func interact_prompt(_player) -> String:
	var n: int = Game.stats["collectors"] + Game.stats["feeders"] + Game.stats["sorters"] + Game.stats["mechanics"]
	return "Biomass Vat  [color=#807060](%d monster(s) out so far - buy more at the terminal)[/color]" % n

func interact_hold_time(_player) -> float:
	return -1.0

func interact(_player) -> void:
	pass
