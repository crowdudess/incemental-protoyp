extends Node
## Global game state (autoload "Game"): money, upgrades, inventory, discoveries,
## persistence and loot rolls.
##
## IMPORTANT: there is NO offline progression. The save file stores progress only.
## Nothing is ever computed from wall-clock time elapsed while the game was closed;
## every machine, worker and timer advances only inside _process while the game runs.

signal money_changed
signal stats_changed
signal notify(text: String, color: Color)
signal item_discovered(id: String)
signal note_found(index: int)
signal upgrade_bought(id: String, level: int)
signal inventory_changed
signal cure_found

const SAVE_PATH := "user://thecure_save.json"

var state: Dictionary = {}
var stats: Dictionary = {}
var earn_rate := 0.0          # smoothed $/s
var _earn_window := 0.0
var _earn_timer := 0.0
var loot_boost := 1.0         # set by random events
var power_on := true          # the power never goes out any more; kept for the machines that read it
var value_buff := 0.0         # seconds of x2 value left (Metabolic Accelerant findings)
var paused_world := false     # true while terminal/inspect/ending UIs are open
var rng := RandomNumberGenerator.new()
var streak := 0               # items shredded back to back (Streak Bonus)
var streak_left := 0.0        # seconds until the streak breaks

const GEN_FUEL_CAP := 30.0    # liters the generator's blood tank holds
const FEED_COST := 0.2        # liters of plasma the feeder belt burns per item it carries

func _ready() -> void:
	rng.randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS
	state = fresh_state({})
	load_game()
	recompute_stats()

func fresh_state(prestige: Dictionary) -> Dictionary:
	var p := {"hope": 0, "runs": 0, "cures": 0, "total_lifetime": 0.0}
	p.merge(prestige, true)
	return {
		"version": 1,
		"money": 0.0,
		"lifetime": 0.0,
		"processed": 0,
		"searches": 0,
		"found": {},
		"notes": [],
		"upgrades": {},
		"inventory": [],
		"storage": [],
		"restricted_searches": 0,
		"cure_found": false,
		"gate_open": false,
		"identified": [],
		"tests": 0,
		"subjects_lost": 0,
		"play_time": 0.0,
		"events": 0,
		"intro_done": false,
		"plasma": 0.0,        # liters of plasma blood in the tanks (you start with no tanks)
		"gen_fuel": 0.0,      # liters in the generator's blood tank
		"plasma_total": 0.0,  # liters collected, ever
		"cans": [],           # liters in each portable can (the cans respawn by the tanks)
		"prestige": p,
	}

func _process(delta: float) -> void:
	if paused_world:
		return
	state["play_time"] += delta
	if streak_left > 0.0:
		streak_left -= delta
		if streak_left <= 0.0:
			streak = 0
	if value_buff > 0.0:
		value_buff = maxf(0.0, value_buff - delta)
	_earn_timer += delta
	if _earn_timer >= 1.0:
		earn_rate = lerpf(earn_rate, _earn_window / _earn_timer, 0.35)
		_earn_window = 0.0
		_earn_timer = 0.0

func recompute_stats() -> void:
	stats = UpgradeDB.compute_stats(state["upgrades"], state["prestige"])
	stats_changed.emit()

# ---------------- plasma blood ----------------
## Put plasma into the tanks; returns the liters that fit.
func add_plasma(liters: float) -> float:
	var room := maxf(0.0, float(stats.get("plasma_cap", 40.0)) - float(state["plasma"]))
	var got := minf(room, maxf(0.0, liters))
	state["plasma"] = float(state["plasma"]) + got
	return got

## Draw plasma from the tanks; returns the liters you got.
## Liters one portable can holds (Bigger Can Bladders).
func can_cap() -> float:
	return float(stats.get("can_cap", 12.0))

func take_plasma(liters: float) -> float:
	var got := minf(float(state["plasma"]), maxf(0.0, liters))
	state["plasma"] = float(state["plasma"]) - got
	return got

## Pour plasma into the generator; returns the liters that fit.
func fuel_generator(liters: float) -> float:
	var got := minf(GEN_FUEL_CAP - float(state["gen_fuel"]), maxf(0.0, liters))
	state["gen_fuel"] = float(state["gen_fuel"]) + got
	return got

## Blood Overdrive: the generators burn plasma and push the shredder harder.
func overdrive() -> bool:
	return float(state.get("gen_fuel", 0.0)) > 0.0

func grind_speed() -> float:
	return float(stats["grind_speed"]) * ((1.0 + float(stats["overdrive_bonus"])) if overdrive() else 1.0)

## Count one shredded item toward the streak; returns the value bonus it earns (0.25 = +25%).
func streak_hit() -> float:
	var step := float(stats.get("streak_step", 0.0))
	if step <= 0.0:
		streak = 0
		return 0.0
	streak = streak + 1 if streak_left > 0.0 else 1
	streak_left = float(stats["streak_window"])
	return streak_bonus()

func streak_bonus() -> float:
	return minf(float(stats.get("streak_cap", 0.0)), maxi(0, streak - 1) * float(stats.get("streak_step", 0.0)))

func level(id: String) -> int:
	return int(state["upgrades"].get(id, 0))

# ---------------- money ----------------
func add_money(amount: float) -> void:
	state["money"] += amount
	state["lifetime"] += amount
	_earn_window += amount
	money_changed.emit()

func upgrade_state(id: String) -> Dictionary:
	var u := UpgradeDB.get_upgrade(id)
	var l := level(id)
	var locked := false
	# the tree: you need the parent node (and any extra requirement) before the first level;
	# once you own a node it never locks again
	if level(id) == 0:
		var r := UpgradeDB.reqs(id)
		for k in r:
			if level(k) < int(r[k]):
				locked = true
	var maxed := l >= int(u["max"])
	var c := UpgradeDB.cost(u, l)
	return {"level": l, "cost": c, "maxed": maxed, "locked": locked, "affordable": not maxed and not locked and state["money"] >= c}

func try_buy(id: String) -> bool:
	var s := upgrade_state(id)
	if not s["affordable"]:
		return false
	state["money"] -= s["cost"]
	state["upgrades"][id] = s["level"] + 1
	recompute_stats()
	money_changed.emit()
	upgrade_bought.emit(id, s["level"] + 1)
	return true

# ---------------- inventory ----------------
func inv_weight() -> float:
	var w := 0.0
	for id in state["inventory"]:
		w += float(ItemDB.ITEMS[id]["weight"])
	return w

func can_carry(id: String) -> bool:
	return inv_weight() + float(ItemDB.ITEMS[id]["weight"]) <= stats["carry_cap"] + 0.001

func add_to_inventory(id: String) -> bool:
	if not can_carry(id):
		return false
	state["inventory"].append(id)
	inventory_changed.emit()
	return true

func take_inventory() -> Array:
	var items: Array = state["inventory"].duplicate()
	state["inventory"].clear()
	inventory_changed.emit()
	return items

func item_value(id: String) -> float:
	return float(ItemDB.ITEMS[id]["value"]) * stats["value_mult"] * (2.0 if value_buff > 0.0 else 1.0)

## Serums are anonymous until tested on the subject. Glowing ones never are.
func is_known(id: String) -> bool:
	var d: Dictionary = ItemDB.ITEMS[id]
	if not d.get("serum", false):
		return true
	if id == "cure" and state["cure_found"]:
		return true
	if d.get("always_unknown", false):
		return false
	return state["identified"].has(id)

func item_name(id: String) -> String:
	var d: Dictionary = ItemDB.ITEMS[id]
	return d["name"] if is_known(id) else d["unknown"]

func item_desc(id: String) -> String:
	var d: Dictionary = ItemDB.ITEMS[id]
	if is_known(id):
		var fx := ""
		if SerumDB.EFFECTS.has(id) and d.get("serum", false):
			fx = "\n[Tested] " + SerumDB.EFFECTS[id]["text"]
		return d["desc"] + fx
	return d["desc"] + "\nUntested. Inject it into the test subject in the observation cell to find out what it does."

## Items the grinder/storage accept. Untested serums and anything glowing stay in your bag.
func grindable(id: String) -> bool:
	if id == "cure" or ItemDB.is_tool_item(id):
		return false
	var d: Dictionary = ItemDB.ITEMS[id]
	if d.get("serum", false) and not is_known(id):
		return false
	return true

func identify(id: String) -> void:
	if not state["identified"].has(id):
		state["identified"].append(id)

func confirm_cure() -> void:
	if state["cure_found"]:
		return
	state["cure_found"] = true
	cure_found.emit()

# ---------------- loot ----------------
## tier 0 = top layers, 1 = sealed deep layer. by_player: only the player can find the cure.
func roll_loot(tier: int, luck: float, by_player: bool) -> String:
	if by_player and tier == 1 and not state["cure_found"] and rng.randf() < cure_chance():
		return "cure"
	var pool: Array = []
	var total := 0.0
	for id in ItemDB.ITEMS:
		var d: Dictionary = ItemDB.ITEMS[id]
		if float(d["chance"]) <= 0.0:
			continue
		if int(d["tier"]) > tier:
			continue
		var w := float(d["chance"])
		var ri := ItemDB.RARITY_ORDER.find(d["rarity"])
		if ri >= 2:
			w *= luck * loot_boost * (1.0 + ri * 0.15 * (luck - 1.0))
		if tier == 1 and ri <= 1:
			w *= 0.35  # the deep layer is mostly the good stuff
		pool.append([id, w])
		total += w
	var r := rng.randf() * total
	for p in pool:
		r -= p[1]
		if r <= 0.0:
			return p[0]
	return pool[0][0]

## The Cure Signal: requires at least 3 recovered notes, grows with notes,
## detection equipment, and restricted-cell searches (a soft pity timer).
func cure_chance() -> float:
	var notes: int = state["notes"].size()
	if notes < 3 or not stats.get("restricted", false):
		return 0.0
	var base := 0.0012 + float(state["restricted_searches"]) * 0.00005
	return base * (1.0 + notes * 0.25) * sqrt(stats["luck"]) * loot_boost

func cure_signal() -> float:
	## 0..1 indicator for the HUD
	var notes: int = state["notes"].size()
	var s := notes / float(LoreDB.NOTES.size()) * 0.6
	if stats.get("restricted", false):
		s += 0.2 + minf(0.2, state["restricted_searches"] * 0.001)
	return clampf(s, 0.0, 1.0)

func register_find(id: String) -> void:
	state["found"][id] = int(state["found"].get(id, 0)) + 1
	item_discovered.emit(id)

func reveal_next_note() -> int:
	for i in LoreDB.NOTES.size():
		if not state["notes"].has(i):
			state["notes"].append(i)
			note_found.emit(i)
			return i
	return -1

# ---------------- prestige / New Game+ ----------------
func prestige_gain() -> int:
	var g := int(floor(sqrt(state["lifetime"] / 100000.0)))
	if state["cure_found"]:
		g += 10
	return g

func prestige_available() -> bool:
	return state["cure_found"] or state["lifetime"] >= 1000000.0

func do_prestige() -> void:
	var p: Dictionary = state["prestige"].duplicate()
	p["hope"] = int(p["hope"]) + prestige_gain()
	p["runs"] = int(p["runs"]) + 1
	p["total_lifetime"] = float(p["total_lifetime"]) + state["lifetime"]
	if state["cure_found"]:
		p["cures"] = int(p["cures"]) + 1
	state = fresh_state(p)
	recompute_stats()
	save_game()
	get_tree().paused = false
	paused_world = false
	get_tree().reload_current_scene()

func wipe() -> void:
	state = fresh_state({})
	recompute_stats()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	get_tree().paused = false
	paused_world = false
	get_tree().reload_current_scene()

# ---------------- persistence ----------------
func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	var fresh := fresh_state(data.get("prestige", {}))
	for k in fresh:
		if data.has(k):
			fresh[k] = data[k]
	# JSON turns ints into floats; normalise the containers we index with ints
	var notes: Array = []
	for n in fresh["notes"]:
		notes.append(int(n))
	fresh["notes"] = notes
	# older saves had four kinds of helper: they are all monsters now
	var ups: Dictionary = fresh["upgrades"]
	var old := 0
	for k in ["collectors", "feeders", "sorters", "mechanics"]:
		old += int(ups.get(k, 0))
		ups.erase(k)
	if old > 0:
		ups["monsters"] = mini(20, int(ups.get("monsters", 0)) + old)
	ups.erase("security")  # only reduced breakdowns and outages, which no longer happen
	# Plasma Tubing used to stack flow levels; now it's one line plus the Flesh Hose Pump
	if int(ups.get("plasmaTubing", 0)) > 1:
		ups["hosePump"] = mini(8, int(ups.get("hosePump", 0)) + int(ups["plasmaTubing"]) - 1)
		ups["plasmaTubing"] = 1
	for k in ups.keys():
		var u := UpgradeDB.get_upgrade(k)
		if u.is_empty():
			ups.erase(k)
		else:
			ups[k] = mini(int(ups[k]), int(u["max"]))
	# drop unknown item ids from older saves
	fresh["inventory"] = fresh["inventory"].filter(func(i): return ItemDB.ITEMS.has(i))
	fresh["storage"] = fresh["storage"].filter(func(i): return ItemDB.ITEMS.has(i))
	fresh["plasma"] = float(fresh["plasma"])
	fresh["gen_fuel"] = float(fresh["gen_fuel"])
	state = fresh

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()

# ---------------- helpers ----------------
func say(text: String, color := Color(0.85, 0.82, 0.7)) -> void:
	notify.emit(text, color)

static func fmt(n: float) -> String:
	var suffix := ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc"]
	if absf(n) < 1000.0:
		return ("%.2f" % n) if absf(n) < 10.0 and n != floor(n) else str(int(n))
	var i := 0
	while absf(n) >= 999.5 and i < suffix.size() - 1:
		n /= 1000.0
		i += 1
	var d := "%.2f" if n < 10.0 else ("%.1f" if n < 100.0 else "%.0f")
	return (d % n) + suffix[i]

static func money_str(n: float) -> String:
	return "$" + fmt(n)
