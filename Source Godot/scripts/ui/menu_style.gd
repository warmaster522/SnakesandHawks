class_name MenuStyle
extends RefCounted
## Felt/gold chrome shared by main menu and setup.

const CREAM := Color(1.0, 0.96, 0.86, 1.0)
const GOLD := Color(0.95, 0.82, 0.35, 1.0)
const GOLD_DIM := Color(0.75, 0.62, 0.28, 1.0)
const FELT_PANEL := Color(0.06, 0.12, 0.09, 0.92)
const FELT_DARK := Color(0.03, 0.07, 0.05, 0.72)
const BTN_SECONDARY := Color(0.12, 0.18, 0.14, 0.95)
const BTN_PRIMARY := Color(0.22, 0.55, 0.28, 1.0)
const WARN := Color(1.0, 0.78, 0.45, 1.0)
const MUTED := Color(0.78, 0.85, 0.78, 0.9)


static func panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = FELT_PANEL
	s.set_border_width_all(2)
	s.border_color = GOLD
	s.set_corner_radius_all(16)
	s.content_margin_left = 28
	s.content_margin_right = 28
	s.content_margin_top = 24
	s.content_margin_bottom = 24
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 18
	s.shadow_offset = Vector2(0, 6)
	return s


static func chip_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.1, 0.16, 0.12, 0.9)
	s.set_border_width_all(1)
	s.border_color = GOLD_DIM
	s.set_corner_radius_all(20)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func coach_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = FELT_PANEL
	s.set_border_width_all(2)
	s.border_color = GOLD
	s.set_corner_radius_all(10)
	s.content_margin_left = 14
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


static func _btn_style(bg: Color, border: Color, border_w: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(border_w)
	s.border_color = border
	s.set_corner_radius_all(10)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s


static func style_primary_button(btn: Button) -> void:
	var normal := _btn_style(BTN_PRIMARY, GOLD, 2)
	var hover := _btn_style(Color(0.28, 0.65, 0.34, 1.0), Color(1.0, 0.92, 0.5, 1.0), 2)
	var pressed := _btn_style(Color(0.16, 0.42, 0.2, 1.0), GOLD_DIM, 2)
	var disabled := _btn_style(Color(0.15, 0.2, 0.16, 0.7), Color(0.35, 0.4, 0.35, 0.6), 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", CREAM)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", CREAM)
	btn.add_theme_color_override("font_disabled_color", Color(0.6, 0.65, 0.6, 0.7))
	btn.add_theme_font_size_override("font_size", 18)


static func style_secondary_button(btn: Button) -> void:
	var normal := _btn_style(BTN_SECONDARY, GOLD_DIM, 1)
	var hover := _btn_style(Color(0.16, 0.24, 0.18, 1.0), GOLD, 2)
	var pressed := _btn_style(Color(0.08, 0.12, 0.1, 1.0), GOLD_DIM, 1)
	var disabled := _btn_style(Color(0.1, 0.12, 0.1, 0.55), Color(0.3, 0.32, 0.3, 0.4), 1)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", CREAM)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 17)


static func style_segment_button(btn: Button, selected: bool) -> void:
	if selected:
		style_primary_button(btn)
	else:
		style_secondary_button(btn)


static func style_panel(panel: PanelContainer) -> void:
	panel.add_theme_stylebox_override("panel", panel_style())


static func style_title(lab: Label, size: int = 52) -> void:
	lab.add_theme_font_size_override("font_size", size)
	lab.add_theme_color_override("font_color", CREAM)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


static func style_subtitle(lab: Label) -> void:
	lab.add_theme_font_size_override("font_size", 16)
	lab.add_theme_color_override("font_color", MUTED)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


static func style_body(lab: Label) -> void:
	lab.add_theme_color_override("font_color", CREAM)
	lab.add_theme_font_size_override("font_size", 16)


static func style_option(opt: OptionButton) -> void:
	var normal := _btn_style(BTN_SECONDARY, GOLD_DIM, 1)
	opt.add_theme_stylebox_override("normal", normal)
	opt.add_theme_stylebox_override("hover", _btn_style(Color(0.16, 0.24, 0.18, 1.0), GOLD, 1))
	opt.add_theme_stylebox_override("pressed", normal)
	opt.add_theme_color_override("font_color", CREAM)
	opt.add_theme_font_size_override("font_size", 15)


static func style_check(btn: CheckButton) -> void:
	btn.add_theme_color_override("font_color", CREAM)
	btn.add_theme_font_size_override("font_size", 16)


static func play_intro(root: Control, title: Control = null, panel: Control = null) -> void:
	if title:
		title.modulate.a = 0.0
		var tw := root.create_tween()
		tw.tween_property(title, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	if panel:
		panel.modulate.a = 0.0
		panel.position.y += 18.0
		var tw2 := root.create_tween()
		tw2.set_parallel(true)
		tw2.tween_property(panel, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_SINE)
		tw2.tween_property(panel, "position:y", panel.position.y - 18.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
