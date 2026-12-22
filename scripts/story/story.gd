## Chapter I, "The Boundary".
## Eleni's forty-first photograph shows this street with a colonnade that no
## longer exists. The player finds where she stood (chalk mark), turns the
## wheel, and completes the photograph by rephotography: the viewfinder
## overlays her print and scores the match of position and angle.
extends Node

const D := preload("res://scripts/world/district.gd")
const P := preload("res://scripts/player/player.gd")

const ELENI_YAW := 0.0524  # 3 degrees to the left
const ELENI_PITCH := 0.0873  # 5 degrees up, towards the Rock
const MATCH_THRESHOLD := 0.62
const ELENI_NOTE := "\"No. 41. Ermou, by the old olive, facing the Rock. Unfinished: the light is wrong, or the century is. Stand where I stood.\""

var main: Node
var eleni_tex: Texture2D
var entries: Array = []
var flags := {}
var photos := 0
var chapter_done := false
var intro_playing := false
var skip_intro := false
var last_photo_path := ""
var _current: Dictionary = {}
var _shooting := false
var _crane: Tween

var interactables := [
	{"id": "chalk", "era": 0, "pos": D.ELENI_POS, "radius": 1.6, "prompt": "E    Examine the chalk mark"},
	{"id": "horos_0", "era": 0, "pos": D.HOROS_POS, "radius": 2.2, "prompt": "E    Examine the worn stone"},
	{"id": "horos_1", "era": 1, "pos": D.HOROS_POS, "radius": 2.2, "prompt": "E    Read the inscription"},
	{"id": "panels", "era": 1, "pos": D.PANELS_POS, "radius": 3.2, "prompt": "E    Look at the paintings"},
	{"id": "altar", "era": 1, "pos": D.ALTAR_POS, "radius": 3.4, "prompt": "E    Approach the altar"},
	{"id": "musician", "era": 0, "pos": D.MUSICIAN_POS, "radius": 2.4, "prompt": "E    Listen"},
	{"id": "lyre", "era": 1, "pos": D.MUSICIAN_POS, "radius": 2.4, "prompt": "E    Listen"},
]


func setup(m: Node) -> void:
	main = m
	main.hud.set_journal(entries, ELENI_NOTE)


## Renders Eleni's view of 430 BCE once, off-screen, while the screen is black.
func capture_eleni_photo() -> void:
	main.apply_era_instant(1)
	var vp := SubViewport.new()
	vp.size = Vector2i(1280, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	main.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = P.VIEWFINDER_FOV
	cam.far = 2500.0
	vp.add_child(cam)
	cam.global_position = D.ELENI_POS + Vector3(0, P.EYE, 0)
	cam.rotation = Vector3(ELENI_PITCH, ELENI_YAW, 0)
	cam.current = true
	for i in 5:
		await RenderingServer.frame_post_draw
	eleni_tex = ImageTexture.create_from_image(vp.get_texture().get_image())
	vp.queue_free()
	main.apply_era_instant(0)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func play_intro() -> void:
	intro_playing = true
	var hud = main.hud
	var p = main.player
	hud.letterbox(true, 0.01)
	await hud.center("My grandmother Eleni left me forty-one photographs of Athens.", 4.4)
	if skip_intro:
		_finish_intro()
		return
	await hud.center("Forty of them are finished.", 3.0)
	if skip_intro:
		_finish_intro()
		return
	hud.show_card(eleni_tex, null, 0.0)
	await _wait(4.0)
	await hud.hide_card()
	if skip_intro:
		_finish_intro()
		return
	await hud.center("The last one shows a street I walk every summer,\nand a colonnade that has not stood there for two thousand years.", 6.0, 26)
	if skip_intro:
		_finish_intro()
		return
	await hud.center("In the same box, wrapped in her scarf: a bronze disc, ringed like a tree.", 4.6, 26)
	if skip_intro:
		_finish_intro()
		return

	# Crane shot down the street to the photographer's eye.
	var cam: Camera3D = p.camera
	var end_t: Transform3D = p.head.global_transform
	cam.top_level = true
	var start := Transform3D(Basis.from_euler(Vector3(deg_to_rad(-3.0), 0.0, 0.0)), Vector3(0.0, 23.0, 30.0))
	cam.global_transform = start
	hud.fade(0.0, 2.8)
	_crane = create_tween()
	var tw := _crane
	tw.tween_method(func(v: float) -> void: cam.global_transform = start.interpolate_with(end_t, v), 0.0, 1.0, 8.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	hud.title("ΑΙΩΝ", "ATHENS.  ONE CITY.  THREE THOUSAND YEARS.", 6.5)
	await tw.finished
	cam.top_level = false
	cam.transform = Transform3D.IDENTITY
	_finish_intro()


func _finish_intro() -> void:
	if not intro_playing:
		return
	intro_playing = false
	var hud = main.hud
	var cam: Camera3D = main.player.camera
	if _crane:
		_crane.kill()
	cam.top_level = false
	cam.transform = Transform3D.IDENTITY
	hud.clear_overlays()
	hud.fade(0.0, 0.6)
	start_play()


func start_play() -> void:
	var hud = main.hud
	hud.fade(0.0, 0.6)
	hud.letterbox(false)
	hud.set_hud_visible(true)
	hud.set_objective("Find where Eleni stood. Her photograph faces the Rock.")
	main.player.input_enabled = true
	main.wheel.enabled = true
	if not main.autotest:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	var hud = main.hud
	var p = main.player
	if p == null or not p.input_enabled:
		hud.prompt("")
		return
	_current = {}
	if not main.wheel.is_busy() and not p.viewfinder:
		var best := 99.0
		var pp: Vector3 = p.global_position
		var fwd: Vector3 = p.forward()
		fwd.y = 0.0
		fwd = fwd.normalized()
		for it in interactables:
			if it.era != main.era:
				continue
			var to: Vector3 = it.pos - pp
			to.y = 0.0
			var d := to.length()
			if d < it.radius and (d < 0.8 or fwd.dot(to.normalized()) > 0.55) and d < best:
				best = d
				_current = it
	hud.prompt(_current.get("prompt", ""))
	if p.viewfinder:
		var s := match_score()
		hud.set_match(s, "ELENI No. 41   ·   MATCH %d%%" % int(round(s * 100.0)))


func match_score() -> float:
	var p = main.player
	var d := Vector2(p.global_position.x - D.ELENI_POS.x, p.global_position.z - D.ELENI_POS.z).length()
	var dyaw := absf(wrapf(p.yaw - ELENI_YAW, -PI, PI))
	var dpitch := absf(p.pitch - ELENI_PITCH)
	return clampf(1.0 - d / 2.5, 0.0, 1.0) * clampf(1.0 - dyaw / deg_to_rad(25.0), 0.0, 1.0) * clampf(1.0 - dpitch / deg_to_rad(20.0), 0.0, 1.0)


func interact_current() -> void:
	if not _current.is_empty():
		interact(_current.id)


func _entry(id: String, tag: String, title: String, body: String) -> bool:
	if flags.has(id):
		return false
	flags[id] = true
	entries.append({"tag": tag, "title": title, "body": body})
	main.hud.set_journal(entries, ELENI_NOTE)
	return true


func interact(id: String) -> void:
	var hud = main.hud
	match id:
		"chalk":
			_entry("chalk", "FICTIONAL", "Eleni's chalk mark", "A circle and a number at the corner by the old olive tree. She marked where she stood.")
			hud.say("A chalk circle, half washed away by the street cleaners. Inside it, in Eleni's hand: 41.", 5.0)
			if not chapter_done:
				hud.set_objective("Raise your camera here (C) and line up Eleni's photograph.")
		"horos_0":
			_entry("horos_0", "FICTIONAL", "A worn stone in the pavement", "Too old to be a kerb. Letters, almost gone: ...ΟΡΟΣ... (This present-day fragment is invented for the game.)")
			hud.say("A stone stump at the foot of the wall. Too old to be a kerb. Letters, almost gone: ...ΟΡΟΣ...", 5.0)
			_check_boundary()
		"horos_1":
			_entry("horos_1", "DOCUMENTED", "Boundary stone of the Agora", "ΗΟΡΟΣ ΕΙΜΙ ΤΕΣ ΑΓΟΡΑΣ: \"I am the boundary of the Agora.\" Stones with this inscription were set around 500 BCE; one still stands where it was placed, at the south-west corner of the Ancient Agora. Its position on this street is a composite for the game.")
			main.audio.chime()
			hud.say("ΗΟΡΟΣ ΕΙΜΙ ΤΕΣ ΑΓΟΡΑΣ.   \"I am the boundary of the Agora.\"", 5.0)
			_check_boundary()
		"panels":
			_entry("panels", "HYPOTHETICAL", "Painted panels", "Ancient writers, Pausanias among them, describe great paintings in a stoa on the Agora, including the Battle of Marathon. None survive. These shapes stand in for what is lost; they are not a reconstruction of it.")
			hud.say("Painted boards along the back wall. What they showed survives only in description.", 5.0)
		"altar":
			_entry("altar", "RECONSTRUCTED", "Altar of the Twelve Gods", "Herodotus measures distances from Athens from this altar (Histories 2.7). Its enclosure is reconstructed in simplified form; its place on this street is a composite for the game.")
			hud.say("The Altar of the Twelve Gods. Every road out of Athens was measured from here.", 5.0)
		"musician":
			hud.say("He plays for the café tables, mostly to himself.", 4.0)
		"lyre":
			hud.say("A kithara player tunes by ear. Same corner. Same evening light.", 4.0)


func _check_boundary() -> void:
	if flags.has("horos_0") and flags.has("horos_1") and not flags.has("boundary"):
		flags.boundary = true
		main.audio.chime()
		await _wait(5.2)
		main.hud.say("The same stone. Twenty-four centuries apart, and the street still bends around it.", 5.5)


func toggle_camera() -> void:
	var p = main.player
	p.viewfinder = not p.viewfinder
	main.hud.set_viewfinder(p.viewfinder, eleni_tex, photos + 1)


func toggle_journal() -> void:
	main.hud.toggle_journal()


func take_photo() -> void:
	if _shooting:
		return
	_shooting = true
	var score := match_score()
	main.hud.visible = false
	await RenderingServer.frame_post_draw
	var img: Image = main.get_viewport().get_texture().get_image()
	main.hud.visible = true
	main.audio.shutter()
	main.hud.flash()
	photos += 1
	DirAccess.make_dir_recursive_absolute("user://photos")
	last_photo_path = "user://photos/aion_%03d_%s.png" % [photos, "present" if main.era == 0 else "430bce"]
	img.save_png(last_photo_path)
	var tex := ImageTexture.create_from_image(img)
	main.hud.show_polaroid(tex)
	main.hud.viewfinder.frame_no = photos + 1
	_shooting = false
	if score >= MATCH_THRESHOLD:
		if main.era == 1 and not chapter_done:
			await finale(tex)
		elif main.era == 0 and not flags.has("matched_present"):
			flags.matched_present = true
			main.hud.say("Same street. Same angle. But in her print, columns stand where the shops are.", 5.0)
			if not chapter_done:
				main.hud.set_objective("Hold T to turn the bronze wheel.")


func on_era_changed(era: int) -> void:
	if era == 1 and not flags.has("first_classical"):
		flags.first_classical = true
		main.hud.say("Athens, 430 BCE. The Parthenon is newly finished; the city is at war with Sparta.", 5.5)
		if not chapter_done:
			main.hud.set_objective("Stand where Eleni stood. Raise your camera (C) and finish her photograph.")


func finale(tex: Texture2D) -> void:
	chapter_done = true
	var hud = main.hud
	var p = main.player
	p.input_enabled = false
	p.viewfinder = false
	main.wheel.enabled = false
	hud.set_viewfinder(false, null, photos + 1)
	hud.letterbox(true)
	hud.set_hud_visible(false)
	await _wait(0.9)
	main.audio.chime()
	hud.show_card(eleni_tex, tex, 0.0)
	await _wait(1.2)
	await hud.develop_card(3.4)
	await hud.say("She stood here. Not in this century, but in this place.", 4.6)
	await hud.say("The colonnade was there all along. Only the light had changed.", 4.6)
	if flags.has("boundary"):
		await hud.say("Some things stay where they are put.", 3.6)
	await hud.say("Eleni never finished this photograph. She left it for someone to stand where she stood.", 5.6)
	await hud.hide_card()
	_entry("photo41", "FICTIONAL", "Photograph No. 41, completed", "Two exposures, one frame: Eleni's half and mine, the same street twenty-four centuries apart.")
	await hud.title("Chapter I", "THE BOUNDARY", 5.0)
	hud.letterbox(false)
	hud.set_hud_visible(true)
	hud.set_objective("Chapter I complete. Wander freely: the wheel turns both ways.")
	p.input_enabled = true
	main.wheel.enabled = true
