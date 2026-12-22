## Two soundscapes on their own buses (Modern, Classical) crossfaded by the
## Chronos Wheel, plus 3D sources that share positions across eras: the
## street musician becomes a kithara player on the same spot.
extends Node

const S := preload("res://scripts/audio/synth.gd")
const DIR := "res://assets/audio/"
const D := preload("res://scripts/world/district.gd")

var bus_modern := 0
var bus_classical := 0
var bus_sfx := 0
var _lp_modern: AudioEffectLowPassFilter
var _lp_classical: AudioEffectLowPassFilter
var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _bells: AudioStreamPlayer3D
var _bell_timer := 35.0


func setup(_player: Node3D) -> void:
	bus_modern = _bus("Modern")
	bus_classical = _bus("Classical")
	bus_sfx = _bus("SFX")
	_lp_modern = AudioEffectLowPassFilter.new()
	_lp_classical = AudioEffectLowPassFilter.new()
	AudioServer.add_bus_effect(bus_modern, _lp_modern)
	AudioServer.add_bus_effect(bus_classical, _lp_classical)
	set_muffle(0.0)

	_streams.shutter = S.to_wav(S.shutter(), false)
	_streams.wind_up = S.to_wav(S.wind_up(), false)
	_streams.sweep_1 = S.to_wav(S.sweep(true), false)
	_streams.sweep_0 = S.to_wav(S.sweep(false), false)
	_streams.chime = S.to_wav(S.chime(), false)
	_streams.step_stone = _variants("step_stone", 5)
	_streams.step_earth = _variants("step_earth", 6)

	# Field recordings (CC0, see ATTRIBUTIONS.md). The present is Athens' own
	# central market. No recording with speech, bells or engines goes on the
	# Classical bus.
	var music := D.MUSICIAN_POS + Vector3(0, 1.2, 0)
	_bed(_loop("market_athens.ogg"), "Modern", -9.0)
	_bed(_loop("swifts.ogg"), "Modern", -10.0)
	_emitter(_loop("pigeons.ogg"), "Modern", Vector3(1, 0.3, -70), -4.0)
	_emitter(S.to_wav(S.bouzouki_phrase(), true), "Modern", music, -4.0)
	_bells = _emitter(load(DIR + "church_bells.wav"), "Modern", D.CHURCH_POS + Vector3(0, 10, 0), 2.0, 22.0, false)
	_bed(_loop("swifts.ogg"), "Classical", -8.0, 21.0)
	_bed(_loop("cicadas.ogg"), "Classical", -9.0)
	_emitter(_loop("doves.ogg"), "Classical", Vector3(-9, 6, -30), -3.0)
	_emitter(_loop("lyre.wav"), "Classical", music, 0.0)
	_emitter(_loop("stonemason.wav"), "Classical", D.WORKSHOP_POS + Vector3(-1, 1.0, -1.6), -6.0)
	_emitter(_loop("torch.ogg"), "Classical", D.ALTAR_POS + Vector3(0, 1.3, 0), -3.0, 2.5)

	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	set_mix(0.0)


func _bus(n: String) -> int:
	var idx := AudioServer.get_bus_index(n)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, n)
		AudioServer.set_bus_send(idx, "Master")
	return idx


func _loop(file: String) -> AudioStream:
	var s: AudioStream = load(DIR + file)
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.get_length() * s.mix_rate)
	else:
		s.loop = true
	return s


## Several takes of one sound, never the same twice in a row.
func _variants(name_: String, count: int) -> AudioStream:
	var r := AudioStreamRandomizer.new()
	r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	for i in count:
		r.add_stream(i, load("%s%s_%d.wav" % [DIR, name_, i]))
	return r


func _bed(stream: AudioStream, bus: String, db: float, from: float = 0.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus
	p.volume_db = db
	add_child(p)
	p.play(from)


func _emitter(stream: AudioStream, bus: String, pos: Vector3, db: float, unit: float = 5.0, auto: bool = true) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = bus
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = unit * 14.0
	p.position = pos
	p.autoplay = auto
	add_child(p)
	return p


## 0 = present day only, 1 = 430 BCE only. Equal-power crossfade.
func set_mix(t: float) -> void:
	t = clampf(t, 0.0, 1.0)
	AudioServer.set_bus_volume_db(bus_modern, linear_to_db(maxf(cos(t * PI * 0.5), 0.0001)))
	AudioServer.set_bus_volume_db(bus_classical, linear_to_db(maxf(sin(t * PI * 0.5), 0.0001)))


## Muffles both eras while the wheel turns (0 = open, 1 = underwater).
func set_muffle(a: float) -> void:
	var hz := lerpf(20000.0, 500.0, clampf(a, 0.0, 1.0))
	_lp_modern.cutoff_hz = hz
	_lp_classical.cutoff_hz = hz


func play(key: String, db: float = 0.0, pitch: float = 1.0) -> void:
	for p in _pool:
		if not p.playing:
			p.stream = _streams[key]
			p.volume_db = db
			p.pitch_scale = pitch
			p.play()
			return


func footstep(era: int) -> void:
	play("step_stone" if era == 0 else "step_earth", -17.0 + randf() * 2.0, randf_range(0.9, 1.12))


func wind_up() -> void:
	play("wind_up", -8.0)


func sweep(to_era: int) -> void:
	play("sweep_%d" % to_era, -4.0)


func shutter() -> void:
	play("shutter", -6.0, randf_range(0.97, 1.03))


func chime() -> void:
	play("chime", -9.0)


func _process(delta: float) -> void:
	_bell_timer -= delta
	if _bell_timer <= 0.0:
		_bell_timer = randf_range(120.0, 240.0)
		_bells.play()
