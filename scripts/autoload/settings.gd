extends Node
## Player settings (autoload "Settings"). Stored in user://settings.cfg, separate from the
## save game, so wiping a run keeps your options. Engine-wide options (window, AA, render
## scale, shadows, audio buses, key binds) are applied here; scene objects (environment,
## camera, junk draw distance, HUD) listen to `changed` and read `get_v`.

signal changed

const PATH := "user://settings.cfg"
const DEFAULTS := {
	# audio (linear 0..1)
	"vol_master": 0.8, "vol_sfx": 1.0, "vol_ambience": 1.0, "mute_unfocused": true,
	# display / graphics
	"window_mode": 0,        # 0 windowed, 1 borderless fullscreen, 2 exclusive fullscreen
	"vsync": true,
	"max_fps": 0,            # 0 = unlimited
	"render_scale": 1.0,     # 3D resolution (0.5..1.0, FSR upscaling below 1)
	"aa": 1,                 # 0 off, 1 FXAA, 2 MSAA 2x, 3 MSAA 4x, 4 TAA
	"shadows": 2,            # 0 off, 1 low, 2 medium, 3 high
	"ssao": true, "glow": true, "vol_fog": true,
	"brightness": 1.0,       # exposure multiplier
	"fov": 75.0,
	"view_range": 75.0,      # junk draw distance (m)
	"show_fps": false,
	# controls
	"mouse_sens": 0.0022, "invert_y": false, "head_bob": true,
	# interface
	"show_hud": true, "show_hints": true, "show_crosshair": true, "film_grain": true,
}
## Actions the player can rebind, in menu order, with readable names.
const REBINDABLE := [
	["move_forward", "Move forward"], ["move_back", "Move back"], ["move_left", "Strafe left"],
	["move_right", "Strafe right"], ["jump", "Jump"], ["sprint", "Sprint"], ["interact", "Use / dig / bag"],
	["grab", "Grab / throw (hold to throw harder)"], ["suck", "Suction / drop held item"], ["drop", "Drop from bag"], ["shoot", "Fire tank"],
	["inventory", "Inventory"], ["flashlight", "Flashlight"],
]

var v := {}
var binds := {}          # action -> serialized event ("k:<physical keycode>" or "m:<button>")
var _defaults_binds := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	v = DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k in DEFAULTS:
			if cfg.has_section_key("settings", k):
				var val = cfg.get_value("settings", k)
				if typeof(val) == typeof(DEFAULTS[k]) or (typeof(DEFAULTS[k]) == TYPE_FLOAT and typeof(val) == TYPE_INT):
					v[k] = val
		if cfg.has_section("binds"):
			for a in cfg.get_section_keys("binds"):
				binds[a] = str(cfg.get_value("binds", a))
	for bus in ["SFX", "Ambience"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	apply()

func get_v(key: String):
	return v.get(key, DEFAULTS.get(key))

func set_v(key: String, value) -> void:
	if v.get(key) == value:
		return
	v[key] = value
	apply()
	save()
	changed.emit()

func reset_defaults() -> void:
	v = DEFAULTS.duplicate()
	binds.clear()
	for a in _defaults_binds:
		_set_action_event(a, _defaults_binds[a])
	apply()
	save()
	changed.emit()

func save() -> void:
	var cfg := ConfigFile.new()
	for k in v:
		cfg.set_value("settings", k, v[k])
	for a in binds:
		cfg.set_value("binds", a, binds[a])
	cfg.save(PATH)

func _headless() -> bool:
	return DisplayServer.get_name() == "headless"

func apply() -> void:
	# audio
	_bus_vol("Master", v["vol_master"])
	_bus_vol("SFX", v["vol_sfx"])
	_bus_vol("Ambience", v["vol_ambience"])
	# frame pacing
	Engine.max_fps = int(v["max_fps"])
	var root := get_tree().root
	# 3D resolution
	var sc: float = clampf(v["render_scale"], 0.5, 1.0)
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if sc >= 0.999 else Viewport.SCALING_3D_MODE_FSR
	root.scaling_3d_scale = sc
	# anti-aliasing
	var aa: int = v["aa"]
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	root.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_DISABLED][aa]
	root.use_taa = aa == 4
	# shadows: lamp / flashlight shadows live in the positional atlas, 0 turns them off
	var sh: int = v["shadows"]
	root.positional_shadow_atlas_size = [0, 1024, 2048, 4096][sh]
	RenderingServer.positional_soft_shadow_filter_set_quality([0, 1, 2, 3][sh])
	RenderingServer.directional_soft_shadow_filter_set_quality([0, 1, 2, 3][sh])
	if _headless():
		return
	# window
	var mode: int = v["window_mode"]
	var want: int = [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN][mode]
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v["vsync"] else DisplayServer.VSYNC_DISABLED)

func _bus_vol(bus: String, lin: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.0001, lin)))
	AudioServer.set_bus_mute(i, lin <= 0.001)

func _notification(what: int) -> void:
	if not v.has("mute_unfocused"):
		return
	var i := AudioServer.get_bus_index("Master")
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and v["mute_unfocused"]:
		AudioServer.set_bus_mute(i, true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioServer.set_bus_mute(i, v["vol_master"] <= 0.001)

# ---------------- key binds ----------------
## Called by the world once the default InputMap exists: remembers the defaults and
## applies the player's overrides on top.
func apply_binds() -> void:
	for pair in REBINDABLE:
		var a: String = pair[0]
		if not InputMap.has_action(a):
			continue
		if not _defaults_binds.has(a):
			var evs := InputMap.action_get_events(a)
			_defaults_binds[a] = event_to_str(evs[0]) if evs.size() > 0 else ""
		if binds.has(a):
			_set_action_event(a, binds[a])

func rebind(action: String, ev: InputEvent) -> void:
	var s := event_to_str(ev)
	if s == "":
		return
	binds[action] = s
	_set_action_event(action, s)
	save()
	changed.emit()

## Replaces the action's primary event (its first one); arrow keys etc. stay as extras.
func _set_action_event(action: String, s: String) -> void:
	var ev := str_to_event(s)
	if ev == null:
		return
	var evs := InputMap.action_get_events(action)
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, ev)
	for i in range(1, evs.size()):
		if event_to_str(evs[i]) != s:
			InputMap.action_add_event(action, evs[i])

func bind_label(action: String) -> String:
	if not InputMap.has_action(action):
		return "-"
	var evs := InputMap.action_get_events(action)
	if evs.is_empty():
		return "-"
	return event_label(evs[0])

static func event_to_str(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
		return "k:%d" % k
	if ev is InputEventMouseButton:
		return "m:%d" % ev.button_index
	return ""

static func str_to_event(s: String) -> InputEvent:
	if s.begins_with("k:"):
		var e := InputEventKey.new()
		e.physical_keycode = int(s.substr(2))
		return e
	if s.begins_with("m:"):
		var m := InputEventMouseButton.new()
		m.button_index = int(s.substr(2))
		return m
	return null

static func event_label(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
		return OS.get_keycode_string(k)
	if ev is InputEventMouseButton:
		match ev.button_index:
			MOUSE_BUTTON_LEFT: return "Left mouse"
			MOUSE_BUTTON_RIGHT: return "Right mouse"
			MOUSE_BUTTON_MIDDLE: return "Middle mouse"
			MOUSE_BUTTON_XBUTTON1: return "Mouse 4"
			MOUSE_BUTTON_XBUTTON2: return "Mouse 5"
		return "Mouse %d" % ev.button_index
	return "?"
