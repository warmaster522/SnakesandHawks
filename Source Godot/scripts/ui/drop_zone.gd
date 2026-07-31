class_name DropZone
extends Control
## Large cast zone for StS-style aim release.

@export var zone_label: String = "PLAY HERE"

var accepting: bool = false:
	set(v):
		accepting = v
		_update_visual()

var highlighted: bool = false:
	set(v):
		highlighted = v
		_update_visual()

var pulsing: bool = false:
	set(v):
		pulsing = v
		_sync_pulse()

var _panel: Panel
var _label: Label
var _pulse_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = Panel.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 22)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	_label.text = zone_label
	_update_visual()


func contains_global(point: Vector2) -> bool:
	var r := get_global_rect()
	return Rect2(r.position - Vector2(12, 12), r.size + Vector2(24, 24)).has_point(point)


func set_label(text: String) -> void:
	zone_label = text
	if _label:
		_label.text = text


func _update_visual() -> void:
	if _panel == null:
		return
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(120)
	style.set_border_width_all(3)
	style.bg_color = Color(0.06, 0.16, 0.1, 0.28)
	style.border_color = Color(0.55, 0.7, 0.5, 0.3)
	if accepting:
		style.border_color = Color(0.95, 0.88, 0.4, 0.9)
		style.set_border_width_all(5)
		style.bg_color = Color(0.12, 0.28, 0.14, 0.45)
		style.shadow_color = Color(1.0, 0.9, 0.3, 0.35)
		style.shadow_size = 18
	if highlighted and accepting:
		style.border_color = Color(1.0, 0.95, 0.35, 1.0)
		style.bg_color = Color(0.2, 0.48, 0.22, 0.58)
		style.set_border_width_all(6)
		style.shadow_size = 28
	_panel.add_theme_stylebox_override("panel", style)
	if _label:
		_label.visible = accepting
		_label.modulate = Color(1, 0.97, 0.75, 1.0 if accepting else 0.35)
		_label.text = zone_label
	_sync_pulse()


func _sync_pulse() -> void:
	if pulsing and accepting:
		if _pulse_tween == null or not _pulse_tween.is_running():
			_pulse_tween = create_tween().set_loops()
			_pulse_tween.tween_property(self, "modulate", Color(1.2, 1.15, 0.95, 1.0), 0.5)
			_pulse_tween.tween_property(self, "modulate", Color.WHITE, 0.5)
	else:
		if _pulse_tween:
			_pulse_tween.kill()
			_pulse_tween = null
		modulate = Color.WHITE
