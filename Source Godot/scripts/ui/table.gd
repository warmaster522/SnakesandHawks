extends Control

const ScoreRevealScript := preload("res://scripts/ui/score_reveal.gd")
const PileTokenScript := preload("res://scripts/ui/pile_token.gd")

@onready var message_label: Label = %MessageLabel
@onready var pot_label: Label = %PotLabel
@onready var snake_label: Label = %SnakeLabel
@onready var coins_label: Label = %CoinsLabel
@onready var lead_label: Label = %LeadLabel
@onready var lead_pill: PanelContainer = %LeadPill
@onready var snake_pill: PanelContainer = %SnakePill
@onready var coach_label: Label = %CoachLabel
@onready var coach_bar: PanelContainer = %CoachBar
@onready var got_it_btn: Button = %GotItButton
@onready var scoreboard: ItemList = %Scoreboard
@onready var scores_panel: PanelContainer = %ScoresPanel
@onready var scores_btn: Button = %ScoresButton
@onready var table_rules_btn: Button = %TableRulesButton
@onready var table_rules_overlay: ColorRect = %TableRulesOverlay
@onready var hand_fan: HandFan = %HandFan
@onready var selected_tray: HBoxContainer = %SelectedTray
@onready var play_zone: DropZone = %PlayZone
@onready var trick_layer: Control = %TrickLayer
@onready var fly_layer: Control = %FlyLayer
@onready var assign_layer: Control = %AssignLayer
@onready var dealer_zone: HBoxContainer = %DealerZone
@onready var aim_arrow: AimArrow = %AimArrow
@onready var opponents_row: HBoxContainer = %OpponentsRow
@onready var action_box: VBoxContainer = %ActionBox
@onready var action_modal: ColorRect = %ActionModal
@onready var action_panel: PanelContainer = $ActionModal/ActionPanel
@onready var confirm_btn: Button = %ConfirmButton
@onready var modal_confirm_btn: Button = %ModalConfirmButton
@onready var menu_btn: Button = %MenuButton
@onready var top_bar: HBoxContainer = $Margin/Root/TopBar
@onready var ai_timer: Timer = %AITimer

var session: GameSession
var selected_cards: Array[Card] = []
var legal_ids: Dictionary = {}
var assign_mode: bool = false
var pile_assignment: Array = []  ## recipient seat per pile index; -1 = unassigned
var _pile_tokens: Array = []
var _seat_drop_nodes: Dictionary = {}  ## player_index -> Control
var partner_need: int = 0
var partner_candidates: Array = []
var selected_partners: Array = []
var viewing_player: int = 0
var hand_pause_open: bool = false
var _aiming_view: CardView = null
var _fly_busy: bool = false
var _fast_anims: bool = false
var _last_hand_result: Dictionary = {}
var score_reveal: Control
const AI_DWELL_SEC := 0.85
const TRICK_DWELL_SEC := 0.9


func _ready() -> void:
	_fast_anims = DisplayServer.get_name() == "headless"
	var bg := get_node_or_null("Bg") as TextureRect
	if bg and ResourceLoader.exists("res://assets/ui/table_bg.jpg"):
		bg.texture = load("res://assets/ui/table_bg.jpg")
	_apply_table_chrome()

	score_reveal = ScoreRevealScript.new()
	score_reveal.name = "ScoreReveal"
	add_child(score_reveal)
	score_reveal.finished.connect(_on_score_reveal_finished)
	score_reveal.export_requested.connect(_on_export_save)

	menu_btn.pressed.connect(_on_menu)
	scores_btn.pressed.connect(_on_toggle_scores)
	table_rules_btn.pressed.connect(_on_table_rules)
	confirm_btn.pressed.connect(_on_confirm)
	modal_confirm_btn.pressed.connect(_on_confirm)
	got_it_btn.pressed.connect(_on_got_it)
	confirm_btn.visible = false
	modal_confirm_btn.visible = false
	ai_timer.timeout.connect(_on_ai_timer)
	var wallet = _wallet()
	if wallet:
		wallet.balance_changed.connect(func(b): coins_label.text = "Coins: %d" % b)
		coins_label.text = "Coins: %d" % wallet.balance
	else:
		coins_label.text = "Coins: —"

	hand_fan.card_tapped.connect(_on_card_tapped)
	hand_fan.card_aim_started.connect(_on_aim_started)
	hand_fan.card_aim_moved.connect(_on_aim_moved)
	hand_fan.card_aim_ended.connect(_on_aim_ended)
	hand_fan.card_aim_cancelled.connect(_on_aim_cancelled)

	session = GameSession.new()
	session.dwell_between_tricks = true
	GameState.session = session

	session.message.connect(_on_message)
	session.refresh_ui.connect(_refresh)
	session.need_human_discard.connect(_on_need_discard)
	session.need_human_assign_piles.connect(_on_need_assign)
	session.need_human_partner.connect(_on_need_partner)
	session.need_human_snake_color.connect(_on_need_snake)
	session.need_human_play.connect(_on_need_play)
	session.need_ai_action.connect(_on_need_ai)
	session.need_trick_dwell.connect(_on_trick_dwell)
	session.need_deal_anim.connect(_on_need_deal_anim)
	session.need_exchange_anim.connect(_on_need_exchange_anim)
	session.need_ai_assign_anim.connect(_on_need_ai_assign_anim)
	session.trick_updated.connect(func(_t): _refresh())
	session.hand_complete_pause.connect(_on_hand_pause)
	session.game_over.connect(_on_game_over)
	session.cash_settled.connect(func(r): _on_message(r.get("summary", "")))

	var resuming := GameState.resume_pending and GameProgress.has_active_session()
	session.animate_table = not _fast_anims and not resuming

	if resuming:
		GameState.resume_pending = false
		var data: Dictionary = GameProgress.load_session_dict()
		session.from_dict(data)
		GameState.variant_id = session.variant.id
		GameState.cash_mode = session.cash_mode
		GameState.denomination = session.denomination
		pot_label.visible = session.cash_mode
		_refresh()
		session.resume_prompts()
	else:
		GameState.resume_pending = false
		GameState.ensure_seats()
		var variant := GameState.get_variant()
		var players := GameState.build_players()
		session.setup(variant, players, GameState.cash_mode, GameState.denomination)
		GameProgress.apply_lobby_from_game_state()
		pot_label.visible = GameState.cash_mode
		session.start_game()
		_refresh()
	_update_coach_visibility()
	_play_table_intro()


func _apply_table_chrome() -> void:
	coach_bar.add_theme_stylebox_override("panel", MenuStyle.coach_style())
	MenuStyle.style_secondary_button(menu_btn)
	MenuStyle.style_secondary_button(scores_btn)
	MenuStyle.style_secondary_button(table_rules_btn)
	MenuStyle.style_secondary_button(got_it_btn)
	MenuStyle.style_primary_button(confirm_btn)
	MenuStyle.style_primary_button(modal_confirm_btn)
	lead_pill.add_theme_stylebox_override("panel", MenuStyle.chip_style())
	snake_pill.add_theme_stylebox_override("panel", MenuStyle.chip_style())
	MenuStyle.style_body(lead_label)
	MenuStyle.style_body(snake_label)
	MenuStyle.style_body(message_label)
	MenuStyle.style_body(coach_label)
	coins_label.add_theme_color_override("font_color", MenuStyle.GOLD)
	pot_label.add_theme_color_override("font_color", MenuStyle.GOLD)
	if action_panel:
		MenuStyle.style_panel(action_panel)
	if scores_panel:
		MenuStyle.style_panel(scores_panel)
	_style_confirm_button(false)


func _play_table_intro() -> void:
	if _fast_anims:
		return
	top_bar.modulate.a = 0.0
	coach_bar.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(top_bar, "modulate:a", 1.0, 0.35)
	tw.tween_property(coach_bar, "modulate:a", 1.0, 0.45).set_delay(0.08)


func _anim_dur(base: float) -> float:
	return 0.01 if _fast_anims else base


func _style_confirm_button(ready: bool) -> void:
	if ready:
		MenuStyle.style_primary_button(confirm_btn)
		confirm_btn.modulate = Color.WHITE
	else:
		MenuStyle.style_secondary_button(confirm_btn)
		confirm_btn.modulate = Color(0.85, 0.85, 0.85, 1.0)
	confirm_btn.add_theme_font_size_override("font_size", 18)


func _style_pill(pill: PanelContainer, bg: Color) -> void:
	var style := MenuStyle.chip_style()
	style.bg_color = bg
	pill.add_theme_stylebox_override("panel", style)


func _wallet():
	return get_node_or_null("/root/Wallet")


func _on_message(text: String) -> void:
	message_label.text = text


func _on_menu() -> void:
	if session != null and session.phase != GameSession.Phase.RESULTS:
		GameProgress.save_session(session)
		GameProgress.apply_lobby_from_game_state()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_got_it() -> void:
	GameProgress.mark_tutorial_complete()
	_update_coach_visibility()
	_refresh()


func _on_toggle_scores() -> void:
	scores_panel.visible = not scores_panel.visible
	if scores_panel.visible:
		_rebuild_scoreboard()


func _on_table_rules() -> void:
	if session != null and session.variant != null:
		table_rules_overlay.show_for_variant(session.variant)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if table_rules_overlay.visible:
			table_rules_overlay.hide_rules()
			get_viewport().set_input_as_handled()
			return
		if _aiming_view != null and is_instance_valid(_aiming_view):
			_aiming_view.cancel_aim()
			get_viewport().set_input_as_handled()
			return
		if scores_panel.visible:
			scores_panel.visible = false
		else:
			_on_menu()
		get_viewport().set_input_as_handled()


func _on_need_ai() -> void:
	if _fly_busy or (session != null and session.is_trick_dwell_pending()):
		return
	ai_timer.start(0.55)


func _on_ai_timer() -> void:
	if session == null or session.phase != GameSession.Phase.TRICK_PLAY or _fly_busy:
		return
	_play_ai_animated()


func _play_ai_animated() -> void:
	var p: Player = session.players[session.current_player]
	if p.is_controlled():
		return
	var legal: Array = RulesEngine.legal_plays(p.hand, session.current_trick)
	if legal.is_empty():
		return
	var card: Card = BotPlayer.choose_play(p, legal, session.current_trick, session.snake_color, session.players)
	_fly_busy = true
	hand_fan.aiming_locked = true
	var start := _opponent_fly_start(p.index)
	var fly := CardView.new()
	fly.custom_minimum_size = CardView.CARD_SIZE
	fly.size = CardView.CARD_SIZE
	fly.setup(card, true)
	fly.interactable = false
	fly.can_aim = false
	fly_layer.add_child(fly)
	fly.global_position = start
	var target := play_zone.get_global_rect().get_center() - CardView.CARD_SIZE * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(fly, "global_position", target, _anim_dur(0.32)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(fly, "scale", Vector2(0.9, 0.9), _anim_dur(0.32))
	tw.chain().tween_callback(func():
		if is_instance_valid(fly):
			fly.queue_free()
		# Land into the trick first so the played card is visible.
		session.submit_play(p.index, card)
		GameProgress.save_session(session)
		_refresh()
		if session.is_trick_dwell_pending():
			# Trick-end dwell owns _fly_busy from here.
			hand_fan.aiming_locked = false
			return
		# Hold so the opponent card is readable before the next action.
		var hold := create_tween()
		hold.tween_interval(_anim_dur(AI_DWELL_SEC))
		hold.tween_callback(func():
			hand_fan.aiming_locked = false
			_fly_busy = false
			if session.phase == GameSession.Phase.TRICK_PLAY and not session.waiting_human:
				_on_need_ai()
			else:
				_refresh()
		)
	)


func _opponent_fly_start(player_index: int) -> Vector2:
	# Approximate from opponents row center; fall back to top-center.
	if opponents_row.get_child_count() > 0:
		var idx := 0
		for p in session.players:
			if p.index == viewing_player:
				continue
			if p.index == player_index and idx < opponents_row.get_child_count():
				var node: Control = opponents_row.get_child(idx) as Control
				return node.get_global_rect().get_center() - CardView.CARD_SIZE * 0.5
			idx += 1
	return Vector2(get_viewport_rect().size.x * 0.5 - 54.0, 80.0)


func _on_trick_dwell(winner: int) -> void:
	_fly_busy = true
	_refresh()
	_sweep_trick_to_winner(winner)
	var tw := create_tween()
	tw.tween_interval(_anim_dur(TRICK_DWELL_SEC))
	tw.tween_callback(func():
		_fly_busy = false
		session.continue_after_trick_dwell()
		GameProgress.save_session(session)
	)


func _sweep_trick_to_winner(winner: int) -> void:
	if trick_layer.get_child_count() == 0:
		return
	var dest := _seat_global_center(winner)
	for c in trick_layer.get_children():
		var node := c as Control
		if node == null:
			continue
		var fly := node.duplicate() as Control
		fly_layer.add_child(fly)
		fly.global_position = node.global_position
		node.visible = false
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(fly, "global_position", dest - Vector2(36, 40), _anim_dur(0.35)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(fly, "modulate:a", 0.0, _anim_dur(0.35))
		tw.chain().tween_callback(func():
			if is_instance_valid(fly):
				fly.queue_free()
		)


func _seat_global_center(player_index: int) -> Vector2:
	if _seat_drop_nodes.has(player_index):
		var node: Control = _seat_drop_nodes[player_index] as Control
		if is_instance_valid(node):
			return node.get_global_rect().get_center()
	if player_index == viewing_player:
		return hand_fan.get_global_rect().get_center()
	return _opponent_fly_start(player_index) + CardView.CARD_SIZE * 0.5


func _viewing_controlled_index() -> int:
	if session.current_player >= 0 and session.current_player < session.players.size():
		var cur: Player = session.players[session.current_player]
		if cur.is_controlled() and session.waiting_human:
			return cur.index
	for p in session.players:
		if p.is_controlled():
			return p.index
	return 0


func _refresh() -> void:
	if session == null or _fly_busy:
		return
	if hand_fan.aiming_locked:
		_update_hud()
		_update_zones()
		_update_coach()
		return
	viewing_player = _viewing_controlled_index()
	_update_hud()
	_update_zones()
	if not assign_mode:
		_update_coach()
	_rebuild_opponents()
	if assign_mode:
		_seat_drop_nodes[viewing_player] = hand_fan
	_rebuild_trick()
	_rebuild_hand()
	_rebuild_selected_tray()
	if assign_mode:
		_update_assign_confirm()
	else:
		_update_discard_confirm()
	if scores_panel.visible:
		_rebuild_scoreboard()


func _update_hud() -> void:
	var show_snake := session.phase >= GameSession.Phase.TRICK_PLAY or session.phase == GameSession.Phase.SNAKE_COLOR
	if show_snake:
		snake_label.text = "Snake: %s" % Card.COLOR_NAMES[session.snake_color]
		var sc := CardAtlas.color_tint(session.snake_color)
		_style_pill(snake_pill, Color(sc.r, sc.g, sc.b, 0.75))
		snake_label.modulate = Color.WHITE
	else:
		snake_label.text = "Snake: —"
		_style_pill(snake_pill, Color(0.15, 0.15, 0.18, 0.85))

	if session.phase == GameSession.Phase.TRICK_PLAY and session.current_trick != null and session.current_trick.lead_set:
		lead_label.text = "Lead: %s" % Card.COLOR_NAMES[session.current_trick.lead_color]
		var lc := CardAtlas.color_tint(session.current_trick.lead_color)
		_style_pill(lead_pill, Color(lc.r, lc.g, lc.b, 0.8))
		lead_pill.visible = true
	else:
		lead_label.text = "Lead: —"
		_style_pill(lead_pill, Color(0.15, 0.15, 0.18, 0.85))
		lead_pill.visible = session.phase == GameSession.Phase.TRICK_PLAY

	pot_label.text = "Pot: %d" % session.pot


func _update_zones() -> void:
	var my_turn_play := (
		session.waiting_human
		and session.phase == GameSession.Phase.TRICK_PLAY
		and session.current_player == viewing_player
	)
	var leading := (
		my_turn_play
		and session.current_trick != null
		and not session.current_trick.lead_set
	)
	# Big labeled CAST HERE only when leading; following keeps a quieter drop target.
	play_zone.accepting = my_turn_play
	play_zone.pulsing = leading and _aiming_view == null
	play_zone.visible = true
	if leading:
		play_zone.set_label("CAST HERE")
		play_zone.offset_left = -220.0
		play_zone.offset_top = -130.0
		play_zone.offset_right = 220.0
		play_zone.offset_bottom = 130.0
	elif my_turn_play:
		play_zone.set_label("")
		play_zone.offset_left = -140.0
		play_zone.offset_top = -85.0
		play_zone.offset_right = 140.0
		play_zone.offset_bottom = 85.0
	else:
		play_zone.set_label("")
		play_zone.offset_left = -140.0
		play_zone.offset_top = -85.0
		play_zone.offset_right = 140.0
		play_zone.offset_bottom = 85.0


func _update_coach() -> void:
	_update_coach_visibility()
	if GameProgress.tutorial_complete:
		if session.waiting_human and session.phase == GameSession.Phase.DISCARD:
			if selected_cards.size() >= 3:
				coach_label.text = session.variant.exchange_coach_ready()
			else:
				coach_label.text = session.variant.exchange_coach_select(selected_cards.size())
		return

	if not session.waiting_human:
		if session.phase == GameSession.Phase.TRICK_PLAY:
			var who := "…"
			if session.current_player >= 0 and session.current_player < session.players.size():
				who = session.players[session.current_player].display_name
			coach_label.text = "Waiting for %s…" % who
		elif session.phase == GameSession.Phase.RESULTS:
			coach_label.text = "Game over"
		else:
			coach_label.text = message_label.text
		return

	# Guided tutorial steps: exchange → lead → follow
	var step: int = GameProgress.tutorial_step
	match session.phase:
		GameSession.Phase.DISCARD:
			if selected_cards.size() >= 3:
				coach_label.text = "Tutorial: tap %s when ready" % session.variant.exchange_confirm_label()
			else:
				coach_label.text = "Tutorial 1/3 — %s" % session.variant.exchange_coach_select(selected_cards.size())
		GameSession.Phase.TRICK_PLAY:
			var leading := session.current_trick != null and not session.current_trick.lead_set
			if _aiming_view != null:
				if leading:
					coach_label.text = "Tutorial — Release over CAST HERE to lead"
				else:
					coach_label.text = "Tutorial — Release over the center to follow"
			elif step <= 0:
				coach_label.text = "Tutorial 1/3 — Finish the card exchange first"
			elif leading or step == 1:
				coach_label.text = "Tutorial 2/3 — Drag any glowing card into CAST HERE to lead"
			else:
				coach_label.text = "Tutorial 3/3 — Drag a glowing card into the center to follow"
		GameSession.Phase.ASSIGN_PILES:
			coach_label.text = "Assign each passed pile to a player"
		GameSession.Phase.PARTNER_SELECT:
			coach_label.text = "Choose your partner(s)"
		GameSession.Phase.SNAKE_COLOR:
			coach_label.text = "Declare the Snake color"
		_:
			coach_label.text = message_label.text


func _update_coach_visibility() -> void:
	var need_confirm: bool = (
		session != null
		and session.waiting_human
		and session.phase == GameSession.Phase.DISCARD
	)
	var show_tutorial: bool = not GameProgress.tutorial_complete
	coach_bar.visible = show_tutorial or need_confirm
	got_it_btn.visible = show_tutorial
	coach_label.visible = show_tutorial or need_confirm


func _update_discard_confirm() -> void:
	if session.waiting_human and session.phase == GameSession.Phase.DISCARD:
		var ready: bool = selected_cards.size() == 3
		confirm_btn.visible = true
		confirm_btn.disabled = not ready
		confirm_btn.text = "%s (%d/3)" % [session.variant.exchange_confirm_label(), selected_cards.size()]
		_style_confirm_button(ready)
	elif not action_modal.visible:
		confirm_btn.visible = false


func _rebuild_scoreboard() -> void:
	scoreboard.clear()
	for p in session.players:
		var team := ""
		if session.variant.uses_teams() and p.team_id >= 0:
			team = " [T%d]" % (p.team_id + 1)
		var turn := " ▶" if p.index == session.current_player and session.phase == GameSession.Phase.TRICK_PLAY else ""
		var dealer := " (D)" if p.index == session.dealer else ""
		scoreboard.add_item("%s%s%s: %d%s" % [p.display_name, team, dealer, p.score, turn])
	if session.hand_history.size() > 0:
		scoreboard.add_item("— Hand history —")
		var start := maxi(0, session.hand_history.size() - 6)
		for i in range(start, session.hand_history.size()):
			var h: Dictionary = session.hand_history[i]
			var parts: PackedStringArray = []
			var deltas: Dictionary = h.get("deltas", {})
			for p in session.players:
				parts.append("%s%+d" % [p.display_name.substr(0, 4), int(deltas.get(p.index, 0))])
			scoreboard.add_item("H%d: %s" % [h.get("hand", i + 1), ", ".join(parts)])


func _rebuild_opponents() -> void:
	for c in opponents_row.get_children():
		c.queue_free()
	_seat_drop_nodes.clear()
	# Self drop target (for assign mode) sits as meta on hand area via a synthetic rect later.
	for p in session.players:
		if p.index == viewing_player:
			continue
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.set_meta("player_index", p.index)
		var chip := PanelContainer.new()
		var chip_style := MenuStyle.chip_style()
		var is_turn: bool = p.index == session.current_player and session.phase == GameSession.Phase.TRICK_PLAY
		if is_turn:
			chip_style.bg_color = Color(0.2, 0.45, 0.25, 0.95)
			chip_style.border_color = MenuStyle.GOLD
		chip.add_theme_stylebox_override("panel", chip_style)
		var name_l := Label.new()
		var turn_mark := " ▶" if is_turn else ""
		var dealer := " (D)" if p.index == session.dealer else ""
		name_l.text = "%s%s%s · %d pts · %d" % [p.display_name, dealer, turn_mark, p.score, p.hand.size()]
		MenuStyle.style_body(name_l)
		name_l.add_theme_font_size_override("font_size", 14)
		chip.add_child(name_l)
		box.add_child(chip)
		var backs := HBoxContainer.new()
		backs.alignment = BoxContainer.ALIGNMENT_CENTER
		backs.add_theme_constant_override("separation", -20)
		var show_n := mini(p.hand.size(), 6)
		for _i in show_n:
			var cv := CardView.new()
			cv.custom_minimum_size = Vector2(36, 50)
			cv.size = Vector2(36, 50)
			cv.setup(null, false)
			cv.interactable = false
			cv.can_aim = false
			cv.playable = false
			backs.add_child(cv)
		box.add_child(backs)
		opponents_row.add_child(box)
		_seat_drop_nodes[p.index] = box


func _rebuild_trick() -> void:
	for c in trick_layer.get_children():
		c.queue_free()
	if session.current_trick == null:
		return
	var plays: Array = session.current_trick.plays
	var n := plays.size()
	if n == 0:
		return
	if trick_layer.size.x < 8 or trick_layer.size.y < 8:
		call_deferred("_rebuild_trick")
		return
	var center := trick_layer.size * 0.5
	var radius := mini(95.0, mini(center.x, center.y) * 0.55)
	var slots := maxi(n, session.players.size())
	for i in n:
		var play: Dictionary = plays[i]
		var angle := -PI * 0.5 + TAU * float(i) / float(slots)
		var wrap := VBoxContainer.new()
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lab := Label.new()
		lab.text = session.players[play["player"]].display_name
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.add_theme_font_size_override("font_size", 12)
		wrap.add_child(lab)
		var cv := CardView.new()
		cv.custom_minimum_size = Vector2(72, 100)
		cv.size = Vector2(72, 100)
		cv.setup(play["card"], true)
		cv.interactable = false
		cv.can_aim = false
		wrap.add_child(cv)
		trick_layer.add_child(wrap)
		var target := center + Vector2(cos(angle), sin(angle)) * radius - Vector2(40, 60)
		wrap.position = target
		wrap.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(wrap, "modulate:a", 1.0, 0.18)


func _rebuild_hand() -> void:
	if hand_fan.aiming_locked or _aiming_view != null:
		return
	if viewing_player < 0 or viewing_player >= session.players.size():
		hand_fan.clear_cards()
		return
	var p: Player = session.players[viewing_player]
	var interact: bool = session.waiting_human and (
		session.phase == GameSession.Phase.DISCARD
		or (session.phase == GameSession.Phase.TRICK_PLAY and session.current_player == viewing_player)
	)
	var can_aim: bool = session.phase == GameSession.Phase.TRICK_PLAY and interact
	var hand_cards: Array = []
	if session.phase == GameSession.Phase.DISCARD and interact:
		# Selected cards live in the tray; hand shows the rest.
		for c in p.hand:
			var taken := false
			for s in selected_cards:
				if s.equals(c):
					taken = true
					break
			if not taken:
				hand_cards.append(c)
	else:
		hand_cards = p.hand

	var opts := {
		"selected": [],
		"interactable": interact,
		"can_aim": can_aim,
		"legal_ids": legal_ids,
		"require_legal": can_aim or (session.phase == GameSession.Phase.DISCARD and interact),
		"show_legal_borders": can_aim,
	}
	if session.phase == GameSession.Phase.DISCARD and interact:
		var legal_disc := RulesEngine.legal_discards(p.hand, session.variant)
		var disc_ids: Dictionary = {}
		for c in legal_disc:
			var already := false
			for s in selected_cards:
				if s.equals(c):
					already = true
					break
			if not already:
				disc_ids[c.id] = true
		opts["legal_ids"] = disc_ids
		opts["require_legal"] = true
		opts["show_legal_borders"] = false
		opts["can_aim"] = false
	hand_fan.set_cards(hand_cards, opts)


func _rebuild_selected_tray() -> void:
	for c in selected_tray.get_children():
		c.queue_free()
	var discarding: bool = session.waiting_human and session.phase == GameSession.Phase.DISCARD
	# Always show tray during exchange so HandFan width doesn't collapse on first pick.
	selected_tray.visible = discarding
	selected_tray.custom_minimum_size = Vector2(0, 100) if discarding else Vector2(0, 0)
	if not discarding:
		return
	# Always show 3 slots for clarity.
	for i in 3:
		var slot := PanelContainer.new()
		var slot_style := StyleBoxFlat.new()
		slot_style.bg_color = Color(0.08, 0.1, 0.09, 0.65)
		slot_style.set_border_width_all(2)
		slot_style.border_color = Color(0.95, 0.82, 0.35, 0.55)
		slot_style.set_corner_radius_all(8)
		slot_style.content_margin_left = 4
		slot_style.content_margin_right = 4
		slot_style.content_margin_top = 4
		slot_style.content_margin_bottom = 4
		slot.add_theme_stylebox_override("panel", slot_style)
		slot.custom_minimum_size = Vector2(88, 112)
		if i < selected_cards.size():
			var cv := CardView.new()
			cv.custom_minimum_size = Vector2(78, 108)
			cv.size = Vector2(78, 108)
			cv.setup(selected_cards[i], true)
			cv.interactable = true
			cv.can_aim = false
			cv.playable = true
			cv.selected = true
			cv.tapped.connect(_on_tray_card_tapped)
			slot.add_child(cv)
		else:
			var lab := Label.new()
			lab.text = "%d" % (i + 1)
			lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lab.modulate = Color(1, 1, 1, 0.35)
			lab.add_theme_font_size_override("font_size", 22)
			slot.add_child(lab)
		selected_tray.add_child(slot)


func _on_tray_card_tapped(cv: CardView) -> void:
	if cv.card == null:
		return
	_toggle_select(cv.card)
	_update_discard_confirm()
	_update_coach()
	_rebuild_hand()
	_rebuild_selected_tray()


func _on_card_tapped(cv: CardView) -> void:
	if not session.waiting_human or cv.card == null:
		return
	if session.phase != GameSession.Phase.DISCARD:
		if session.phase == GameSession.Phase.TRICK_PLAY:
			# Trick play is aim-to-cast, not tap. Guide instead of a false "follow" error.
			var tip := ""
			if legal_ids.is_empty():
				tip = "Drag a card into the center to play"
			elif not legal_ids.has(cv.card.id):
				cv.shake_illegal()
				if session.current_trick != null and session.current_trick.lead_set:
					tip = "Must follow %s — drag a glowing card" % Card.COLOR_NAMES[session.current_trick.lead_color]
				else:
					tip = "Drag a glowing card into CAST HERE to lead"
			else:
				tip = "Drag the card into the center — don't just tap"
			if GameProgress.tutorial_complete:
				message_label.text = tip
			else:
				coach_label.text = tip
		return
	if not cv.playable:
		cv.shake_illegal()
		return
	_toggle_select(cv.card)
	_update_discard_confirm()
	_update_coach()
	_rebuild_hand()
	_rebuild_selected_tray()


func _on_aim_started(cv: CardView) -> void:
	_aiming_view = cv
	play_zone.highlighted = false
	_update_coach()
	_update_aim(cv, cv.get_global_rect().get_center())


func _on_aim_moved(cv: CardView, global_pos: Vector2) -> void:
	_update_aim(cv, global_pos)


func _update_aim(cv: CardView, global_pos: Vector2) -> void:
	var valid: bool = play_zone.accepting and play_zone.contains_global(global_pos) and cv.card != null and legal_ids.has(cv.card.id)
	play_zone.highlighted = valid
	var tint := Color(1.0, 0.92, 0.4)
	if cv.card != null:
		tint = CardAtlas.color_tint(cv.card.color).lightened(0.35)
	aim_arrow.show_aim(cv.get_global_rect().get_center(), global_pos, valid, tint)


func _on_aim_ended(cv: CardView, global_pos: Vector2) -> void:
	_aiming_view = null
	aim_arrow.hide_aim()
	play_zone.highlighted = false
	hand_fan.aiming_locked = false

	if not session.waiting_human or cv.card == null:
		_rebuild_hand()
		_update_coach()
		return

	if session.phase == GameSession.Phase.TRICK_PLAY and play_zone.accepting and play_zone.contains_global(global_pos) and legal_ids.has(cv.card.id):
		_play_card_animated(cv)
		return

	cv.shake_illegal()
	var tip := "Release over CAST HERE to play"
	if GameProgress.tutorial_complete:
		message_label.text = tip
	else:
		coach_label.text = tip
	_rebuild_hand()
	_update_coach()


func _on_aim_cancelled(_cv: CardView) -> void:
	_aiming_view = null
	aim_arrow.hide_aim()
	play_zone.highlighted = false
	hand_fan.aiming_locked = false
	_rebuild_hand()
	_update_coach()


func _play_card_animated(cv: CardView) -> void:
	var card := cv.card
	_fly_busy = true
	hand_fan.aiming_locked = true
	var start := cv.get_global_rect().position
	cv.visible = false
	var fly := CardView.new()
	fly.custom_minimum_size = CardView.CARD_SIZE
	fly.size = CardView.CARD_SIZE
	fly.setup(card, true)
	fly.interactable = false
	fly.can_aim = false
	fly_layer.add_child(fly)
	fly.global_position = start
	var target := play_zone.get_global_rect().get_center() - CardView.CARD_SIZE * 0.5
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(fly, "global_position", target, _anim_dur(0.26)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(fly, "scale", Vector2(0.92, 0.92), _anim_dur(0.26))
	tw.chain().tween_callback(func():
		if is_instance_valid(fly):
			fly.queue_free()
		_fly_busy = false
		hand_fan.aiming_locked = false
		# submit_play may emit need_human_play (e.g. you won and lead next).
		# Do not clear legal_ids afterward — that wiped the next lead's playables.
		var was_leading: bool = session.current_trick == null or not session.current_trick.lead_set
		session.submit_play(session.current_player, card)
		selected_cards.clear()
		confirm_btn.visible = false
		if not session.waiting_human:
			legal_ids.clear()
		if was_leading:
			GameProgress.advance_tutorial_step(2)
		else:
			GameProgress.advance_tutorial_step(3)
		GameProgress.save_session(session)
		_refresh()
	)



func _submit_discard() -> void:
	if selected_cards.size() != 3:
		return
	var who := viewing_player
	var cards := selected_cards.duplicate()
	selected_cards.clear()
	confirm_btn.visible = false
	_hide_action_modal()
	_fly_busy = true
	_animate_cards_to_dealer_zone(who, cards, func():
		session.submit_discard(who, cards)
		GameProgress.advance_tutorial_step(1)
		GameProgress.save_session(session)
		_fly_busy = false
		_refresh()
	)


func _toggle_select(card: Card) -> void:
	for i in selected_cards.size():
		if selected_cards[i].equals(card):
			selected_cards.remove_at(i)
			return
	if selected_cards.size() >= 3:
		return
	if session.phase == GameSession.Phase.DISCARD and not RulesEngine.can_discard(card, session.variant):
		return
	selected_cards.append(card)


func _show_action_modal() -> void:
	action_modal.visible = true


func _hide_action_modal() -> void:
	action_modal.visible = false
	modal_confirm_btn.visible = false
	_clear_action_box()


func _set_modal_confirm(visible_flag: bool, text: String = "Confirm") -> void:
	modal_confirm_btn.visible = visible_flag
	modal_confirm_btn.text = text
	confirm_btn.visible = false


func _on_need_discard(player_index: int, _count: int) -> void:
	viewing_player = player_index
	selected_cards.clear()
	_hide_action_modal()
	_clear_assign_ui()
	_refresh()


func _on_need_deal_anim() -> void:
	_fly_busy = true
	hand_fan.clear_cards()
	for c in opponents_row.get_children():
		c.queue_free()
	_rebuild_opponents()
	message_label.text = "Dealing…"
	var center := play_zone.get_global_rect().get_center() - Vector2(27, 38)
	var order: Array = []
	for p in session.players:
		order.append(p.index)
	# Interleave: deal one card round-robin visually (capped for speed).
	var max_cards := 0
	for p in session.players:
		max_cards = maxi(max_cards, p.hand.size())
	var shown := mini(max_cards, 8 if not _fast_anims else 1)
	var tw := create_tween()
	for round_i in shown:
		for pi in order:
			var dest := _seat_global_center(int(pi)) - Vector2(27, 38)
			tw.tween_callback(func():
				var fly := CardView.new()
				fly.custom_minimum_size = Vector2(54, 76)
				fly.size = Vector2(54, 76)
				fly.setup(null, false)
				fly.interactable = false
				fly_layer.add_child(fly)
				fly.global_position = center
				var t2 := create_tween()
				t2.tween_property(fly, "global_position", dest, _anim_dur(0.12)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				t2.tween_callback(func():
					if is_instance_valid(fly):
						fly.queue_free()
				)
			)
			tw.tween_interval(_anim_dur(0.045))
	tw.tween_callback(func():
		_fly_busy = false
		session.continue_after_deal_anim()
		GameProgress.save_session(session)
		_refresh()
	)


func _on_need_exchange_anim() -> void:
	_fly_busy = true
	_hide_action_modal()
	match session.variant.discard_mode:
		VariantConfig.DiscardMode.SWAP:
			_animate_swap_resolve(func():
				_fly_busy = false
				session.continue_after_exchange_anim()
				GameProgress.save_session(session)
				_refresh()
			)
		VariantConfig.DiscardMode.KITTY:
			_animate_kitty_resolve(func():
				_fly_busy = false
				session.continue_after_exchange_anim()
				GameProgress.save_session(session)
				_refresh()
			)
		VariantConfig.DiscardMode.DEALER_ASSIGN:
			_fly_busy = false
			session.continue_after_exchange_anim()
			# Human/AI assign handlers follow via signals.
		_:
			_fly_busy = false
			session.continue_after_exchange_anim()
			_refresh()


func _animate_cards_to_dealer_zone(from_player: int, _cards: Array, done: Callable) -> void:
	var start := _seat_global_center(from_player) - Vector2(32, 45)
	var dest := dealer_zone.get_global_rect().get_center() - Vector2(32, 45)
	if not assign_layer.visible:
		# Temporary target at table center.
		dest = play_zone.get_global_rect().get_center() - Vector2(32, 45)
	var tw := create_tween()
	for i in 3:
		tw.tween_callback(func():
			var fly := CardView.new()
			fly.custom_minimum_size = Vector2(64, 90)
			fly.size = Vector2(64, 90)
			fly.setup(null, false)
			fly.interactable = false
			fly_layer.add_child(fly)
			fly.global_position = start + Vector2(i * 6, 0)
			var t2 := create_tween()
			t2.tween_property(fly, "global_position", dest + Vector2(i * 4, i * 3), _anim_dur(0.2))
			t2.tween_callback(func():
				if is_instance_valid(fly):
					fly.queue_free()
			)
		)
		tw.tween_interval(_anim_dur(0.05))
	tw.tween_callback(done)


func _animate_swap_resolve(done: Callable) -> void:
	if session.discard_piles.size() < 2:
		done.call()
		return
	var a := _seat_global_center(0) - Vector2(32, 45)
	var b := _seat_global_center(1) - Vector2(32, 45)
	var mid := play_zone.get_global_rect().get_center() - Vector2(32, 45)
	var tw := create_tween()
	# Show piles at mid, then cross.
	tw.tween_interval(_anim_dur(0.15))
	tw.tween_callback(func():
		_spawn_cross_fly(mid, b)
		_spawn_cross_fly(mid + Vector2(40, 0), a)
	)
	tw.tween_interval(_anim_dur(0.35))
	tw.tween_callback(done)


func _spawn_cross_fly(from_pos: Vector2, to_pos: Vector2) -> void:
	var fly := CardView.new()
	fly.custom_minimum_size = Vector2(64, 90)
	fly.size = Vector2(64, 90)
	fly.setup(null, false)
	fly.interactable = false
	fly_layer.add_child(fly)
	fly.global_position = from_pos
	var tw := create_tween()
	tw.tween_property(fly, "global_position", to_pos, _anim_dur(0.3)).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(func():
		if is_instance_valid(fly):
			fly.queue_free()
	)


func _animate_kitty_resolve(done: Callable) -> void:
	var kitty_pos := play_zone.get_global_rect().get_center() - Vector2(32, 100)
	var tw := create_tween()
	for p in session.players:
		var dest := _seat_global_center(p.index) - Vector2(32, 45)
		for i in 3:
			tw.tween_callback(func():
				var fly := CardView.new()
				fly.custom_minimum_size = Vector2(54, 76)
				fly.size = Vector2(54, 76)
				fly.setup(null, false)
				fly.interactable = false
				fly_layer.add_child(fly)
				fly.global_position = kitty_pos
				var t2 := create_tween()
				t2.tween_property(fly, "global_position", dest + Vector2(i * 5, 0), _anim_dur(0.22))
				t2.tween_callback(func():
					if is_instance_valid(fly):
						fly.queue_free()
				)
			)
			tw.tween_interval(_anim_dur(0.04))
	tw.tween_callback(done)


func _on_need_assign(_dealer: int) -> void:
	assign_mode = true
	_hide_action_modal()
	_setup_drag_assign_ui()
	_refresh()
	_update_assign_confirm()


func _on_need_ai_assign_anim(assignment: Array) -> void:
	_fly_busy = true
	_setup_drag_assign_ui(false)
	var tw := create_tween()
	tw.tween_interval(_anim_dur(0.2))
	for i in assignment.size():
		var seat: int = int(assignment[i])
		var token_i := i
		tw.tween_callback(func():
			if token_i < _pile_tokens.size():
				var token: Control = _pile_tokens[token_i]
				var dest := _seat_global_center(seat) - PileTokenScript.PILE_SIZE * 0.5
				var t2 := create_tween()
				t2.tween_property(token, "global_position", dest, _anim_dur(0.28))
		)
		tw.tween_interval(_anim_dur(0.2))
	tw.tween_callback(func():
		_clear_assign_ui()
		_fly_busy = false
		session.submit_pile_assignment(assignment)
		GameProgress.save_session(session)
		_refresh()
	)


func _setup_drag_assign_ui(human_drag: bool = true) -> void:
	_clear_assign_ui(false)
	assign_layer.visible = true
	pile_assignment.clear()
	_pile_tokens.clear()
	_rebuild_opponents()
	_seat_drop_nodes[viewing_player] = hand_fan
	for i in session.discard_piles.size():
		pile_assignment.append(-1)
		var token = PileTokenScript.new()
		token.pile_index = i
		token.draggable = human_drag
		dealer_zone.add_child(token)
		_pile_tokens.append(token)
		token.call_deferred("set_home_from_current")
		if human_drag:
			token.drag_ended.connect(_on_pile_drag_ended)
	coach_label.text = "Drag each pile to a player, then Confirm."
	message_label.text = "Assign passed piles"


func _clear_assign_ui(hide_layer: bool = true) -> void:
	for c in dealer_zone.get_children():
		c.queue_free()
	_pile_tokens.clear()
	pile_assignment.clear()
	if hide_layer:
		assign_layer.visible = false
		assign_mode = false
		confirm_btn.visible = false


func _on_pile_drag_ended(token: Control, global_pos: Vector2) -> void:
	var pile_i: int = token.pile_index
	var hit_seat := _seat_at_global(global_pos)
	if hit_seat < 0:
		token.snap_home()
		if pile_i < pile_assignment.size():
			pile_assignment[pile_i] = -1
		_update_assign_confirm()
		return
	# Unique recipients: if seat taken, snap home.
	for j in pile_assignment.size():
		if j != pile_i and int(pile_assignment[j]) == hit_seat:
			token.snap_home()
			if pile_i < pile_assignment.size():
				pile_assignment[pile_i] = -1
			message_label.text = "That player already has a pile."
			_update_assign_confirm()
			return
	pile_assignment[pile_i] = hit_seat
	token.assigned_seat = hit_seat
	var dest := _seat_global_center(hit_seat) - PileTokenScript.PILE_SIZE * 0.5
	token.global_position = dest
	token.home_global = dest
	_update_assign_confirm()


func _seat_at_global(global_pos: Vector2) -> int:
	for pid in _seat_drop_nodes.keys():
		var node: Control = _seat_drop_nodes[pid] as Control
		if is_instance_valid(node) and node.get_global_rect().grow(18).has_point(global_pos):
			return int(pid)
	if hand_fan.get_global_rect().grow(12).has_point(global_pos):
		return viewing_player
	return -1


func _assign_ready() -> bool:
	if pile_assignment.size() != session.players.size():
		return false
	var used: Dictionary = {}
	for v in pile_assignment:
		var seat := int(v)
		if seat < 0 or used.has(seat):
			return false
		used[seat] = true
	return used.size() == session.players.size()


func _update_assign_confirm() -> void:
	if not assign_mode:
		return
	var ready := _assign_ready()
	confirm_btn.visible = true
	confirm_btn.text = "Confirm Assign"
	confirm_btn.disabled = not ready
	_style_confirm_button(ready)
	if ready:
		coach_label.text = "All piles placed — tap Confirm Assign."
	else:
		coach_label.text = "Drag each pile to a player (%d/%d placed)." % [_assigned_count(), session.players.size()]


func _assigned_count() -> int:
	var n := 0
	for v in pile_assignment:
		if int(v) >= 0:
			n += 1
	return n


func _on_need_partner(picker: int, need_count: int, candidates: Array) -> void:
	partner_need = need_count
	partner_candidates = candidates
	selected_partners.clear()
	_clear_assign_ui()
	_clear_action_box()
	_show_action_modal()
	var title := Label.new()
	title.text = "%s: pick %d partner(s)" % [session.players[picker].display_name, need_count]
	MenuStyle.style_body(title)
	action_box.add_child(title)
	for cid in candidates:
		var btn := Button.new()
		btn.text = session.players[cid].display_name
		MenuStyle.style_secondary_button(btn)
		var id := int(cid)
		btn.toggled.connect(func(on: bool): _on_partner_toggle(id, on, btn))
		btn.toggle_mode = true
		action_box.add_child(btn)
	_set_modal_confirm(true, "Confirm Partners")
	MenuStyle.style_primary_button(modal_confirm_btn)
	_refresh()


func _on_partner_toggle(id: int, on: bool, btn: Button) -> void:
	if on:
		if selected_partners.size() >= partner_need:
			btn.button_pressed = false
			return
		selected_partners.append(id)
	else:
		selected_partners.erase(id)


func _on_need_snake(dealer: int) -> void:
	_clear_assign_ui()
	_clear_action_box()
	_show_action_modal()
	var title := Label.new()
	title.text = "%s: declare Snake color" % session.players[dealer].display_name
	MenuStyle.style_body(title)
	action_box.add_child(title)
	for col_i in 4:
		var col: Card.ColorSuit = col_i as Card.ColorSuit
		var btn := Button.new()
		btn.text = Card.COLOR_NAMES[col]
		MenuStyle.style_secondary_button(btn)
		btn.modulate = CardAtlas.color_tint(col).lightened(0.4)
		var c: Card.ColorSuit = col
		btn.pressed.connect(func():
			_hide_action_modal()
			session.submit_snake_color(c)
			_refresh()
		)
		action_box.add_child(btn)
	_set_modal_confirm(false)
	_refresh()


func _on_need_play(player_index: int, legal: Array) -> void:
	viewing_player = player_index
	legal_ids.clear()
	for c in legal:
		legal_ids[c.id] = true
	selected_cards.clear()
	confirm_btn.visible = false
	_hide_action_modal()
	_refresh()


func _on_hand_pause(result: Dictionary) -> void:
	hand_pause_open = true
	_last_hand_result = result.duplicate(true)
	_hide_action_modal()
	confirm_btn.visible = false
	modal_confirm_btn.visible = false
	GameProgress.save_session(session)
	_refresh()
	score_reveal.start_reveal(
		session.players,
		session.snake_color,
		session.variant.uses_teams(),
		result
	)


func _on_score_reveal_finished() -> void:
	hand_pause_open = false
	session.continue_after_hand_pause()
	GameProgress.save_session(session)
	_refresh()


func _on_export_save() -> void:
	var path: String = GameProgress.export_review_json(session, _last_hand_result)
	message_label.text = "Exported (clipboard + %s)" % path


func _on_game_over(winners: Array) -> void:
	_clear_assign_ui()
	_clear_action_box()
	_show_action_modal()
	var title := Label.new()
	var names: PackedStringArray = []
	var human_won := false
	for w in winners:
		names.append(session.players[w].display_name)
		if session.players[w].is_controlled():
			human_won = true
	title.text = "Game Over! Winner: %s" % ", ".join(names)
	MenuStyle.style_title(title, 22)
	action_box.add_child(title)
	for p in session.players:
		var lab := Label.new()
		lab.text = "%s — %d points" % [p.display_name, p.score]
		MenuStyle.style_body(lab)
		action_box.add_child(lab)
	var export_btn := Button.new()
	export_btn.text = "Export save for review"
	MenuStyle.style_secondary_button(export_btn)
	export_btn.pressed.connect(_on_export_save)
	action_box.add_child(export_btn)
	_set_modal_confirm(true, "Main Menu")
	MenuStyle.style_primary_button(modal_confirm_btn)
	GameProgress.record_game_result(human_won)
	_refresh()


func _on_confirm() -> void:
	if session.phase == GameSession.Phase.RESULTS:
		_on_menu()
		return
	if hand_pause_open:
		# Score reveal owns Continue; ignore modal confirm during reveal.
		return
	if session.phase == GameSession.Phase.DISCARD:
		_submit_discard()
		return
	if session.phase == GameSession.Phase.ASSIGN_PILES:
		var assignment: Array = []
		if not _assign_ready():
			message_label.text = "Each player must get exactly one pile."
			return
		for v in pile_assignment:
			assignment.append(int(v))
		confirm_btn.visible = false
		modal_confirm_btn.visible = false
		var final_assignment := assignment.duplicate()
		_fly_busy = true
		var tw := create_tween()
		tw.tween_interval(_anim_dur(0.15))
		tw.tween_callback(func():
			_clear_assign_ui()
			_fly_busy = false
			session.submit_pile_assignment(final_assignment)
			GameProgress.save_session(session)
			_refresh()
		)
		return
	if session.phase == GameSession.Phase.PARTNER_SELECT:
		if selected_partners.size() != partner_need:
			message_label.text = "Select exactly %d partner(s)." % partner_need
			return
		var picker := -1
		if session.partner_pick_index < session.partner_pick_queue.size():
			picker = session.partner_pick_queue[session.partner_pick_index]["picker"]
		confirm_btn.visible = false
		modal_confirm_btn.visible = false
		_hide_action_modal()
		session.submit_partners(picker, selected_partners.duplicate())
		selected_partners.clear()
		_refresh()


func _clear_action_box() -> void:
	for c in action_box.get_children():
		c.queue_free()
