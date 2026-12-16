class_name ItemDB
extends RefCounted
## Material catalogue. Every system reads from this table; add new materials here.
## weight: kg, from the item's size x its material (soft waste is light, organs are about as
## dense as water, metal and glass equipment is heaviest). Bigger things are heavier.
## The rest: value: base processing value ($), tier: 0 = top layers, 1 = sealed deep layer (6 m+ below the original surface).
## chance: relative drop weight. shape/color drive the procedural mesh (see MeshFactory).

const RARITY_ORDER := ["common", "uncommon", "rare", "epic", "legendary", "mythic"]
const RARITY_COLORS := {
	"common": Color("9a9a86"), "uncommon": Color("7fa05a"), "rare": Color("4f8fc0"),
	"epic": Color("a060c8"), "legendary": Color("d8a63a"), "mythic": Color("40ffb0"),
}
const RARITY_LABELS := {
	"common": "Common", "uncommon": "Uncommon", "rare": "Rare",
	"epic": "Epic", "legendary": "Legendary", "mythic": "???",
}

const ITEMS := {
	# ---- common ----
	"gauze": {"name": "Soiled Gauze", "cat": "Contaminated", "rarity": "common", "weight": 0.75, "value": 1.0, "tier": 0, "shape": "bag", "color": Color("9c8f6a"), "chance": 30.0,
		"desc": "A wad of yellowed gauze. Still damp. Do not think about why."},
	"gloves": {"name": "Used Latex Gloves", "cat": "Contaminated", "rarity": "common", "weight": 0.7, "value": 1.0, "tier": 0, "shape": "bag", "color": Color("8fa8a0"), "chance": 28.0,
		"desc": "A tangled knot of gloves turned inside-out."},
	"pillbottle": {"name": "Empty Pill Bottle", "cat": "Containers", "rarity": "common", "weight": 0.4, "value": 2.0, "tier": 0, "shape": "cylinder", "color": Color("b46a2a"), "chance": 26.0,
		"desc": "Amber plastic. The label has been scratched off deliberately."},
	"ivbag": {"name": "Drained IV Bag", "cat": "Containers", "rarity": "common", "weight": 0.2, "value": 2.0, "tier": 0, "shape": "flat", "color": Color("cfd6d0"), "chance": 22.0,
		"desc": "A collapsed saline bag. Something dark has dried at the port."},
	"syringe": {"name": "Discarded Syringe", "cat": "Sharps", "rarity": "common", "weight": 0.1, "value": 3.0, "tier": 0, "shape": "syringe", "color": Color("d8d8d0"), "chance": 20.0,
		"desc": "Bent needle, cracked barrel. Not the one you are looking for."},
	"meds": {"name": "Expired Medication", "cat": "Pharmaceutical", "rarity": "common", "weight": 1.0, "value": 4.0, "tier": 0, "shape": "box", "color": Color("d0c8b0"), "chance": 18.0,
		"desc": "Blister packs that expired eleven years ago. Half the pills are missing."},
	"tubing": {"name": "Tangled Tubing", "cat": "Contaminated", "rarity": "common", "weight": 0.9, "value": 3.0, "tier": 0, "shape": "bag", "color": Color("7a9a8a"), "chance": 16.0,
		"desc": "Meters of surgical tubing knotted around itself like a nest."},
	# ---- uncommon ----
	"sealedvial": {"name": "Sealed Vial", "cat": "Containers", "rarity": "uncommon", "weight": 0.1, "value": 12.0, "tier": 0, "shape": "vial", "color": Color("7ab0c0"), "chance": 9.0,
		"desc": "Still sealed. The liquid inside moves slower than it should."},
	"scalpel": {"name": "Surgical Instruments", "cat": "Instruments", "rarity": "uncommon", "weight": 0.65, "value": 15.0, "tier": 0, "shape": "flat", "color": Color("aab0b4"), "chance": 8.0,
		"desc": "A roll of scalpels and clamps. Stainless, mostly."},
	"oxygen": {"name": "Oxygen Canister", "cat": "Equipment", "rarity": "uncommon", "weight": 4.7, "value": 22.0, "tier": 0, "shape": "cylinder", "color": Color("3a6a4a"), "chance": 7.0,
		"desc": "A dented green canister. The gauge reads empty. You hope."},
	"bloodbag": {"name": "Blood Bag", "cat": "Biological", "rarity": "uncommon", "weight": 0.45, "value": 18.0, "tier": 0, "shape": "flat", "color": Color("5a1010"), "chance": 6.0,
		"desc": "Unlabeled. Unrefrigerated. It is warm."},
	"labglass": {"name": "Laboratory Glassware", "cat": "Laboratory", "rarity": "uncommon", "weight": 0.65, "value": 16.0, "tier": 0, "shape": "vial", "color": Color("a0c0c8"), "chance": 7.0,
		"desc": "Beakers and flasks, some fused together by heat."},
	# ---- organs (biological waste: grab them, throw them in the grinder) ----
	# rusted parts torn out of dead hospital machines: grind them, or use them to grow helpers
	"piston": {"name": "Gurney Hydraulic Piston", "cat": "Parts", "rarity": "common", "weight": 1.4, "value": 4.0, "tier": 0, "shape": "piston", "color": Color("7a4a2a"), "chance": 10.0,
		"desc": "The lift cylinder from a hospital gurney, rusted solid at one end. Still pumps, sort of."},
	"wiring": {"name": "Monitor Wiring Harness", "cat": "Parts", "rarity": "common", "weight": 0.6, "value": 3.0, "tier": 0, "shape": "wiring", "color": Color("3a3632"), "chance": 11.0,
		"desc": "A knot of frayed cables and corroded connectors ripped out of a patient monitor."},
	"servo": {"name": "Ventilator Motor", "cat": "Parts", "rarity": "uncommon", "weight": 2.2, "value": 12.0, "tier": 0, "shape": "servo", "color": Color("6a5a48"), "chance": 5.0,
		"desc": "The rusted bellows motor from a ventilator. It turns over when you shake it, like it wants to breathe."},
	"eyeball": {"name": "Loose Eyeball", "cat": "Organs", "rarity": "common", "weight": 0.2, "value": 3.0, "tier": 0, "shape": "eye", "color": Color("e8e2d8"), "chance": 14.0,
		"desc": "It rolls to face you no matter how you set it down."},
	"intestine": {"name": "Coiled Intestine", "cat": "Organs", "rarity": "common", "weight": 2.9, "value": 4.0, "tier": 0, "shape": "intestine", "color": Color("c07a70"), "chance": 14.0,
		"desc": "Several meters of it, knotted in a slick grey-pink coil."},
	"stomach": {"name": "Stomach", "cat": "Organs", "rarity": "common", "weight": 1.7, "value": 5.0, "tier": 0, "shape": "stomach", "color": Color("b8706a"), "chance": 12.0,
		"desc": "Something inside it still sloshes."},
	"kidney": {"name": "Kidney", "cat": "Organs", "rarity": "uncommon", "weight": 0.25, "value": 14.0, "tier": 0, "shape": "kidney", "color": Color("6a1a18"), "chance": 8.0,
		"desc": "Bean-shaped, dark, and wrapped in a hospital tag with a scratched-out name."},
	"lung": {"name": "Lung", "cat": "Organs", "rarity": "uncommon", "weight": 1.4, "value": 16.0, "tier": 0, "shape": "lung", "color": Color("c88a8a"), "chance": 7.0,
		"desc": "Spongy and mottled black. A smoker, or worse."},
	"liver": {"name": "Liver", "cat": "Organs", "rarity": "uncommon", "weight": 2.5, "value": 18.0, "tier": 0, "shape": "liver", "color": Color("5a1814"), "chance": 6.0,
		"desc": "Heavy and glossy. Too pale at the edges."},
	"heart": {"name": "Human Heart", "cat": "Organs", "rarity": "rare", "weight": 1.5, "value": 75.0, "tier": 0, "shape": "heart", "color": Color("8a1c1c"), "chance": 2.4,
		"desc": "Fist-sized. For a second you could swear it twitched."},
	"brain": {"name": "Human Brain", "cat": "Organs", "rarity": "rare", "weight": 2.7, "value": 120.0, "tier": 0, "shape": "brain", "color": Color("d8a8a0"), "chance": 1.6,
		"desc": "A surgical staple still holds a numbered tag to the left lobe."},
	"tumor": {"name": "Tumor Mass", "cat": "Organs", "rarity": "rare", "weight": 1.6, "value": 170.0, "tier": 1, "shape": "tumor", "color": Color("9a8a5a"), "chance": 2.0,
		"desc": "A fist of grey-yellow growth with veins running across it. It is warm."},
	"mutheart": {"name": "Mutated Heart", "cat": "Organs", "rarity": "epic", "weight": 2.0, "value": 750.0, "tier": 1, "shape": "heart", "color": Color("4a7a3a"), "chance": 0.6,
		"desc": "Four extra chambers and green-black veins. It is still beating, slowly."},
	# ---- sealed medical containers: hold E to open them up and spill what is inside ----
	"bodybag": {"name": "Sealed Body Bag", "cat": "Sealed", "rarity": "uncommon", "weight": 45.0, "value": 5.0, "tier": 0, "shape": "bodybag", "color": Color("18191c"), "chance": 3.0,
		"locked": {"rolls": 3, "luck": 2.0, "time": 2.5, "verb": "Unzip", "cats": ["Organs"]},
		"desc": "Zipped and tagged: JOHN DOE / NO AUTOPSY. It is lighter than it should be. Hold E to unzip it."},
	"sharpsbin": {"name": "Locked Sharps Container", "cat": "Sealed", "rarity": "uncommon", "weight": 4.0, "value": 4.0, "tier": 0, "shape": "sharpsbin", "color": Color("d8b020"), "chance": 3.0,
		"locked": {"rolls": 3, "luck": 2.5, "time": 2.0, "verb": "Cut open", "cats": ["Sharps", "Serum", "Containers"]},
		"desc": "The lid is locked for disposal. Needles rattle inside, and something glass. Hold E to cut it open."},
	"organcooler": {"name": "Transplant Cooler", "cat": "Sealed", "rarity": "rare", "weight": 12.0, "value": 12.0, "tier": 0, "shape": "cooler", "color": Color("d8d8d0"), "chance": 1.4,
		"locked": {"rolls": 2, "luck": 4.0, "time": 3.5, "verb": "Break the seal on", "cats": ["Organs"]},
		"desc": "HUMAN ORGAN FOR TRANSPLANT - DO NOT X-RAY. The seal is intact. Hold E to break it."},
	"dewar": {"name": "Cryogenic Dewar", "cat": "Sealed", "rarity": "epic", "weight": 33.0, "value": 20.0, "tier": 1, "shape": "dewar", "color": Color("c8ccd0"), "chance": 1.2,
		"locked": {"rolls": 4, "luck": 6.0, "time": 6.0, "verb": "Unclamp", "cats": ["Research", "Serum", "Biological", "Organs", "Documents"]},
		"desc": "A liquid-nitrogen flask for tissue samples, clamped shut and still frosted. Hold E to unclamp the lid."},
	# ---- rare ----
	"monitor": {"name": "Broken Patient Monitor", "cat": "Equipment", "rarity": "rare", "weight": 14.0, "value": 70.0, "tier": 0, "shape": "box", "color": Color("4a4e50"), "chance": 2.5,
		"desc": "The screen is shattered. It flickers on when you lift it, showing a flat line."},
	"specimen": {"name": "Specimen Jar", "cat": "Biological", "rarity": "rare", "weight": 2.9, "value": 85.0, "tier": 0, "shape": "jar", "color": Color("6a7a3a"), "chance": 2.2,
		"desc": "Something curled in formaldehyde. It has too many joints."},
	"centrifuge": {"name": "Centrifuge Rotor", "cat": "Laboratory", "rarity": "rare", "weight": 5.0, "value": 95.0, "tier": 0, "shape": "cylinder", "color": Color("8a8e90"), "chance": 1.8,
		"desc": "Precision-machined titanium. Worth something to someone."},
	"document": {"name": "Classified Document", "cat": "Documents", "rarity": "rare", "weight": 0.1, "value": 40.0, "tier": 0, "shape": "paper", "color": Color("d8cfa8"), "chance": 1.6,
		"desc": "A folder stamped with a red seal. Read it before you grind it.", "lore": true},
	# ---- epic ----
	"cryobox": {"name": "Cryo Transport Case", "cat": "Research", "rarity": "epic", "weight": 17.0, "value": 450.0, "tier": 0, "shape": "box", "color": Color("2a4a6a"), "chance": 0.35,
		"desc": "Frost still clings to the seams. The lock has been cut."},
	"serumrack": {"name": "Serum Rack", "cat": "Research", "rarity": "epic", "weight": 0.75, "value": 380.0, "tier": 0, "shape": "vial", "color": Color("3ac0a0"), "chance": 0.3,
		"desc": "Twelve slots. Eleven empty. The last vial is labeled only with a date."},
	# ---- sealed deep layer exclusives ----
	"biosample": {"name": "Quarantined Bio-Sample", "cat": "Biological", "rarity": "rare", "weight": 2.2, "value": 160.0, "tier": 1, "shape": "jar", "color": Color("3a8a3a"), "chance": 5.0,
		"desc": "Triple-bagged and stamped LEVEL 4. The bags are breathing."},
	"harddrive": {"name": "Patient Records Drive", "cat": "Research", "rarity": "rare", "weight": 5.8, "value": 190.0, "tier": 1, "shape": "box", "color": Color("2a2e30"), "chance": 4.0,
		"desc": "A drive pulled from a server rack. Scorched, deliberately."},
	"failedcure": {"name": "Failed Cure Prototype", "cat": "Research", "rarity": "epic", "weight": 0.1, "value": 900.0, "tier": 1, "shape": "syringe", "color": Color("7a3ad0"), "chance": 1.0,
		"desc": "A syringe marked TRIAL 31 - REJECTED. The fluid has separated into layers."},
	"incubator": {"name": "Portable Incubator", "cat": "Research", "rarity": "epic", "weight": 21.0, "value": 1400.0, "tier": 1, "shape": "box", "color": Color("8a9a9a"), "chance": 0.6,
		"desc": "Still humming faintly. You do not open it."},
	"patientzero": {"name": "Patient File: ZERO", "cat": "Documents", "rarity": "legendary", "weight": 0.1, "value": 5000.0, "tier": 1, "shape": "paper", "color": Color("b03030"), "chance": 0.08,
		"desc": "The file everyone was told did not exist.", "lore": true},
	# ---- serums: unlabeled until tested on the subject (see SerumDB) ----
	"serum_amber": {"name": "Adrenal Stimulant", "unknown": "Unlabeled Syringe (Amber)", "cat": "Serum", "rarity": "uncommon", "weight": 0.1, "value": 6.0, "tier": 0, "shape": "syringe", "color": Color("d89a2a"), "chance": 4.0, "serum": true,
		"desc": "Amber fluid, faintly fizzing."},
	"serum_blue": {"name": "Ward C Sedative", "unknown": "Unlabeled Syringe (Blue)", "cat": "Serum", "rarity": "uncommon", "weight": 0.1, "value": 5.0, "tier": 0, "shape": "syringe", "color": Color("4a7ad8"), "chance": 4.0, "serum": true,
		"desc": "Pale blue. The plunger is sticky."},
	"serum_red": {"name": "Coagulant Compound", "unknown": "Unlabeled Syringe (Red)", "cat": "Serum", "rarity": "uncommon", "weight": 0.1, "value": 6.0, "tier": 0, "shape": "syringe", "color": Color("c02a2a"), "chance": 3.5, "serum": true,
		"desc": "Thick and dark red. Hopefully not blood."},
	"serum_black": {"name": "Necrotoxin N-2", "unknown": "Unlabeled Syringe (Black)", "cat": "Serum", "rarity": "uncommon", "weight": 0.1, "value": 8.0, "tier": 0, "shape": "syringe", "color": Color("161616"), "chance": 3.0, "serum": true,
		"desc": "Opaque black. The glass is cold to the touch."},
	"serum_purple": {"name": "Mutagen M-5", "unknown": "Unlabeled Syringe (Violet)", "cat": "Serum", "rarity": "rare", "weight": 0.1, "value": 25.0, "tier": 0, "shape": "syringe", "color": Color("9a3ad8"), "chance": 1.6, "serum": true,
		"desc": "Violet, and it seems to swirl on its own."},
	"serum_white": {"name": "Neural Primer", "unknown": "Unlabeled Syringe (Milky)", "cat": "Serum", "rarity": "rare", "weight": 0.1, "value": 25.0, "tier": 0, "shape": "syringe", "color": Color("e8e8e0"), "chance": 1.4, "serum": true,
		"desc": "Milky white. Someone wrote 'MEMORY?' on the barrel."},
	"serum_gold": {"name": "Metabolic Accelerant", "unknown": "Unlabeled Syringe (Gold)", "cat": "Serum", "rarity": "epic", "weight": 0.1, "value": 60.0, "tier": 0, "shape": "syringe", "color": Color("e8c040"), "chance": 0.45, "serum": true,
		"desc": "Liquid gold, warm through your glove."},
	"serum_teal": {"name": "HB-8 Trial Serum", "unknown": "Unlabeled Syringe (Teal)", "cat": "Serum", "rarity": "rare", "weight": 0.1, "value": 90.0, "tier": 1, "shape": "syringe", "color": Color("2ac0b0"), "chance": 3.0, "serum": true,
		"desc": "Teal, with a Halvorsen batch stamp."},
	"serum_glow": {"name": "HB-9 Degraded Batch", "unknown": "Glowing Syringe", "cat": "Serum", "rarity": "epic", "weight": 0.25, "value": 150.0, "tier": 1, "shape": "cure", "color": Color("40ffb0"), "chance": 0.9, "serum": true, "always_unknown": true,
		"desc": "A glass syringe in a steel cradle with a green seal. The serum glows. Could this be it?"},
	# ---- tools (never found in the junk, never ground) ----
	"plasmacan": {"name": "Portable Plasma Can", "cat": "Tool", "tool": true, "rarity": "common", "weight": 4.0, "value": 0.0, "tier": 0, "shape": "plasmacan", "color": Color("6a2a1e"), "chance": 0.0,
		"desc": "A rusted jerrycan with a fleshy bladder stitched inside. Fill it at the plasma tanks and pour it into the generator."},
	# ---- the objective ----
	"cure": {"name": "THE CURE", "unknown": "Glowing Syringe", "cat": "Serum", "serum": true, "always_unknown": true, "rarity": "mythic", "weight": 0.25, "value": 0.0, "tier": 1, "shape": "cure", "color": Color("40ffb0"), "chance": 0.0,
		"desc": "A glass syringe in a steel cradle with a green seal. The serum glows. Could this be it?", "unique": true},
}

## Plasma blood (liters) the grinder squeezes out of an item. Anything not listed gives none.
const PLASMA := {
	"bloodbag": 3.0, "mutheart": 4.0, "heart": 1.5, "liver": 1.2, "lung": 0.8, "brain": 0.6,
	"intestine": 0.6, "stomach": 0.5, "kidney": 0.5, "tumor": 0.4, "eyeball": 0.05,
	"biosample": 0.8, "specimen": 0.6, "bodybag": 8.0, "organcooler": 2.0, "sealedvial": 0.1,
}

static func plasma(id: String) -> float:
	return float(PLASMA.get(id, 0.0))

static func is_tool_item(id: String) -> bool:
	return ITEMS.has(id) and ITEMS[id].get("tool", false)

static func get_item(id: String) -> Dictionary:
	return ITEMS.get(id, {})

static func rarity_index(id: String) -> int:
	return RARITY_ORDER.find(ITEMS[id]["rarity"])

static func rarity_color(id: String) -> Color:
	return RARITY_COLORS[ITEMS[id]["rarity"]]
