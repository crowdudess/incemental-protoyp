class_name SearchContainer
extends GarbagePile
## Event-spawned searchable object (abandoned truck, research container, rare crate,
## mysterious package). Reuses pile logic with its own look and finite contents.

@export var kind := "crate"   # crate | truck | research | package
@export var searches := 3
@export var guaranteed_note := false

func _build() -> void:
	max_contents = searches
	contents = searches
	temporary = true
	var root := Node3D.new()
	add_child(root)
	var col_size := Vector3(1.4, 1.2, 1.0)
	match kind:
		"truck":
			label_name = "Abandoned Truck"
			root.add_child(MF.box(Vector3(2.4, 2.2, 5.0), MF.rust(), Vector3(0, 1.4, -0.8)))
			root.add_child(MF.box(Vector3(2.4, 1.8, 1.8), MF.mat(Color("4a5a5a"), 0.7, 0.4), Vector3(0, 1.2, 2.6)))
			root.add_child(MF.box(Vector3(2.0, 0.6, 0.05), MF.glass(Color("203030"), 0.8), Vector3(0, 1.7, 3.5)))
			for x in [-1.2, 1.2]:
				for z in [-2.4, 0.6, 2.6]:
					var w := MF.cyl(0.45, 0.45, 0.35, MF.mat(Color("141414")), Vector3(x, 0.45, z))
					w.rotation.z = PI / 2
					root.add_child(w)
			var back := MF.box(Vector3(2.2, 2.0, 0.05), MF.mat(Color("0a0a0a")), Vector3(0, 1.4, -3.32))
			root.add_child(back)
			for i in 6:
				var bg := MF.lumpy(0.35, 0.3, i, MF.red_bag(), 0.3)
				bg.position = Vector3(randf_range(-0.8, 0.8), 0.25, -3.6 - randf() * 0.8)
				root.add_child(bg)
			col_size = Vector3(2.4, 2.6, 6.8)
			radius = 3.4
		"research":
			label_name = "Research Container"
			root.add_child(MF.box(Vector3(2.4, 2.4, 4.0), MF.mat(Color("d8d8d0"), 0.6, 0.3), Vector3(0, 1.2, 0)))
			root.add_child(MF.box(Vector3(2.45, 0.3, 4.05), MF.hazard(), Vector3(0, 2.2, 0)))
			var lb := MF.label("HALVORSEN BIOMEDICAL\nCOLD STORAGE", 50, Color("203040"))
			lb.position = Vector3(1.23, 1.3, 0)
			lb.rotation.y = PI / 2
			root.add_child(lb)
			var fog := OmniLight3D.new()
			fog.light_color = Color("80c0ff")
			fog.light_energy = 1.5
			fog.omni_range = 5.0
			fog.position = Vector3(0, 1.0, 2.3)
			root.add_child(fog)
			col_size = Vector3(2.4, 2.4, 4.0)
			radius = 2.4
		"package":
			label_name = "Mysterious Package"
			root.add_child(MF.box(Vector3(0.6, 0.45, 0.5), MF.mat(Color("6a5a3a"), 0.95), Vector3(0, 0.23, 0)))
			root.add_child(MF.box(Vector3(0.62, 0.06, 0.1), MF.mat(Color("2a2a2a")), Vector3(0, 0.46, 0)))
			var tag := MF.label("FOR: WHOEVER FINDS THIS", 30, Color("e0d0b0"))
			tag.position = Vector3(0, 0.3, 0.26)
			root.add_child(tag)
			col_size = Vector3(0.6, 0.45, 0.5)
			radius = 0.6
		_:
			label_name = "Sealed Biohazard Crate"
			root.add_child(MF.box(Vector3(1.4, 1.0, 1.0), MF.mat(Color("a8861c"), 0.7, 0.2), Vector3(0, 0.5, 0)))
			root.add_child(MF.box(Vector3(1.45, 0.15, 1.05), MF.mat(Color("1a1a1a")), Vector3(0, 0.9, 0)))
			var glow := OmniLight3D.new()
			glow.light_color = Color("d8a63a")
			glow.light_energy = 2.5
			glow.omni_range = 6.0
			glow.position = Vector3(0, 1.5, 0)
			root.add_child(glow)
			radius = 1.0
	var marker := OmniLight3D.new()
	marker.light_color = Color("ffe0a0")
	marker.light_energy = 0.6
	marker.omni_range = 4.0
	marker.position.y = 3.0
	add_child(marker)
	_mound = MeshInstance3D.new()  # parent class scales this; keep a dummy
	add_child(_mound)
	_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = col_size
	cs.shape = bs
	cs.position.y = col_size.y / 2.0
	_body.add_child(cs)
	add_child(_body)
	if kind == "truck":
		cs.position.z = -0.1

func interact(player) -> void:
	if guaranteed_note and contents >= 1.0:
		guaranteed_note = false
		contents -= 1.0
		var origin := global_position + Vector3(0, 1.0, 0)
		LooseItem.spawn(get_tree().current_scene, "document", origin, Vector3(0, 3, 0) + (player.global_position - global_position).normalized() * 2.0)
		Game.register_find("document")
		Sfx.play("discover2", -4.0, 0.0)
		if contents < 1.0:
			_vanish()
		return
	super.interact(player)
