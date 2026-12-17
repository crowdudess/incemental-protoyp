extends Node
## Headless smoke test: drives the real game through its core loop.
## Run: godot --headless --path . res://tests/smoke_test.tscn

var main: Node
var fails := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		fails += 1
		print("  FAIL ", msg)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _ready() -> void:
	Game.state = Game.fresh_state({})
	Game.recompute_stats()
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	await frames(3)
	get_tree().current_scene = main
	await run()

func run() -> void:
	print("== boot")
	var ui = main.ui
	var player: Player = main.player
	check(ui.is_modal(), "title card shown at start")
	check(player.global_position.y > 20.0, "intro: player starts inside the chute (y=%.1f)" % player.global_position.y)
	ui._start_game()
	await frames(2)
	check(not Game.paused_world, "world running after start")
	var t0 := 0
	while not Game.state["intro_done"] and t0 < 600:
		await get_tree().physics_frame
		t0 += 1
	check(Game.state["intro_done"], "intro: survived the fall down the chute (landed at y=%.1f)" % player.global_position.y)
	print("== the pit")
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var walkable := 0
	var probes := 0
	for x in range(-50, 51, 10):
		for z in range(-40, 51, 10):
			probes += 1
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 29, z), Vector3(x, -35, z), 1)
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty() and hit["position"].y > -4.0:
				walkable += 1
	check(walkable == probes, "junk floor is solid everywhere (%d/%d probes)" % [walkable, probes])
	check(main.get_node("BigProps").get_child_count() > 500, "big walkable props placed (%d nodes)" % main.get_node("BigProps").get_child_count())
	var roof: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(20, 5, 0), Vector3(20, 60, 0), 1))
	check(not roof.is_empty() and roof["position"].y > 25.0, "underground: there is a ceiling overhead")
	player.global_position = Vector3(0, 0.5, 14)
	player.velocity = Vector3.ZERO
	await frames(5)
	var field: JunkField = main.field
	var hi := -99.0
	var lo := 99.0
	for c in field.cnt.size():
		hi = maxf(hi, field.surface_of(c))
		lo = minf(lo, field.surface_of(c))
	check(hi > 12.0, "mountains of objects rise high (peak y=%.1f)" % hi)
	check(field.cnt[field.col_at(20, 20)] > 40, "the floor is objects stacked %d layers deep" % field.cnt[field.col_at(20, 20)])

	print("== digging the object floor")
	var dig := Vector3(24, 0, 28)
	for t in 40:
		var cc := field.col_at(dig.x, dig.z)
		if field.can_dig(cc) == "":
			break
		dig.x += 1.0
	var col := field.col_at(dig.x, dig.z)
	var h0 := field.surface_of(col)
	player.global_position = Vector3(dig.x + 1.5, h0 + 0.5, dig.z)
	player._ray_hit_point = Vector3(dig.x, h0, dig.z)
	var pile := Node3D.new()
	add_child(pile)
	pile.global_position = Vector3(dig.x, h0, dig.z)
	var before := get_tree().get_nodes_in_group("loose_items").size()
	for i in 6:
		field.interact(player)
	await frames(5)
	var after := get_tree().get_nodes_in_group("loose_items").size()
	check(after >= before + 6, "digging pops out physical items (%d -> %d)" % [before, after])
	check(Game.state["searches"] == 6, "search counter")
	check(field.surface_of(col) < h0 - 2.9, "the stack dropped as you dug (%.1f -> %.1f)" % [h0, field.surface_of(col)])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ray: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(dig.x, 30, dig.z), Vector3(dig.x, -35, dig.z), 1))
	check(not ray.is_empty() and absf(ray["position"].y - field.surface_of(col)) < 0.4, "collision follows the dug surface")
	# depth makes finds better, organs come out of organ objects
	var organs := 0
	var tried := 0
	for c in range(col, col + 400):
		if field.can_dig(c) == "" and field._kind_at(c) in JunkKit.ORGANS:
			tried += 1
			if ItemDB.ITEMS[field._roll(c, false)]["cat"] == "Organs":
				organs += 1
	check(tried > 0 and organs >= tried * 0.8, "organ objects yield organs (%d/%d)" % [organs, tried])
	field.orig[col] += 60
	var luck_deep := 0.0
	var luck_top := 0.0
	for t in 3000:
		luck_deep += ItemDB.rarity_index(field._roll(col, false))
	field.orig[col] -= 60
	for t in 3000:
		luck_top += ItemDB.rarity_index(field._roll(col, false))
	check(luck_deep > luck_top, "deeper digging finds rarer things (%.2f vs %.2f avg rarity)" % [luck_deep / 3000.0, luck_top / 3000.0])
	var deep_c := field.col_at(-30, 30)
	var deep_n0 := field.cnt[deep_c]
	field.cnt[deep_c] = field.orig[deep_c] - int(JunkField.DEEP_TIER / JunkField.LAYER)
	check(field.tier_of(deep_c) == 1, "6 m down you reach the sealed deep layer")
	check(field.can_dig(deep_c) != "", "the sealed layer needs Deep Clearance")
	player.global_position = Vector3(-30, field.surface_at(-30, 34) - 2.0, 34)
	player.velocity = Vector3.ZERO
	await get_tree().physics_frame
	await frames(3)
	check(player.global_position.y > field.surface_at(-30, 34) - 0.7, "buried under junk, you get lifted back on top")
	# sealed medical containers spill their contents
	var bag := LooseItem.spawn(main, "bodybag", Vector3(-30, field.surface_at(-30, 40) + 1.0, 40))
	await frames(2)
	check(bag.interact_hold_time(player) > 0.0 and bag.interact_prompt(player).contains("Unzip"), "body bags are unzipped with a hold")
	var spilled: Array = bag.crack_open()
	check(spilled.size() == 3 and spilled.all(func(i): return ItemDB.ITEMS[i]["cat"] == "Organs"), "body bag spills organs (%s)" % [spilled])
	var dw := LooseItem.spawn(main, "dewar", Vector3(-28, field.surface_at(-28, 40) + 1.0, 40))
	await frames(2)
	var frozen: Array = dw.crack_open()
	check(frozen.size() == 4 and not frozen.has("cure"), "cryogenic dewar yields 4 finds and never the cure")
	field.set_view_range(50.0)
	field.set_view_range(75.0)

	print("== settings / unstuck")
	Settings.set_v("fov", 90.0)
	check(is_equal_approx(player.camera.fov, 90.0), "FOV setting reaches the camera")
	Settings.set_v("view_range", 50.0)
	check(is_equal_approx(field.view_range, 50.0), "render distance setting reaches the junk field")
	Settings.set_v("vol_sfx", 0.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "effects volume 0 mutes the SFX bus")
	Settings.set_v("shadows", 0)
	check(get_tree().root.positional_shadow_atlas_size == 0, "shadows off empties the shadow atlas")
	Settings.set_v("ssao", false)
	check(not main._env.ssao_enabled, "SSAO toggle reaches the environment")
	var gkey := InputEventKey.new()
	gkey.physical_keycode = KEY_G
	Settings.rebind("flashlight", gkey)
	check(Settings.bind_label("flashlight") == "G", "flashlight rebound to G")
	ui._sync_settings()
	Settings.reset_defaults()
	check(Settings.bind_label("flashlight") == "F" and is_equal_approx(player.camera.fov, 75.0) and not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "reset to defaults restores binds, FOV and audio")
	# buried deep inside a junk mountain: unstuck puts you back on top
	var sx := -40.0
	var sz := 30.0
	var stop: float = field.surface_at(sx, sz)
	player.global_position = Vector3(sx, stop - 4.0, sz)
	var dest: Vector3 = main.unstuck(player)
	check(dest.y >= stop - 0.2 and Vector2(dest.x - sx, dest.z - sz).length() < 6.0, "unstuck lifts you out of the junk (%.1f -> %.1f, surface %.1f)" % [stop - 4.0, dest.y, stop])
	await frames(10)
	check(player.global_position.y >= stop - 1.0, "you stay on top after unstuck")
	main.unstuck(player, true)
	check(player.global_position.distance_to(main.SPAWN) < 0.5, "return to platform goes to spawn")
	var mound_c := field.col_at(main.CHUTE.x, main.CHUTE.z - 4.0)
	var mound0 := field.cnt[mound_c]
	field.pile_on(Vector3(main.CHUTE.x, 0, main.CHUTE.z - 4.0), 9.0, 6)
	check(field.cnt[mound_c] == mound0 + 6, "chute loads heap new layers on the mound")
	var picked := 0
	for li in get_tree().get_nodes_in_group("loose_items").duplicate():
		if li.global_position.distance_to(pile.global_position) < 8.0 and Game.can_carry(li.item_id):
			player.pick_up(li)
			if player._inspect_node:
				ui._close_inspect()
			picked += 1
	await frames(2)
	check(Game.state["inventory"].size() == picked and picked > 0, "picked up %d items into inventory" % picked)
	check(Game.inv_weight() <= Game.stats["carry_cap"], "weight limit respected")

	print("== grinding")
	var g: Grinder = main.grinder
	check(g.interact_hold_time(player) < 0.0, "the grinder has no click-to-dump: things must fall in")
	# stand at the edge of the pit and drop the bag into it with G
	player.global_position = Vector3(0, 0.2, 3.4)
	player.rotation.y = 0.0
	player._pitch = -0.5
	player.head.rotation.x = -0.5
	await get_tree().physics_frame
	var to_drop: int = Game.state["inventory"].size()
	for t in to_drop:
		player.drop_from_bag()
		await frames(4)
	check(Game.state["inventory"].is_empty(), "G dropped %d items out of the bag" % to_drop)
	await frames(2)
	await secs(1.5)
	check(g.queue.size() + g.slots.size() > 0 or Game.state["processed"] > 0, "dropped items fell into the pit and reached the cutters")
	await secs(12.0)
	check(Game.state["money"] > 0.0, "grinder produced money: %s" % Game.money_str(Game.state["money"]))
	check(Game.state["processed"] > 0, "processed %d items" % Game.state["processed"])

	print("== hands: grab and throw into the grinder")
	var gr: Grinder = main.grinder
	player.global_position = Vector3(0, 0.2, 6.5)
	player.rotation.y = 0.0
	player._pitch = 0.1
	player.head.rotation.x = 0.1
	await get_tree().physics_frame
	var meat := LooseItem.spawn(main, "kidney", player.global_position + Vector3(0.3, 1.0, -1.0))
	await frames(3)
	player.grab(meat)
	for t in 30:
		await get_tree().physics_frame
	check(player.held() == meat and meat.global_position.distance_to(player.camera.global_position) < 2.5, "grabbed item floats in your hands")
	player.throw_held(0.55)
	for t in 150:
		await get_tree().physics_frame
		if not is_instance_valid(meat):
			break
	check(not is_instance_valid(meat), "thrown kidney landed in the grinder mouth and was swallowed (%s)" % (str(meat.global_position) + " q%d" % gr.space_left() if is_instance_valid(meat) else "gone"))
	var syr := LooseItem.spawn(main, "serum_amber", Vector3(0, 2.0, 1.8))
	for t in 60:
		await get_tree().physics_frame
	check(is_instance_valid(syr), "grinder spits out untested serums")
	if is_instance_valid(syr):
		syr.queue_free()
	player.global_position = Vector3(0, -1.5, 0.5)
	player.velocity = Vector3.ZERO
	await frames(4)
	check(player.global_position.y > -0.5, "falling into the shredder pit throws you back out")
	await frames(10)
	print("== weight")
	var W := func(id): return float(ItemDB.ITEMS[id]["weight"])
	check(W.call("bodybag") > W.call("organcooler") and W.call("organcooler") > W.call("sharpsbin") and W.call("brain") > W.call("kidney") and W.call("kidney") > W.call("syringe"), "bigger things weigh more")
	player.global_position = Vector3(0, 0.2, 14)
	await frames(2)
	var corpse := LooseItem.spawn(main, "bodybag", player.global_position + Vector3(0, 0.4, -1.8))
	await frames(10)
	check(corpse.too_heavy() and corpse.interact_prompt(player).contains("Drag"), "a %.0f kg body bag is too heavy to lift by hand" % corpse.weight())
	player.grab(corpse)
	await frames(2)
	check(player.held_speed_factor() < 0.5 and corpse.gravity_scale > 0.5, "dragging a body bag slows you down and it stays on the ground")
	player.throw_held()
	check(player.held() == null and not corpse.has_meta("thrown"), "you can't throw what you can't lift: it just drops")
	Game.state["upgrades"]["lift"] = 9
	Game.recompute_stats()
	check(not corpse.too_heavy(), "a Lifting Harness lets you lift it (%d kg)" % int(Game.stats["lift_max"]))
	Game.state["upgrades"]["lift"] = 0
	Game.recompute_stats()
	corpse.queue_free()
	var light := LooseItem.spawn(main, "kidney", player.camera.global_position - player.camera.global_transform.basis.z * 1.2)
	await frames(3)
	player.grab(light)
	await frames(3)
	check(player.held_speed_factor() > 0.95, "a kidney barely slows you down")
	player._charging = true
	player._charge_t = 2.0
	check(is_equal_approx(player.throw_charge(), 1.0), "holding LMB winds up a full-power throw")
	player.release_held(Vector3.ZERO)
	light.queue_free()
	print("== suction pack")
	Game.state["upgrades"]["magnet"] = 4
	Game.recompute_stats()
	Game.state["inventory"] = []
	var big := LooseItem.spawn(main, "monitor", player.camera.global_position - player.camera.global_transform.basis.z * 1.6 + Vector3(0.6, -0.3, 0))
	var bits: Array = []
	for t in 4:
		bits.append(LooseItem.spawn(main, "gauze", player.camera.global_position - player.camera.global_transform.basis.z * (2.0 + t * 0.6) + Vector3(0, -0.2, 0)))
	Input.action_press("suck")
	for t in 90:
		await get_tree().process_frame
	Input.action_release("suck")
	check(Game.state["inventory"].size() >= 3, "suction pulled %d items into the tank" % Game.state["inventory"].size())
	check(not Game.state["inventory"].has("monitor"), "suction can't lift a 14 kg monitor")
	if is_instance_valid(big):
		big.queue_free()
	player.rotation.y = 0.0
	var n0: int = Game.state["inventory"].size()
	player.fire_from_tank()
	check(Game.state["inventory"].size() == n0 - 1, "Q fires items out of the tank")
	Game.state["inventory"] = []
	Game.state["upgrades"]["magnet"] = 0
	Game.recompute_stats()

	print("== plasma blood")
	var tanks: PlasmaTanks = main.plasma_tanks
	check(tanks._tanks.is_empty() and tanks.cans().is_empty() and tanks._drain_hose == null and Game.stats["plasma_cap"] == 0.0, "you start with no plasma tanks, cans or hoses")
	check(Game.streak_hit() == 0.0, "no streak bonus before you buy it")
	Game.state["plasma"] = 0.0
	gr.add_items(["heart"])
	for t in 600:
		await get_tree().physics_frame
		if gr.queue.is_empty() and gr.slots.is_empty():
			break
	check(float(Game.state["plasma"]) == 0.0, "without a tank and drain line the plasma runs off into the pit")
	check(not Game.upgrade_state("plasmaDrain")["affordable"] or Game.upgrade_state("plasmaDrain")["locked"], "the drain line needs a tank first")
	Game.state["money"] += 2000.0
	check(Game.try_buy("plasmaTanks") and Game.try_buy("plasmaDrain") and Game.try_buy("plasmaCans"), "buy a plasma tank, the drain line and a can at the terminal")
	await frames(3)
	check(tanks._tanks.size() == 1 and tanks._drain_hose != null and Game.stats["plasma_cap"] == 60.0, "one tank (60 L) and a hose from the grinder appear")
	gr.add_items(["heart", "gauze"])
	for t in 600:
		await get_tree().physics_frame
		if gr.queue.is_empty() and gr.slots.is_empty():
			break
	check(is_equal_approx(float(Game.state["plasma"]), ItemDB.plasma("heart")), "the grinder pipes a heart's plasma into the tanks (%.2f L), gauze gives none" % float(Game.state["plasma"]))
	await frames(130)
	var cans: Array = tanks.cans()
	check(cans.size() == 1 and is_instance_valid(cans[0]) and cans[0].is_can(), "one portable plasma can by the tanks")
	var can: LooseItem = cans[0]
	check(not Game.grindable("plasmacan") and float(ItemDB.ITEMS["plasmacan"]["chance"]) == 0.0, "cans are never found in the junk or ground up")
	Game.state["plasma"] = 20.0
	player.global_position = Vector3(11.2, 0.2, -1.0)
	player.rotation.y = -PI / 2
	player._pitch = 0.0
	player.head.rotation.x = 0.0
	player.velocity = Vector3.ZERO
	await frames(3)
	can.interact(player)
	await frames(3)
	check(player.held() == can, "E on a can picks it up in your hands, not the bag")
	check(player._target == tanks, "looking at the plasma tanks while holding the can")
	Input.action_press("interact")
	await frames(2)
	Input.action_release("interact")
	await frames(2)
	check(is_equal_approx(can.can_liters(), Game.can_cap()) and is_equal_approx(float(Game.state["plasma"]), 20.0 - Game.can_cap()), "E fills the can from the tanks (%.1f L in the can)" % can.can_liters())
	check(player.held() == can and Game.state["inventory"].is_empty(), "the can stays in your hands")
	player.release_held(Vector3.ZERO)
	player.global_position = Vector3(-7.4, 0.2, -2.0)
	player.rotation.y = PI / 2
	player._pitch = -0.35
	player.head.rotation.x = -0.35
	await frames(2)
	can.global_position = player.camera.global_position + Vector3(-0.8, -0.3, 0.3)
	player.grab(can)
	await frames(4)
	check(player._target == main.generator, "looking at the generator's blood tank while holding the can")
	var base_speed := Game.grind_speed()
	Input.action_press("interact")
	await frames(2)
	Input.action_release("interact")
	await frames(2)
	check(can.can_liters() < 0.01 and float(Game.state["gen_fuel"]) > 11.9, "E pours the can into the generator (%.1f L)" % float(Game.state["gen_fuel"]))
	check(Game.overdrive() and Game.grind_speed() > base_speed * 1.3, "Blood Overdrive: the shredder runs faster (x%.2f -> x%.2f)" % [base_speed, Game.grind_speed()])
	player.release_held(Vector3.ZERO)
	var f0 := float(Game.state["gen_fuel"])
	gr.add_items(["bodybag"])
	await secs(1.0)
	check(float(Game.state["gen_fuel"]) < f0, "the generator burns plasma while the cutters chew")
	Game.state["gen_fuel"] = 0.0
	player._pitch = 0.0
	player.head.rotation.x = 0.0

	print("== upgrade tree")
	var pos := UpgradeDB.layout()
	check(UpgradeDB.UPGRADES.all(func(u): return UpgradeDB.TREE.has(u["id"])), "every upgrade has a place in the tree")
	var min_d := 1e9
	var keys: Array = pos.keys()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			min_d = minf(min_d, (pos[keys[i]] as Vector2).distance_to(pos[keys[j]]))
	check(min_d > 70.0, "tree nodes don't overlap (closest %.0f px apart)" % min_d)
	for k in ["searchSpeed", "carry", "gear"]:
		Game.state["upgrades"][k] = 0
	Game.recompute_stats()
	Game.state["money"] = 1e6
	check(not Game.upgrade_state("searchSpeed")["locked"] and Game.upgrade_state("carry")["locked"], "branch roots open from THE PIT; their children wait for the parent")
	main.player.open_terminal()
	await frames(3)
	var tree: UpgradeTree = ui._tree
	check(ui._term_tabs.current_tab == 0 and tree.is_visible_in_tree(), "the terminal opens on the upgrade tree")
	check(tree.state("carry") == "rumor" and tree.state("gear") == "hidden" and tree._nodes["carry"].text == "?", "nodes past your reach show as ? and further ones are hidden")
	tree.select("searchSpeed")
	ui._td["btn"].pressed.emit()
	await frames(2)
	check(Game.level("searchSpeed") == 1 and tree.state("carry") in ["buy", "poor"] and tree.state("gear") == "rumor", "buying a node opens the next ones")
	ui._close_all()
	for k in ["searchSpeed"]:
		Game.state["upgrades"][k] = 0
	Game.recompute_stats()

	print("== upgrades")
	Game.state["money"] = 1e12
	var bought := 0
	for pass_i in 60:
		for u in UpgradeDB.UPGRADES:
			if Game.try_buy(u["id"]):
				bought += 1
	bought += 3  # tank, drain line and can bought in the plasma test
	check(bought == UpgradeDB.total_tiers(), "bought every tier (%d / %d)" % [bought, UpgradeDB.total_tiers()])
	print("== monsters")
	var wm0 := main.get_children().filter(func(c): return c is WorkerManager)[0] as WorkerManager
	check(Game.level("monsters") == 20 and wm0.workers["monster"].size() == 20, "20 flesh monsters bought at the terminal")
	check(not UpgradeDB.UPGRADES.any(func(u): return u["id"] in ["collectors", "feeders", "sorters", "mechanics", "security"]), "one kind of monster, no breakdown upgrades")
	await frames(10)
	check(Game.stats["chambers"] == 8, "8 chambers")
	check(Game.stats["auto_feed"], "auto feeder installed")
	var w := main.get_children().filter(func(c): return c is WorkerManager)[0] as WorkerManager
	check(w.workers["monster"].size() == 20, "20 monsters visible in world")
	check(field.can_dig(deep_c) == "", "Deep Clearance lets you dig into the sealed layer")
	field.cnt[deep_c] = deep_n0
	field._refresh_column(deep_c)
	check(main.get_node_or_null("NorthGate") == null and not ("gate" in main), "one room: no gate or restricted cell")

	print("== plasma upgrades")
	check(gr._extra_blades.size() == 8, "8 extra saw blades welded onto the shafts")
	await frames(130)
	check(tanks._tanks.size() == 6 and tanks.cans().size() == 6, "6 plasma tanks and 6 cans bought")
	check(Game.stats["plasma_cap"] == 1080.0 and Game.can_cap() == 36.0, "tank walls and can bladders upgraded (%d L, %d L cans)" % [int(Game.stats["plasma_cap"]), int(Game.can_cap())])
	check(tanks._feeder_hose != null and tanks._gen_hose != null, "flesh hoses run to the feeder belt and the generator")
	Game.state["plasma"] = 50.0
	Game.state["gen_fuel"] = 0.0
	var pt0 := float(Game.state["plasma_total"])
	await secs(1.0)
	check(float(Game.state["gen_fuel"]) > 0.5 and float(Game.state["plasma"]) < 50.0 + float(Game.state["plasma_total"]) - pt0, "plasma tubing pumps the tanks into the generator (%.1f L)" % float(Game.state["gen_fuel"]))
	Game.streak = 0
	Game.streak_left = 0.0
	var b1 := Game.streak_hit()
	var b2 := Game.streak_hit()
	var b3 := Game.streak_hit()
	check(b1 == 0.0 and b2 > 0.0 and b3 > b2, "streak bonus grows while you keep feeding (+%d%%, +%d%%)" % [int(b2 * 100), int(b3 * 100)])
	Game.streak_left = 0.01
	await frames(3)
	check(Game.streak == 0, "the streak breaks when the shredder goes hungry")
	Game.state["plasma"] = 0.0
	Game.state["storage"] = ["gauze", "gauze", "gauze"]
	await frames(2)
	var riders0: int = main.conveyor._riders.size()
	var max_riders := riders0
	for t in 120:
		Game.state["plasma"] = 0.0   # organs still in the grinder would top the tanks back up
		await get_tree().process_frame
		max_riders = maxi(max_riders, main.conveyor._riders.size())
	check(max_riders <= riders0 and Game.state["storage"].size() >= 3, "with the tanks dry the feeder belt stops (riders %d -> max %d, storage %d)" % [riders0, max_riders, Game.state["storage"].size()])
	Game.state["plasma"] = 300.0

	print("== automation running")
	Game.state["storage"] = []
	for i in 30:
		Game.state["storage"].append("gauze")
	var m0: float = Game.state["money"]
	var p0: int = Game.state["processed"]
	# monsters out digging pick their next job once they're back with empty hands
	var loaders := 0
	for t in 40:
		await secs(0.5)
		Game.state["storage"].append("gauze")
		loaders = w.workers["monster"].filter(func(m): return m.role == "loader").size()
		if loaders > 0:
			break
	check(loaders > 0 and loaders <= 7, "with storage backed up, some monsters switch to feeding the shredder (%d of 20)" % loaders)
	await secs(10.0)
	check(Game.state["money"] > m0, "automation earns money (+%s)" % Game.money_str(Game.state["money"] - m0))
	check(Game.state["processed"] - p0 >= 10, "conveyor and monsters move storage into the grinder (%d items shredded)" % (Game.state["processed"] - p0))

	print("== events")
	for e in main.events.EVENTS:
		main.events.trigger(e[0])
		await frames(5)
	check(Game.power_on and not g.jammed, "no event cuts the power or jams the grinder")
	check(not main.events.EVENTS.any(func(e): return e[0] in ["outage", "breakdown"]), "no outage or breakdown events exist")

	print("== the deep layer & the cure")
	check(Game.cure_chance() == 0.0, "no cure chance without notes")
	for i in 3:
		Game.reveal_next_note()
	check(Game.cure_chance() > 0.0, "cure chance after 3 notes: %.4f" % Game.cure_chance())
	var tries := 0
	var got := ""
	Game.state["restricted_searches"] = 400
	while tries < 20000 and got != "cure":
		got = Game.roll_loot(1, Game.stats["luck"], true)
		tries += 1
	check(got == "cure", "cure is findable (%d rolls at high signal)" % tries)
	print("== test subject")
	var subj: TestSubject = main.subject
	Game.state["inventory"] = ["serum_amber", "serum_white", "serum_glow"]
	var m1: float = Game.state["money"]
	check(not Game.is_known("serum_amber") and Game.item_name("serum_amber").begins_with("Unlabeled"), "serums start unidentified")
	check(not Game.grindable("serum_amber"), "untested serums are kept out of the grinder")
	for i in 3:
		subj.interact(player)
	check(Game.state["tests"] == 3 and Game.state["inventory"].is_empty(), "injected 3 syringes")
	check(Game.is_known("serum_amber"), "amber identified after testing")
	check(not Game.is_known("serum_glow"), "glowing syringes stay anonymous")
	check(Game.state["money"] > m1, "research payouts paid")
	check(Game.state["notes"].size() >= 4, "neural primer revealed a document")
	subj.health = 50.0
	subj.inject("serum_black")
	check(subj.status == "dead", "necrotoxin can kill the subject")
	subj._replace_t = 999.0
	await frames(2)
	check(subj.status == "calm" and subj.health == 100.0, "replacement subject arrives")
	subj.inject("serum_gold")
	check(Game.value_buff > 0.0, "gold serum grants x2 value buff")
	Game.register_find("cure")
	check(not Game.state["cure_found"], "finding the glowing syringe alone is not enough")
	subj.inject("cure")
	check(Game.state["cure_found"] and subj.status == "cured", "the cure cures the subject")
	await secs(7.5)
	check(ui._ending != null and ui._ending.visible, "ending sequence plays")
	check(Game.prestige_available(), "prestige available after cure")

	print("== save / load")
	Game.save_game()
	var money: float = Game.state["money"]
	Game.state["money"] = 0.0
	Game.load_game()
	check(absf(Game.state["money"] - money) < 1.0, "save/load roundtrip")
	check(not Game.state.has("last_seen"), "no offline timestamp stored")

	print("\nRESULT: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game.SAVE_PATH))
	get_tree().quit(fails)
