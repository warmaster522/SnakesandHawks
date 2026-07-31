class_name HandFan
extends Control
## Readable spaced hand with mild arc, hover lift, aim-safe rebuild.

signal card_tapped(card_view: CardView)
signal card_aim_started(card_view: CardView)
signal card_aim_moved(card_view: CardView, global_pos: Vector2)
signal card_aim_ended(card_view: CardView, global_pos: Vector2)
signal card_aim_cancelled(card_view: CardView)

@export var card_size: Vector2 = CardView.CARD_SIZE
@export var overlap_ratio: float = 0.78
@export var max_edge_angle_deg: float = 8.0
@export var hover_lift: float = 56.0
@export var hover_scale: float = 1.18
@export var neighbor_nudge: float = 12.0
@export var min_scale: float = 0.85

var aiming_locked: bool = false
var _hovered: CardView = null
var _card_fingerprint: String = ""
var _layout_scale: float = 1.0
var _layout_retry_pending: bool = false


func _ready() -> void:
	clip_contents = false
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(_layout_cards)


func clear_cards() -> void:
	# Remove immediately — queue_free alone leaves children in the tree until frame end,
	# which made layout count dead + live cards and park new ones at (0,0).
	var doomed: Array = []
	for c in get_children():
		if c is CardView:
			doomed.append(c)
	for c in doomed:
		remove_child(c)
		(c as Node).queue_free()
	_hovered = null
	_card_fingerprint = ""


func _live_card_views() -> Array[CardView]:
	var views: Array[CardView] = []
	for c in get_children():
		if c is CardView and not c.is_queued_for_deletion():
			views.append(c)
	return views


func set_cards(cards: Array, opts: Dictionary = {}) -> void:
	if aiming_locked or _has_aiming_child():
		return

	var fp := _card_ids_fingerprint(cards)
	var live := _live_card_views()
	if fp == _card_fingerprint and live.size() == cards.size():
		_apply_opts_to_existing(opts)
		_layout_cards()
		return

	clear_cards()
	_card_fingerprint = fp
	var legal: Dictionary = opts.get("legal_ids", {})
	var selected: Array = opts.get("selected", [])
	var interactable: bool = opts.get("interactable", true)
	var can_aim: bool = opts.get("can_aim", false)
	var show_borders: bool = opts.get("show_legal_borders", false)
	var require_legal: bool = opts.get("require_legal", false)

	for card in cards:
		var cv := CardView.new()
		cv.custom_minimum_size = card_size
		cv.size = card_size
		add_child(cv)
		cv.setup(card, true)
		cv.interactable = interactable
		cv.can_aim = can_aim and interactable
		_apply_card_state(cv, card, selected, legal, require_legal, show_borders)
		cv.tapped.connect(_on_tapped)
		cv.aim_started.connect(_on_aim_started)
		cv.aim_moved.connect(_on_aim_moved)
		cv.aim_ended.connect(_on_aim_ended)
		cv.aim_cancelled.connect(_on_aim_cancelled)
		cv.hover_changed.connect(_on_hover_changed)
	# Layout after the container has a real width (tray show can reflow the VBox).
	call_deferred("_layout_cards")


func _card_ids_fingerprint(cards: Array) -> String:
	var parts: PackedStringArray = []
	for c in cards:
		parts.append(c.id if c != null else "?")
	return "|".join(parts)


func _apply_opts_to_existing(opts: Dictionary) -> void:
	var legal: Dictionary = opts.get("legal_ids", {})
	var selected: Array = opts.get("selected", [])
	var interactable: bool = opts.get("interactable", true)
	var can_aim: bool = opts.get("can_aim", false)
	var show_borders: bool = opts.get("show_legal_borders", false)
	var require_legal: bool = opts.get("require_legal", false)
	for cv in _live_card_views():
		cv.interactable = interactable
		cv.can_aim = can_aim and interactable
		_apply_card_state(cv, cv.card, selected, legal, require_legal, show_borders)


func _apply_card_state(cv: CardView, card: Card, selected: Array, legal: Dictionary, require_legal: bool, show_borders: bool) -> void:
	var is_sel := false
	for s in selected:
		if s != null and card != null and s.equals(card):
			is_sel = true
			break
	cv.selected = is_sel
	if require_legal:
		cv.playable = card != null and legal.has(card.id)
		cv.show_legal_border = show_borders and cv.playable
	else:
		cv.playable = true
		cv.show_legal_border = false


func _has_aiming_child() -> bool:
	for cv in _live_card_views():
		if cv.is_aiming():
			return true
	return false


func _layout_cards() -> void:
	var views := _live_card_views()
	var count := views.size()
	if count == 0:
		return
	if size.x < 32.0:
		# HandFan often has width 0 for a frame after SelectedTray appears — retry.
		if not _layout_retry_pending:
			_layout_retry_pending = true
			call_deferred("_retry_layout")
		return
	_layout_retry_pending = false

	_layout_scale = 1.0
	var usable := size.x - 24.0
	var step := card_size.x * overlap_ratio
	var total_w := step * float(maxi(count - 1, 0)) + card_size.x
	if total_w > usable and count > 1:
		# Prefer shrinking cards slightly before crushing overlap.
		var needed_scale := usable / total_w
		_layout_scale = clampf(needed_scale, min_scale, 1.0)
		var scaled_w := card_size.x * _layout_scale
		step = scaled_w * overlap_ratio
		total_w = step * float(count - 1) + scaled_w
		if total_w > usable:
			step = (usable - scaled_w) / float(count - 1)
			step = maxf(step, scaled_w * 0.55)
			total_w = step * float(count - 1) + scaled_w

	var draw_size := card_size * _layout_scale
	var start_x := (size.x - total_w) * 0.5
	var base_y := size.y - draw_size.y - 6.0
	if base_y < 0.0:
		base_y = 0.0

	var hover_i := -1
	if _hovered != null:
		hover_i = views.find(_hovered)

	for i in count:
		var cv := views[i]
		var t := 0.0 if count == 1 else (float(i) / float(count - 1)) * 2.0 - 1.0
		var angle_deg := t * max_edge_angle_deg
		var arc_y := absf(t) * absf(t) * 14.0
		var lift := 0.0
		var scl := _layout_scale
		var nudge := 0.0
		var z := i
		if cv.selected:
			lift = hover_lift * 0.75
			scl = _layout_scale * 1.1
			z = 80 + i
		if cv == _hovered or cv.is_aiming():
			lift = hover_lift
			scl = _layout_scale * hover_scale
			angle_deg = lerpf(angle_deg, 0.0, 0.9)
			z = 120 + i
		if hover_i >= 0 and i != hover_i:
			nudge = neighbor_nudge if i > hover_i else -neighbor_nudge

		cv.size = draw_size
		cv.custom_minimum_size = draw_size
		var pos := Vector2(start_x + step * float(i) + nudge, base_y + arc_y - lift)
		cv.fan_angle_deg = angle_deg
		cv.fan_lift = lift
		cv.fan_scale = scl
		# Fresh cards sit at (0,0); snap first layout so they don't "fly" into a corner pile.
		var fresh := cv.position.length() < 0.5 and cv.base_position.length() < 0.5
		if fresh:
			cv.base_position = pos
			cv.base_rotation = angle_deg
			cv.fan_scale = scl
			cv.base_z = z
			cv.snap_layout()
		else:
			cv.tween_to_layout(pos, angle_deg, scl, z)


func _retry_layout() -> void:
	_layout_retry_pending = false
	_layout_cards()
	if size.x < 32.0 and _live_card_views().size() > 0:
		# Still not ready — try once more next frame.
		_layout_retry_pending = true
		call_deferred("_retry_layout")


func _on_tapped(cv: CardView) -> void:
	card_tapped.emit(cv)


func _on_aim_started(cv: CardView) -> void:
	aiming_locked = true
	_hovered = cv
	card_aim_started.emit(cv)
	_layout_cards()


func _on_aim_moved(cv: CardView, global_pos: Vector2) -> void:
	card_aim_moved.emit(cv, global_pos)


func _on_aim_ended(cv: CardView, global_pos: Vector2) -> void:
	aiming_locked = false
	card_aim_ended.emit(cv, global_pos)
	_layout_cards()


func _on_aim_cancelled(cv: CardView) -> void:
	aiming_locked = false
	card_aim_cancelled.emit(cv)
	_layout_cards()


func _on_hover_changed(cv: CardView, hovering: bool) -> void:
	if aiming_locked:
		return
	if hovering:
		_hovered = cv
	elif _hovered == cv:
		_hovered = null
	_layout_cards()
