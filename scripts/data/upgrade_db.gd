class_name UpgradeDB
extends RefCounted
## Tiered upgrade catalogue. cost(level) = base * growth^level.
## Stats are derived from levels in compute_stats(); add an upgrade here and read it there.

const CATEGORIES := [
	{"id": "scav", "name": "SCAVENGING"},
	{"id": "proc", "name": "PROCESSING"},
	{"id": "infra", "name": "INFRASTRUCTURE"},
	{"id": "auto", "name": "AUTOMATION"},
	{"id": "plasma", "name": "PLASMA BLOOD"},
]

const GEAR := [
	{"name": "Bare Hands", "cap": 0.0},
	{"name": "Garbage Bag", "cap": 8.0},
	{"name": "Heavy-Duty Sack", "cap": 18.0},
	{"name": "Shopping Cart", "cap": 40.0},
	{"name": "Hospital Gurney", "cap": 75.0},
	{"name": "Industrial Hauler", "cap": 140.0},
]

const UPGRADES := [
	# ---------------- Scavenging ----------------
	{"id": "gear", "cat": "scav", "name": "Collection Gear", "base": 60.0, "growth": 6.5, "max": 5,
		"desc": "Better ways to haul garbage. Each tier is visible in your hands."},
	{"id": "carry", "cat": "scav", "name": "Back Conditioning", "base": 25.0, "growth": 1.32, "max": 30,
		"desc": "Lift with the legs. +1.5 kg bag capacity per level."},
	{"id": "lift", "cat": "scav", "name": "Lifting Harness", "base": 35.0, "growth": 1.36, "max": 25,
		"desc": "A back brace, then a powered exo-frame. +4 kg you can lift and throw by hand per level. Anything heavier you can only drag."},
	{"id": "searchSpeed", "cat": "scav", "name": "Reinforced Gloves", "base": 20.0, "growth": 1.28, "max": 25,
		"desc": "Dig faster without slicing your palms open. +15% search speed."},
	{"id": "extraFind", "cat": "scav", "name": "Rake & Sifter", "base": 45.0, "growth": 1.35, "max": 20,
		"desc": "+12% chance per level to pull an extra item from each search."},
	{"id": "luck", "cat": "scav", "name": "Detection Equipment", "base": 80.0, "growth": 1.38, "max": 30,
		"desc": "Geiger counter, UV lamp, bio-scanner. +10% rare discovery weight."},
	{"id": "magnet", "cat": "scav", "name": "Suction Pack", "base": 70.0, "growth": 1.45, "max": 10,
		"desc": "A waste vacuum. Hold right mouse to suck loose items into your tank, press Q to fire them out (straight into the grinder)."},
	{"id": "boots", "cat": "scav", "name": "Steel-Toe Boots", "base": 40.0, "growth": 1.4, "max": 10,
		"desc": "+5% movement speed. The mud is slightly less of a problem."},
	{"id": "regen", "cat": "scav", "name": "Pile Turnover", "base": 55.0, "growth": 1.33, "max": 15,
		"desc": "Bulldoze fresh waste into the piles. +20% pile refill rate."},
	# ---------------- Processing ----------------
	{"id": "grindSpeed", "cat": "proc", "name": "Grinder Motor", "base": 30.0, "growth": 1.25, "max": 40,
		"desc": "Rewind the motor. +12% processing speed."},
	{"id": "blades", "cat": "proc", "name": "Sharpened Blades", "base": 50.0, "growth": 1.3, "max": 50,
		"desc": "+10% material value. Every 10th level doubles all output."},
	{"id": "hopper", "cat": "proc", "name": "Hopper Extension", "base": 40.0, "growth": 1.3, "max": 30,
		"desc": "+3 grinder input capacity."},
	{"id": "extraBlades", "cat": "proc", "name": "Extra Cutter Blades", "base": 250.0, "growth": 1.55, "max": 8,
		"desc": "Weld more hooked blade discs onto the shafts. You can see them. +10% grinder speed and +4% value per level."},
	{"id": "streak", "cat": "proc", "name": "Streak Bonus", "base": 400.0, "growth": 1.45, "max": 10,
		"desc": "Keep the cutters fed. Every item shredded soon after the last one adds to a streak, and the streak makes each item worth more."},
	{"id": "chambers", "cat": "proc", "name": "Processing Chambers", "base": 600.0, "growth": 3.2, "max": 7,
		"desc": "Bolt another grinding chamber onto the machine. Items process in parallel."},
	{"id": "autoFeed", "cat": "proc", "name": "Automatic Feeder", "base": 1500.0, "growth": 1.0, "max": 1,
		"desc": "A belt of stitched hide on rusted rollers that feeds the shredder from the storage bin. It runs on plasma blood: it needs a plasma tank and the Feeder Plasma Line."},
	{"id": "conveyor", "cat": "proc", "name": "Conveyor Speed", "base": 400.0, "growth": 1.3, "max": 20,
		"desc": "+15% conveyor belt speed.", "req": {"autoFeed": 1}},
	{"id": "sorting", "cat": "proc", "name": "Automatic Sorting", "base": 2500.0, "growth": 1.42, "max": 20,
		"desc": "An optical sorter on the belt. +6% value per level.", "req": {"autoFeed": 1}},
	# ---------------- Plasma blood: everything is bought, nothing comes free ----------------
	{"id": "plasmaTanks", "cat": "plasma", "name": "Buy Plasma Tank", "base": 400.0, "growth": 1.9, "max": 6,
		"desc": "A rusted tank with a glass window and flesh grown over its base. Holds 60 L of plasma blood. You need one before the grinder can keep any plasma."},
	{"id": "tankSize", "cat": "plasma", "name": "Reinforced Tank Walls", "base": 600.0, "growth": 1.5, "max": 8,
		"desc": "Rivet more plates on and let the flesh stretch. +25% capacity for every tank.", "req": {"plasmaTanks": 1}},
	{"id": "plasmaDrain", "cat": "plasma", "name": "Grinder Drain Line", "base": 250.0, "growth": 1.0, "max": 1,
		"desc": "A flesh hose from under the cutters to the tanks. Without it, the plasma just drains away into the pit.", "req": {"plasmaTanks": 1}},
	{"id": "plasmaExtract", "cat": "plasma", "name": "Plasma Extraction", "base": 300.0, "growth": 1.4, "max": 15,
		"desc": "Fit drain valves under the cutters. +15% plasma blood squeezed out of every item.", "req": {"plasmaDrain": 1}},
	{"id": "plasmaCans", "cat": "plasma", "name": "Buy Plasma Can", "base": 150.0, "growth": 1.9, "max": 6,
		"desc": "A small rusted can with a flesh bladder, to carry plasma by hand. Fill it at the tanks and pour it into the generator.", "req": {"plasmaTanks": 1}},
	{"id": "canSize", "cat": "plasma", "name": "Bigger Can Bladders", "base": 300.0, "growth": 1.6, "max": 6,
		"desc": "Stitch a bigger bladder into every can. +4 L per can.", "req": {"plasmaCans": 1}},
	{"id": "feederLine", "cat": "plasma", "name": "Feeder Plasma Line", "base": 600.0, "growth": 1.0, "max": 1,
		"desc": "A flesh hose from the tanks to the feeder belt. The belt runs on plasma and stays dead without it.", "req": {"autoFeed": 1, "plasmaTanks": 1}},
	{"id": "plasmaTubing", "cat": "plasma", "name": "Generator Plasma Line", "base": 1200.0, "growth": 1.0, "max": 1,
		"desc": "A ribbed flesh hose from the tanks to the generator's blood tank. Plasma pumps into it on its own, so you stop carrying cans.", "req": {"plasmaTanks": 1}},
	{"id": "hosePump", "cat": "plasma", "name": "Flesh Hose Pump", "base": 900.0, "growth": 1.55, "max": 8,
		"desc": "A throbbing pump grafted onto the generator line. Pumps plasma faster.", "req": {"plasmaTubing": 1}},
	{"id": "bloodBurner", "cat": "plasma", "name": "Blood Burner", "base": 800.0, "growth": 1.5, "max": 10,
		"desc": "Rebore the generators to burn plasma hotter. Blood Overdrive gives +10% more grinder speed per level and burns 4% less plasma."},
	# ---------------- Infrastructure ----------------
	{"id": "generators", "cat": "infra", "name": "Generators", "base": 350.0, "growth": 2.1, "max": 8,
		"desc": "+10 kW each. Chambers and machines draw power; a shortfall slows everything."},
	{"id": "powerEff", "cat": "infra", "name": "Power Efficiency", "base": 500.0, "growth": 1.45, "max": 15,
		"desc": "-5% power draw."},
	{"id": "lighting", "cat": "infra", "name": "Industrial Lighting", "base": 120.0, "growth": 1.6, "max": 10,
		"desc": "Restore a floodlight. +3% search speed each, and you can see what you touch."},
	{"id": "storage", "cat": "infra", "name": "Storage Facilities", "base": 90.0, "growth": 1.35, "max": 30,
		"desc": "+15 storage bin capacity."},
	{"id": "machinery", "cat": "infra", "name": "Machinery Overhaul", "base": 900.0, "growth": 1.5, "max": 15,
		"desc": "Replace seized bearings. +5% grinder speed."},
	{"id": "expansion", "cat": "infra", "name": "Facility Expansion", "base": 2000.0, "growth": 2.4, "max": 6,
		"desc": "Clear new ground and open two more waste piles."},
	{"id": "keycard", "cat": "infra", "name": "Deep Clearance", "base": 25000.0, "growth": 1.0, "max": 1,
		"desc": "Permit to dig past 6 m, into the sealed biohazard layer. Higher-value waste. Something else, too."},
	# ---------------- Automation ----------------
	# The only help down here: monsters of rusted machine parts and human flesh. One kind
	# does every job (workers/worker.gd); buy more of them and upgrade them below.
	{"id": "monsters", "cat": "auto", "name": "Buy Flesh Monster", "base": 300.0, "growth": 1.55, "max": 20,
		"desc": "Rusted machine parts and human flesh on six piston legs. It does every job: digs the junk, hauls finds to storage, and carries storage to the shredder."},
	{"id": "workerSpeed", "cat": "auto", "name": "Adrenal Grafts", "base": 500.0, "growth": 1.35, "max": 20,
		"desc": "Inject your helpers with something that makes them hurry. +10% helper speed."},
	{"id": "workerCarry", "cat": "auto", "name": "Wider Ribcages", "base": 400.0, "growth": 1.35, "max": 15,
		"desc": "Crack their ribs open wider. +2 kg your helpers carry per trip."},
	{"id": "intake", "cat": "auto", "name": "Waste Intake Chute", "base": 3000.0, "growth": 1.45, "max": 20,
		"desc": "Contract trucks dump straight into storage. +0.25 items/s per level."},
	{"id": "hazmat", "cat": "auto", "name": "Hazmat Certification", "base": 60000.0, "growth": 1.0, "max": 1,
		"desc": "Thicken their hides. Your collectors will dig into the sealed deep layer too.", "req": {"keycard": 1}},
]

# ---------------- the upgrade tree ----------------
## Each upgrade's parent in the tree ("" = the root, THE PIT, which you always have).
## A node can be bought once its parent has at least one level. Some nodes also keep
## an extra "req" (e.g. the Feeder Plasma Line needs the Automatic Feeder too).
const TREE := {
	# processing, straight up
	"grindSpeed": "", "blades": "grindSpeed", "extraBlades": "blades", "streak": "extraBlades",
	"hopper": "grindSpeed", "chambers": "hopper", "autoFeed": "hopper", "conveyor": "autoFeed", "sorting": "autoFeed",
	# infrastructure
	"storage": "", "lighting": "storage", "generators": "storage", "powerEff": "generators",
	"machinery": "generators", "expansion": "machinery", "keycard": "expansion",
	# plasma blood
	"plasmaTanks": "", "plasmaDrain": "plasmaTanks", "plasmaExtract": "plasmaDrain", "tankSize": "plasmaTanks",
	"plasmaCans": "plasmaTanks", "canSize": "plasmaCans", "feederLine": "plasmaTanks",
	"plasmaTubing": "plasmaTanks", "hosePump": "plasmaTubing", "bloodBurner": "plasmaTubing",
	# automation
	"monsters": "", "workerSpeed": "monsters", "workerCarry": "monsters", "hazmat": "workerCarry", "intake": "monsters",
	# scavenging
	"searchSpeed": "", "carry": "searchSpeed", "gear": "carry", "lift": "carry", "boots": "carry",
	"extraFind": "searchSpeed", "luck": "extraFind", "regen": "luck", "magnet": "extraFind",
}
## Branch order around the circle, clockwise from the top.
const BRANCHES := ["grindSpeed", "storage", "plasmaTanks", "monsters", "searchSpeed"]

static func parent_of(id: String) -> String:
	return TREE.get(id, "")

static func children_of(id: String) -> Array:
	var out: Array = []
	for u in UPGRADES:
		if TREE.has(u["id"]) and TREE[u["id"]] == id:
			out.append(u["id"])
	if id == "":
		out = BRANCHES.duplicate()
	return out

## Everything an upgrade needs before you can buy it: its tree parent plus any extra req.
static func reqs(id: String) -> Dictionary:
	var u := get_upgrade(id)
	var r: Dictionary = (u.get("req", {}) as Dictionary).duplicate()
	var p := parent_of(id)
	if p != "":
		r[p] = maxi(1, int(r.get(p, 0)))
	return r

static var _layout_cache := {}

## Node positions for the tree view (root at 0,0): every leaf gets an equal slice of
## the circle, each node sits at the mean angle of its leaves, deeper nodes further out.
const TREE_COL := 200.0   # horizontal distance between depth columns
const TREE_ROW := 80.0    # vertical distance between neighbouring leaves
const TREE_GAP := 40.0    # extra space between the five branches

## Left-to-right layout: THE PIT on the far left, each depth one column further right,
## leaves stacked top to bottom and every parent centred on its children.
static func layout() -> Dictionary:
	if not _layout_cache.is_empty():
		return _layout_cache
	var out := {"": Vector2.ZERO}
	var y := [0.0]   # boxed: lambdas capture locals by value
	var place := func(self_ref: Callable, id: String, d: int) -> float:
		var ch := children_of(id)
		var py := 0.0
		if ch.is_empty():
			py = y[0]
			y[0] += TREE_ROW
		else:
			var first: float = self_ref.call(self_ref, ch[0], d + 1)
			var last := first
			for i in range(1, ch.size()):
				last = self_ref.call(self_ref, ch[i], d + 1)
			py = (first + last) / 2.0
		out[id] = Vector2((d + 1) * TREE_COL, py)
		return py
	for b in BRANCHES:
		place.call(place, b, 0)
		y[0] += TREE_GAP
	# centre everything vertically on THE PIT
	var mid: float = (y[0] - TREE_GAP - TREE_ROW) / 2.0
	for id in out:
		if id != "":
			out[id] = out[id] - Vector2(0, mid)
	_layout_cache = out
	return out

## Bounding box of the laid-out node centres.
static func layout_bounds() -> Rect2:
	var r := Rect2()
	for p in layout().values():
		r = r.expand(p)
	return r

static func get_upgrade(id: String) -> Dictionary:
	for u in UPGRADES:
		if u["id"] == id:
			return u
	return {}

static func total_tiers() -> int:
	var t := 0
	for u in UPGRADES:
		t += int(u["max"])
	return t

static func cost(u: Dictionary, level: int) -> float:
	return ceil(float(u["base"]) * pow(float(u["growth"]), level))

static func blade_mult(l: int) -> float:
	return (1.0 + l * 0.1) * pow(2.0, floor(l / 10.0))

static func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)

## Liters a second the Plasma Tubing pumps from the tanks into the generator.
static func tubing_flow(line: int, pump: int) -> float:
	return 0.0 if line <= 0 else 0.5 + pump * 0.35

static func tank_liters(size_l: int) -> float:
	return 60.0 * (1.0 + size_l * 0.25)

static func can_liters(size_l: int) -> float:
	return 12.0 + size_l * 4.0

## Streak Bonus: value added per item in the streak, and the most it can add.
static func streak_step(l: int) -> float:
	return 0.0 if l <= 0 else 0.02 + l * 0.01

static func streak_cap(l: int) -> float:
	return 0.0 if l <= 0 else 0.3 + l * 0.15

## Heaviest thing you can lift (and throw) by hand, in kg.
static func lift_max(l: int) -> float:
	return 12.0 + l * 4.0

## Human-readable effect of an upgrade at a level.
static func effect_text(id: String, l: int) -> String:
	match id:
		"gear": return "%s (+%d kg)" % [GEAR[l]["name"], int(GEAR[l]["cap"])]
		"carry": return "+%.1f kg" % (l * 1.5)
		"lift": return "lift %d kg by hand" % int(lift_max(l))
		"searchSpeed": return "+%s search speed" % _pct(l * 0.15)
		"extraFind": return "%s extra-item chance" % _pct(l * 0.12)
		"luck": return "+%s rare chance" % _pct(l * 0.10)
		"magnet": return ("%.1f m suction, up to %.1f kg, hold RMB / fire with Q" % [(1.0 + l * 0.5) * 2.5, 3.0 + l * 1.5]) if l > 0 else "none"
		"boots": return "+%s move speed" % _pct(l * 0.05)
		"regen": return "+%s refill rate" % _pct(l * 0.2)
		"grindSpeed": return "+%s speed" % _pct(l * 0.12)
		"blades": return "x%.2f value" % blade_mult(l)
		"hopper": return "%d item capacity" % (12 + l * 3)
		"chambers": return "%d chamber(s)" % (1 + l)
		"extraBlades": return "+%s speed, +%s value" % [_pct(l * 0.10), _pct(l * 0.04)]
		"streak": return ("+%s per item in a streak, up to +%s" % [_pct(streak_step(l)), _pct(streak_cap(l))]) if l > 0 else "no streak bonus"
		"plasmaExtract": return "+%s plasma per item" % _pct(l * 0.15)
		"plasmaTanks": return "%d tank(s)" % l
		"tankSize": return "%d L per tank" % int(tank_liters(l))
		"plasmaDrain": return "installed" if l > 0 else "plasma drains into the pit"
		"plasmaCans": return "%d can(s)" % l
		"canSize": return "%d L per can" % int(can_liters(l))
		"feederLine": return "installed" if l > 0 else "the belt has no plasma"
		"hosePump": return "pumps %.1f L/s" % tubing_flow(1, l)
		"plasmaTubing": return ("pumps %.1f L/s to the generator" % tubing_flow(l, 0)) if l > 0 else "no line: carry plasma by hand"
		"bloodBurner": return "overdrive +%s grinder speed" % _pct(0.4 + l * 0.1)
		"autoFeed": return "Installed" if l > 0 else "None"
		"conveyor": return "+%s belt speed" % _pct(l * 0.15)
		"sorting": return "+%s value" % _pct(l * 0.06)
		"generators": return "%d kW capacity" % (10 + l * 10)
		"powerEff": return "-%s draw" % _pct(l * 0.05)
		"lighting": return "%d floodlight(s) online" % l
		"storage": return "%d item storage" % (20 + l * 15)
		"machinery": return "+%s grinder speed" % _pct(l * 0.05)
		"expansion": return "+%d piles" % (l * 2)
		"keycard": return "ACCESS GRANTED" if l > 0 else "LOCKED"
		"monsters": return "%d monster(s) crawling" % l
		"workerSpeed": return "+%s speed" % _pct(l * 0.1)
		"workerCarry": return "%d kg per trip" % (8 + l * 2)
		"intake": return "%.2f items/s" % (l * 0.25)
		"hazmat": return "Certified" if l > 0 else "Uncertified"
	return ""

static func compute_stats(levels: Dictionary, prestige: Dictionary) -> Dictionary:
	var L := func(id: String) -> int: return int(levels.get(id, 0))
	var hope := float(prestige.get("hope", 0))
	var cures := int(prestige.get("cures", 0))
	var draw = (4.0 + L.call("chambers") * 5.0 + (3.0 if L.call("autoFeed") > 0 else 0.0)
		+ (2.0 if L.call("sorting") > 0 else 0.0) + L.call("intake") * 0.5 + L.call("lighting") * 0.5) \
		* (1.0 - L.call("powerEff") * 0.05)
	var cap = 10.0 + L.call("generators") * 10.0
	var ratio := minf(1.0, cap / maxf(0.01, draw))
	var gear: int = L.call("gear")
	return {
		"gear_tier": gear,
		"gear_name": GEAR[gear]["name"],
		"carry_cap": 6.0 + float(GEAR[gear]["cap"]) + L.call("carry") * 1.5,
		"search_speed": (1.0 + L.call("searchSpeed") * 0.15 + L.call("lighting") * 0.03) * (1.0 + hope * 0.05),
		"extra_find": L.call("extraFind") * 0.12,
		"luck": 1.0 + L.call("luck") * 0.10,
		"magnet": (1.0 + L.call("magnet") * 0.5) if L.call("magnet") > 0 else 0.0,
		"lift_max": lift_max(L.call("lift")),
		"suck_max": 3.0 + L.call("magnet") * 1.5,
		"move_speed": (1.0 + L.call("boots") * 0.05) * (0.9 if gear >= 3 else 1.0),
		"regen": 1.0 + L.call("regen") * 0.2,
		"grind_speed": (1.0 + L.call("grindSpeed") * 0.12 + L.call("machinery") * 0.05) * (1.0 + L.call("extraBlades") * 0.10) * ratio,
		"value_mult": blade_mult(L.call("blades")) * (1.0 + L.call("sorting") * 0.06) * (1.0 + L.call("extraBlades") * 0.04)
			* (1.0 + hope * 0.10) * pow(2.0, cures),
		"input_cap": 12 + L.call("hopper") * 3,
		"chambers": 1 + L.call("chambers"),
		"auto_feed": L.call("autoFeed") > 0,
		"conveyor_speed": 1.0 + L.call("conveyor") * 0.15,
		"sorting": L.call("sorting"),
		"storage_cap": 20 + L.call("storage") * 15,
		"power_cap": cap, "power_draw": draw, "power_ratio": ratio,
		"generators": L.call("generators"),
		"lights": L.call("lighting"),
		"extra_piles": L.call("expansion") * 2,
		"restricted": L.call("keycard") > 0,
		"monsters": L.call("monsters"),
		"worker_speed": 1.0 + L.call("workerSpeed") * 0.1,
		"worker_carry": 8.0 + L.call("workerCarry") * 2.0,
		"intake_rate": L.call("intake") * 0.25,
		"hazmat": L.call("hazmat") > 0,
		"extra_blades": L.call("extraBlades"),
		"streak_step": streak_step(L.call("streak")),
		"streak_cap": streak_cap(L.call("streak")),
		"streak_window": 2.5 + L.call("streak") * 0.15,
		"plasma_mult": 1.0 + L.call("plasmaExtract") * 0.15,
		"plasma_cap": L.call("plasmaTanks") * tank_liters(L.call("tankSize")),
		"plasma_tanks": L.call("plasmaTanks"),
		"plasma_drain": L.call("plasmaDrain") > 0,
		"feeder_line": L.call("feederLine") > 0,
		"can_cap": can_liters(L.call("canSize")),
		"overdrive_bonus": 0.4 + L.call("bloodBurner") * 0.1,
		"tubing_flow": tubing_flow(L.call("plasmaTubing"), L.call("hosePump")),
		"plasma_cans": L.call("plasmaCans"),
		"fuel_burn": 0.25 * (1.0 - L.call("bloodBurner") * 0.04),
	}
