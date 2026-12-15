class_name EventDirector
extends Node
## Random events that keep the landfill alive. Fires only while playing.

var world: Node
var _timer := 75.0
var _surge_t := 0.0
var rng := RandomNumberGenerator.new()

const EVENTS := [
	["shipment", 26.0], ["abandoned_truck", 14.0], ["rare_container", 10.0],
	["breakdown", 12.0], ["outage", 9.0], ["package", 10.0],
	["surge", 9.0], ["research", 8.0],
]

func _ready() -> void:
	rng.randomize()

func _process(delta: float) -> void:
	if Game.paused_world:
		return
	if _surge_t > 0.0:
		_surge_t -= delta
		if _surge_t <= 0.0:
			Game.loot_boost = 1.0
			Game.say("The air settles. The discovery surge has passed.", Color("a09070"))
			Sfx.set_ambient_db("drone", -16.0, 1.0)
	_timer -= delta
	if _timer <= 0.0:
		_timer = rng.randf_range(55.0, 110.0)
		trigger(_pick())

func _pick() -> String:
	var total := 0.0
	for e in EVENTS:
		total += _weight(e)
	var r := rng.randf() * total
	for e in EVENTS:
		r -= _weight(e)
		if r <= 0.0:
			return e[0]
	return "shipment"

func _weight(e: Array) -> float:
	var w: float = e[1]
	if e[0] in ["breakdown", "outage"]:
		w *= Game.stats["incident_mult"]
		if Game.state["processed"] < 25:
			w = 0.0  # spare brand-new players
	if e[0] == "research" and Game.state["notes"].size() < 1:
		w *= 0.3
	return w

func trigger(kind: String) -> void:
	Game.state["events"] += 1
	match kind:
		"shipment":
			Game.say("EVENT: A waste load is rumbling down the chute. Stand clear of the mound.", Color("e0c060"))
			world.run_truck()
		"abandoned_truck":
			var p: Vector3 = world.random_open_point()
			var c := _container("truck", p, 6, 2.5, 0)
			c.rotation.y = rng.randf() * TAU
			Game.say("EVENT: A wrecked truck came down the chute. It might hold something.", Color("e0c060"))
			Sfx.play("clank_far", -6.0)
		"rare_container":
			_container("crate", world.random_open_point(), 1, 25.0, 0)
			Game.say("EVENT: Something sealed and heavy has surfaced. Look for the glow.", Color("d8a63a"))
			Sfx.play("discover2", -6.0, 0.0)
		"breakdown":
			if Game.power_on:
				world.grinder.jam()
		"outage":
			if Game.power_on:
				Game.power_on = false
				Sfx.play("power_down", 0.0, 0.0)
				Game.say("EVENT: POWER OUTAGE. Restart the generators at the power shed.", Color("ff5040"))
		"package":
			var c := _container("package", world.package_point, 2, 4.0, 0)
			c.guaranteed_note = Game.state["notes"].size() < LoreDB.NOTES.size()
			Game.say("EVENT: A mysterious package was lowered onto the platform on a rope.", Color("c0a0ff"))
			Sfx.play("creak", -4.0)
		"surge":
			Game.loot_boost = 2.5
			_surge_t = 90.0
			Sfx.set_ambient_db("drone", -6.0, 1.0)
			Sfx.play("heartbeat", -2.0, 0.0)
			Game.say("EVENT: DISCOVERY SURGE. Rare finds are far more likely for 90 seconds.", Color("a060c8"))
		"research":
			_container("research", world.random_open_point(), 3, 3.0, 1)
			Game.say("EVENT: An old research container has been shaken loose from the junk.", Color("80c0ff"))
			Sfx.play("clank_far", -4.0)

func _container(kind: String, pos: Vector3, searches: int, luck: float, tier: int) -> SearchContainer:
	var c := SearchContainer.new()
	c.kind = kind
	c.searches = searches
	c.luck_bonus = luck
	c.tier = tier
	world.add_child(c)
	c.global_position = pos
	world.add_obstacle(pos, c.radius)
	return c
