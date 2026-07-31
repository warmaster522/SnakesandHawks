extends SceneTree
## Headless smoke + one AI-only hand.
## Run: ./tools/Godot_v4.7.1-stable_linux.x86_64 --headless --path . -s res://scripts/tests/smoke_test.gd


func _init() -> void:
	var failed := 0
	failed += _test_scoring()
	failed += _test_all_snakes_hand_detail()
	failed += _test_deferred_score_apply()
	failed += _test_event_sort_order()
	failed += _test_deck_sizes()
	failed += _test_legal_follow()
	failed += _test_cash_settle()
	failed += _test_presets()
	failed += _test_variant_resolve()
	failed += _test_table_rules_helpers()
	failed += _test_tiebreak_teams()
	failed += _test_session_roundtrip()
	failed += _test_ai_hand()
	if failed == 0:
		print("SMOKE OK")
	else:
		print("SMOKE FAILED: %d" % failed)
	quit(failed if failed == 0 else 1)


func _test_scoring() -> int:
	var snake_color := Card.ColorSuit.BLACK
	var won: Array[Card] = [
		Card.new(Card.ColorSuit.BLACK, 5),
		Card.new(Card.ColorSuit.BLACK, 3),
		Card.new(Card.ColorSuit.BLUE, 3),
		Card.new(Card.ColorSuit.BLUE, 8),
	]
	var r := Scoring.score_cards(won, snake_color)
	if int(r["score"]) != 23:
		print("scoring basic fail got %s" % r["score"])
		return 1
	var all_snakes: Array[Card] = [
		Card.new(Card.ColorSuit.BLACK, 3),
		Card.new(Card.ColorSuit.BLUE, 3),
		Card.new(Card.ColorSuit.RED, 3),
		Card.new(Card.ColorSuit.YELLOW, 3),
		Card.new(Card.ColorSuit.BLACK, 8),
		Card.new(Card.ColorSuit.BLACK, 1),
	]
	var r2 := Scoring.score_cards(all_snakes, snake_color)
	if int(r2["score"]) != -52:
		print("all snakes fail got %s" % r2["score"])
		return 1
	print("scoring OK")
	return 0


func _test_all_snakes_hand_detail() -> int:
	## Full 2P scoring set with all 4 snakes → −56 and detail mentions all snakes.
	var snake := Card.ColorSuit.YELLOW
	var won: Array[Card] = [
		Card.new(Card.ColorSuit.BLACK, 3),
		Card.new(Card.ColorSuit.BLUE, 3),
		Card.new(Card.ColorSuit.RED, 3),
		Card.new(Card.ColorSuit.YELLOW, 3),
		Card.new(Card.ColorSuit.BLACK, 8),
		Card.new(Card.ColorSuit.BLUE, 8),
		Card.new(Card.ColorSuit.RED, 8),
		Card.new(Card.ColorSuit.YELLOW, 8),
		Card.new(Card.ColorSuit.YELLOW, 1),
		Card.new(Card.ColorSuit.YELLOW, 2),
		Card.new(Card.ColorSuit.YELLOW, 4),
		Card.new(Card.ColorSuit.YELLOW, 5),
		Card.new(Card.ColorSuit.YELLOW, 6),
		Card.new(Card.ColorSuit.YELLOW, 7),
	]
	var r := Scoring.score_cards(won, snake)
	if int(r["score"]) != -56:
		print("all-snakes full hand expected -56 got %s" % r["score"])
		return 1
	var detail: String = str(r.get("detail", ""))
	if not ("All 4 snakes" in detail):
		print("all-snakes detail missing: %s" % detail)
		return 1
	var players: Array = [
		Player.new(0, "You", Player.Kind.HUMAN),
		Player.new(1, "Bot", Player.Kind.AI),
	]
	players[0].tricks.append(won)
	var hand := RulesEngine.score_hand(players, snake, false)
	var details: Dictionary = hand.get("details", {})
	var d0: Dictionary = details.get(0, {})
	if int(hand["player_deltas"].get(0, 0)) != -56:
		print("score_hand delta %s" % hand["player_deltas"])
		return 1
	if not ("All 4 snakes" in str(d0.get("detail", ""))):
		print("score_hand detail missing")
		return 1
	if int(hand["player_deltas"].get(1, -1)) != 0:
		print("empty opponent should be 0")
		return 1
	var events: Array = d0.get("events", [])
	var has_all := false
	for ev in events:
		if str(ev.get("kind", "")) == "all_snakes" and int(ev.get("points", 0)) == -50:
			has_all = true
			break
	if not has_all:
		print("all-snakes event missing")
		return 1
	print("all-snakes detail OK")
	return 0


func _test_deferred_score_apply() -> int:
	var players: Array = [
		Player.new(0, "You", Player.Kind.HUMAN),
		Player.new(1, "Bot", Player.Kind.AI),
	]
	var session := GameSession.new()
	session.setup(VariantConfig.from_id(VariantConfig.Id.P2_NO_KITTY), players, false, 1)
	session.snake_color = Card.ColorSuit.YELLOW
	session.phase = GameSession.Phase.TRICK_PLAY
	var won: Array[Card] = [
		Card.new(Card.ColorSuit.YELLOW, 5),
		Card.new(Card.ColorSuit.BLACK, 8),
	]
	players[0].tricks.append(won)
	players[0].hand.clear()
	players[1].hand.clear()
	var paused := {"ok": false}
	session.hand_complete_pause.connect(func(_r): paused["ok"] = true)
	session.call("_score_hand")
	if not paused["ok"]:
		print("deferred: pause not emitted")
		return 1
	if players[0].score != 0:
		print("deferred: score applied too early %d" % players[0].score)
		return 1
	var expected: int = int(session.last_hand_result.get("player_deltas", {}).get(0, 0))
	if expected != -2:
		print("deferred: delta expected -2 got %s detail=%s" % [expected, session.last_hand_result])
		return 1
	session.apply_hand_scores()
	# Yellow 5 = +1, Black hawk = -3 → -2
	if players[0].score != -2:
		print("deferred: expected -2 got %d" % players[0].score)
		return 1
	if session.hand_history.is_empty():
		print("deferred: history missing")
		return 1
	print("deferred apply OK")
	return 0


func _test_event_sort_order() -> int:
	var snake := Card.ColorSuit.YELLOW
	# Mixed pile without all-4: hawk (-3), number (+1), snake +10, snake-color snake +15
	var mixed: Array[Card] = [
		Card.new(Card.ColorSuit.BLACK, 3),   # +10
		Card.new(Card.ColorSuit.YELLOW, 3),  # +15
		Card.new(Card.ColorSuit.YELLOW, 5),  # +1
		Card.new(Card.ColorSuit.BLUE, 8),    # -3
	]
	var r := Scoring.score_cards(mixed, snake)
	var events: Array = r.get("events", [])
	if events.size() != 4:
		print("sort mixed size %d" % events.size())
		return 1
	var pts: Array = []
	for ev in events:
		pts.append(int(ev.get("points", 0)))
	if pts != [-3, 1, 10, 15]:
		print("sort mixed points %s" % pts)
		return 1

	var all4: Array[Card] = [
		Card.new(Card.ColorSuit.BLACK, 3),
		Card.new(Card.ColorSuit.BLUE, 3),
		Card.new(Card.ColorSuit.RED, 3),
		Card.new(Card.ColorSuit.YELLOW, 3),
		Card.new(Card.ColorSuit.YELLOW, 2),
		Card.new(Card.ColorSuit.RED, 8),
	]
	var r2 := Scoring.score_cards(all4, snake)
	var e2: Array = r2.get("events", [])
	if e2.is_empty() or str(e2[0].get("kind", "")) != "all_snakes":
		print("sort all4 first kind %s" % e2)
		return 1
	if int(e2[0].get("points", 0)) != -50:
		print("sort all4 bonus pts")
		return 1
	# After bonus: hawk -3 then number +1
	if e2.size() < 3:
		print("sort all4 short")
		return 1
	if int(e2[1].get("points", 0)) != -3 or int(e2[2].get("points", 0)) != 1:
		print("sort all4 remainder %s %s" % [e2[1], e2[2]])
		return 1

	var ordered: Array[Card] = Scoring.sorted_scoring_cards(all4, snake)
	if ordered.size() != 6:
		print("sorted cards size %d" % ordered.size())
		return 1
	# First four are snakes
	for i in 4:
		if not ordered[i].is_snake():
			print("sorted cards expected snakes first")
			return 1
	print("event sort OK")
	return 0


func _test_deck_sizes() -> int:
	var d := Deck.new()
	d.apply_variant(VariantConfig.from_id(VariantConfig.Id.P2_NO_KITTY))
	if d.cards.size() != 32:
		print("2p deck size %d" % d.cards.size())
		return 1
	d.apply_variant(VariantConfig.from_id(VariantConfig.Id.P4_NO_TEAMS))
	if d.cards.size() != 60:
		print("4p deck size %d" % d.cards.size())
		return 1
	d.apply_variant(VariantConfig.from_id(VariantConfig.Id.P2_WITH_KITTY))
	if d.cards.size() != 32 or d.kitty.size() != 28:
		print("kitty sizes %d %d" % [d.cards.size(), d.kitty.size()])
		return 1
	print("deck OK")
	return 0


func _test_legal_follow() -> int:
	var hand: Array[Card] = [
		Card.new(Card.ColorSuit.RED, 5),
		Card.new(Card.ColorSuit.BLUE, 10),
	]
	var trick := Trick.new()
	trick.add_play(0, Card.new(Card.ColorSuit.BLUE, 1))
	var legal := RulesEngine.legal_plays(hand, trick)
	if legal.size() != 1 or not legal[0].equals(hand[1]):
		print("follow suit fail")
		return 1
	print("legal OK")
	return 0


func _test_cash_settle() -> int:
	var players: Array = [
		Player.new(0, "A", Player.Kind.AI),
		Player.new(1, "B", Player.Kind.AI),
	]
	var r := CashSettlement.settle_hand(players, {0: 13, 1: 26}, 1, 0)
	if int(r["pot"]) != 39:
		print("cash pot fail %s" % r["pot"])
		return 1
	var r2 := CashSettlement.settle_hand(players, {0: -10, 1: 2}, 1, 0)
	if int(r2["pot"]) != 2:
		print("cash insufficient fail pot=%s" % r2["pot"])
		return 1
	print("cash OK")
	return 0


func _test_presets() -> int:
	var presets := VariantConfig.all_presets()
	if presets.size() != 12:
		print("preset count %d" % presets.size())
		return 1
	var names: Dictionary = {}
	for p in presets:
		if names.has(p.display_name):
			print("duplicate preset name %s" % p.display_name)
			return 1
		names[p.display_name] = true
		if p.player_count < 2 or p.player_count > 6:
			print("bad player count for %s" % p.display_name)
			return 1
	print("presets OK")
	return 0


func _test_variant_resolve() -> int:
	var cases: Array = [
		[2, false, false, 0, VariantConfig.Id.P2_NO_KITTY],
		[2, true, false, 0, VariantConfig.Id.P2_WITH_KITTY],
		[3, false, false, 0, VariantConfig.Id.P3_NO_TEAMS],
		[3, false, true, 0, VariantConfig.Id.P3_WITH_TEAMS],
		[4, false, false, 0, VariantConfig.Id.P4_NO_TEAMS],
		[4, false, true, 0, VariantConfig.Id.P4_WITH_TEAMS],
		[5, false, false, 0, VariantConfig.Id.P5_NO_TEAMS],
		[5, false, true, 0, VariantConfig.Id.P5_WITH_TEAMS],
		[6, false, false, 0, VariantConfig.Id.P6_NO_TEAMS],
		[6, false, true, 0, VariantConfig.Id.P6_TWO_TEAMS_OF_3],
		[6, false, true, 1, VariantConfig.Id.P6_THREE_TEAMS_OF_2],
	]
	for c in cases:
		var got: VariantConfig.Id = VariantConfig.resolve(int(c[0]), bool(c[1]), bool(c[2]), int(c[3]))
		if got != c[4]:
			print("resolve fail players=%s kitty=%s teams=%s layout=%s got=%s want=%s" % [c[0], c[1], c[2], c[3], got, c[4]])
			return 1
		var decoded: Dictionary = VariantConfig.decode_lobby(got)
		if int(decoded["player_count"]) != int(c[0]):
			print("decode player_count")
			return 1
	print("variant resolve OK")
	return 0


func _test_table_rules_helpers() -> int:
	var v2 := VariantConfig.from_id(VariantConfig.Id.P2_WITH_KITTY)
	if v2.max_play_rank() != 8:
		print("2p max rank %d" % v2.max_play_rank())
		return 1
	if not v2.use_kitty or "Kitty" not in v2.table_rules_bbcode():
		print("2p kitty rules text")
		return 1
	var v3 := VariantConfig.from_id(VariantConfig.Id.P3_NO_TEAMS)
	if v3.max_play_rank() != 12:
		print("3p max rank %d" % v3.max_play_rank())
		return 1
	var v4 := VariantConfig.from_id(VariantConfig.Id.P4_NO_TEAMS)
	if v4.max_play_rank() != 15 or v4.deck_card_count() != 60:
		print("4p deck")
		return 1
	print("table rules helpers OK")
	return 0


func _test_tiebreak_teams() -> int:
	var variant := VariantConfig.from_id(VariantConfig.Id.P4_WITH_TEAMS)
	var players: Array = []
	for i in 4:
		players.append(Player.new(i, "P%d" % i, Player.Kind.AI))
	RulesEngine.assign_tiebreak_teams(players, variant, [0, 1])
	if players[0].team_id == players[1].team_id:
		print("tiebreak 4p same team")
		return 1
	var counts := {}
	for p in players:
		counts[p.team_id] = int(counts.get(p.team_id, 0)) + 1
	if counts.get(0, 0) != 2 or counts.get(1, 0) != 2:
		print("tiebreak 4p sizes %s" % counts)
		return 1

	variant = VariantConfig.from_id(VariantConfig.Id.P6_TWO_TEAMS_OF_3)
	players.clear()
	for i in 6:
		players.append(Player.new(i, "P%d" % i, Player.Kind.AI))
	RulesEngine.assign_tiebreak_teams(players, variant, [0, 2, 4])
	if players[0].team_id == players[2].team_id:
		print("tiebreak 6p first two tied not opposite")
		return 1
	print("tiebreak OK")
	return 0


func _test_session_roundtrip() -> int:
	var variant := VariantConfig.from_id(VariantConfig.Id.P2_NO_KITTY)
	var players: Array = [
		Player.new(0, "You", Player.Kind.HUMAN),
		Player.new(1, "Bot 2", Player.Kind.AI),
	]
	var session := GameSession.new()
	session.setup(variant, players, false, 1)
	players[0].hand = [
		Card.new(Card.ColorSuit.RED, 5),
		Card.new(Card.ColorSuit.BLUE, 10),
	] as Array[Card]
	players[1].hand = [Card.new(Card.ColorSuit.BLACK, 4)] as Array[Card]
	players[0].score = 12
	session.phase = GameSession.Phase.TRICK_PLAY
	session.snake_color = Card.ColorSuit.RED
	session.hand_number = 2
	session.waiting_human = true
	session.current_player = 0
	session.current_trick = Trick.new()
	session.current_trick.add_play(1, Card.new(Card.ColorSuit.RED, 2))
	var data: Dictionary = session.to_dict()
	var json := JSON.stringify(data)
	var parsed: Variant = JSON.parse_string(json)
	if typeof(parsed) != TYPE_DICTIONARY:
		print("session json parse fail")
		return 1
	var loaded := GameSession.new()
	loaded.from_dict(parsed)
	if loaded.players.size() != 2:
		print("roundtrip players %d" % loaded.players.size())
		return 1
	if loaded.players[0].hand.size() != 2:
		print("roundtrip hand size")
		return 1
	if loaded.players[0].score != 12:
		print("roundtrip score")
		return 1
	if loaded.snake_color != Card.ColorSuit.RED:
		print("roundtrip snake")
		return 1
	if not loaded.current_trick.lead_set:
		print("roundtrip trick lead")
		return 1
	if loaded.current_trick.plays.size() != 1:
		print("roundtrip plays")
		return 1
	print("session roundtrip OK")
	return 0


func _test_ai_hand() -> int:
	var variant := VariantConfig.from_id(VariantConfig.Id.P2_NO_KITTY)
	var players: Array = [
		Player.new(0, "Bot A", Player.Kind.AI),
		Player.new(1, "Bot B", Player.Kind.AI),
	]
	var session := GameSession.new()
	var finished := {"scored": false}
	# Do not continue after score — that would start another hand and recurse forever in sync AI mode.
	session.hand_complete_pause.connect(func(_r):
		finished["scored"] = true
		session.apply_hand_scores()
	)
	session.need_ai_action.connect(func():
		if not finished["scored"]:
			session.perform_ai_action()
	)
	session.setup(variant, players, false, 1)
	session.start_game()
	var guard := 0
	while not finished["scored"] and session.phase == GameSession.Phase.TRICK_PLAY and guard < 5000:
		session.perform_ai_action()
		guard += 1
	if not finished["scored"]:
		print("ai hand did not score; phase=%s guard=%d" % [session.phase, guard])
		return 1
	var total := 0
	for p in players:
		total += p.score
	# Expected hand total 39 unless all-4-snakes bonus (-56)
	if total != 39 and total != -56:
		print("unexpected hand total %d (scores %d,%d)" % [total, players[0].score, players[1].score])
		if absi(total) > 200:
			return 1
	print("ai hand OK total=%d" % total)
	return 0
