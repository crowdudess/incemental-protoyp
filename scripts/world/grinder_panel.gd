class_name GrinderPanel
extends Node3D
## Physical control panel next to the grinder: live status readout and jam clearing.

var grinder: Grinder
var _screen: Label3D
var _lamp: MeshInstance3D
var _t := 0.0

func _ready() -> void:
	add_to_group("interactable")
	add_child(MF.box(Vector3(0.12, 1.0, 0.12), MF.metal(), Vector3(0, 0.5, 0)))
	add_child(MF.box(Vector3(1.0, 0.8, 0.25), MF.green_metal(), Vector3(0, 1.3, 0)))
	add_child(MF.box(Vector3(0.85, 0.5, 0.02), MF.mat(Color("041a0a"), 0.3, 0.0, Color("0a3a1a"), 0.6), Vector3(0, 1.35, 0.13)))
	_screen = MF.label("", 26, Color("5aff8a"), 0)
	_screen.position = Vector3(0, 1.35, 0.15)
	_screen.width = 160.0
	_screen.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_screen.pixel_size = 0.0045
	add_child(_screen)
	_lamp = MF.sphere(0.06, MF.mat(Color("40ff60"), 0.3, 0.0, Color("40ff60"), 3.0), Vector3(0.38, 1.62, 0.13))
	add_child(_lamp)
	var lever := MF.box(Vector3(0.05, 0.3, 0.05), MF.mat(Color("a02020")), Vector3(-0.35, 1.75, 0.1))
	add_child(lever)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.0, 1.7, 0.3)
	cs.shape = bs
	cs.position.y = 0.85
	body.add_child(cs)
	add_child(body)

func _process(delta: float) -> void:
	_t += delta
	if _t < 0.25:
		return
	_t = 0.0
	var st: Dictionary = Game.stats
	var status := "RUNNING"
	if not Game.power_on:
		status = "NO POWER"
	elif grinder.jammed:
		status = "!! JAMMED !!"
	_screen.text = "UNIT 01  %s\nQUEUE %d/%d  CH %d\nSPEED x%.2f\nPOWER %.0f/%.0fkW\n%s/s" % [
		status, grinder.queue.size(), st["input_cap"], st["chambers"], st["grind_speed"],
		st["power_draw"], st["power_cap"], Game.money_str(Game.earn_rate)]
	var c := Color("40ff60") if grinder.running() else Color("ff3020")
	(_lamp.material_override as StandardMaterial3D).emission = c
	_screen.modulate = Color("5aff8a") if Game.power_on else Color("1a3a1a")

func interact_prompt(_player) -> String:
	if grinder.jammed:
		return "[Hold E] [color=#ff6040]Clear the jam[/color]"
	return "Grinder control panel"

func interact_hold_time(_player) -> float:
	return 3.0 if grinder.jammed else -1.0

func interact(_player) -> void:
	if grinder.jammed:
		grinder.unjam()
