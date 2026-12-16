class_name UpgradeDB
extends RefCounted
## Tiered upgrade catalogue. cost(level) = base * growth^level.
## Stats are derived from levels in compute_stats(); add an upgrade here and read it there.

const CATEGORIES := [
	{"id": "scav", "name": "SCAVENGING"},
	{"id": "proc", "name": "PROCESSING"},
	{"id": "infra", "name": "INFRASTRUCTURE"},
	{"id": "auto", "name": "AUTOMATION"},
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
	{"id": "chambers", "cat": "proc", "name": "Processing Chambers", "base": 600.0, "growth": 3.2, "max": 7,
		"desc": "Bolt another grinding chamber onto the machine. Items process in parallel."},
	{"id": "autoFeed", "cat": "proc", "name": "Automatic Feeder", "base": 1500.0, "growth": 1.0, "max": 1,
		"desc": "A conveyor belt that feeds the grinder from the storage bin."},
	{"id": "conveyor", "cat": "proc", "name": "Conveyor Speed", "base": 400.0, "growth": 1.3, "max": 20,
		"desc": "+15% conveyor belt speed.", "req": {"autoFeed": 1}},
	{"id": "sorting", "cat": "proc", "name": "Automatic Sorting", "base": 2500.0, "growth": 1.42, "max": 20,
		"desc": "An optical sorter on the belt. +6% value per level.", "req": {"autoFeed": 1}},
	# ---------------- Infrastructure ----------------
	{"id": "generators", "cat": "infra", "name": "Generators", "base": 350.0, "growth": 2.1, "max": 8,
		"desc": "+10 kW each. Chambers and machines draw power; a shortfall slows everything."},
	{"id": "powerEff", "cat": "infra", "name": "Power Efficiency", "base": 500.0, "growth": 1.45, "max": 15,
		"desc": "-5% power draw."},
	{"id": "lighting", "cat": "infra", "name": "Industrial Lighting", "base": 120.0, "growth": 1.6, "max": 10,
		"desc": "Restore a floodlight. +3% search speed each, and you can see what you touch."},
	{"id": "storage", "cat": "infra", "name": "Storage Facilities", "base": 90.0, "growth": 1.35, "max": 30,
		"desc": "+15 storage bin capacity."},
	{"id": "security", "cat": "infra", "name": "Security Systems", "base": 800.0, "growth": 1.5, "max": 10,
		"desc": "Cameras and patrols. -8% chance of breakdowns and outages."},
	{"id": "machinery", "cat": "infra", "name": "Machinery Overhaul", "base": 900.0, "growth": 1.5, "max": 15,
		"desc": "Replace seized bearings. -6% jam chance, +5% grinder speed."},
	{"id": "expansion", "cat": "infra", "name": "Facility Expansion", "base": 2000.0, "growth": 2.4, "max": 6,
		"desc": "Clear new ground and open two more waste piles."},
	{"id": "keycard", "cat": "infra", "name": "Deep Clearance", "base": 25000.0, "growth": 1.0, "max": 1,
		"desc": "Permit to dig past 6 m, into the sealed biohazard layer. Higher-value waste. Something else, too."},
	# ---------------- Automation ----------------
	# Helpers can't be bought. Nobody else is down here: you grow them out of human flesh
	# in the Biomass Vat (world/biomass_vat.gd). "grown" lines are levelled by the vat, and
	# "parts" are the 6 pieces you drop into the vat to grow one: organs and rusted parts.
	{"id": "collectors", "cat": "auto", "name": "Flesh Collector", "base": 0.0, "growth": 1.0, "max": 12, "grown": true,
		"parts": ["eyeball", "intestine", "stomach", "piston", "piston", "wiring"],
		"desc": "A crawling heap of stitched flesh on six legs. It digs the junk and carries finds to storage in its ribcage."},
	{"id": "feeders", "cat": "auto", "name": "Flesh Loader", "base": 0.0, "growth": 1.0, "max": 4, "grown": true,
		"parts": ["eyeball", "lung", "liver", "piston", "piston", "servo"],
		"desc": "A bigger one, with a deeper ribcage. Carries waste from the storage bin to the shredder."},
	{"id": "sorters", "cat": "auto", "name": "Flesh Sorter", "base": 0.0, "growth": 1.0, "max": 6, "grown": true,
		"parts": ["eyeball", "eyeball", "brain", "servo", "wiring", "wiring"],
		"desc": "Squats at the sorting table and picks through the waste with long fingers. +5% value each."},
	{"id": "mechanics", "cat": "auto", "name": "Flesh Mechanic", "base": 0.0, "growth": 1.0, "max": 3, "grown": true,
		"parts": ["heart", "kidney", "servo", "servo", "piston", "wiring"],
		"desc": "Crawls into jammed cutters and dead generators until they run again."},
	{"id": "workerSpeed", "cat": "auto", "name": "Adrenal Grafts", "base": 500.0, "growth": 1.35, "max": 20,
		"desc": "Inject your helpers with something that makes them hurry. +10% helper speed."},
	{"id": "workerCarry", "cat": "auto", "name": "Wider Ribcages", "base": 400.0, "growth": 1.35, "max": 15,
		"desc": "Crack their ribs open wider. +2 kg your helpers carry per trip."},
	{"id": "intake", "cat": "auto", "name": "Waste Intake Chute", "base": 3000.0, "growth": 1.45, "max": 20,
		"desc": "Contract trucks dump straight into storage. +0.25 items/s per level."},
	{"id": "hazmat", "cat": "auto", "name": "Hazmat Certification", "base": 60000.0, "growth": 1.0, "max": 1,
		"desc": "Thicken their hides. Your collectors will dig into the sealed deep layer too.", "req": {"keycard": 1}},
]

static func get_upgrade(id: String) -> Dictionary:
	for u in UPGRADES:
		if u["id"] == id:
			return u
	return {}

## Tiers you can buy at the terminal (helpers are grown in the vat, not bought).
static func total_tiers() -> int:
	var t := 0
	for u in UPGRADES:
		if not u.get("grown", false):
			t += int(u["max"])
	return t

static func is_grown(id: String) -> bool:
	return get_upgrade(id).get("grown", false)

## The 6 pieces (item ids, repeats allowed) the vat needs to grow one helper of this kind.
static func recipe(id: String) -> Array:
	return get_upgrade(id).get("parts", [])

static func cost(u: Dictionary, level: int) -> float:
	return ceil(float(u["base"]) * pow(float(u["growth"]), level))

static func blade_mult(l: int) -> float:
	return (1.0 + l * 0.1) * pow(2.0, floor(l / 10.0))

static func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)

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
		"autoFeed": return "Installed" if l > 0 else "None"
		"conveyor": return "+%s belt speed" % _pct(l * 0.15)
		"sorting": return "+%s value" % _pct(l * 0.06)
		"generators": return "%d kW capacity" % (10 + l * 10)
		"powerEff": return "-%s draw" % _pct(l * 0.05)
		"lighting": return "%d floodlight(s) online" % l
		"storage": return "%d item storage" % (20 + l * 15)
		"security": return "-%s incidents" % _pct(l * 0.08)
		"machinery": return "-%s jams" % _pct(l * 0.06)
		"expansion": return "+%d piles" % (l * 2)
		"keycard": return "ACCESS GRANTED" if l > 0 else "LOCKED"
		"collectors": return "%d collector(s) crawling" % l
		"feeders": return "%d loader(s) crawling" % l
		"sorters": return "%d sorter(s), +%s value" % [l, _pct(l * 0.05)]
		"mechanics": return "%d mechanic(s) crawling" % l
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
		"grind_speed": (1.0 + L.call("grindSpeed") * 0.12 + L.call("machinery") * 0.05) * ratio,
		"value_mult": blade_mult(L.call("blades")) * (1.0 + L.call("sorting") * 0.06 + L.call("sorters") * 0.05)
			* (1.0 + hope * 0.10) * pow(2.0, cures),
		"input_cap": 12 + L.call("hopper") * 3,
		"chambers": 1 + L.call("chambers"),
		"auto_feed": L.call("autoFeed") > 0,
		"conveyor_speed": 1.0 + L.call("conveyor") * 0.15,
		"sorting": L.call("sorting"),
		"storage_cap": 20 + L.call("storage") * 15,
		"incident_mult": maxf(0.1, 1.0 - L.call("security") * 0.08),
		"jam_mult": maxf(0.1, 1.0 - L.call("machinery") * 0.06),
		"power_cap": cap, "power_draw": draw, "power_ratio": ratio,
		"generators": L.call("generators"),
		"lights": L.call("lighting"),
		"extra_piles": L.call("expansion") * 2,
		"restricted": L.call("keycard") > 0,
		"collectors": L.call("collectors"),
		"feeders": L.call("feeders"),
		"sorters": L.call("sorters"),
		"mechanics": L.call("mechanics"),
		"worker_speed": 1.0 + L.call("workerSpeed") * 0.1,
		"worker_carry": 8.0 + L.call("workerCarry") * 2.0,
		"intake_rate": L.call("intake") * 0.25,
		"hazmat": L.call("hazmat") > 0,
	}
