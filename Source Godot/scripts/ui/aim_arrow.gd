class_name AimArrow
extends Control
## StS-style bezier aim line from a card to the pointer.

var from_global: Vector2 = Vector2.ZERO
var to_global: Vector2 = Vector2.ZERO
var valid_target: bool = false
var accent: Color = Color(1.0, 0.92, 0.45)

const INVALID_COLOR := Color(0.92, 0.88, 0.78, 0.55)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 250
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func show_aim(from_g: Vector2, to_g: Vector2, valid: bool, tint: Color = Color(1.0, 0.92, 0.45)) -> void:
	from_global = from_g
	to_global = to_g
	valid_target = valid
	accent = tint
	visible = true
	queue_redraw()


func hide_aim() -> void:
	visible = false
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var a := from_global - global_position
	var b := to_global - global_position
	var mid := (a + b) * 0.5 + Vector2(0, -60)
	var col := accent if valid_target else INVALID_COLOR
	var width := 5.0 if valid_target else 3.0

	var points := PackedVector2Array()
	for i in 24:
		var t := float(i) / 23.0
		var p := (1.0 - t) * (1.0 - t) * a + 2.0 * (1.0 - t) * t * mid + t * t * b
		points.append(p)
	if points.size() >= 2:
		draw_polyline(points, col, width, true)

	# Arrowhead
	var dir := (b - mid).normalized()
	if dir.length_squared() < 0.001:
		dir = (b - a).normalized()
	var tip := b
	var left := tip - dir.rotated(0.7) * 16.0
	var right := tip - dir.rotated(-0.7) * 16.0
	draw_colored_polygon(PackedVector2Array([tip, left, right]), col)

	# Origin blob
	draw_circle(a, 6.0 if valid_target else 4.0, col)
