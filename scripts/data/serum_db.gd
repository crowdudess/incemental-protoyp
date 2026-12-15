class_name SerumDB
extends RefCounted
## What each serum does when injected into the test subject.
## pay: research payout (x value multiplier). dmg/heal: subject health.
## reaction: subject animation. Extras: note (reveals a document), buff (seconds of x2 value),
## signal (adds restricted-search progress to the cure odds), sleep (seconds sedated), cure.

const EFFECTS := {
	"serum_amber": {"reaction": "agitated", "dmg": 10, "pay": 45.0,
		"text": "The subject thrashes against the straps, heart rate spiking. Halvorsen pays for this kind of data."},
	"serum_blue": {"reaction": "sleep", "sleep": 20.0, "pay": 15.0,
		"text": "The subject slumps and starts snoring. Sedative. Nobody can test anything for a while."},
	"serum_red": {"reaction": "calm", "heal": 40, "pay": 20.0,
		"text": "Color returns to the subject's skin and the wounds close up. Coagulant."},
	"serum_black": {"reaction": "convulse", "dmg": 70, "pay": 0.0,
		"text": "The veins turn black. The subject screams through the gag. Necrotoxin. No useful data."},
	"serum_purple": {"reaction": "mutate", "dmg": 25, "pay": 260.0,
		"text": "Bones crack. The subject's arm grows by a few centimetres while you watch. Mutagen. The data is extremely valuable."},
	"serum_white": {"reaction": "whisper", "note": true, "pay": 60.0,
		"text": "The subject's eyes go glassy and it starts whispering things it shouldn't know."},
	"serum_gold": {"reaction": "agitated", "dmg": 15, "pay": 120.0, "buff": 180.0,
		"text": "Metabolism goes through the roof. The lab findings double the value of all processed material for 3 minutes."},
	"serum_teal": {"reaction": "convulse", "dmg": 35, "pay": 700.0, "signal": 25,
		"text": "HB-8. For a moment the subject's symptoms recede... then come back twice as hard. Partial success. Halvorsen would kill for this data."},
	"serum_glow": {"reaction": "convulse", "dmg": 30, "pay": 1500.0, "signal": 60,
		"text": "The subject's eyes clear. It speaks a name. Then the light fades and the infection floods back. HB-9, degraded. Close. The real one is still out there."},
	"failedcure": {"reaction": "convulse", "dmg": 50, "pay": 1100.0, "signal": 15,
		"text": "Trial 31. The layers in the serum separate inside the vein. A violent reaction, but plenty of data."},
	"cure": {"reaction": "cured", "cure": true, "pay": 0.0,
		"text": "The subject's breathing slows and evens out. The grey drains from its skin. For the first time in years, it looks human."},
}

static func is_testable(id: String) -> bool:
	return EFFECTS.has(id)
