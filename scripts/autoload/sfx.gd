extends Node
## Procedural audio (autoload "Sfx"). Every sound is synthesised into an AudioStreamWAV
## at startup: no sample files. Environmental sound carries the atmosphere; there is
## no music beyond a low horror drone.

const RATE := 22050
var streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _ambient := {}
var _distant_timer := 6.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	rng.seed = 1337
	_build_all()
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_start_ambient("rain", -14.0)
	_start_ambient("wind", -12.0)
	_start_ambient("drone", -16.0)
	_start_ambient("buzz", -80.0)

func _process(delta: float) -> void:
	if Game.paused_world:
		return
	_distant_timer -= delta
	if _distant_timer <= 0.0:
		_distant_timer = rng.randf_range(4.0, 16.0)
		var r := rng.randf()
		if r < 0.5:
			play("clank_far", rng.randf_range(-18, -10), 0.25)
		elif r < 0.8:
			play("creak", -14.0, 0.3)
		else:
			play("alarm_far", -18.0, 0.05)

# ---------------- playback ----------------
func play(name: String, volume_db := 0.0, pitch_var := 0.08) -> void:
	if not streams.has(name):
		return
	for p in _pool:
		if not p.playing:
			p.stream = streams[name]
			p.volume_db = volume_db
			p.pitch_scale = 1.0 + rng.randf_range(-pitch_var, pitch_var)
			p.play()
			return

func play_at(name: String, pos: Vector3, volume_db := 0.0, pitch_var := 0.08, max_dist := 40.0) -> void:
	if not streams.has(name):
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = streams[name]
	p.volume_db = volume_db
	p.max_distance = max_dist
	p.bus = "SFX"
	p.unit_size = 4.0
	p.pitch_scale = 1.0 + rng.randf_range(-pitch_var, pitch_var)
	scene.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)

func _start_ambient(name: String, db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = streams[name]
	p.volume_db = db
	p.bus = "Ambience"
	add_child(p)
	p.play()
	_ambient[name] = p

func set_ambient_db(name: String, db: float, rate := 0.1) -> void:
	if _ambient.has(name):
		var p: AudioStreamPlayer = _ambient[name]
		p.volume_db = lerpf(p.volume_db, db, rate)

# ---------------- synthesis helpers ----------------
func _to_wav(data: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		var v := int(clampf(data[i], -1.0, 1.0) * 32000.0)
		bytes.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = data.size()
	return w

func _buf(seconds: float) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	a.resize(int(seconds * RATE))
	return a

func _env(i: int, n: int, attack: float, decay_pow := 2.0) -> float:
	var t := float(i) / n
	var a := minf(1.0, t / maxf(0.0001, attack))
	return a * pow(1.0 - t, decay_pow)

func _normalize(a: PackedFloat32Array, peak := 0.9) -> PackedFloat32Array:
	var m := 0.0001
	for v in a:
		m = maxf(m, absf(v))
	for i in a.size():
		a[i] = a[i] / m * peak
	return a

## Crossfade the tail into the head so a looping buffer has no click.
func _loopify(a: PackedFloat32Array, fade := 2000) -> PackedFloat32Array:
	var n := a.size()
	for i in fade:
		var t := float(i) / fade
		a[i] = a[i] * t + a[n - fade + i] * (1.0 - t)
	a.resize(n - fade)
	return a

# ---------------- sound design ----------------
func _build_all() -> void:
	streams["rain"] = _to_wav(_loopify(_rain()), true)
	streams["wind"] = _to_wav(_loopify(_wind()), true)
	streams["drone"] = _to_wav(_loopify(_drone(), 4000), true)
	streams["grinder"] = _to_wav(_loopify(_grinder_loop()), true)
	streams["grind_load"] = _to_wav(_loopify(_grind_load()), true)
	streams["buzz"] = _to_wav(_loopify(_buzz(), 500), true)
	streams["generator"] = _to_wav(_loopify(_generator_loop()), true)
	streams["clank"] = _to_wav(_clank(260.0, 1.0))
	streams["clank_far"] = _to_wav(_clank_far())
	streams["creak"] = _to_wav(_creak())
	streams["footstep"] = _to_wav(_footstep())
	streams["rustle"] = _to_wav(_rustle())
	streams["pickup"] = _to_wav(_pickup())
	streams["drop"] = _to_wav(_drop())
	streams["cash"] = _to_wav(_cash())
	streams["crunch"] = _to_wav(_crunch())
	streams["squelch"] = _to_wav(_squelch())
	streams["bubble"] = _to_wav(_bubble())
	streams["discover1"] = _to_wav(_chime([329.6, 392.0, 493.9]))
	streams["discover2"] = _to_wav(_chime([261.6, 311.1, 392.0, 466.2]))
	streams["discover3"] = _to_wav(_chime([220.0, 277.2, 329.6, 415.3, 554.4], 3.5))
	streams["click"] = _to_wav(_click())
	streams["beep"] = _to_wav(_beep(880.0, 0.08))
	streams["deny"] = _to_wav(_beep(160.0, 0.25))
	streams["alarm"] = _to_wav(_alarm(false))
	streams["alarm_far"] = _to_wav(_alarm(true))
	streams["power_down"] = _to_wav(_sweep(220.0, 20.0, 2.5))
	streams["power_up"] = _to_wav(_sweep(30.0, 200.0, 1.6))
	streams["truck"] = _to_wav(_truck())
	streams["heartbeat"] = _to_wav(_heartbeat())
	streams["gate"] = _to_wav(_gate())

func _rain() -> PackedFloat32Array:
	var a := _buf(3.0)
	var lp := 0.0
	for i in a.size():
		var x := rng.randf_range(-1, 1)
		lp += 0.25 * (x - lp)
		a[i] = (x - lp) * 0.5
		if rng.randf() < 0.002:  # individual drops hitting metal
			a[i] += rng.randf_range(0.4, 0.9)
	return _normalize(a, 0.5)

func _wind() -> PackedFloat32Array:
	var a := _buf(6.0)
	var lp := 0.0
	var lp2 := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1, 1)
		var cutoff := 0.01 + 0.02 * (0.5 + 0.5 * sin(TAU * t / 6.0))
		lp += cutoff * (x - lp)
		lp2 += cutoff * (lp - lp2)
		a[i] = lp2 * (0.6 + 0.4 * sin(TAU * t / 3.0))
	return _normalize(a, 0.6)

func _drone() -> PackedFloat32Array:
	var a := _buf(8.0)
	var freqs := [43.75, 44.125, 65.5, 87.5, 131.0]
	var amps := [0.5, 0.5, 0.25, 0.15, 0.05]
	for i in a.size():
		var t := float(i) / RATE
		var v := 0.0
		for k in freqs.size():
			v += sin(TAU * freqs[k] * t) * amps[k]
		a[i] = v * (0.7 + 0.3 * sin(TAU * t / 8.0))
	return _normalize(a, 0.5)

func _grinder_loop() -> PackedFloat32Array:
	var a := _buf(2.0)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var saw := fmod(t * 48.0, 1.0) * 2.0 - 1.0
		var sq := 1.0 if fmod(t * 96.5, 1.0) < 0.5 else -1.0
		var x := saw * 0.7 + sq * 0.2 + rng.randf_range(-0.15, 0.15)
		lp += 0.08 * (x - lp)
		a[i] = lp * (0.85 + 0.15 * sin(TAU * 4.0 * t))
	return _normalize(a, 0.6)

func _grind_load() -> PackedFloat32Array:
	var a := _buf(2.0)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1, 1)
		lp += 0.3 * (x - lp)
		var am := 0.5 + 0.5 * absf(sin(TAU * 3.5 * t))
		var crack := rng.randf_range(0.5, 1.0) if rng.randf() < 0.004 else 0.0
		a[i] = (x - lp) * 0.4 * am + lp * 0.6 * am + crack
	return _normalize(a, 0.7)

func _buzz() -> PackedFloat32Array:
	var a := _buf(1.0)
	for i in a.size():
		var t := float(i) / RATE
		var v := 0.0
		for h in [1, 3, 5, 7, 9]:
			v += sin(TAU * 120.0 * h * t) / h
		a[i] = v
	return _normalize(a, 0.4)

func _generator_loop() -> PackedFloat32Array:
	var a := _buf(1.0)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var pulse := pow(absf(sin(TAU * 15.0 * t)), 8.0)
		var x := rng.randf_range(-1, 1) * pulse + sin(TAU * 30.0 * t) * 0.5
		lp += 0.1 * (x - lp)
		a[i] = lp
	return _normalize(a, 0.6)

func _clank(base: float, dur: float) -> PackedFloat32Array:
	var a := _buf(dur)
	var partials := [1.0, 2.76, 5.4, 8.93, 13.3]
	for i in a.size():
		var t := float(i) / RATE
		var v := 0.0
		for k in partials.size():
			v += sin(TAU * base * partials[k] * t) * exp(-t * (3.0 + k * 3.0)) / (k + 1)
		if t < 0.02:
			v += rng.randf_range(-1, 1) * (1.0 - t / 0.02)
		a[i] = v
	return _normalize(a, 0.8)

func _clank_far() -> PackedFloat32Array:
	var dry := _clank(rng.randf_range(150, 400), 2.5)
	var a := _buf(3.5)
	var lp := 0.0
	var delay := int(0.23 * RATE)
	for i in a.size():
		var x := dry[i] if i < dry.size() else 0.0
		if i >= delay:
			x += a[i - delay] * 0.4
		lp += 0.15 * (x - lp)
		a[i] = lp
	return _normalize(a, 0.6)

func _creak() -> PackedFloat32Array:
	var a := _buf(2.0)
	var ph := 0.0
	var lp := 0.0
	for i in a.size():
		var t := float(i) / 2.0 / RATE
		var f := lerpf(80.0, 45.0, t) + sin(t * 40.0) * 6.0
		ph += f / RATE
		var x := fmod(ph, 1.0) * 2.0 - 1.0
		lp += 0.2 * (x - lp)
		a[i] = (x - lp) * sin(PI * t)
	return _normalize(a, 0.5)

func _footstep() -> PackedFloat32Array:
	var a := _buf(0.18)
	var lp := 0.0
	for i in a.size():
		var x := rng.randf_range(-1, 1)
		lp += 0.08 * (x - lp)
		var e := _env(i, a.size(), 0.05, 3.0)
		a[i] = (lp * 2.0 + (x - lp) * 0.15) * e
	return _normalize(a, 0.6)

func _rustle() -> PackedFloat32Array:
	var a := _buf(0.35)
	var lp := 0.0
	for i in a.size():
		var x := rng.randf_range(-1, 1) * (0.4 + 0.6 * rng.randf())
		lp += 0.4 * (x - lp)
		a[i] = (x - lp) * _env(i, a.size(), 0.1, 1.5) * (0.5 + 0.5 * sin(float(i) * 0.01))
	return _normalize(a, 0.5)

func _pickup() -> PackedFloat32Array:
	var a := _buf(0.14)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = (sin(TAU * lerpf(520.0, 300.0, t / 0.14) * t) * 0.6 + rng.randf_range(-0.4, 0.4)) * _env(i, a.size(), 0.02, 2.0)
	return _normalize(a, 0.5)

func _drop() -> PackedFloat32Array:
	var a := _buf(0.4)
	var lp := 0.0
	for i in a.size():
		var x := rng.randf_range(-1, 1)
		lp += 0.05 * (x - lp)
		a[i] = lp * _env(i, a.size(), 0.01, 4.0)
	return _normalize(a, 0.7)

func _cash() -> PackedFloat32Array:
	var a := _buf(0.35)
	for i in a.size():
		var t := float(i) / RATE
		var v := sin(TAU * 1250.0 * t) * exp(-t * 18.0)
		if t > 0.06:
			v += sin(TAU * 1875.0 * (t - 0.06)) * exp(-(t - 0.06) * 14.0)
		a[i] = v
	return _normalize(a, 0.35)

## Wet flesh: a few low, resonant, filtered bursts that slide down in pitch.
func _squelch() -> PackedFloat32Array:
	var a := _buf(0.45)
	var lp := 0.0
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var f := 140.0 - t * 160.0 + sin(t * 40.0) * 30.0
		ph += TAU * maxf(30.0, f) / RATE
		var noise := rng.randf_range(-1, 1)
		lp += 0.08 * (noise - lp)
		var gate := 0.6 + 0.4 * sin(t * 55.0)
		a[i] = (lp * 3.0 + sin(ph) * 0.5) * gate * _env(i, a.size(), 0.01, 0.9)
	return _normalize(a, 0.6)

## A thick bubble rising through fluid.
func _bubble() -> PackedFloat32Array:
	var a := _buf(0.25)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / RATE
		ph += TAU * (180.0 + t * 900.0) / RATE
		a[i] = sin(ph) * _env(i, a.size(), 0.005, 0.6)
	return _normalize(a, 0.5)

func _crunch() -> PackedFloat32Array:
	var a := _buf(0.5)
	var lp := 0.0
	for i in a.size():
		var x := rng.randf_range(-1, 1) * (1.0 if rng.randf() < 0.3 else 0.2)
		lp += 0.25 * (x - lp)
		a[i] = lp * _env(i, a.size(), 0.02, 1.2)
	return _normalize(a, 0.7)

func _chime(notes: Array, dur := 2.5) -> PackedFloat32Array:
	var a := _buf(dur)
	for i in a.size():
		var t := float(i) / RATE
		var v := 0.0
		for k in notes.size():
			var st := k * 0.12
			if t >= st:
				var tt := t - st
				v += (sin(TAU * notes[k] * tt) + sin(TAU * notes[k] * 1.004 * tt)) * exp(-tt * 1.6) * minf(1.0, tt * 30.0)
		a[i] = v
	return _normalize(a, 0.45)

func _click() -> PackedFloat32Array:
	var a := _buf(0.03)
	for i in a.size():
		a[i] = rng.randf_range(-1, 1) * (1.0 - float(i) / a.size())
	return _normalize(a, 0.4)

func _beep(f: float, dur: float) -> PackedFloat32Array:
	var a := _buf(dur)
	for i in a.size():
		var t := float(i) / RATE
		a[i] = (1.0 if fmod(t * f, 1.0) < 0.5 else -1.0) * _env(i, a.size(), 0.02, 1.0)
	return _normalize(a, 0.2)

func _alarm(far: bool) -> PackedFloat32Array:
	var a := _buf(3.0)
	var ph := 0.0
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var f := 600.0 + 300.0 * absf(sin(PI * t / 0.9))
		if not far:
			f = 740.0 if int(t / 0.35) % 2 == 0 else 560.0
		ph += f / RATE
		var x := sin(TAU * ph) if far else (1.0 if fmod(ph, 1.0) < 0.5 else -1.0)
		lp += (0.1 if far else 0.5) * (x - lp)
		a[i] = lp * sin(PI * t / 3.0)
	return _normalize(a, 0.4)

func _sweep(f0: float, f1: float, dur: float) -> PackedFloat32Array:
	var a := _buf(dur)
	var ph := 0.0
	for i in a.size():
		var t := float(i) / a.size()
		ph += f0 * pow(f1 / f0, t) / RATE
		a[i] = (fmod(ph, 1.0) * 2.0 - 1.0) * sin(PI * t)
	return _normalize(a, 0.5)

func _truck() -> PackedFloat32Array:
	var a := _buf(8.0)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var x := fmod(t * 38.0, 1.0) * 2.0 - 1.0 + rng.randf_range(-0.3, 0.3)
		lp += 0.04 * (x - lp)
		var env := minf(1.0, t / 2.0) * minf(1.0, (8.0 - t) / 2.0)
		var v := lp * env
		if t > 3.0 and t < 6.6 and fmod(t - 3.0, 0.6) < 0.3:
			v += sin(TAU * 1100.0 * t) * 0.12
		a[i] = v
	return _normalize(a, 0.6)

func _heartbeat() -> PackedFloat32Array:
	var a := _buf(0.6)
	for i in a.size():
		var t := float(i) / RATE
		var v := 0.0
		for st in [0.0, 0.28]:
			if t >= st:
				var tt: float = t - st
				v += sin(TAU * lerpf(70.0, 35.0, minf(1.0, tt / 0.15)) * tt) * exp(-tt * 18.0)
		a[i] = v
	return _normalize(a, 0.8)

func _gate() -> PackedFloat32Array:
	var a := _buf(3.0)
	var lp := 0.0
	for i in a.size():
		var t := float(i) / RATE
		var x := rng.randf_range(-1, 1) * (0.5 + 0.5 * sin(TAU * 11.0 * t)) + (fmod(t * 55.0, 1.0) - 0.5)
		lp += 0.05 * (x - lp)
		a[i] = lp * sin(PI * t / 3.0)
		if t > 2.7:
			a[i] += sin(TAU * 180.0 * t) * exp(-(t - 2.7) * 12.0)
	return _normalize(a, 0.6)
