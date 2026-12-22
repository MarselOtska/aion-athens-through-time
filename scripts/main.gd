## Composition root: builds the world and wires the systems together.
extends Node3D

const T := preload("res://scripts/tokens.gd")
const District := preload("res://scripts/world/district.gd")
const Player := preload("res://scripts/player/player.gd")
const EraEnvironment := preload("res://scripts/chronos/era_environment.gd")
const ChronosWheel := preload("res://scripts/chronos/chronos_wheel.gd")
const Soundscape := preload("res://scripts/audio/soundscape.gd")
const Hud := preload("res://scripts/ui/hud.gd")
const Story := preload("res://scripts/story/story.gd")
const Autotest := preload("res://scripts/autotest.gd")
const POST_SHADER := preload("res://shaders/transition_post.gdshader")

var district: Node3D
var player: CharacterBody3D
var env: Node
var wheel: Node
var audio: Node
var hud: CanvasLayer
var story: Node
var era := 0
var distortion := 0.0
var reduce_motion := false
var autotest := false
var _post_rect: ColorRect
var _post_mat: ShaderMaterial
var _time := 0.0


func _ready() -> void:
	autotest = "--autotest" in OS.get_cmdline_user_args()
	_setup_input()
	set_transition(Vector3.ZERO, 0.0, 0, 0)

	district = District.new()
	district.name = "District"
	add_child(district)
	district.build()

	env = EraEnvironment.new()
	env.name = "EraEnvironment"
	add_child(env)
	env.setup()
	env.apply(0.0)

	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.global_position = Vector3(0.0, 0.05, 9.0)

	audio = Soundscape.new()
	audio.name = "Soundscape"
	add_child(audio)
	audio.setup(player)
	player.footstep.connect(func() -> void: audio.footstep(era))

	_build_post()
	hud = Hud.new()
	add_child(hud)
	hud.set_era(0)

	wheel = ChronosWheel.new()
	wheel.name = "ChronosWheel"
	add_child(wheel)
	wheel.setup(self)
	wheel.era_changed.connect(_on_era_changed)
	wheel.recovered.connect(func(_a: Vector3, _b: Vector3) -> void: hud.say("The wheel sets you down where the stones allow.", 3.0))

	story = Story.new()
	story.name = "Story"
	add_child(story)
	story.setup(self)
	await story.capture_eleni_photo()

	if autotest:
		var t := Autotest.new()
		add_child(t)
		t.run(self)
	else:
		story.play_intro()


func set_transition(origin: Vector3, radius: float, from_era: int, to_era: int) -> void:
	RenderingServer.global_shader_parameter_set("aion_origin", origin)
	RenderingServer.global_shader_parameter_set("aion_radius", radius)
	RenderingServer.global_shader_parameter_set("aion_from", float(from_era))
	RenderingServer.global_shader_parameter_set("aion_to", float(to_era))


func set_distortion(v: float) -> void:
	distortion = v
	var shown := 0.0 if reduce_motion else v
	_post_mat.set_shader_parameter("intensity", shown)
	_post_rect.visible = shown > 0.001


## Switches era without a transition (used for the off-screen photograph).
func apply_era_instant(e: int) -> void:
	set_transition(Vector3.ZERO, 0.0, e, e)
	district.set_layer_visible(e, true)
	district.set_layer_visible(1 - e, false)
	district.apply_toggles(Vector3.ZERO, 0.0, e, e)
	env.apply(float(e))
	audio.set_mix(float(e))
	era = e
	player.set_era(e)
	hud.set_era(e)


func _on_era_changed(e: int) -> void:
	hud.set_era(e)
	story.on_era_changed(e)


func _build_post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_post_rect = ColorRect.new()
	_post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = POST_SHADER
	_post_rect.material = _post_mat
	_post_rect.visible = false
	layer.add_child(_post_rect)


func _process(delta: float) -> void:
	_time += delta
	var dial = hud.dial
	dial.charge = wheel.charge
	var a_from: float = -dial.era_angle(wheel.from_era)
	if wheel.state == ChronosWheel.State.TRANSITIONING:
		var dir := -1.0 if wheel.to_era == 1 else 1.0
		var a_to: float = -dial.era_angle(wheel.to_era) + dir * TAU
		dial.angle = lerpf(a_from, a_to, smoothstep(0.0, 1.0, wheel.progress))
	elif not wheel.is_busy():
		dial.angle = -dial.era_angle(era) + sin(_time * 38.0) * 0.02 * wheel.charge


func _unhandled_input(event: InputEvent) -> void:
	if story == null:
		return
	if story.intro_playing:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			story.skip_intro = true
			story._finish_intro()
		return
	if event.is_action_pressed("ui_cancel"):
		if hud.journal.visible:
			hud.toggle_journal()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and player.input_enabled:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("reduce_motion"):
		reduce_motion = not reduce_motion
		player.reduce_motion = reduce_motion
		set_distortion(distortion)
		hud.say("Reduced motion " + ("on" if reduce_motion else "off") + ".", 2.0)
	if not player.input_enabled:
		return
	if event.is_action_pressed("interact"):
		story.interact_current()
	elif event.is_action_pressed("camera") and not wheel.is_busy():
		story.toggle_camera()
	elif event.is_action_pressed("shoot") and player.viewfinder:
		story.take_photo()
	elif event.is_action_pressed("journal"):
		story.toggle_journal()


func _setup_input() -> void:
	_bind("move_forward", [KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]])
	_bind("move_back", [KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]])
	_bind("move_left", [KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]])
	_bind("move_right", [KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]])
	_bind("look_left", [], [], [[JOY_AXIS_RIGHT_X, -1.0]])
	_bind("look_right", [], [], [[JOY_AXIS_RIGHT_X, 1.0]])
	_bind("look_up", [], [], [[JOY_AXIS_RIGHT_Y, -1.0]])
	_bind("look_down", [], [], [[JOY_AXIS_RIGHT_Y, 1.0]])
	_bind("sprint", [KEY_SHIFT], [], [], [JOY_BUTTON_LEFT_STICK])
	_bind("chronos", [KEY_T], [], [], [JOY_BUTTON_Y])
	_bind("interact", [KEY_E], [], [], [JOY_BUTTON_A])
	_bind("camera", [KEY_C], [MOUSE_BUTTON_RIGHT], [], [JOY_BUTTON_LEFT_SHOULDER])
	_bind("shoot", [KEY_SPACE], [MOUSE_BUTTON_LEFT], [], [JOY_BUTTON_RIGHT_SHOULDER])
	_bind("journal", [KEY_J], [], [], [JOY_BUTTON_BACK])
	_bind("reduce_motion", [KEY_F1], [], [])


func _bind(action: String, keys: Array, mouse: Array, axes: Array, buttons: Array = []) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for b in mouse:
		var m := InputEventMouseButton.new()
		m.button_index = b
		InputMap.action_add_event(action, m)
	for a in axes:
		var j := InputEventJoypadMotion.new()
		j.axis = a[0]
		j.axis_value = a[1]
		InputMap.action_add_event(action, j)
	for b in buttons:
		var jb := InputEventJoypadButton.new()
		jb.button_index = b
		InputMap.action_add_event(action, jb)
