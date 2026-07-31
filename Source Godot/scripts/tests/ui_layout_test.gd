extends SceneTree
## Headless UI layout checks for Confirm placement and discard readiness.
## Run: ./tools/Godot_v4.7.1-stable_linux.x86_64 --headless --path . -s res://scripts/tests/ui_layout_test.gd


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# Match project target so Confirm-on-screen checks are meaningful.
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	var failed := 0
	failed += await _test_confirm_in_coach_bar()
	failed += _test_hand_fan_spacing()
	failed += await _test_top_chrome_visible()
	failed += await _test_lead_after_trick_keeps_legal()
	failed += await _test_setup_reaches_table()
	failed += await _test_table_rules_and_deal_assign()
	if failed == 0:
		print("UI LAYOUT OK")
	else:
		print("UI LAYOUT FAILED: %d" % failed)
	quit(1 if failed > 0 else 0)


func _game_state() -> Node:
	# Autoload global name is unavailable in -s main scripts; use the node path.
	return root.get_node_or_null("GameState")


func _test_confirm_in_coach_bar() -> int:
	var gs: Node = _game_state()
	if gs == null:
		print("GameState autoload missing")
		return 1
	gs.set("variant_id", VariantConfig.Id.P2_NO_KITTY)
	gs.set("cash_mode", false)
	gs.set("seat_kinds", [Player.Kind.HUMAN, Player.Kind.AI] as Array[int])

	var packed: PackedScene = load("res://scenes/table.tscn") as PackedScene
	if packed == null:
		print("table scene missing")
		return 1
	var table: Control = packed.instantiate() as Control
	root.add_child(table)
	await process_frame
	await process_frame

	var btn: Button = table.get_node_or_null("%ConfirmButton") as Button
	if btn == null:
		print("ConfirmButton missing")
		table.queue_free()
		return 1
	var parent_node: Node = btn.get_parent()
	var parent_n: String = str(parent_node.name) if parent_node else ""
	if parent_n != "CoachRow":
		print("Confirm not in CoachRow (parent=%s)" % parent_n)
		table.queue_free()
		return 1

	var selected: Array[Card] = [
		Card.new(Card.ColorSuit.BLACK, 1),
		Card.new(Card.ColorSuit.BLUE, 2),
		Card.new(Card.ColorSuit.RED, 4),
	]
	table.set("selected_cards", selected)
	var session: GameSession = table.get("session") as GameSession
	if session == null:
		print("table session missing")
		table.queue_free()
		return 1
	session.phase = GameSession.Phase.DISCARD
	session.waiting_human = true
	table.call("_update_discard_confirm")
	table.call("_rebuild_selected_tray")
	await process_frame

	if not btn.visible:
		print("Confirm not visible during discard")
		table.queue_free()
		return 1
	if btn.disabled:
		print("Confirm still disabled at 3/3")
		table.queue_free()
		return 1

	var rect: Rect2 = btn.get_global_rect()
	var vp: Vector2 = Vector2(1280, 720)
	var screen := Rect2(Vector2.ZERO, vp)
	if not screen.intersects(rect) or rect.position.y < 0.0 or rect.end.y > vp.y + 1.0:
		print("Confirm off-screen rect=%s vp=%s table=%s" % [rect, vp, table.size])
		table.queue_free()
		return 1
	if rect.position.x < -8.0 or rect.end.x > vp.x + 8.0:
		print("Confirm off-screen x rect=%s vp=%s" % [rect, vp])
		table.queue_free()
		return 1

	var tray: Control = table.get_node_or_null("%SelectedTray") as Control
	if tray == null or not tray.visible:
		print("SelectedTray missing/hidden")
		table.queue_free()
		return 1
	if tray.get_child_count() != 3:
		print("SelectedTray slot count %d" % tray.get_child_count())
		table.queue_free()
		return 1

	print("confirm placement OK rect=%s" % rect)
	table.queue_free()
	await process_frame
	return 0


func _test_hand_fan_spacing() -> int:
	var fan := HandFan.new()
	fan.size = Vector2(1200, 180)
	root.add_child(fan)
	var cards: Array = []
	for i in 13:
		cards.append(Card.new(Card.ColorSuit.BLACK, (i % 15) + 1))
	fan.set_cards(cards, {"interactable": false, "can_aim": false})
	fan.call("_layout_cards")
	var views: Array = []
	for c in fan.get_children():
		if c is CardView:
			views.append(c)
	if views.size() < 2:
		print("hand fan empty")
		fan.queue_free()
		return 1
	var a: CardView = views[0] as CardView
	var b: CardView = views[1] as CardView
	var gap: float = b.base_position.x - a.base_position.x
	if gap < CardView.CARD_SIZE.x * 0.5:
		print("hand too bunched gap=%s" % gap)
		fan.queue_free()
		return 1
	print("hand spacing OK gap=%s" % gap)
	fan.queue_free()
	return 0


func _test_top_chrome_visible() -> int:
	var gs: Node = _game_state()
	if gs == null:
		print("GameState missing for top chrome test")
		return 1
	gs.set("variant_id", VariantConfig.Id.P2_NO_KITTY)
	gs.set("cash_mode", false)
	gs.set("seat_kinds", [Player.Kind.HUMAN, Player.Kind.AI] as Array[int])
	var packed: PackedScene = load("res://scenes/table.tscn") as PackedScene
	var table: Control = packed.instantiate() as Control
	root.add_child(table)
	await process_frame
	await process_frame
	var top: Control = table.get_node_or_null("Margin/Root/TopBar") as Control
	var menu: Button = table.get_node_or_null("%MenuButton") as Button
	var opponents: Control = table.get_node_or_null("%OpponentsRow") as Control
	if top == null or menu == null or opponents == null:
		print("top chrome nodes missing")
		table.queue_free()
		return 1
	var screen := Rect2(Vector2.ZERO, Vector2(1280, 720))
	var top_r: Rect2 = top.get_global_rect()
	var menu_r: Rect2 = menu.get_global_rect()
	var opp_r: Rect2 = opponents.get_global_rect()
	if top_r.position.y < 0.0 or not screen.encloses(Rect2(top_r.position, Vector2(mini(top_r.size.x, 200), top_r.size.y))):
		print("TopBar clipped rect=%s" % top_r)
		table.queue_free()
		return 1
	if menu_r.position.y < 0.0 or menu_r.end.y > 720.0:
		print("MenuButton clipped rect=%s" % menu_r)
		table.queue_free()
		return 1
	if opp_r.position.y < top_r.end.y - 2.0:
		print("Opponents overlap/above TopBar opp=%s top=%s" % [opp_r, top_r])
		table.queue_free()
		return 1
	print("top chrome OK top=%s menu=%s" % [top_r, menu_r])
	table.queue_free()
	await process_frame
	return 0


func _test_lead_after_trick_keeps_legal() -> int:
	## Regression: fly-animation callback used to clear legal_ids after submit_play
	## already filled them for the next lead, so no cards glowed / played.
	var gs: Node = _game_state()
	if gs == null:
		print("GameState missing for lead test")
		return 1
	gs.set("variant_id", VariantConfig.Id.P2_NO_KITTY)
	gs.set("cash_mode", false)
	gs.set("seat_kinds", [Player.Kind.HUMAN, Player.Kind.AI] as Array[int])

	var packed: PackedScene = load("res://scenes/table.tscn") as PackedScene
	var table: Control = packed.instantiate() as Control
	root.add_child(table)
	await process_frame
	await process_frame

	var session: GameSession = table.get("session") as GameSession
	if session == null or session.players.size() < 2:
		print("lead test: bad session")
		table.queue_free()
		return 1

	var you: Player = session.players[0]
	var bot: Player = session.players[1]
	you.hand.clear()
	bot.hand.clear()
	you.hand.append(Card.new(Card.ColorSuit.RED, 10))
	you.hand.append(Card.new(Card.ColorSuit.BLUE, 5))
	bot.hand.append(Card.new(Card.ColorSuit.RED, 2))

	session.phase = GameSession.Phase.TRICK_PLAY
	session.snake_color = Card.ColorSuit.YELLOW
	session.current_trick = Trick.new()
	session.current_trick.add_play(1, Card.new(Card.ColorSuit.RED, 4))
	session.current_player = 0
	session.waiting_human = true

	var legal: Array = RulesEngine.legal_plays(you.hand, session.current_trick)
	table.call("_on_need_play", 0, legal)
	await process_frame

	# Human plays last card of trick and wins → next lead must keep legal_ids.
	var play_card: Card = you.hand[0]
	# Mirror post-fly callback (fixed): submit then only clear legal when not waiting.
	session.dwell_between_tricks = false
	session.submit_play(0, play_card)
	if session.is_trick_dwell_pending():
		session.continue_after_trick_dwell()
	table.set("selected_cards", [])
	if not session.waiting_human:
		table.set("legal_ids", {})
	table.call("_refresh")
	await process_frame

	if session.phase != GameSession.Phase.TRICK_PLAY:
		print("lead test: expected still in tricks")
		table.queue_free()
		return 1
	if not session.waiting_human or session.current_player != 0:
		print("lead test: expected human to lead next")
		table.queue_free()
		return 1
	var ids: Dictionary = table.get("legal_ids") as Dictionary
	if ids == null or ids.is_empty():
		print("lead test: legal_ids empty after winning trick (cannot lead)")
		table.queue_free()
		return 1
	if session.current_trick.lead_set:
		print("lead test: new trick should have no lead yet")
		table.queue_free()
		return 1

	print("lead-after-trick legal OK count=%d" % ids.size())
	table.queue_free()
	await process_frame
	return 0


func _test_setup_reaches_table() -> int:
	var gs: Node = _game_state()
	if gs == null:
		print("setup: GameState missing")
		return 1

	var menu_packed: PackedScene = load("res://scenes/main_menu.tscn") as PackedScene
	if menu_packed == null:
		print("setup: main_menu missing")
		return 1
	var menu: Control = menu_packed.instantiate() as Control
	root.add_child(menu)
	await process_frame
	if menu.get_node_or_null("%PlayButton") == null or menu.get_node_or_null("%Panel") == null:
		print("setup: main_menu chrome missing")
		menu.queue_free()
		return 1
	menu.queue_free()
	await process_frame

	var setup_packed: PackedScene = load("res://scenes/setup.tscn") as PackedScene
	if setup_packed == null:
		print("setup: setup scene missing")
		return 1
	var setup: Control = setup_packed.instantiate() as Control
	root.add_child(setup)
	await process_frame
	await process_frame

	if setup.get_node_or_null("%KittyCheck") == null:
		print("setup: controls missing")
		setup.queue_free()
		return 1

	# Drive lobby: 4 players with teams → P4_WITH_TEAMS (not full-hand).
	setup.set("_player_count", 4)
	(setup.get_node("%TeamsCheck") as CheckButton).button_pressed = true
	(setup.get_node("%KittyCheck") as CheckButton).button_pressed = false
	(setup.get_node("%CashCheck") as CheckButton).button_pressed = false
	setup.call("_apply_resolved_variant")
	setup.call("_refresh_reactive_ui", true)
	setup.call("_rebuild_seats")
	await process_frame

	if int(gs.get("variant_id")) != VariantConfig.Id.P4_WITH_TEAMS:
		print("setup: expected P4_WITH_TEAMS got %s" % gs.get("variant_id"))
		setup.queue_free()
		return 1
	if not (setup.get_node("%KittyRow") as Control).visible == false:
		print("setup: kitty should hide for 4p")
		setup.queue_free()
		return 1
	if not (setup.get_node("%TeamsRow") as Control).visible:
		print("setup: teams should show for 4p")
		setup.queue_free()
		return 1
	var seats: VBoxContainer = setup.get_node("%SeatsBox") as VBoxContainer
	if seats.get_child_count() != 4:
		print("setup: seat rows %d want 4" % seats.get_child_count())
		setup.queue_free()
		return 1

	# Seat options are Player / AI only (no Hotseat).
	var first_opt: OptionButton = setup.get("_seat_options")[0] as OptionButton
	if first_opt == null or first_opt.item_count != 2:
		print("setup: seat options should be Player/Bot")
		setup.queue_free()
		return 1
	if first_opt.get_item_text(0).find("Player") < 0:
		print("setup: expected Player label")
		setup.queue_free()
		return 1

	# All-AI should block Start.
	var seat_opts: Array = setup.get("_seat_options") as Array
	for i in seat_opts.size():
		var opt := seat_opts[i] as OptionButton
		opt.select(1)  # AI
		setup.call("_on_seat_changed", i, opt)
	if not (setup.get_node("%StartButton") as Button).disabled:
		print("setup: Start should disable with no Player seats")
		setup.queue_free()
		return 1

	# Restore one Player.
	(seat_opts[0] as OptionButton).select(0)
	setup.call("_on_seat_changed", 0, seat_opts[0])
	if int(setup.call("_controlled_seat_count")) < 1:
		print("setup: expected a Player seat after restore")
		setup.queue_free()
		return 1

	# Two Player seats → Player 1 / Player 2 labels.
	(seat_opts[1] as OptionButton).select(0)
	setup.call("_on_seat_changed", 1, seat_opts[1])
	if (seat_opts[0] as OptionButton).get_item_text(0) != "Player 1":
		print("setup: expected Player 1 got %s" % (seat_opts[0] as OptionButton).get_item_text(0))
		setup.queue_free()
		return 1
	if (seat_opts[1] as OptionButton).get_item_text(0) != "Player 2":
		print("setup: expected Player 2")
		setup.queue_free()
		return 1

	# Panel must fit viewport height (buttons not clipped by oversized content).
	var panel: Control = setup.get_node("%Panel") as Control
	var vp_h: float = root.get_viewport().get_visible_rect().size.y
	if panel.size.y > vp_h + 1.0:
		print("setup: panel taller than viewport %s > %s" % [panel.size.y, vp_h])
		setup.queue_free()
		return 1
	var start_btn: Button = setup.get_node("%StartButton") as Button
	var btn_bottom: float = start_btn.get_global_rect().end.y
	if btn_bottom > vp_h + 1.0:
		print("setup: Start clipped below viewport bottom=%s vp=%s" % [btn_bottom, vp_h])
		setup.queue_free()
		return 1

	# 2p + kitty visibility / resolve
	setup.set("_player_count", 2)
	(setup.get_node("%KittyCheck") as CheckButton).button_pressed = true
	setup.call("_apply_resolved_variant")
	setup.call("_refresh_reactive_ui", true)
	setup.call("_rebuild_seats")
	await process_frame
	if int(gs.get("variant_id")) != VariantConfig.Id.P2_WITH_KITTY:
		print("setup: expected P2_WITH_KITTY")
		setup.queue_free()
		return 1
	if not (setup.get_node("%KittyRow") as Control).visible:
		print("setup: kitty should show for 2p")
		setup.queue_free()
		return 1

	# Commit lobby like Start (without changing scene), then open table.
	gs.set("cash_mode", false)
	gs.set("seat_kinds", [Player.Kind.HUMAN, Player.Kind.AI] as Array[int])
	setup.queue_free()
	await process_frame

	var table_packed: PackedScene = load("res://scenes/table.tscn") as PackedScene
	var table: Control = table_packed.instantiate() as Control
	root.add_child(table)
	await process_frame
	await process_frame
	var session: GameSession = table.get("session") as GameSession
	if session == null:
		print("setup: table session missing after lobby")
		table.queue_free()
		return 1
	if session.variant.player_count != 2:
		print("setup: table players %d" % session.variant.player_count)
		table.queue_free()
		return 1
	print("setup→table OK variant=%s" % VariantConfig.Id.keys()[int(gs.get("variant_id"))])
	table.queue_free()
	await process_frame
	return 0


func _test_table_rules_and_deal_assign() -> int:
	var gs: Node = _game_state()
	if gs == null:
		print("facelift: GameState missing")
		return 1
	gs.set("variant_id", VariantConfig.Id.P3_NO_TEAMS)
	gs.set("cash_mode", false)
	gs.set("seat_kinds", [Player.Kind.HUMAN, Player.Kind.AI, Player.Kind.AI] as Array[int])

	var packed: PackedScene = load("res://scenes/table.tscn") as PackedScene
	var table: Control = packed.instantiate() as Control
	root.add_child(table)
	await process_frame
	await process_frame

	var rules_btn: Button = table.get_node_or_null("%TableRulesButton") as Button
	var overlay: ColorRect = table.get_node_or_null("%TableRulesOverlay") as ColorRect
	if rules_btn == null or overlay == null:
		print("facelift: Table Rules chrome missing")
		table.queue_free()
		return 1
	rules_btn.pressed.emit()
	await process_frame
	if not overlay.visible:
		print("facelift: Table Rules overlay not shown")
		table.queue_free()
		return 1
	var body: RichTextLabel = table.get_node_or_null("%RulesBody") as RichTextLabel
	if body == null or body.text.find("12") < 0 or body.text.find("Full Rules") < 0:
		print("facelift: rules body missing summary or full rules")
		table.queue_free()
		return 1
	overlay.hide_rules()

	# Force deal animation path (fast), then wait for discard.
	var session: GameSession = table.get("session") as GameSession
	table.set("_fast_anims", true)
	session.animate_table = true
	session.start_game()  # new hand with anim pending
	await process_frame
	if session.is_deal_anim_pending():
		table.call("_on_need_deal_anim")
		# Allow tween callbacks to finish under fast anim.
		for _i in 30:
			await process_frame
	if session.phase != GameSession.Phase.DISCARD and session.phase != GameSession.Phase.DEAL:
		# After deal continue should be discard (or still finishing).
		pass
	for _j in 40:
		await process_frame
		if session.phase == GameSession.Phase.DISCARD:
			break
	if session.phase != GameSession.Phase.DISCARD:
		print("facelift: expected DISCARD after deal anim, got %s" % session.phase)
		table.queue_free()
		return 1

	# Assign uniqueness helper
	table.set("assign_mode", true)
	table.set("pile_assignment", [-1, -1, -1])
	if table.call("_assign_ready"):
		print("facelift: assign should not be ready when empty")
		table.queue_free()
		return 1
	table.set("pile_assignment", [0, 1, 2])
	if not table.call("_assign_ready"):
		print("facelift: assign should be ready for unique seats")
		table.queue_free()
		return 1
	table.set("pile_assignment", [0, 0, 2])
	if table.call("_assign_ready"):
		print("facelift: assign should reject duplicate seats")
		table.queue_free()
		return 1

	print("facelift deal/rules/assign OK")
	table.queue_free()
	await process_frame
	return 0
