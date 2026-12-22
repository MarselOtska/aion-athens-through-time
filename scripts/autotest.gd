## Scripted playthrough of milestone 1. Run with a real renderer:
##   godot --path . -- --autotest
## Saves screenshots to test_output/, prints PASS/FAIL per check and the
## measured frame rate, then exits with code 0 (all pass) or 1.
extends Node

const D := preload("res://scripts/world/district.gd")
const W := preload("res://scripts/chronos/chronos_wheel.gd")
const S := preload("res://scripts/story/story.gd")

var main: Node
var out_dir := ""
var passed := 0
var failed := 0


func run(m: Node) -> void:
	main = m
	# Real mouse or key use during the run would move the player off the marks.
	get_viewport().set_disable_input(true)
	main.player.ignore_devices = true
	out_dir = ProjectSettings.globalize_path("res://test_output")
	DirAccess.make_dir_recursive_absolute(out_dir)
	main.story.start_play()
	await _frames(45)
	await _shot("01_present_day")
	_check("starts in the present day", main.era == 0)
	_check("classical layer hidden while idle", not main.district.classical.visible)
	_check("Eleni's photograph rendered", main.story.eleni_tex != null and main.story.eleni_tex.get_width() == 1280)
	var stats := await _sample(120)
	print("PERF present-day street: %.1f fps avg, %d draw calls, %d objects" % stats)

	# Stand where the classical altar enclosure wall will appear, then turn the wheel.
	main.player.global_position = Vector3(2.5, 0.05, -3.0)
	main.player.set_look(0.35, 0.02)
	await _frames(10)
	main.wheel.begin(1)
	await _until(func() -> bool: return main.wheel.state == W.State.TRANSITIONING and main.wheel.progress > 0.2, 5.0)
	await _shot("02_transition_wave")
	await _until(func() -> bool: return main.wheel.state == W.State.IDLE, 12.0)
	_check("era switched to 430 BCE", main.era == 1)
	_check("collision recovery triggered inside the altar wall", main.wheel.last_recovery)
	print("  player after recovery: ", main.player.global_position)
	_check("player is clear of classical geometry", not main.wheel.is_blocked(main.player.global_position, 1))
	_check("present-day layer hidden after transition", not main.district.modern.visible)
	main.player.global_position = Vector3(0.6, 0.05, -11.0)
	main.player.set_look(0.06, 0.06)
	await _frames(30)
	await _shot("03_classical")
	stats = await _sample(120)
	print("PERF classical street: %.1f fps avg, %d draw calls, %d objects" % stats)

	main.story.interact("horos_1")
	_check("discovery recorded in the journal", main.story.flags.has("horos_1") and main.story.entries.size() >= 1)

	main.player.global_position = D.ELENI_POS + Vector3(0, 0.05, 0)
	main.player.set_look(S.ELENI_YAW, S.ELENI_PITCH)
	await _frames(10)
	main.story.toggle_camera()
	await _frames(40)
	await _shot("04_viewfinder_aligned")
	print("  player at the mark: ", main.player.global_position, "  score ", main.story.match_score())
	_check("viewfinder alignment over threshold", main.story.match_score() >= S.MATCH_THRESHOLD)
	main.story.take_photo()
	await _until(func() -> bool: return main.story.chapter_done, 3.0)
	_check("photograph saved", FileAccess.file_exists(main.story.last_photo_path))
	await _seconds(7.5)
	await _shot("05_photograph_completed")
	_check("narrative moment reached", main.story.chapter_done)
	await _until(func() -> bool: return main.player.input_enabled, 45.0)
	_check("control returned after the chapter ending", main.player.input_enabled)

	main.wheel.begin(0)
	await _until(func() -> bool: return main.wheel.state == W.State.IDLE and main.era == 0, 12.0)
	_check("wheel turns back to the present", main.era == 0)
	await _frames(30)
	await _shot("06_back_to_present")
	if "--closeups" in OS.get_cmdline_user_args():
		for c: Array in [["10_bouzouki", Vector3(2.3, 0.05, -18.6), -0.2, -0.05, 0], ["11_shops", Vector3(1.0, 0.05, -22.0), 1.1, 0.0, 0],
				["12_pigeons", Vector3(1.0, 0.05, -60.0), 0.0, -0.1, 0], ["13_kiosk", Vector3(0.0, 0.05, 2.0), -0.5, 0.0, 0],
				["14_lyre", Vector3(2.3, 0.05, -18.6), -0.2, -0.05, 1], ["15_stoa", Vector3(-1.5, 0.05, -20.0), 1.0, 0.1, 1],
				["16_potter", Vector3(5.6, 0.05, -20.5), -0.6, -0.05, 1], ["17_market", Vector3(0.5, 0.05, -44.0), 0.0, 0.05, 1]]:
			main.apply_era_instant(c[4])
			main.player.global_position = c[1]
			main.player.set_look(c[2], c[3])
			await _frames(30)
			await _shot(c[0])

	print("AUTOTEST %s: %d passed, %d failed" % ["PASS" if failed == 0 else "FAIL", passed, failed])
	get_tree().quit(0 if failed == 0 else 1)


func _check(label: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print(("  PASS  " if ok else "  FAIL  ") + label)


func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, n])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(cond: Callable, timeout: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()


func _sample(n: int) -> Array:
	# Uncapped, and clear of the frame that wrote the last screenshot.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await _frames(20)
	var total := 0.0
	for i in n:
		await get_tree().process_frame
		total += get_process_delta_time()
	var fps := n / maxf(total, 0.0001)
	var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var objs := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	return [fps, calls, objs]
