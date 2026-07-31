class_name PileToken
extends Control
## Face-down 3-card pile that can be dragged onto a seat during dealer assign.

signal drag_ended(token: PileToken, global_pos: Vector2)
signal drag_moved(token: PileToken, global_pos: Vector2)

const PILE_SIZE := Vector2(86, 110)

var pile_index: int = 0
var home_global: Vector2 = Vector2.ZERO
var assigned_seat: int = -1
var draggable: bool = true

var _dragging: bool = false
var _grab_offset := Vector2.ZERO
var _stack: Control


func _ready() -> void:
	custom_minimum_size = PILE_SIZE
	size = PILE_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_stack()


func _build_stack() -> void:
	if _stack != null:
		return
	_stack = Control.new()
	_stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stack)
	for i in 3:
		var cv := CardView.new()
		cv.custom_minimum_size = Vector2(64, 90)
		cv.size = Vector2(64, 90)
		cv.setup(null, false)
		cv.interactable = false
		cv.can_aim = false
		cv.playable = false
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stack.add_child(cv)
		cv.position = Vector2(6 + i * 4, 6 + i * 3)


func set_home_from_current() -> void:
	home_global = global_position


func snap_home() -> void:
	global_position = home_global
	assigned_seat = -1


func _gui_input(event: InputEvent) -> void:
	if not draggable:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_grab_offset = global_position - event.global_position
			z_index = 40
			accept_event()
		elif _dragging:
			_dragging = false
			z_index = 0
			drag_ended.emit(self, event.global_position)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		global_position = event.global_position + _grab_offset
		drag_moved.emit(self, event.global_position)
		accept_event()
