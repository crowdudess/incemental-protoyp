# THE CURE: WASTE PROCESSOR

> *"One man's garbage is another man's last hope."*

A first-person incremental horror simulator built in **Godot 4.3** (GDScript, Forward+).
They threw you down **Disposal Chute 9** with the rest of the medical waste. You survived the
fall. Now you live in **The Pit**, a pitch-dark underground dump lit by failing, flickering
lamps. You dig through the junk, feed the finds to a giant rusting grinder, and grow the
operation into an automated waste-processing empire, all while looking for the one syringe
that could end a worldwide infection.

Everything happens in **one room**, The Pit, a single enclosed cavern:
- the landing mound under the chute, where new loads crash down
- mountains of stacked junk all around, every object of which you can dig out
- a steel **processing platform** in the middle with everything you need (the shredder pit,
  storage, terminal, generator, sorting table, test-subject cell, maintenance office)

There are no other rooms or levels. The rarest waste isn't behind a door but **deep down**:
dig 6 m below the original surface and you break into the **sealed biohazard layer**
(needs the *Deep Clearance* upgrade). That is where the cure is.

| | |
| --- | --- |
| ![Spawn](docs/01_spawn_grinder.png) | ![Waste falling into the shredder pit](docs/02b_shredding.png) |
| ![Object floor](docs/03_pile.png) | ![Flesh helpers](docs/08_helpers.png) |
| ![Biomass Vat](docs/09_vat.png) | |
| ![Mountain of objects](docs/03f_mountain.png) | ![Grabbing a heart](docs/03g_grab.png) |
| ![Landfill](docs/03b_landfill.png) | ![Test subject](docs/03c_test_subject.png) |
| ![Chute](docs/03d_chute.png) | ![Platform](docs/03e_platform.png) |
| ![Inspect](docs/04_inspect.png) | ![Late game](docs/06_late_game.png) |
| ![Deep hole into the sealed layer](docs/07_deep_hole.png) | ![Settings menu](docs/05b_settings.png) |

---

## Running it

1. Install **Godot 4.3 or newer** (standard build; .NET is not needed): https://godotengine.org/download
2. Open Godot, choose **Import**, and select this folder's `project.godot`.
3. Press **F5** (Run Project).

From the command line:

```bash
godot --path .
```

The game has **no art or audio files**. All meshes, textures and sounds are generated at
runtime, so the repo is pure code.

### Controls

| Key | Action |
| --- | --- |
| WASD | Walk |
| Shift | Sprint (uses stamina) |
| Mouse | Look |
| **E** | Use things. **Hold** on the junk floor to dig, also clears jams and restarts generators. E on an item puts it in your bag |
| **Left click** | **Grab** a loose item in your hands. Click again to **throw** it; **hold** to wind up a harder throw. Things too heavy to lift are **dragged** instead |
| **Right click** | While holding an item: **drop** it. With the **Suction Pack**: suck loose items into your tank |
| **G** | **Drop from your bag**, one item at a time (hold to keep dropping). Stand at the pit's edge to empty your bag into the shredder |
| **Q** | Suction Pack: fire items out of the tank, one after another (aim at the grinder) |
| Tab / I | Inventory (inspect or drop items) |
| F | Flashlight |
| **Hold E** on a sealed container | Open it: unzip a body bag, cut open a sharps bin, break the seal on a transplant cooler, unclamp a cryogenic dewar |
| Esc | Pause menu: settings, **Unstuck**, return to platform, save, wipe, quit |

All keys can be rebound in **Esc → Settings → Controls**.

### Pause menu and settings

Settings are saved to `user://settings.cfg`, separate from your save, so wiping a run keeps
them. **Reset to defaults** puts everything back.

- **Unstuck** puts you back on top of whatever is under you: the junk, a prop or the deck.
  It looks in a widening ring for a spot with headroom, and drops anything you're holding.
  **Return to platform** takes you back to the start.
- **Audio**: master, effects and ambience volume (separate audio buses), and mute when the
  window loses focus
- **Graphics**:
  - window mode (windowed, borderless or exclusive fullscreen), V-Sync, frame-rate limit
  - render resolution (FSR upscaling below 100%)
  - anti-aliasing (off, FXAA, MSAA 2x/4x, TAA)
  - shadow quality (off, low, medium, high)
  - junk render distance, field of view, brightness
  - SSAO, glow and volumetric fog toggles, FPS counter
- **Controls**: mouse sensitivity, invert Y, head bob, and rebinding for every action
  (keyboard or mouse buttons)
- **Interface**: show or hide the HUD, the key hints and the crosshair

---

## The loop

1. **Search** a garbage pile (hold E). Finds pop out as physical objects.
2. **Pick them up.** Every item has a weight that follows its size, so you can't take
   everything: your bag has a weight limit, and anything heavier than you can lift has to
   be dragged.
3. **Get them into the shredder pit.** There's nothing to click: throw them in, drop them
   from your bag at the edge (G), or fire them in with the Suction Pack. They fall to the
   cutters under gravity and get shredded.
4. The grinder **processes** each item in a processing chamber, and money comes out.
5. **Upgrade** at the physical terminal. There are 28 upgrade lines with **489 tiers** to buy (plus 4 kinds of helper you grow in the vat) in total,
   across Scavenging, Processing, Infrastructure and Automation.
6. **Automate** with conveyors, intake chutes and helpers you grow yourself from flesh.
7. **Get Deep Clearance** and dig down into the sealed layer for the cure.

### Progression highlights

- **Collection gear** goes from bare hands to a garbage bag, a heavy sack, a shopping cart, a
  hospital gurney and finally an industrial hauler. Each tier is visible in your hands or in
  front of you.
- **Grinder**: motor speed, blade value (×2 every 10 levels), hopper size, and up to 8
  **processing chambers** that bolt onto the machine where you can see them.
- **Power**: chambers and machines draw kW. Generators appear in the power shed as you buy
  them. A power shortfall slows everything down.
- **You are alone down here.** Nobody can be hired. The only help is what you grow:
  - Every helper takes **6 pieces**: organs and rusted machine parts torn out of dead
    hospital equipment. Drop them into the **Biomass Vat** on the platform: throw them in,
    or stand at its edge and drop them from your bag with G. The vat shows a checklist
    ([x] in, [ ] still needed). Anything the recipe doesn't need is spat back out.
  - When the 6th piece goes in, the mass in the vat starts to beat. A few seconds later
    the helper climbs out and goes to work, and the vat is empty for the next one.
  - **E** on the vat changes what it grows. Pieces that fit the new recipe stay in; the
    rest float back out.

    | Helper | The 6 pieces |
    | --- | --- |
    | Collector | Eyeball, Intestine, Stomach, 2 × Gurney Hydraulic Piston, Monitor Wiring Harness |
    | Loader | Eyeball, Lung, Liver, 2 × Gurney Hydraulic Piston, Ventilator Motor |
    | Sorter | 2 × Eyeball, Brain, Ventilator Motor, 2 × Monitor Wiring Harness |
    | Mechanic | Heart, Kidney, 2 × Ventilator Motor, Gurney Hydraulic Piston, Monitor Wiring Harness |

  - The three machine parts are new finds in the junk (pistons and wiring are common, motors
    uncommon). You can grind them too, but they're worth far more in the vat.
  - Helpers are **rusted machine parts grown over with human flesh**: a stitched lump of
    meat with corroded plates bolted in, six rusted piston legs with raw flesh at the
    joints, a corroded motor on its back cabled into the meat, a rusted cage for finds, an
    eyeball in a rusted camera housing, and a hydraulic arm with hook fingers. They breathe,
    scuttle and squelch, and their eye scans the dark when they're idle.
  - The terminal sells upgrades for them (Adrenal Grafts for speed, Wider Ribcages for
    carrying, Hazmat Certification for the sealed layer), but never the helpers themselves.
- **Helper jobs**:
  - **Collectors** search piles and haul finds to storage. Anything rare is set aside on the
    ground for you to inspect.
  - **Loaders** carry stock from storage into the grinder.
  - **Sorters** work the sorting table.
  - **Mechanics** clear jams and restart the generators.
- **Random events** happen every 1–2 minutes:
  - a waste load crashing down the chute (a fresh pile on the mound, all piles topped up)
  - a wrecked truck dropped down the chute
  - a sealed rare crate
  - grinder breakdowns
  - power outages
  - a mysterious package
  - a discovery surge
  - an old research container
- **Serum testing**: unlabeled syringes (amber, blue, red, black, violet, milky, gold,
  teal) turn up in the piles. You don't know what one does until you inject it into
  **Subject 0417** in the observation cell next to the site office (hold E). Outcomes:
  - research payouts
  - sedation
  - healing
  - lethal toxins (the subject can die; a replacement arrives after a while)
  - mutations
  - a whispered lore document
  - a 3-minute ×2 value buff

  Once a colour has been tested, it is identified and logged under RECORDS → SERUM TEST LOG.
  Untested syringes never go into the grinder.
- **Lore**: 12 classified documents tell the story of HB-9. Each one you recover strengthens
  the **Cure Signal**.
- **The Cure** can only drop for *you* (not for your helpers), only in the sealed deep layer, and only
  after you have recovered at least 3 documents. It is extremely rare at first, and the odds
  grow with documents read, detection gear and the number of deep-layer digs.
  - It looks exactly like the **Glowing Syringes** of the degraded HB-9 batch. Those pay out
    well and strengthen the cure signal, but they aren't the cure.
  - The only way to know is to test it on the subject. When the subject recovers, the ending
    plays.
- **There is no ground, only objects**: the whole cavern floor is medical waste and organs
  stacked in 1 m columns, up to ~110 layers deep, heaped into mountains up to 25 m high.
  Hold E anywhere to dig: the top object pops out as a real item, the stack drops a layer
  and you sink with it. **The deeper you dig below the original surface, the rarer the
  finds.** Organ-looking objects give organs. New loads crash down the chute onto the mound.
  See `world/junk_field.gd`.
- **Weight follows size.** Each item's weight is its size × its material. Soft waste is
  light, organs are about as dense as water, and metal and glass equipment is heaviest. A
  syringe is 0.1 kg, a kidney 0.25 kg, a brain 2.7 kg, an X-ray monitor 14 kg, a cryogenic
  dewar 33 kg and a full body bag 45 kg. Weight matters everywhere:
  - **Bag**: limited by Collection Gear and Back Conditioning.
  - **Hands**: you can lift up to 12 kg, plus 4 kg per level of the **Lifting Harness**
    upgrade. Anything heavier can only be dragged along the ground, and can't be thrown.
  - **Speed**: heavy things in your hands slow you down; dragging slows you a lot.
  - **Throwing**: light things fly far, heavy things barely leave your hands.
  - **Suction Pack**: pulls only up to 3 kg, plus 1.5 kg per level.
  - **Grinder**: big things take longer to shred.
- **Items are physical, Lost Bitcoin-style**: grab them, carry them in your hands, throw them
  into the shredder pit, or vacuum them up with the Suction Pack and fire them in. Nothing is
  clicked into the grinder. Items fall down the pit, land on the cutter shafts and get
  pulled into the teeth in a spray of shreds (blood for organs). When the cutters are full,
  new items rattle on top until there's room. The shafts kick back anything that shouldn't
  be ground (untested serums, the cure).
- **The grinder is an industrial shredder sunk into the platform**: a 4×4 m pit in the deck
  with sloped steel hopper walls, and four counter-rotating shafts of hooked cutter discs
  turning 2.4 m down over a hot, glowing cutting chamber. A gantry with the sign, beacon and
  a splash guard stands over the back edge, so overshooting throws drop back in. The 400 kW
  motor and gearbox sit on the deck beside it, and extra chambers bolt on in a row behind.
  Railings guard the sides; the front is open, and if you fall in, the emergency stop throws
  you back out.
- **Sealed medical containers** turn up in the junk, Lost Bitcoin-style but medical: grab and
  carry them, or hold E to open them where they lie. Each one spills several finds of its own
  kind.
  - **Body bag** (unzip): organs
  - **Sharps bin** (cut open): sharps, serums and vials
  - **Transplant cooler** (break the seal): rare organs
  - **Cryogenic dewar** (unclamp, deep layer only): research samples, serums and documents.
    It never holds the cure.
- **Depth meter**: the HUD shows how far below the original surface you are standing, and
  warns when you reach the sealed layer. Warm work lamps hang over the highest peaks, and a
  white work light shines down into the shredder pit.
- **No dirt anywhere**: the floor and the mountains are drawn entirely from props. Every
  column shows its top objects plus fillers, and on slopes and in dug holes the layers
  underneath are shown too. The only thing between objects is shadow.
- **Only medical waste and organs**: eyeballs, intestines, stomachs, kidneys, lungs, livers,
  hearts, brains, tumors and a mutated heart, plus syringes, sharps bins, waste bags,
  instrument trays and drums. The big props are hospital equipment: ambulances, gurneys,
  hospital beds, body bags, morgue drawer banks, organ fridges, autoclaves, ventilators,
  pharmacy cabinets, X-ray viewers, IV stands and stacks of biohazard bins.
- **Everything is walkable**: the junk floor is one heightmap collider, and more than 600 big props (wrecked cars, fridges, vending machines, hospital
  beds, server racks, shipping containers, mattresses, stacked crates) are solid. Some lie
  toppled and some are stacked, so you can climb over them. Piles have dome colliders you can
  walk up.
- **The landfill is made of objects**: every pile is a heap of hundreds of individual props,
  and the floor is carpeted with thousands more. The props are boxes, biohazard and bin bags,
  sharps bins, waste tubs, bottle crates, pallets, tires, gas cylinders, monitors, drums,
  scrubs and jugs. Searching takes objects off the top of a pile, and it rebuilds as it
  refills. See `util/junk_kit.gd`; everything is drawn through MultiMesh, so it stays fast.
- **Decontamination Protocol (New Game+)** becomes available after $1M lifetime earnings or
  after finding the cure. It resets the run for permanent **HOPE**:
  - each point of HOPE gives +10% value and +5% search speed
  - each cure you recover doubles all value

### No offline progression

Nothing happens while the game is closed. The save file (`user://thecure_save.json`)
stores progress only. It holds no timestamps, and nothing is ever computed from real time
that passed while you were away. Machines and helpers advance only inside `_process`, and they
also stop while the pause menu is open.

---

## Project layout

```
project.godot
scenes/main.tscn              # a single Node3D running world.gd
scripts/
  autoload/game.gd            # "Game": state, economy, loot rolls, cure odds, prestige, save/load
  autoload/settings.gd        # "Settings": options, audio buses, key binds (user://settings.cfg)
  autoload/sfx.gd             # "Sfx": procedural audio synthesis (ambience, machinery, one-shots)
  data/item_db.gd             # material catalogue (weight, value, rarity, category, description)
  data/upgrade_db.gd          # upgrade catalogue + compute_stats()
  data/lore_db.gd             # research notes and ending text
  util/mesh_factory.gd        # "MF": procedural meshes, materials, noise textures
  util/junk_kit.gd            # junk prop kit (one merged mesh per kind) + MultiMesh builder
  data/serum_db.gd            # what each syringe does to the test subject
  world/test_subject.gd       # observation cell, Subject 0417, injections and reactions
  world/junk_field.gd         # the floor: stacked objects you dig through (no ground)
  world/world.gd              # builds The Pit: cavern, junk terrain, chute, platform, props, lamps; navmesh; autosave
  world/garbage_pile.gd       # searchable piles (deplete and refill while playing)
  world/search_container.gd   # event containers (truck, crate, research container, package)
  world/loose_item.gd         # physical items (RigidBody3D)
  world/grinder.gd            # the sunken shredder pit: hopper queue, cutters, chambers, jams
  world/grinder_panel.gd      # live status panel / jam clearing
  world/storage_bin.gd, conveyor.gd, terminal.gd, generator_shed.gd
  player/player.gd            # first-person controller, hands, carts, interaction, inspection
  workers/worker.gd, worker_manager.gd   # the flesh helpers (grown in world/biomass_vat.gd)
  systems/events.gd           # random event director
  ui/ui.gd                    # HUD, inventory, terminal UI, inspect, pause, title, ending
tests/
  smoke_test.tscn             # headless end-to-end gameplay test
  screenshots.tscn            # renders in-game screenshots
```

### Extending

- **New material**: add an entry to `ItemDB.ITEMS`. Loot tables, the inventory, records and the
  grinder all pick it up automatically. Use `tier` to restrict it to a zone.
- **New upgrade**: add an entry to `UpgradeDB.UPGRADES`, give it a line in `effect_text()` and
  read it in `compute_stats()`.
- **New event**: add it to `EventDirector.EVENTS` and handle it in `trigger()`.
- **New zone**: piles and containers take a `tier`. The world builder is split per area, so a
  second zone can be added as another builder section with its own tier.
- **Interactables**: any node with `interact_prompt(player)`, `interact_hold_time(player)`
  and `interact(player)` works automatically. A hold time of 0 is instant, > 0 means hold,
  and < 0 shows the prompt only.

### Tests

```bash
godot --headless --path . res://tests/smoke_test.tscn
```

The smoke test drives the real game:

- search, pick up, weight limits and grinding
- weight: bigger things are heavier, body bags must be dragged until you have a Lifting
  Harness, heavy things slow you, the Suction Pack can't lift a monitor, and charged throws
- dropping your bag into the pit with G; the grinder has no click-to-dump
- buying all 489 upgrade tiers (helpers can't be bought)
- the Biomass Vat: a collector takes 6 pieces, a kidney it doesn't need is spat out,
  nothing grows at 5/6, it beats at 6/6 and a collector climbs out, and changing the recipe
  keeps the pieces that fit
- automation earning money
- every random event, with mechanics recovering from them
- digging: the stack drops, collision follows, depth gives rarer finds, the sealed layer
  needs Deep Clearance
- grabbing and throwing into the shredder, suction, falling into the pit
- settings reaching the game (FOV, render distance, audio buses, shadows, SSAO), key
  rebinding and reset, Unstuck and Return to platform
- opening sealed containers (body bags spill organs, dewars never give the cure)
- the cure odds and the ending
- the save/load roundtrip
