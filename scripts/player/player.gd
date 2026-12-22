## First-person photographer. Unhurried walk, gentle head motion, a camera
## that can be raised to the eye (viewfinder FOV), and hooks the Chronos
## Wheel uses for its camera choreography (fov punch, roll).
extends CharacterBody3D

const T := preload("res://scripts/tokens.gd")

signal footstep

const EYE := 1.62
const WALK := 2.7
const SPRINT := 4.6
const BASE_FOV := 72.0
const VIEWFINDER_FOV := 50.0

var head: Node3D
var camera: Camera3D
var input_enabled := false
var ignore_devices := false  # set by the scripted playthrough
var reduce_motion := false
var viewfinder := false
var look_sensitivity := 0.0022
var yaw := 0.0
var pitch := 0.0
var fx_fov := 0.0  # transition punch, added to FOV
var fx_roll := 0.0  # transition roll, radians

var _bob := 0.0
var _last_step_sign := 1.0


func _ready() -> void:
	collision_layer = T.LAYER_PLAYER
	collision_mask = T.LAYER_SHARED | T.LAYER_MODERN
	floor_snap_length = 0.35
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	head = Node3D.new()
	head.position.y = EYE
	add_child(head)
	camera = Camera3D.new()
	camera.fov = BASE_FOV
	camera.near = 0.05
	camera.far = 2500.0
	head.add_child(camera)
	camera.current = true


func set_era(era: int) -> void:
	collision_mask = T.LAYER_SHARED | T.era_bit(era)


func set_look(new_yaw: float, new_pitch: float) -> void:
	yaw = new_yaw
	pitch = new_pitch
	rotation.y = yaw
	head.rotation.x = pitch


func forward() -> Vector3:
	return -camera.global_transform.basis.z


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or ignore_devices:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := look_sensitivity * (0.6 if viewfinder else 1.0)
		yaw -= event.relative.x * s
		pitch = clampf(pitch - event.relative.y * s, deg_to_rad(-75), deg_to_rad(75))


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	var dir := Vector3.ZERO
	var speed := WALK
	if input_enabled and not ignore_devices:
		var v := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		dir = (transform.basis * Vector3(v.x, 0, v.y))
		if dir.length() > 1.0:
			dir = dir.normalized()
		if Input.is_action_pressed("sprint") and not viewfinder:
			speed = SPRINT
		if viewfinder:
			speed = WALK * 0.5
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		yaw -= look.x * delta * 2.4
		pitch = clampf(pitch - look.y * delta * 1.8, deg_to_rad(-75), deg_to_rad(75))
	var target := dir * speed
	var accel := 10.0 if dir.length() > 0.01 else 12.0
	velocity.x = lerpf(velocity.x, target.x, clampf(accel * delta, 0, 1))
	velocity.z = lerpf(velocity.z, target.z, clampf(accel * delta, 0, 1))
	move_and_slide()

	rotation.y = yaw
	head.rotation.x = pitch
	var hs := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hs > 0.3:
		_bob += delta * hs * 2.1
		var s := sin(_bob)
		if signf(s) != _last_step_sign:
			_last_step_sign = signf(s)
			footstep.emit()
	var amp := 0.0 if reduce_motion else 0.022
	head.position.y = lerpf(head.position.y, EYE + absf(sin(_bob)) * amp, 0.25)
	camera.rotation.z = lerpf(camera.rotation.z, (0.0 if reduce_motion else fx_roll) + (sin(_bob * 0.5) * 0.004 if not reduce_motion else 0.0), 0.2)
	var target_fov := (VIEWFINDER_FOV if viewfinder else BASE_FOV) + (0.0 if reduce_motion else fx_fov)
	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 7.0, 0, 1))
