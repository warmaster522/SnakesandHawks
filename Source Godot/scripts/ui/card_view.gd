class_name CardView
extends Control
## Card face for fan hands. Trick play uses aim (no reparent); discard uses tap-select.

signal aim_started(card_view: CardView)
signal aim_moved(card_view: CardView, global_pos: Vector2)
signal aim_ended(card_view: CardView, global_pos: Vector2)
signal aim_cancelled(card_view: CardView)
signal tapped(card_view: CardView)
signal hover_changed(card_view: CardView, hovering: bool)

const CARD_SIZE := Vector2(108, 150)
const AIM_THRESHOLD := 14.0

var card: Card
var face_up: bool = true
var interactable: bool = true
var can_aim: bool = false  ## Trick play: drag to aim
var playable: bool = true:
	set(v):
		playable = v
		_apply_visual()

var selected: bool = false:
	set(v):
		selected = v
		_apply_visual()

var show_legal_border: bool = false:
	set(v):
		show_legal_border = v
		_apply_visual()

var fan_angle_deg: float = 0.0
var fan_lift: float = 0.0
var fan_scale: float = 1.0
var base_position: Vector2 = Vector2.ZERO
var base_rotation: float = 0.0
var base_z: int = 0
var aiming: bool = false

var _pressing: bool = false
var _hovering: bool = false
var _press_pos := Vector2.ZERO
var _face: TextureRect
var _border: Panel
var _label: Label
var _layout_tween: Tween


func _ready() -> void:
	custom_minimum_size = CARD_SIZE
	size = CARD_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_ensure_nodes()
	_apply_visual()


func _ensure_nodes() -> void:
	if _face != null:
		return
	_border = Panel.new()
	_border.name = "Border"
	_border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_border)

	_face = TextureRect.new()
	_face.name = "Face"
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.offset_left = 3
	_face.offset_top = 3
	_face.offset_right = -3
	_face.offset_bottom = -3
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_face)

	_label = Label.new()
	_label.name = "Fallback"
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 14)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func setup(p_card: Card, p_face_up: bool = true) -> void:
	_ensure_nodes()
	card = p_card
	face_up = p_face_up
	tooltip_text = card.display_name() if card != null and face_up else "Card"
	if face_up and card != null:
		var tex := CardAtlas.card_texture(card)
		if tex:
			_face.texture = tex
			_face.visible = true
			_label.visible = false
		else:
			_face.texture = null
			_face.visible = false
			_label.visible = true
			_label.text = card.display_name()
	else:
		var back := CardAtlas.back_texture()
		_face.texture = back
		_face.visible = back != null
		_label.visible = back == null
		_label.text = "🂠"
	_apply_visual()


func is_aiming() -> bool:
	return aiming


func tween_to_layout(pos: Vector2, rot_deg: float, scl: float, z: int, duration: float = 0.12) -> void:
	base_position = pos
	base_rotation = rot_deg
	fan_scale = scl
	base_z = z
	z_index = z
	if aiming:
		return
	if _layout_tween:
		_layout_tween.kill()
	_layout_tween = create_tween().set_parallel(true)
	_layout_tween.tween_property(self, "position", pos, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_layout_tween.tween_property(self, "rotation_degrees", rot_deg, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_layout_tween.tween_property(self, "scale", Vector2.ONE * scl, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func snap_layout() -> void:
	if aiming:
		return
	position = base_position
	rotation_degrees = base_rotation
	scale = Vector2.ONE * fan_scale
	z_index = base_z


func shake_illegal() -> void:
	var tw := create_tween()
	var origin := position.x
	tw.tween_property(self, "position:x", origin + 8, 0.04)
	tw.tween_property(self, "position:x", origin - 8, 0.04)
	tw.tween_property(self, "position:x", origin + 5, 0.04)
	tw.tween_property(self, "position:x", origin, 0.04)


func cancel_aim() -> void:
	if not aiming:
		return
	aiming = false
	_pressing = false
	_apply_visual()
	snap_layout()
	aim_cancelled.emit(self)


func _gui_input(event: InputEvent) -> void:
	if not interactable:
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if aiming:
				cancel_aim()
				accept_event()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_pressing = true
			_press_pos = mb.global_position
			accept_event()
		else:
			if aiming:
				aiming = false
				_pressing = false
				_apply_visual()
				aim_ended.emit(self, mb.global_position)
				accept_event()
			elif _pressing:
				_pressing = false
				# Short press = tap (discard select). Aim only starts after threshold.
				tapped.emit(self)
				accept_event()
			_pressing = false

	elif event is InputEventMouseMotion and _pressing:
		var mm := event as InputEventMouseMotion
		if not aiming and can_aim and playable and mm.global_position.distance_to(_press_pos) >= AIM_THRESHOLD:
			aiming = true
			_apply_visual()
			aim_started.emit(self)
		if aiming:
			aim_moved.emit(self, mm.global_position)
			accept_event()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_ENTER:
		if interactable and not aiming:
			_hovering = true
			hover_changed.emit(self, true)
			_apply_visual()
	elif what == NOTIFICATION_MOUSE_EXIT:
		if not aiming:
			_hovering = false
			hover_changed.emit(self, false)
			_apply_visual()


func _apply_visual() -> void:
	_ensure_nodes()
	var mod := Color.WHITE
	if not playable:
		mod = Color(0.5, 0.5, 0.55, 0.72)
	elif selected or aiming:
		mod = Color(1.12, 1.1, 0.92)
	elif _hovering and interactable:
		mod = Color(1.04, 1.04, 1.04)
	modulate = mod

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.set_border_width_all(0)
	style.set_corner_radius_all(8)
	style.shadow_size = 0
	if show_legal_border and playable and card != null:
		style.set_border_width_all(4)
		style.border_color = CardAtlas.color_tint(card.color).lightened(0.45)
		style.shadow_color = CardAtlas.color_tint(card.color).lightened(0.2)
		style.shadow_size = 8
		style.shadow_offset = Vector2(0, 2)
	elif selected:
		style.set_border_width_all(5)
		style.border_color = Color(1.0, 0.88, 0.25)
		style.shadow_color = Color(1.0, 0.85, 0.15, 0.7)
		style.shadow_size = 14
		style.shadow_offset = Vector2(0, 2)
	elif aiming:
		style.set_border_width_all(3)
		style.border_color = Color(1.0, 0.95, 0.55)
	_border.add_theme_stylebox_override("panel", style)
