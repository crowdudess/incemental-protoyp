extends Node
## Renders a set of in-game screenshots (needs a real renderer, e.g. xvfb + lavapipe).
## Run: xvfb-run godot --path . res://tests/screenshots.tscn -- <out_dir>

var main: Node

func _ready() -> void:
	Game.state = Game.fresh_state({})
	Game.recompute_stats()
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().current_scene = main
	var out := "user://shots"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	DirAccess.make_dir_recursive_absolute(out)
	await _shot(out + "/00_title.png", Vector3(0, 0.2, 15), 0.0, 0.0)
	Game.state["intro_done"] = true
	main.ui._start_game()
	await _wait(1.0)
	var p: Player = main.player
	if args.size() > 1 and args[1] == "helpers":
		await _helper_shots(out)
		get_tree().quit()
		return
	if args.size() > 1 and args[1] == "pit":
		await _pit_shots(out)
		get_tree().quit()
		return
	if args.size() > 1 and args[1] == "plasma":
		await _plasma_shots(out)
		get_tree().quit()
		return
	if args.size() > 1 and args[1] == "ui":
		await _ui_shots(out)
		get_tree().quit()
		return
	if args.size() > 1 and args[1] == "map":
		await _map_shots(out)
		get_tree().quit()
		return
	if args.size() > 1 and args[1] == "menu":
		await _menu_shots(out)
		get_tree().quit()
		return
	await _shot(out + "/01_spawn_grinder.png", Vector3(0, 0.2, 15), 0.0, -0.05)
	await _shot(out + "/02_intake.png", Vector3(-0.8, 0.2, 4.6), 0.1, -0.75)
	var w = get_tree().current_scene
	# the floor is nothing but objects: up close, then a mountain of them
	await _shot(out + "/03_pile.png", Vector3(24, w.height_at(24, 28) + 0.2, 28), 0.3, -0.55)
	var f: JunkField = w.field
	var peak := 0
	for c in f.cnt.size():
		var z := JunkField.Z0 + c / JunkField.W
		if f.cnt[c] > f.cnt[peak]:
			peak = c
	var pk := Vector3(JunkField.X0 + peak % JunkField.W, f.surface_of(peak), JunkField.Z0 + peak / JunkField.W)
	var from := pk + (Vector3(0, 0, 15) - pk).normalized() * 22.0
	from.y = w.height_at(from.x, from.z) + 0.3
	var dir := pk - from
	await _shot(out + "/03f_mountain.png", from, atan2(-dir.x, -dir.z), atan2(dir.y + 4.0, Vector2(dir.x, dir.z).length()))
	# grabbing an organ out of the junk
	p.global_position = Vector3(-24, w.height_at(-24, 24) + 0.3, 24)
	p.rotation.y = 0.6
	p._pitch = -0.2
	p.head.rotation.x = -0.2
	await get_tree().physics_frame
	var heart := LooseItem.spawn(w, "heart", p.camera.global_position - p.camera.global_transform.basis.z * 1.4)
	await get_tree().physics_frame
	p.grab(heart)
	for i in 40:
		await get_tree().physics_frame
	await _shot(out + "/03g_grab.png", p.global_position, 0.6, -0.2, false)
	p.release_held(Vector3.ZERO)
	# sealed medical containers lying on the junk
	var sx := 9.0
	var sz := 20.0
	var sy: float = w.height_at(sx, sz)
	var kinds := ["bodybag", "sharpsbin", "organcooler", "dewar"]
	for i in kinds.size():
		LooseItem.spawn(w, kinds[i], Vector3(sx - 1.5 + i * 1.0, sy + 0.6, sz - 2.2))
	for i in 60:
		await get_tree().physics_frame
	await _shot(out + "/03h_sealed.png", Vector3(sx, sy + 0.4, sz), 0.0, -0.45)
	await _shot(out + "/03b_landfill.png", Vector3(-22, w.height_at(-22, 26) + 0.3, 26), -2.3, -0.02)
	await _shot(out + "/03d_chute.png", Vector3(6, w.height_at(6, 26) + 0.3, 26), 2.71, 0.45)
	await _shot(out + "/03e_platform.png", Vector3(30, w.height_at(30, 30) + 0.3, 30), 0.85, -0.12)
	await _shot(out + "/03c_test_subject.png", Vector3(-9.5, 0.2, 21.5), PI / 2, -0.15)
	# inspect a rare find
	p.global_position = Vector3(0, 0.2, 15)
	p.inspect("specimen", -1)
	await _shot(out + "/04_inspect.png", Vector3(-3, 0.2, 12), 0.6, -0.1, false)
	main.ui._close_inspect()
	# terminal
	main.ui.open_terminal()
	await _shot(out + "/05_terminal.png", Vector3(-4.5, 0.2, 11), 0.0, -0.1, false)
	main.ui._close_all()
	await _menu_shots(out)
	# late game: everything bought
	Game.state["money"] = 1e12
	for i in 60:
		for u in UpgradeDB.UPGRADES:
			Game.try_buy(u["id"])
	for i in 40:
		Game.state["storage"].append("gauze")
	await _wait(12.0)
	await _shot(out + "/06_late_game.png", Vector3(9, 0.2, 16), 0.45, -0.12)
	# a deep hole dug down into the sealed layer
	var hole := Vector3(-30, 0, 30)
	var fld: JunkField = w.field
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var hc := fld.col_at(hole.x + dx, hole.z + dz)
			var depth := 14 - (absi(dx) + absi(dz)) * 2
			for t in depth:
				fld._take(hc)
	await _shot(out + "/07_deep_hole.png", Vector3(hole.x, fld.surface_at(hole.x, hole.z + 3.6) + 0.3, hole.z + 3.6), 0.0, -0.95)
	get_tree().quit()

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

## The flesh monsters you buy.
func _helper_shots(out: String) -> void:
	var w = main
	Game.state["money"] = 1e6
	for id in ["monsters", "monsters", "monsters", "monsters"]:
		Game.try_buy(id)
	await _wait(0.3)
	# freeze them in place in front of the camera for a close look
	var wm: WorkerManager = w.get_node("Workers")
	var all: Array = wm.workers["monster"]
	var spots := [Vector3(3.6, 0, 12.2), Vector3(5.0, 0, 12.8), Vector3(2.4, 0, 13.4), Vector3(4.2, 0, 14.4)]
	for i in all.size():
		all[i].set_process(false)
		all[i].global_position = spots[i % spots.size()]
		all[i].rotation.y = PI * 0.85 + i * 0.4
	all[0]._anim_work = true
	await _shot(out + "/08_helpers.png", Vector3(2.2, 0.2, 9.6), PI * 0.93, -0.32)
	for i in 3:
		LooseItem.spawn(w, ["servo", "piston", "wiring"][i], Vector3(-1.0 + i * 0.5, 0.5, 10.6))
	await _wait(1.0)
	await _shot(out + "/09b_parts.png", Vector3(-0.5, 0.2, 12.0), 0.0, -0.75)

## Waste dropped into the shredder pit: falling, then being chewed up.
func _pit_shots(out: String) -> void:
	var p: Player = main.player
	p.global_position = Vector3(1.2, 0.2, 4.2)
	p.rotation.y = 0.25
	p._pitch = -0.85
	p.head.rotation.x = -0.85
	var ids := ["intestine", "liver", "gauze", "brain", "meds", "heart", "lung", "tubing", "stomach", "pillbottle"]
	for i in ids.size():
		LooseItem.spawn(main, ids[i], Vector3(randf_range(-1.2, 1.2), 1.2 + i * 0.25, randf_range(-0.6, 1.6)))
	for i in 20:
		await get_tree().physics_frame
	await _shot(out + "/02b_falling.png", Vector3.ZERO, 0.0, 0.0, false)
	await _wait(1.2)
	await _shot(out + "/02c_shredding.png", Vector3.ZERO, 0.0, 0.0, false)

## Plasma blood: tanks, hoses, a can in your hands, the generator on overdrive, saws, the hide belt.
func _plasma_shots(out: String) -> void:
	await _shot(out + "/10a_tank_pad.png", Vector3(9.0, 0.2, 1.5), -1.1, -0.12)
	Game.state["money"] = 1e9
	main.player.open_terminal()
	await _wait(0.3)
	main.ui._term_tabs.current_tab = 5
	await _shot(out + "/05d_terminal_plasma.png", Vector3.ZERO, 0.0, 0.0, false)
	main.ui._close_all()
	await _wait(0.3)
	for id in ["grindSpeed", "hopper", "blades", "plasmaTanks", "plasmaTanks", "plasmaTanks", "plasmaTanks", "plasmaDrain", "plasmaCans", "plasmaCans", "plasmaCans", "autoFeed", "feederLine", "plasmaTubing", "extraBlades", "extraBlades", "extraBlades", "extraBlades", "streak"]:
		Game.try_buy(id)
	Game.state["plasma"] = 150.0
	Game.state["gen_fuel"] = 22.0
	await _wait(2.5)
	await _shot(out + "/10_plasma_tanks.png", Vector3(8.0, 0.2, 2.0), -1.0, -0.12)
	var p: Player = main.player
	var can: LooseItem = main.plasma_tanks.cans()[0]
	can.set_can_liters(7.0)
	p.global_position = Vector3(11.0, 0.2, -1.6)
	p.rotation.y = -PI / 2 + 0.25
	p._pitch = -0.1
	p.head.rotation.x = -0.1
	await _wait(0.2)
	p.grab(can)
	await _wait(1.0)
	await _shot(out + "/11_plasma_can.png", Vector3.ZERO, 0.0, 0.0, false)
	p.release_held(Vector3.ZERO)
	await _shot(out + "/12_generator_overdrive.png", Vector3(-6.5, 0.2, 4.5), 0.74, -0.14)
	for li in main.get_tree().get_nodes_in_group("loose_items"):
		if li.global_position.distance_to(main.grinder.global_position) < 3.5:
			li.queue_free()
	main.grinder.add_items(["heart", "liver", "bloodbag"])
	await _wait(0.3)
	await _shot(out + "/13_extra_blades.png", Vector3(0.0, 0.2, 2.9), 0.0, -1.2)
	Game.state["storage"] = ["gauze", "kidney", "meds", "liver", "tubing", "heart", "syringe", "lung"]
	await _wait(1.5)
	await _shot(out + "/14_hide_belt.png", Vector3(1.6, 0.2, 5.6), -0.75, -0.3)

## The map: a labelled top-down plan of the whole cave and of the platform, angled
## bird's-eye views, and a few walks around the platform at eye height. The overhead
## shots get extra light and no fog so the layout can be read; the eye-height ones are
## lit as in the game.
func _map_shots(out: String) -> void:
	var w = main
	Game.state["money"] = 1e9
	for id in ["plasmaTanks", "plasmaTanks", "plasmaTanks", "plasmaDrain", "plasmaCans", "plasmaCans", "hopper", "autoFeed",
			"conveyor", "feederLine", "plasmaTubing", "storage", "generators", "monsters", "monsters", "monsters", "lighting"]:
		Game.try_buy(id)
	Game.state["money"] = 2400.0
	Game.state["plasma"] = 120.0
	Game.state["gen_fuel"] = 18.0
	w.field.set_view_range(400.0)
	await _wait(2.0)
	# eye-height walk first, while the cave is lit as in the game
	await _shot(out + "/36_walk_spawn.png", Vector3(0, 0.2, 18.5), 0.0, -0.12)
	await _shot(out + "/37_walk_machines.png", Vector3(-6.0, 0.2, 13.0), 0.46, -0.12)
	await _shot(out + "/38_walk_tanks.png", Vector3(4.0, 0.2, -6.5), -2.0, -0.1)
	await _shot(out + "/39_walk_edge.png", Vector3(-17.5, 0.2, 24.0), 2.4, -0.05)
	main.ui.visible = false
	var env: Environment = w._env
	env.fog_enabled = false
	env.volumetric_fog_enabled = false
	env.ambient_light_energy = 1.2
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.15, 0.5, 0)
	sun.light_energy = 1.3
	sun.light_color = Color("e0d8c0")
	sun.shadow_enabled = false   # the concrete ceiling would block it
	w.add_child(sun)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.current = true
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.near = 0.05
	cam.far = 120.0
	var tags: Array = []
	var tag := func(text: String, pos: Vector3, px: float) -> void:
		var l := Label3D.new()
		l.text = text
		l.font_size = 64
		l.outline_size = 18
		l.pixel_size = px
		l.modulate = Color("f0d890")
		l.outline_modulate = Color(0, 0, 0, 0.9)
		l.no_depth_test = true
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = pos + Vector3(0, 6, 0)
		w.add_child(l)
		tags.append(l)
	# the whole cave
	cam.size = (w.CAVE_Z_MAX - w.CAVE_Z_MIN) + 4.0
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(-PI / 2, 0, 0)), Vector3(0, 27, (w.CAVE_Z_MAX + w.CAVE_Z_MIN) / 2.0))
	await _shot(out + "/30_map_cave.png", Vector3.ZERO, 0.0, 0.0, false)
	for t in [["PLATFORM", Vector3(-2, 0, 8)], ["CHUTE\n(you fell in here)", w.CHUTE], ["JUNK MOUNTAINS", Vector3(-42, 0, -20)],
			["JUNK MOUNTAINS", Vector3(42, 0, -20)], ["LANDFILL", Vector3(-30, 0, 34)], ["LANDFILL", Vector3(32, 0, 34)],
			["DEEP PILES", Vector3(0, 0, -38)]]:
		tag.call(t[0], t[1], 0.045)
	await _shot(out + "/30b_map_cave_labelled.png", Vector3.ZERO, 0.0, 0.0, false)
	for t in tags:
		t.queue_free()
	tags.clear()
	# the platform up close
	cam.size = 40.0
	cam.global_transform = Transform3D(Basis.from_euler(Vector3(-PI / 2, 0, 0)), Vector3(-2, 22, 8.5))
	await _shot(out + "/31_map_platform.png", Vector3.ZERO, 0.0, 0.0, false)
	for t in [["GRINDER", Vector3(0, 0, -1.5)], ["STORAGE", w.storage.global_position + Vector3(1.6, 0, 0)],
			["GENERATOR", w.generator.global_position], ["PLASMA TANKS", Vector3(13.2, 0, -4.5)],
			["TERMINAL", Vector3(-4.5, 0, 9)], ["MAINTENANCE", Vector3(-12, 0, 13)], ["TEST SUBJECT", w.subject.global_position],
			["SORTING TABLE", w.sorting_table_pos], ["YOU START HERE", Vector3(0, 0, 15.5)], ["MONSTER PEN", w.worker_spawn]]:
		tag.call(t[0], t[1], 0.016)
	await _shot(out + "/31b_map_platform_labelled.png", Vector3.ZERO, 0.0, 0.0, false)
	for t in tags:
		t.queue_free()
	# angled bird's-eye views
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 62.0
	for v in [["32_birdseye_south", Vector3(-16, 22, 46), Vector3(-2, 0, 6)],
			["33_birdseye_north", Vector3(6, 22, -40), Vector3(-2, 0, 10)],
			["34_birdseye_west", Vector3(-50, 20, 10), Vector3(0, 0, 8)],
			["35_birdseye_platform", Vector3(18, 12, 26), Vector3(-3, 0, 6)]]:
		cam.look_at_from_position(v[1], v[2])
		await _shot(out + "/" + v[0] + ".png", Vector3.ZERO, 0.0, 0.0, false)

## The interface: HUD with prompt, streak and toasts; the terminal; the bag; the pause menu.
func _ui_shots(out: String) -> void:
	Game.state["money"] = 48250.0
	for id in ["plasmaTanks", "plasmaDrain", "plasmaCans", "grindSpeed", "grindSpeed", "blades", "extraBlades", "streak", "streak",
			"searchSpeed", "carry", "gear", "gear", "storage", "generators", "monsters", "monsters", "hopper"]:
		Game.try_buy(id)
	Game.state["money"] = 12840.0
	Game.state["plasma"] = 37.5
	Game.state["gen_fuel"] = 14.0
	for id in ["kidney", "heart", "gauze", "gauze", "syringe", "meds", "liver"]:
		Game.state["inventory"].append(id)
	Game.state["storage"] = ["gauze", "gauze", "meds", "tubing", "kidney", "lung"]
	main.grinder.add_items(["gauze", "meds", "tubing"])
	for i in 4:
		Game.streak_hit()
	Game.say("Purchased: Buy Plasma Tank (Lv 1)", Color("6aff9a"))
	Game.say("Inside: Human Heart", Color("4f8fc0"))
	Game.say("Plasma blood runs off the cutters into the pit. Buy a Plasma Tank and the Grinder Drain Line to keep it.", Color("ff7070"))
	await _shot(out + "/20_hud.png", Vector3(-0.8, 0.2, 5.4), 0.05, -0.55)
	main.player.open_terminal()
	main.ui._term_tabs.current_tab = 0
	await _wait(0.2)
	main.ui._tree.select("extraBlades")
	await _shot(out + "/24_upgrade_tree.png", Vector3.ZERO, 0.0, 0.0, false)
	main.ui._term_tabs.current_tab = 2
	await _shot(out + "/21_terminal.png", Vector3.ZERO, 0.0, 0.0, false)
	main.ui._close_all()
	main.ui._open_inventory()
	main.ui._inv_list.select(1)
	main.ui._inv_select(1)
	await _shot(out + "/22_inventory.png", Vector3.ZERO, 0.0, 0.0, false)
	main.ui._close_all()
	main.ui._toggle_pause()
	await _shot(out + "/23_pause.png", Vector3.ZERO, 0.0, 0.0, false)
	main.ui._toggle_pause()

## The pause menu: the Graphics and Controls tabs.
func _menu_shots(out: String) -> void:
	main.ui._toggle_pause()
	main.ui._pause_tabs.current_tab = 1
	await _shot(out + "/05b_settings.png", Vector3.ZERO, 0.0, 0.0, false)
	main.ui._pause_tabs.current_tab = 2
	await _shot(out + "/05c_controls.png", Vector3.ZERO, 0.0, 0.0, false)
	main.ui._toggle_pause()

func _shot(path: String, pos: Vector3, yaw: float, pitch: float, move := true) -> void:
	var p: Player = main.player
	if move:
		p.global_position = pos
		p.rotation.y = yaw
		p._pitch = pitch
		p.head.rotation.x = pitch
	for i in 30:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("saved ", path)
