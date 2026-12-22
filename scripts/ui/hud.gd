## All screen UI: era plate, objective, subtitles, prompts, the bronze
## Chronos dial, the camera viewfinder, photographs and the journal.
## Typography: serif (Iowan Old Style / Palatino) for narrative, a quiet
## sans (Avenir Next) for system text. Palette in scripts/tokens.gd.
extends CanvasLayer

const T := preload("res://scripts/tokens.gd")
const PRINT_SHADER := preload("res://shaders/photo_print.gdshader")

var root: Control
var dial: WheelDial
var viewfinder: Viewfinder
var ghost: TextureRect
var era_title: Label
var era_chip: Label
var objective: Label
var subtitle_label: Label
var center_label: Label
var title_label: Label
var tagline_label: Label
var prompt_label: Label
var controls_label: Label
var crosshair: ColorRect
var bar_top: ColorRect
var bar_bottom: ColorRect
var fade_rect: ColorRect
var flash_rect: ColorRect
var card: TextureRect
var card_mat: ShaderMaterial
var polaroid: Control
var polaroid_tex: TextureRect
var journal: PanelContainer
var journal_text: RichTextLabel
var _sub_tween: Tween
var _center_tween: Tween
var _title_tween: Tween
var _card_tween: Tween
var _hud_items: Array[Control] = []


func _ready() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	ghost = TextureRect.new()
	ghost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.stretch_mode = TextureRect.STRETCH_SCALE
	ghost.modulate = Color(1.0, 0.92, 0.78, 0.0)
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ghost)

	viewfinder = Viewfinder.new()
	viewfinder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewfinder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewfinder.visible = false
	root.add_child(viewfinder)

	crosshair = ColorRect.new()
	crosshair.color = Color(T.PARCHMENT, 0.7)
	crosshair.size = Vector2(4, 4)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-2, -2)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)

	era_title = _label(T.serif(), 22, T.PARCHMENT)
	era_title.position = Vector2(40, 34)
	era_chip = _label(T.sans(), 12, T.BRONZE_LIGHT)
	era_chip.position = Vector2(42, 66)
	objective = _label(T.serif_italic(), 17, Color(T.PARCHMENT, 0.85))
	objective.position = Vector2(40, 92)
	objective.custom_minimum_size = Vector2(520, 0)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud_items.append_array([era_title, era_chip, objective])

	prompt_label = _label(T.sans(), 15, T.PARCHMENT)
	prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.size = Vector2(600, 30)
	_at(prompt_label, Vector2(-300, 46))

	controls_label = _label(T.sans(), 13, Color(T.PARCHMENT, 0.7))
	controls_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_at(controls_label, Vector2(40, -64))
	controls_label.text = "WASD walk   ·   Shift stroll faster   ·   hold T turn the wheel   ·   C camera   ·   E examine   ·   J journal   ·   F1 reduce motion"
	_hud_items.append(controls_label)

	dial = WheelDial.new()
	dial.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	dial.size = Vector2(176, 176)
	dial.position = Vector2(-216, -220)
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dial)
	_hud_items.append(dial)

	bar_top = _bar(true)
	bar_bottom = _bar(false)

	subtitle_label = _label(T.serif(), 24, T.PARCHMENT)
	subtitle_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_label.size = Vector2(1000, 90)
	_at(subtitle_label, Vector2(-500, -170))
	subtitle_label.modulate.a = 0.0

	fade_rect = ColorRect.new()
	fade_rect.color = Color(0.03, 0.025, 0.02, 1.0)
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade_rect)

	card = TextureRect.new()
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_SCALE
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.size = Vector2(800, 470)
	card.position = Vector2(-400, -270)
	card.pivot_offset = card.size * 0.5
	card.rotation = deg_to_rad(-1.2)
	card_mat = ShaderMaterial.new()
	card_mat.shader = PRINT_SHADER
	card.material = card_mat
	card.modulate.a = 0.0
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card)

	center_label = _label(T.serif(), 30, T.PARCHMENT)
	center_label.set_anchors_preset(Control.PRESET_CENTER)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	center_label.size = Vector2(980, 200)
	_at(center_label, Vector2(-490, -100))
	center_label.modulate.a = 0.0

	title_label = _label(T.serif(), 120, T.PARCHMENT)
	title_label.set_anchors_preset(Control.PRESET_CENTER)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.size = Vector2(900, 150)
	_at(title_label, Vector2(-450, -150))
	title_label.modulate.a = 0.0
	tagline_label = _label(T.sans(), 18, T.BRONZE_LIGHT)
	tagline_label.set_anchors_preset(Control.PRESET_CENTER)
	tagline_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tagline_label.size = Vector2(900, 40)
	_at(tagline_label, Vector2(-450, 10))
	tagline_label.modulate.a = 0.0

	flash_rect = ColorRect.new()
	flash_rect.color = Color(1, 0.98, 0.94, 0.0)
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)

	polaroid = ColorRect.new()
	(polaroid as ColorRect).color = Color("ece4d2")
	polaroid.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	polaroid.size = Vector2(300, 196)
	polaroid.position = Vector2(40, 40)
	polaroid.rotation = deg_to_rad(2.0)
	polaroid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(polaroid)
	polaroid_tex = TextureRect.new()
	polaroid_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	polaroid_tex.stretch_mode = TextureRect.STRETCH_SCALE
	polaroid_tex.position = Vector2(10, 10)
	polaroid_tex.size = Vector2(280, 157)
	polaroid.add_child(polaroid_tex)

	journal = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(T.INK, 0.94)
	sb.border_color = Color(T.BRONZE, 0.8)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(32)
	journal.add_theme_stylebox_override("panel", sb)
	journal.set_anchors_preset(Control.PRESET_CENTER)
	journal.size = Vector2(760, 560)
	journal.position = Vector2(-380, -280)
	journal.visible = false
	root.add_child(journal)
	journal_text = RichTextLabel.new()
	journal_text.bbcode_enabled = true
	journal_text.scroll_active = true
	journal_text.add_theme_font_override("normal_font", T.serif())
	journal_text.add_theme_font_override("italics_font", T.serif_italic())
	journal_text.add_theme_font_override("bold_font", T.sans())
	journal_text.add_theme_font_size_override("normal_font_size", 18)
	journal_text.add_theme_font_size_override("italics_font_size", 18)
	journal_text.add_theme_font_size_override("bold_font_size", 12)
	journal_text.add_theme_color_override("default_color", T.PARCHMENT)
	journal.add_child(journal_text)

	set_hud_visible(false)


## Offset from the control's anchor. `position` measures from the parent's
## corner once the control is in the tree, whatever the anchor.
func _at(c: Control, pos: Vector2) -> void:
	var s := c.size
	c.offset_left = pos.x
	c.offset_top = pos.y
	c.offset_right = pos.x + s.x
	c.offset_bottom = pos.y + s.y


func _label(font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = size
	ls.font_color = color
	ls.shadow_color = Color(0, 0, 0, 0.55)
	ls.shadow_size = 6
	ls.shadow_offset = Vector2(0, 1)
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l


func _bar(top: bool) -> ColorRect:
	var b := ColorRect.new()
	b.color = Color(0.02, 0.018, 0.015, 1.0)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
	b.offset_top = 0.0
	b.offset_bottom = 0.0
	root.add_child(b)
	return b


# ---------------------------------------------------------------------------

## Instantly clears intro overlays (used when the intro is skipped).
func clear_overlays() -> void:
	for tw in [_center_tween, _title_tween, _card_tween]:
		if tw != null and tw.is_valid():
			tw.kill()
	center_label.modulate.a = 0.0
	title_label.modulate.a = 0.0
	tagline_label.modulate.a = 0.0
	card.modulate.a = 0.0


func set_hud_visible(v: bool) -> void:
	for c in _hud_items:
		var tw := create_tween()
		tw.tween_property(c, "modulate:a", 1.0 if v else 0.0, 0.8)
	crosshair.visible = v


func set_era(era: int) -> void:
	era_title.text = T.ERA_TITLES[era]
	era_chip.text = ("A COMPOSITE STREET INSPIRED BY MONASTIRAKI AND PLAKA" if era == 0
		else "RECONSTRUCTION  ·  CONFIDENCE VARIES BY ELEMENT  ·  SEE JOURNAL (J)")
	dial.era = era


func set_objective(text: String) -> void:
	var tw := create_tween()
	tw.tween_property(objective, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func() -> void: objective.text = text)
	tw.tween_property(objective, "modulate:a", 1.0, 0.6)


func prompt(text: String) -> void:
	prompt_label.text = text


## Shows one line of narration; awaitable (returns after `seconds`).
func say(text: String, seconds: float = 4.0) -> void:
	if _sub_tween:
		_sub_tween.kill()
	subtitle_label.text = text
	_sub_tween = create_tween()
	_sub_tween.tween_property(subtitle_label, "modulate:a", 1.0, 0.5)
	_sub_tween.tween_interval(maxf(0.5, seconds - 1.1))
	_sub_tween.tween_property(subtitle_label, "modulate:a", 0.0, 0.6)
	await get_tree().create_timer(seconds).timeout


func center(text: String, seconds: float, font_size: int = 30) -> void:
	center_label.text = text
	center_label.label_settings.font_size = font_size
	_center_tween = create_tween()
	var tw := _center_tween
	tw.tween_property(center_label, "modulate:a", 1.0, 0.9)
	tw.tween_interval(maxf(0.2, seconds - 1.8))
	tw.tween_property(center_label, "modulate:a", 0.0, 0.9)
	await tw.finished


func title(big: String, small: String, seconds: float) -> void:
	title_label.text = big
	tagline_label.text = small
	_title_tween = create_tween().set_parallel(true)
	var tw := _title_tween
	tw.tween_property(title_label, "modulate:a", 1.0, 1.4)
	tw.tween_property(tagline_label, "modulate:a", 1.0, 1.4).set_delay(0.6)
	tw.chain().tween_interval(maxf(0.2, seconds - 2.8))
	tw.chain().tween_property(title_label, "modulate:a", 0.0, 1.2)
	tw.parallel().tween_property(tagline_label, "modulate:a", 0.0, 1.2)
	await tw.finished


func fade(to_alpha: float, seconds: float) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", to_alpha, seconds).set_trans(Tween.TRANS_SINE)
	await tw.finished


func letterbox(on: bool, seconds: float = 1.0) -> void:
	var h := get_viewport().get_visible_rect().size.y * (0.1 if on else 0.0)
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bar_top, "offset_bottom", h, seconds)
	tw.tween_property(bar_bottom, "offset_top", -h, seconds)


func show_card(eleni: Texture2D, other: Texture2D, reveal: float) -> void:
	card.texture = eleni
	card_mat.set_shader_parameter("other_tex", other if other != null else eleni)
	card_mat.set_shader_parameter("reveal", reveal)
	_card_tween = create_tween()
	_card_tween.tween_property(card, "modulate:a", 1.0, 1.0)


func develop_card(seconds: float) -> void:
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: card_mat.set_shader_parameter("reveal", v), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE)
	await tw.finished


func hide_card() -> void:
	var tw := create_tween()
	tw.tween_property(card, "modulate:a", 0.0, 0.9)
	await tw.finished


func set_viewfinder(on: bool, ghost_tex: Texture2D, frame_no: int) -> void:
	viewfinder.visible = on
	viewfinder.frame_no = frame_no
	crosshair.visible = not on
	for c in _hud_items:
		create_tween().tween_property(c, "modulate:a", 0.0 if on else 1.0, 0.25)
	ghost.texture = ghost_tex
	var tw := create_tween()
	tw.tween_property(ghost, "modulate:a", 0.2 if on else 0.0, 0.35)


func set_match(score: float, label_text: String) -> void:
	viewfinder.score = score
	viewfinder.match_label = label_text
	viewfinder.queue_redraw()


func flash() -> void:
	flash_rect.color.a = 0.85
	var tw := create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


func show_polaroid(tex: Texture2D) -> void:
	polaroid_tex.texture = tex
	var w := get_viewport().get_visible_rect().size.x
	polaroid.position = Vector2(w + 40, 40)
	var tw := create_tween()
	tw.tween_property(polaroid, "position:x", w - 360.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.6)
	tw.tween_property(polaroid, "position:x", w + 60.0, 0.6).set_trans(Tween.TRANS_SINE)


func set_journal(entries: Array, eleni_note: String) -> void:
	var s := "[i]Eleni's notebook, last page:[/i]\n%s\n\n" % eleni_note
	for e in entries:
		var col: Color = T.CONFIDENCE_COLORS.get(e.tag, T.PARCHMENT)
		s += "[b][color=#%s]%s[/color][/b]\n[font_size=22]%s[/font_size]\n%s\n\n" % [col.to_html(false), e.tag, e.title, e.body]
	if entries.is_empty():
		s += "[i]Nothing recorded yet.[/i]"
	journal_text.text = s


func toggle_journal() -> bool:
	journal.visible = not journal.visible
	return journal.visible


# ---------------------------------------------------------------------------

class WheelDial extends Control:
	const TK := preload("res://scripts/tokens.gd")
	## Periods engraved on the disc. Only the first two are unlocked.
	const MARKS := [
		["ΣΗΜΕΡΑ", 0.0, true], ["1834", -1.0, false], ["1600", -2.0, false],
		["1100", -3.0, false], ["ΡΩΜΗ", -4.0, false], ["430", -5.0, true],
	]
	var angle := 0.0
	var charge := 0.0
	var era := 0
	var pulse := 0.0

	static func era_angle(e: int) -> float:
		return 0.0 if e == 0 else TAU / 6.0

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 12.0
		var font := TK.sans()
		draw_circle(c, r + 8.0, Color(TK.INK, 0.62))
		if charge > 0.001:
			draw_arc(c, r + 6.0, -PI * 0.5, -PI * 0.5 + TAU * charge, 72, TK.BRONZE_LIGHT, 3.0, true)
		draw_arc(c, r, 0.0, TAU, 96, TK.BRONZE, 2.0, true)
		for k in 4:
			draw_arc(c, r * (0.84 - k * 0.16), 0.0, TAU, 72, Color(TK.BRONZE, 0.5), 1.1, true)
		for i in 60:
			var a := angle + TAU * i / 60.0
			var d := Vector2(cos(a), sin(a))
			var inner := r * (0.89 if i % 5 == 0 else 0.94)
			draw_line(c + d * inner, c + d * r * 0.985, Color(TK.BRONZE_LIGHT, 0.75), 1.0, true)
		for m in MARKS:
			var a: float = angle + m[1] * TAU / 6.0 - PI * 0.5
			var p := c + Vector2(cos(a), sin(a)) * r * 0.7
			var col := Color(TK.PARCHMENT, 0.95) if m[2] else Color(TK.BRONZE, 0.45)
			draw_string(font, p + Vector2(-36, 5), m[0], HORIZONTAL_ALIGNMENT_CENTER, 72, 11, col)
		# Inner counter-rotating disc and hub.
		for i in 24:
			var a := -angle * 1.6 + TAU * i / 24.0
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * r * 0.3, c + d * r * 0.36, Color(TK.BRONZE, 0.7), 1.0, true)
		draw_circle(c, r * 0.26, Color(TK.BRONZE, 0.35 + 0.4 * charge))
		draw_arc(c, r * 0.26, 0.0, TAU, 48, TK.BRONZE_LIGHT, 1.2, true)
		var hub := "ΝΥΝ" if era == 0 else "430 π.Χ."
		draw_string(TK.serif(), c + Vector2(-40, 6), hub, HORIZONTAL_ALIGNMENT_CENTER, 80, 14, TK.PARCHMENT)
		# Fixed pointer.
		var tip := c + Vector2(0, -r - 2.0)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-7, -13), tip + Vector2(7, -13)]), TK.BRONZE_LIGHT)
		draw_string(font, c + Vector2(-60, r + 26), "HOLD  T", HORIZONTAL_ALIGNMENT_CENTER, 120, 11, Color(TK.PARCHMENT, 0.6))


class Viewfinder extends Control:
	const TK := preload("res://scripts/tokens.gd")
	var score := 0.0
	var frame_no := 1
	var match_label := ""

	func _draw() -> void:
		var s := size
		var m := Vector2(s.x * 0.07, s.y * 0.09)
		var col := Color(TK.PARCHMENT, 0.85)
		var L := 46.0
		for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			var p := Vector2(lerpf(m.x, s.x - m.x, corner.x), lerpf(m.y, s.y - m.y, corner.y))
			var dx := L if corner.x == 0 else -L
			var dy := L if corner.y == 0 else -L
			draw_line(p, p + Vector2(dx, 0), col, 2.0, true)
			draw_line(p, p + Vector2(0, dy), col, 2.0, true)
		var faint := Color(TK.PARCHMENT, 0.14)
		for k in [1.0 / 3.0, 2.0 / 3.0]:
			draw_line(Vector2(s.x * k, m.y), Vector2(s.x * k, s.y - m.y), faint, 1.0)
			draw_line(Vector2(m.x, s.y * k), Vector2(s.x - m.x, s.y * k), faint, 1.0)
		var c := s * 0.5
		draw_rect(Rect2(c - Vector2(22, 16), Vector2(44, 32)), Color(TK.PARCHMENT, 0.6), false, 1.0)
		var f := TK.sans()
		var y := s.y - m.y + 30.0
		draw_string(f, Vector2(m.x, y), "f/8   ·   1/125   ·   ISO 100   ·   FRAME %02d" % frame_no, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
		if match_label != "":
			var w := 220.0
			var x0 := s.x - m.x - w
			draw_string(f, Vector2(x0, y - 16), match_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(TK.BRONZE_LIGHT, 0.95))
			draw_rect(Rect2(Vector2(x0, y - 4), Vector2(w, 4)), Color(TK.PARCHMENT, 0.18))
			draw_rect(Rect2(Vector2(x0, y - 4), Vector2(w * score, 4)), TK.BRONZE_LIGHT if score < 0.7 else Color("8fb38a"))
		draw_string(f, Vector2(m.x, m.y - 14), "CLICK / SPACE  take photograph      C  lower camera", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(TK.PARCHMENT, 0.6))
