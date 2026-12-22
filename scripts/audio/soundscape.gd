## Two soundscapes on their own buses (Modern, Classical) crossfaded by the
## Chronos Wheel, plus 3D sources that share positions across eras: the
## street musician becomes a kithara player on the same spot.
extends Node

const S := preload("res://scripts/audio/synth.gd")
const D := preload("res://scripts/world/district.gd")

var bus_modern := 0
var bus_classical := 0
var bus_sfx := 0
var _lp_modern: AudioEffectLowPassFilter
var _lp_classical: AudioEffectLowPassFilter
var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _swift: AudioStreamPlayer3D
var _swift_timer := 4.0
var _player: Node3D


func setup(player: Node3D) -> void:
	_player = player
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
	_streams.step_stone = S.to_wav(S.step(true), false)
	_streams.step_earth = S.to_wav(S.step(false), false)
	_streams.swift = S.to_wav(S.swift_call(), false)

	_bed(S.to_wav(S.city_bed(9.0), true), "Modern", -12.0)
	_bed(S.to_wav(S.ancient_bed(9.0), true), "Classical", -11.0)
	_emitter(S.to_wav(S.bouzouki_phrase(), true), "Modern", D.MUSICIAN_POS + Vector3(0, 1.2, 0), -4.0)
	_emitter(S.to_wav(S.lyre_phrase(), true), "Classical", D.MUSICIAN_POS + Vector3(0, 1.2, 0), -3.0)
	_emitter(S.to_wav(S.chisel_loop(7.0), true), "Classical", D.WORKSHOP_POS + Vector3(-1, 1.0, -1.6), -10.0)

	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	_swift = AudioStreamPlayer3D.new()
	_swift.stream = _streams.swift
	_swift.bus = "SFX"
	_swift.unit_size = 18.0
	_swift.volume_db = -14.0
	add_child(_swift)
	set_mix(0.0)


func _bus(n: String) -> int:
	var idx := AudioServer.get_bus_index(n)
	if idx == -1:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, n)
		AudioServer.set_bus_send(idx, "Master")
	return idx


func _bed(stream: AudioStream, bus: String, db: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus
	p.volume_db = db
	p.autoplay = true
	add_child(p)


func _emitter(stream: AudioStream, bus: String, pos: Vector3, db: float) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = bus
	p.volume_db = db
	p.unit_size = 5.0
	p.max_distance = 70.0
	p.position = pos
	p.autoplay = true
	add_child(p)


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
	_swift_timer -= delta
	if _swift_timer <= 0.0 and _player != null:
		_swift_timer = randf_range(3.5, 9.0)
		var a := randf() * TAU
		_swift.global_position = _player.global_position + Vector3(cos(a) * 14.0, randf_range(12.0, 22.0), sin(a) * 14.0)
		_swift.pitch_scale = randf_range(0.9, 1.15)
		_swift.play()
