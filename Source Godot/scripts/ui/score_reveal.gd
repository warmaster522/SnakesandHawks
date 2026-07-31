class_name ScoreReveal
extends Control
## Full-table animated hand scoring: show won cards, strip junk, tally +/-.

signal finished
signal export_requested

const CARD_W := 64.0
const CARD_H := 90.0
const LAYOUT_HOLD := 0.65
const STRIP_DUR := 0.4
const TALLY_HOLD := 0.42
const REMOVE_DUR := 0.28
const FLOAT_DUR := 0.4

var _snake_color: Card.ColorSuit = Card.ColorSuit.BLACK
var _uses_teams: bool = false
var _result: Dictionary = {}
var _players: Array = []
var _seat_nodes: Dictionary = {}  ## player_index -> seat dict
var _skip: bool = false
var _busy: bool = false
var _title: Label
var _seats_row: HBoxContainer
var _btn_row: HBoxContainer
var _skip_btn: Button
var _continue_btn: Button
var _export_btn: Button
var _status: Label


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_chrome()


func _build_chrome() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.05, 0.04, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	_title = Label.new()
	_title.text = "Hand scoring"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 28)
	_title.modulate = Color(1.0, 0.95, 0.75)
	root.add_child(_title)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_font_size_override("font_size", 16)
	_status.modulate = Color(0.85, 0.9, 0.8)
	root.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	root.add_child(scroll)

	_seats_row = HBoxContainer.new()
	_seats_row.add_theme_constant_override("separation", 18)
	_seats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(_seats_row)

	_btn_row = HBoxContainer.new()
	_btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_btn_row.add_theme_constant_override("separation", 12)
	root.add_child(_btn_row)

	_skip_btn = Button.new()
	_skip_btn.text = "Skip"
	_skip_btn.custom_minimum_size = Vector2(120, 44)
	_skip_btn.pressed.connect(_on_skip)
	_btn_row.add_child(_skip_btn)

	_export_btn = Button.new()
	_export_btn.text = "Export save for review"
	_export_btn.custom_minimum_size = Vector2(220, 44)
	_export_btn.pressed.connect(func(): export_requested.emit())
	_btn_row.add_child(_export_btn)

	_continue_btn = Button.new()
	_continue_btn.text = "Continue"
	_continue_btn.custom_minimum_size = Vector2(160, 48)
	_continue_btn.visible = false
	_continue_btn.pressed.connect(_on_continue)
	_btn_row.add_child(_continue_btn)


func start_reveal(players: Array, snake_color: Card.ColorSuit, uses_teams: bool, result: Dictionary) -> void:
	_players = players
	_snake_color = snake_color
	_uses_teams = uses_teams
	_result = result
	_skip = false
	_busy = true
	visible = true
	_continue_btn.visible = false
	_skip_btn.visible = true
	_title.text = "Hand scoring — Snake: %s" % Card.COLOR_NAMES[snake_color]
	_status.text = "Cards won this hand…"
	_rebuild_seats()
	call_deferred("_run_sequence")


func _rebuild_seats() -> void:
	for c in _seats_row.get_children():
		c.queue_free()
	_seat_nodes.clear()
	var scores_before: Dictionary = _result.get("scores_before", {})
	for p in _players:
		var panel := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.08, 0.12, 0.1, 0.92)
		style.set_border_width_all(2)
		style.border_color = Color(0.95, 0.82, 0.35, 0.55)
		style.set_corner_radius_all(12)
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		panel.add_theme_stylebox_override("panel", style)
		panel.custom_minimum_size = Vector2(200, 280)

		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		panel.add_child(col)

		var name_l := Label.new()
		var team_bit := ""
		if _uses_teams and p.team_id >= 0:
			team_bit = "  [T%d]" % (p.team_id + 1)
		name_l.text = "%s%s" % [p.display_name, team_bit]
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.add_theme_font_size_override("font_size", 18)
		col.add_child(name_l)

		# Totals under the name (top of column).
		var total_lab := Label.new()
		var before: int = int(scores_before.get(p.index, p.score))
		total_lab.text = "Hand: 0   Total: %d" % before
		total_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		total_lab.add_theme_font_size_override("font_size", 16)
		col.add_child(total_lab)

		var grid := HFlowContainer.new()
		grid.custom_minimum_size = Vector2(180, 160)
		col.add_child(grid)

		var card_views: Dictionary = {}
		for card in p.cards_won():
			var cv := _make_card_view(card)
			grid.add_child(cv)
			card_views[card.id] = cv

		_seats_row.add_child(panel)
		_seat_nodes[p.index] = {
			"root": panel,
			"col": col,
			"grid": grid,
			"total_lab": total_lab,
			"card_views": card_views,
			"running": 0,
			"before": before,
			"player": p,
		}


func _make_card_view(card: Card) -> CardView:
	var cv := CardView.new()
	cv.custom_minimum_size = Vector2(CARD_W, CARD_H)
	cv.size = Vector2(CARD_W, CARD_H)
	cv.setup(card, true)
	cv.interactable = false
	cv.can_aim = false
	cv.playable = true
	return cv


func _run_sequence() -> void:
	await _wait(LAYOUT_HOLD)
	if _skip:
		_finish_totals()
		return
	_status.text = "Removing cards that don’t score…"
	await _strip_non_scoring()
	if _skip:
		_finish_totals()
		return
	_status.text = "Sorting scoring cards…"
	_sort_grids()
	await _wait(0.35)
	if _skip:
		_finish_totals()
		return
	_status.text = "Tallying points…"
	await _tally_events()
	if _skip:
		_finish_totals()
		return
	_finish_totals()


func _strip_non_scoring() -> void:
	for idx in _seat_nodes.keys():
		var seat: Dictionary = _seat_nodes[idx]
		var views: Dictionary = seat["card_views"]
		var keep: Dictionary = {}
		for card_id in views.keys():
			var cv: CardView = views[card_id]
			if cv.card != null and Scoring.is_scoring_card(cv.card, _snake_color):
				keep[card_id] = cv
			else:
				var tw := create_tween()
				tw.tween_property(cv, "modulate:a", 0.0, STRIP_DUR)
				tw.tween_callback(cv.queue_free)
		seat["card_views"] = keep
	await _wait(STRIP_DUR + 0.05)


func _sort_grids() -> void:
	for idx in _seat_nodes.keys():
		var seat: Dictionary = _seat_nodes[idx]
		var p: Player = seat["player"]
		var grid: HFlowContainer = seat["grid"]
		var ordered: Array[Card] = Scoring.sorted_scoring_cards(p.cards_won(), _snake_color)
		var new_views: Dictionary = {}
		for c in grid.get_children():
			grid.remove_child(c)
			c.queue_free()
		for card in ordered:
			var cv := _make_card_view(card)
			grid.add_child(cv)
			new_views[card.id] = cv
		seat["card_views"] = new_views


func _detail_for_player(p: Player) -> Dictionary:
	var details: Dictionary = _result.get("details", {})
	if _uses_teams:
		return details.get(p.team_id, {}) as Dictionary
	return details.get(p.index, {}) as Dictionary


func _tally_events() -> void:
	if _uses_teams:
		await _tally_teams()
	else:
		for p in _players:
			if _skip:
				return
			var detail: Dictionary = _detail_for_player(p)
			var events: Array = detail.get("events", [])
			for ev in events:
				if _skip:
					return
				await _play_event(int(p.index), ev)


func _tally_teams() -> void:
	var seen_teams: Dictionary = {}
	for p in _players:
		if _skip:
			return
		if seen_teams.has(p.team_id):
			continue
		seen_teams[p.team_id] = true
		var detail: Dictionary = _detail_for_player(p)
		var events: Array = detail.get("events", [])
		var members: Array = []
		for q in _players:
			if q.team_id == p.team_id:
				members.append(q.index)
		for ev in events:
			if _skip:
				return
			var pts: int = int(ev.get("points", 0))
			var label: String = str(ev.get("label", "%+d" % pts))
			for mid in members:
				_highlight_event_cards(int(mid), ev)
			if members.size() > 0 and _seat_nodes.has(members[0]):
				_float_at_grid_top(int(members[0]), label, pts)
			for mid in members:
				_add_running(int(mid), pts)
			await _wait(TALLY_HOLD * 0.55)
			for mid in members:
				await _remove_event_cards(int(mid), ev)
			await _wait(0.12)


func _highlight_event_cards(player_index: int, ev: Dictionary) -> void:
	for cv in _event_card_views(player_index, ev):
		_pulse_card(cv)


func _event_card_views(player_index: int, ev: Dictionary) -> Array:
	var out: Array = []
	if not _seat_nodes.has(player_index):
		return out
	var views: Dictionary = _seat_nodes[player_index]["card_views"]
	var kind: String = str(ev.get("kind", ""))
	if kind == "all_snakes":
		for cid in ev.get("card_ids", []):
			if views.has(cid):
				out.append(views[cid])
		for cv in views.values():
			if cv is CardView and (cv as CardView).card != null and (cv as CardView).card.is_snake():
				if not out.has(cv):
					out.append(cv)
	else:
		var cid: String = str(ev.get("card_id", ""))
		if views.has(cid):
			out.append(views[cid])
	return out


func _play_event(player_index: int, ev: Dictionary) -> void:
	if not _seat_nodes.has(player_index):
		return
	var pts: int = int(ev.get("points", 0))
	var label: String = str(ev.get("label", "%+d" % pts))
	_highlight_event_cards(player_index, ev)
	_float_at_grid_top(player_index, label, pts)
	_add_running(player_index, pts)
	await _wait(TALLY_HOLD)
	await _remove_event_cards(player_index, ev)


func _remove_event_cards(player_index: int, ev: Dictionary) -> void:
	if not _seat_nodes.has(player_index):
		return
	var seat: Dictionary = _seat_nodes[player_index]
	var views: Dictionary = seat["card_views"]
	var targets: Array = _event_card_views(player_index, ev)
	for cv in targets:
		if cv == null or not is_instance_valid(cv):
			continue
		var card_id := ""
		if (cv as CardView).card != null:
			card_id = (cv as CardView).card.id
		var tw := create_tween()
		tw.tween_property(cv, "modulate:a", 0.0, REMOVE_DUR)
		tw.parallel().tween_property(cv, "scale", Vector2(0.7, 0.7), REMOVE_DUR)
		tw.tween_callback(cv.queue_free)
		if card_id != "" and views.has(card_id):
			views.erase(card_id)
	seat["card_views"] = views
	await _wait(REMOVE_DUR + 0.02)


func _pulse_card(cv: CardView) -> void:
	if cv == null or not is_instance_valid(cv):
		return
	cv.modulate = Color(1.25, 1.2, 0.7)
	var tw := create_tween()
	tw.tween_property(cv, "scale", Vector2(1.12, 1.12), 0.15)
	tw.tween_property(cv, "scale", Vector2.ONE, 0.2)
	tw.parallel().tween_property(cv, "modulate", Color.WHITE, 0.35)


func _float_at_grid_top(player_index: int, text: String, pts: int) -> void:
	if not _seat_nodes.has(player_index):
		return
	var seat: Dictionary = _seat_nodes[player_index]
	var grid: Control = seat["grid"]
	var lab := Label.new()
	lab.text = text if text != "" else ("%+d" % pts)
	lab.add_theme_font_size_override("font_size", 22)
	lab.modulate = Color(0.45, 1.0, 0.55) if pts >= 0 else Color(1.0, 0.45, 0.4)
	lab.z_index = 20
	add_child(lab)
	# Anchor at the top of the card area so scoring reads top-down.
	var top := grid.get_global_rect().position
	lab.global_position = top + Vector2(8, -8)
	var tw := create_tween()
	tw.tween_property(lab, "global_position:y", lab.global_position.y - 40.0, FLOAT_DUR)
	tw.parallel().tween_property(lab, "modulate:a", 0.0, FLOAT_DUR)
	tw.tween_callback(lab.queue_free)


func _add_running(player_index: int, pts: int) -> void:
	if not _seat_nodes.has(player_index):
		return
	var seat: Dictionary = _seat_nodes[player_index]
	seat["running"] = int(seat["running"]) + pts
	_update_total_label(seat)


func _update_total_label(seat: Dictionary) -> void:
	var lab: Label = seat["total_lab"]
	var running: int = int(seat["running"])
	var before: int = int(seat["before"])
	lab.text = "Hand: %+d   Total: %d" % [running, before + running]


func _finish_totals() -> void:
	_skip = true
	var deltas: Dictionary = _result.get("player_deltas", {})
	for p in _players:
		if not _seat_nodes.has(p.index):
			continue
		var seat: Dictionary = _seat_nodes[p.index]
		seat["running"] = int(deltas.get(p.index, 0))
		_update_total_label(seat)
	_status.text = "Hand complete"
	_skip_btn.visible = false
	_continue_btn.visible = true
	_busy = false


func _on_skip() -> void:
	_skip = true
	if not _busy:
		_finish_totals()


func _on_continue() -> void:
	visible = false
	finished.emit()


func _wait(sec: float) -> void:
	if _skip:
		return
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(sec).timeout
