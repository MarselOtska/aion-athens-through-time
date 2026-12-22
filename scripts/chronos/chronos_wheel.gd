## The Chronos Wheel: hold to turn the bronze disc; the city changes era in
## a wave that radiates from the player.
##
## Explicit state machine:
##   IDLE -> PREPARING -> PRELOADING -> TRANSITIONING -> VALIDATING_POSITION
##        -> (RECOVERING) -> COMPLETING -> IDLE
## The player can never end up inside the new era's geometry: after the
## wave, the capsule is tested against the target layer and, if blocked,
## moved to the nearest free spot (or a known safe anchor).
extends Node

const T := preload("res://scripts/tokens.gd")

enum State { IDLE, PREPARING, PRELOADING, TRANSITIONING, VALIDATING_POSITION, COMPLETING, RECOVERING }

signal state_changed(state: int)
signal era_changed(era: int)
signal recovered(from_pos: Vector3, to_pos: Vector3)

const CHARGE_TIME := 0.7
const DURATION := 3.8
const MAX_RADIUS := 380.0

var main: Node
var state: int = State.IDLE
var enabled := false
var charge := 0.0
var progress := 0.0
var from_era := 0
var to_era := 0
var origin := Vector3.ZERO
var radius := 0.0
var last_recovery := false
var _needs_release := false
var ring: GPUParticles3D
var _ring_mat: ParticleProcessMaterial


func setup(m: Node) -> void:
	main = m
	ring = GPUParticles3D.new()
	ring.amount = 1600
	ring.lifetime = 1.6
	ring.emitting = false
	ring.local_coords = false
	ring.visibility_aabb = AABB(Vector3(-450, -20, -450), Vector3(900, 120, 900))
	_ring_mat = ParticleProcessMaterial.new()
	_ring_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	_ring_mat.emission_ring_axis = Vector3.UP
	_ring_mat.emission_ring_height = 1.4
	_ring_mat.emission_ring_radius = 1.0
	_ring_mat.emission_ring_inner_radius = 0.5
	_ring_mat.direction = Vector3.UP
	_ring_mat.spread = 25.0
	_ring_mat.initial_velocity_min = 0.3
	_ring_mat.initial_velocity_max = 1.2
	_ring_mat.gravity = Vector3(0, 0.35, 0)
	_ring_mat.scale_min = 0.35
	_ring_mat.scale_max = 0.9
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.8, 0.45, 0.9))
	g.set_color(1, Color(1.0, 0.55, 0.2, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	_ring_mat.color_ramp = gt
	ring.process_material = _ring_mat
	ring.draw_pass_1 = main.district._particle_quad(0.07, 2.2)
	main.add_child(ring)


func is_busy() -> bool:
	return state != State.IDLE


func _set_state(s: int) -> void:
	state = s
	state_changed.emit(s)


func _process(delta: float) -> void:
	if state == State.IDLE:
		var held := Input.is_action_pressed("chronos")
		if not held:
			_needs_release = false
		if enabled and held and not _needs_release:
			charge = minf(1.0, charge + delta / CHARGE_TIME)
			if charge >= 1.0:
				begin()
		else:
			charge = maxf(0.0, charge - delta * 2.5)
	elif state == State.TRANSITIONING:
		progress = minf(1.0, progress + delta / DURATION)
		radius = MAX_RADIUS * progress * progress
		main.set_transition(origin, radius, from_era, to_era)
		var near := smoothstep(0.0, 1.0, clampf(radius / 70.0, 0.0, 1.0))
		main.env.apply(lerpf(float(from_era), float(to_era), near))
		main.audio.set_mix(lerpf(float(from_era), float(to_era), near))
		main.audio.set_muffle(sin(progress * PI) * 0.8)
		main.district.apply_toggles(origin, radius, from_era, to_era)
		_ring_mat.emission_ring_radius = maxf(radius, 0.6)
		_ring_mat.emission_ring_inner_radius = maxf(radius - 0.8, 0.0)
		ring.amount_ratio = 0.0 if radius < 3.0 else clampf(1.0 - progress * 0.6, 0.25, 1.0)
		if progress >= 1.0:
			_validate()


## Starts a transition. target = -1 flips to the other era.
func begin(target: int = -1) -> void:
	if state != State.IDLE:
		return
	from_era = main.era
	to_era = (1 - from_era) if target < 0 else target
	if to_era == from_era:
		return
	charge = 1.0
	_needs_release = true
	_set_state(State.PREPARING)
	origin = main.player.global_position + Vector3(0, 1.0, 0)
	main.audio.wind_up()
	var tw := create_tween().set_parallel(true)
	tw.tween_method(Callable(main, "set_distortion"), 0.0, 0.7, 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_property(main.player, "fx_fov", 9.0, 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_property(main.player, "fx_roll", deg_to_rad(1.6) * (1 if to_era == 1 else -1), 0.45)
	await tw.finished

	_set_state(State.PRELOADING)
	# The target layer is built at load; showing it a couple of frames
	# before the wave lets the renderer prepare its pipelines.
	main.district.set_layer_visible(to_era, true)
	await get_tree().process_frame
	await get_tree().process_frame

	_set_state(State.TRANSITIONING)
	progress = 0.0
	radius = 0.0
	ring.global_position = Vector3(origin.x, 0.0, origin.z)
	ring.emitting = true
	main.audio.sweep(to_era)


func _validate() -> void:
	_set_state(State.VALIDATING_POSITION)
	ring.emitting = false
	main.set_transition(origin, 0.0, to_era, to_era)
	main.env.apply(float(to_era))
	main.audio.set_mix(float(to_era))
	main.district.apply_toggles(origin, 0.0, to_era, to_era)
	main.era = to_era
	main.player.set_era(to_era)
	await get_tree().physics_frame
	var pos: Vector3 = main.player.global_position
	last_recovery = false
	if is_blocked(pos, to_era):
		_set_state(State.RECOVERING)
		last_recovery = true
		var safe := find_safe(pos, to_era)
		var tw := create_tween()
		tw.tween_property(main.player, "global_position", safe, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await tw.finished
		main.player.velocity = Vector3.ZERO
		recovered.emit(pos, safe)
	_complete()


func _complete() -> void:
	_set_state(State.COMPLETING)
	main.district.set_layer_visible(from_era, false)
	main.audio.set_muffle(0.0)
	var tw := create_tween().set_parallel(true)
	tw.tween_method(Callable(main, "set_distortion"), main.distortion, 0.0, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_property(main.player, "fx_fov", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(main.player, "fx_roll", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
	await tw.finished
	charge = 0.0
	_set_state(State.IDLE)
	era_changed.emit(to_era)


## True when a player capsule standing at pos overlaps the era's geometry.
func is_blocked(pos: Vector3, era: int) -> bool:
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.8
	q.shape = cap
	q.transform = Transform3D(Basis(), pos + Vector3(0, 1.02, 0))
	q.collision_mask = T.era_bit(era) | T.LAYER_SHARED
	q.exclude = [main.player.get_rid()]
	return not space.intersect_shape(q, 1).is_empty()


func _ground_at(p: Vector3, era: int) -> float:
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3.0, 0), p + Vector3(0, -2.0, 0), T.era_bit(era) | T.LAYER_SHARED)
	rq.exclude = [main.player.get_rid()]
	var hit := space.intersect_ray(rq)
	return hit.position.y if not hit.is_empty() else 0.0


## Nearest walkable spot, searched in widening rings; falls back to anchors.
func find_safe(pos: Vector3, era: int) -> Vector3:
	for ring_i in range(1, 24):
		var r := ring_i * 0.45
		for k in 20:
			var a := TAU * k / 20.0 + ring_i * 0.37
			var c := Vector3(pos.x + cos(a) * r, pos.y, pos.z + sin(a) * r)
			if absf(c.x) > 23.5 or c.z > 15.5 or c.z < -95.5:
				continue
			c.y = _ground_at(c, era) + 0.02
			if c.y > pos.y + 0.7:
				continue
			if not is_blocked(c, era):
				return c
	return main.district.safe_anchor(era, pos)
