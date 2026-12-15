class_name LoreDB
extends RefCounted
## Research notes. Each Classified Document recovered reveals the next unread note.
## Notes strengthen the Cure Signal (see Game.cure_chance()).

const NOTES := [
	{"title": "MEMO 01 - Disposal Contract", "body": "Per the agreement with Halvorsen Biomedical, all Ward C waste is to be routed to Site 9 without manifest. Drivers are not to open containers. Drivers are not to ask questions. Payment doubles for night runs."},
	{"title": "NURSE LOG - Ward C", "body": "Third patient this week who stopped responding to everything. Not unconscious. Just... still. Eyes tracking. Dr. Okafor says it's the new strain. Dr. Okafor has stopped sleeping."},
	{"title": "LAB REPORT 14", "body": "Compound HB-7 halts progression in 4 of 6 subjects. Subjects 2 and 5 accelerated. Recommend dose adjustment. Recommend we stop writing down what happened to 2 and 5."},
	{"title": "SHIPPING MANIFEST (TORN)", "body": "...crate 31-C: cold chain, DO NOT GRIND. crate 31-D: cold chain, DO NOT GRIND. crate 31-E: [illegible] ... rerouted to restricted cell, north fence..."},
	{"title": "PERSONAL LETTER", "body": "Mara - if this reaches you, they shut the lab. They're burying everything at the landfill like it never happened. I hid one. The good one. I can't tell you where on paper. Look north. Look deep. - E."},
	{"title": "MEMO 06 - Containment", "body": "Restricted cell at Site 9 is to remain fenced. Any worker found beyond the north gate is to be terminated from contract. Keycard access only."},
	{"title": "LAB REPORT 22", "body": "HB-9 is stable. Full reversal in all twelve subjects. Total. We did it. Board meeting tomorrow. I have never been so happy in my life."},
	{"title": "BOARD MINUTES (REDACTED)", "body": "Motion: HB-9 to be shelved. Reason: [REDACTED] treatment revenue projections [REDACTED] a cure ends the market [REDACTED]. Motion carried 6-1. Destroy all samples."},
	{"title": "DR. OKAFOR - FINAL ENTRY", "body": "They took the samples. All but one. Elias got it out in a cryo cradle, steel housing, green seal. If you are reading this in the garbage, then the garbage is where it is. Please keep digging."},
	{"title": "SITE 9 SURVEY", "body": "Ground-penetrating scan of the north cell shows dense medical fill to 14m depth. Anomalous thermal signature at grid N-4. Survey team declined to excavate. Survey team reported hearing something."},
	{"title": "TRUCK DRIVER STATEMENT", "body": "Last load I hauled out there had a steel box in it, like a little coffin for a needle. Guy in a lab coat paid me cash to put it at the bottom. Said someone would come for it. Nobody ever came."},
	{"title": "WORLD HEALTH BULLETIN", "body": "Infection rate now exceeds containment capacity on all continents. No treatment exists. All research programs have reported failure. Citizens are advised to remain indoors."},
]

const ENDING := [
	"The cradle is cold steel. The seal is green.",
	"Inside, the serum glows with a soft, impossible light.",
	"HB-9. The last one. Buried under fourteen meters of the world's refuse.",
	"Somewhere, a board voted to destroy it.",
	"Somewhere, a man named Elias hid it anyway.",
	"And beneath the grinder's endless roar, you found it.",
	"Above you, the chute still drips. Tonight, you climb it.",
	"One man's garbage is another man's last hope.",
]
