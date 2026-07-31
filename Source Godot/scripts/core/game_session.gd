class_name GameSession
extends RefCounted

signal phase_changed(phase: int)
signal message(text: String)
signal need_human_discard(player_index: int, count: int)
signal need_human_assign_piles(dealer: int)
signal need_human_partner(picker: int, need_count: int, candidates: Array)
signal need_human_snake_color(dealer: int)
signal need_human_play(player_index: int, legal: Array)
signal need_ai_action
signal trick_updated(trick: Trick)
signal hand_scored(result: Dictionary)
signal cash_settled(result: Dictionary)
signal game_over(winners: Array)
signal refresh_ui
signal hand_complete_pause(result: Dictionary)
signal need_trick_dwell(winner: int)
signal need_deal_anim
signal need_exchange_anim
signal need_ai_assign_anim(assignment: Array)

enum Phase {
	IDLE,
	DEAL,
	DISCARD,
	ASSIGN_PILES,
	PARTNER_SELECT,
	SNAKE_COLOR,
	TRICK_PLAY,
	SCORE_HAND,
	CASH_SETTLE,
	CHECK_END,
	RESULTS,
}

var variant: VariantConfig
var players: Array = []
var dealer: int = 0
var phase: Phase = Phase.IDLE
var deck: Deck = Deck.new()
var discard_piles: Array = []
var pending_discards: Dictionary = {}
var partner_choices: Dictionary = {}
var partner_pick_queue: Array = []
var partner_pick_index: int = 0
var snake_color: Card.ColorSuit = Card.ColorSuit.BLACK
var current_trick: Trick = Trick.new()
var trick_leader: int = 0
var current_player: int = 0
var cash_mode: bool = false
var denomination: int = 1
var pot: int = 0
var tiebreak_mode: bool = false
var tiebreak_players: Array = []  ## player indices tied at game end
var last_hand_result: Dictionary = {}
var hand_history: Array = []  ## {hand, snake, deltas, totals}
var hand_number: int = 0
var waiting_human: bool = false
## When true, finishing a trick emits need_trick_dwell and waits for continue_after_trick_dwell().
var dwell_between_tricks: bool = false
var _trick_dwell_pending: bool = false
## When true, UI plays deal/exchange animations and must call continue_* before logic advances.
var animate_table: bool = false
var _deal_anim_pending: bool = false
var _exchange_anim_pending: bool = false


func setup(p_variant: VariantConfig, p_players: Array, p_cash: bool, p_denom: int) -> void:
	variant = p_variant
	players = p_players
	cash_mode = p_cash
	denomination = p_denom
	pot = 0
	dealer = 0
	tiebreak_mode = false
	tiebreak_players.clear()
	hand_history.clear()
	hand_number = 0
	waiting_human = false
	for p in players:
		p.score = 0
		p.broke = false
		p.clear_hand_state()


func start_game() -> void:
	_start_hand()


func _set_phase(p: Phase) -> void:
	phase = p
	phase_changed.emit(phase)
	refresh_ui.emit()


func _start_hand() -> void:
	hand_number += 1
	pending_discards.clear()
	discard_piles.clear()
	partner_choices.clear()
	partner_pick_queue.clear()
	partner_pick_index = 0
	waiting_human = false
	_deal_anim_pending = false
	_exchange_anim_pending = false
	current_trick = Trick.new()
	for p in players:
		p.clear_hand_state()
		p.team_id = -1

	_set_phase(Phase.DEAL)
	deck.apply_variant(variant)
	var hands: Array = deck.deal(players.size())
	for i in players.size():
		players[i].hand = hands[i]
		players[i].sort_hand()

	message.emit("Hand %d — Dealer: %s" % [hand_number, players[dealer].display_name])
	if animate_table:
		_deal_anim_pending = true
		refresh_ui.emit()
		need_deal_anim.emit()
	else:
		_begin_discard()


func continue_after_deal_anim() -> void:
	if not _deal_anim_pending:
		return
	_deal_anim_pending = false
	_begin_discard()


func is_deal_anim_pending() -> bool:
	return _deal_anim_pending


func _begin_discard() -> void:
	_set_phase(Phase.DISCARD)
	message.emit(variant.exchange_prompt_message())
	_process_discards()


func _process_discards() -> void:
	for p in players:
		if pending_discards.has(p.index):
			continue
		if p.is_controlled():
			waiting_human = true
			need_human_discard.emit(p.index, 3)
			return
		var chosen := BotPlayer.choose_discards(p, variant, 3)
		_apply_discard(p.index, chosen)
	waiting_human = false
	_finish_discards()


func submit_discard(player_index: int, cards: Array) -> void:
	if phase != Phase.DISCARD:
		return
	waiting_human = false
	_apply_discard(player_index, cards)
	_process_discards()


func _apply_discard(player_index: int, cards: Array) -> void:
	var p: Player = players[player_index]
	var chosen: Array[Card] = []
	for c in cards:
		chosen.append(c)
	for c in chosen:
		for i in p.hand.size():
			if p.hand[i].equals(c):
				p.hand.remove_at(i)
				break
	pending_discards[player_index] = chosen


func _finish_discards() -> void:
	discard_piles.clear()
	for p in players:
		discard_piles.append(pending_discards[p.index])
	if animate_table:
		_exchange_anim_pending = true
		refresh_ui.emit()
		need_exchange_anim.emit()
		return
	_resolve_exchange_immediate()


func continue_after_exchange_anim() -> void:
	if not _exchange_anim_pending:
		return
	_exchange_anim_pending = false
	match variant.discard_mode:
		VariantConfig.DiscardMode.SWAP:
			_apply_swap_piles()
			_after_piles()
		VariantConfig.DiscardMode.KITTY:
			_apply_kitty_draws()
			_after_piles()
		VariantConfig.DiscardMode.DEALER_ASSIGN:
			_begin_assign_piles()
		_:
			_after_piles()


func is_exchange_anim_pending() -> bool:
	return _exchange_anim_pending


func _resolve_exchange_immediate() -> void:
	match variant.discard_mode:
		VariantConfig.DiscardMode.SWAP:
			_apply_swap_piles()
			_after_piles()
		VariantConfig.DiscardMode.KITTY:
			_apply_kitty_draws()
			_after_piles()
		VariantConfig.DiscardMode.DEALER_ASSIGN:
			_begin_assign_piles()


func _apply_swap_piles() -> void:
	players[0].hand.append_array(discard_piles[1])
	players[1].hand.append_array(discard_piles[0])
	for p in players:
		p.sort_hand()


func _apply_kitty_draws() -> void:
	for p in players:
		var drawn := deck.draw_from_kitty(3)
		p.hand.append_array(drawn)
		p.sort_hand()


func _begin_assign_piles() -> void:
	_set_phase(Phase.ASSIGN_PILES)
	if players[dealer].is_controlled():
		waiting_human = true
		need_human_assign_piles.emit(dealer)
	else:
		var assignment := BotPlayer.assign_piles(dealer, players, discard_piles)
		if animate_table:
			need_ai_assign_anim.emit(assignment)
		else:
			submit_pile_assignment(assignment)


func submit_pile_assignment(assignment: Array) -> void:
	if phase != Phase.ASSIGN_PILES:
		return
	if assignment.size() != discard_piles.size():
		return
	waiting_human = false
	for i in discard_piles.size():
		var recv: int = assignment[i]
		players[recv].hand.append_array(discard_piles[i])
	for p in players:
		p.sort_hand()
	_after_piles()


func _after_piles() -> void:
	if variant.uses_teams():
		if tiebreak_mode and tiebreak_players.size() >= 2:
			RulesEngine.assign_tiebreak_teams(players, variant, tiebreak_players)
			message.emit("Tiebreak hand — tied players on opposite teams.")
			_begin_snake_color()
		else:
			_begin_partner_select()
	else:
		for p in players:
			p.team_id = p.index
		_begin_snake_color()


func _begin_partner_select() -> void:
	_set_phase(Phase.PARTNER_SELECT)
	partner_pick_queue.clear()
	partner_pick_index = 0
	match variant.team_mode:
		VariantConfig.TeamMode.DEALER_PICKS_ONE:
			partner_pick_queue.append({"picker": dealer, "need": 1})
		VariantConfig.TeamMode.DEALER_PICKS_TWO:
			partner_pick_queue.append({"picker": dealer, "need": 2})
		VariantConfig.TeamMode.DEALER_AND_RIGHT_PICK:
			partner_pick_queue.append({"picker": dealer, "need": 1})
			partner_pick_queue.append({"picker": -1, "need": 1})
	_process_partner_picks()


func _process_partner_picks() -> void:
	if partner_pick_index >= partner_pick_queue.size():
		RulesEngine.assign_teams(players, variant, dealer, partner_choices)
		_begin_snake_color()
		return

	var step: Dictionary = partner_pick_queue[partner_pick_index]
	var picker: int = step["picker"]
	var need: int = step["need"]

	if picker < 0:
		picker = RulesEngine.right_of_dealer(dealer, players.size())
		var assigned: Dictionary = {}
		for pid in partner_choices.get(dealer, []):
			assigned[int(pid)] = true
		assigned[dealer] = true
		var guard := 0
		while assigned.has(picker) and guard < players.size():
			picker = RulesEngine.next_player(picker, players.size())
			guard += 1
		step["picker"] = picker
		partner_pick_queue[partner_pick_index] = step

	var candidates: Array = []
	var taken: Dictionary = {}
	taken[picker] = true
	for prev in partner_choices.keys():
		taken[int(prev)] = true
		for pid in partner_choices[prev]:
			taken[int(pid)] = true
	for p in players:
		if not taken.has(p.index):
			candidates.append(p.index)

	if players[picker].is_controlled():
		waiting_human = true
		need_human_partner.emit(picker, need, candidates)
		return

	var chosen := BotPlayer.choose_partners(picker, need, candidates, players)
	submit_partners(picker, chosen)


func submit_partners(picker: int, partners: Array) -> void:
	waiting_human = false
	partner_choices[picker] = partners
	partner_pick_index += 1
	_process_partner_picks()


func _begin_snake_color() -> void:
	_set_phase(Phase.SNAKE_COLOR)
	message.emit("%s declares the Snake color." % players[dealer].display_name)
	if players[dealer].is_controlled():
		waiting_human = true
		need_human_snake_color.emit(dealer)
	else:
		submit_snake_color(BotPlayer.choose_snake_color(players[dealer]))


func submit_snake_color(color: Card.ColorSuit) -> void:
	waiting_human = false
	snake_color = color
	message.emit("Snake color: %s" % Card.COLOR_NAMES[snake_color])
	_begin_tricks()


func _begin_tricks() -> void:
	_set_phase(Phase.TRICK_PLAY)
	trick_leader = RulesEngine.left_of_dealer(dealer, players.size())
	current_player = trick_leader
	current_trick = Trick.new()
	_prompt_play()


func _prompt_play() -> void:
	var p: Player = players[current_player]
	var legal := RulesEngine.legal_plays(p.hand, current_trick)
	if p.is_controlled():
		waiting_human = true
		need_human_play.emit(current_player, legal)
		return
	waiting_human = false
	refresh_ui.emit()
	need_ai_action.emit()


func perform_ai_action() -> void:
	if phase != Phase.TRICK_PLAY:
		return
	var p: Player = players[current_player]
	if p.is_controlled():
		return
	var legal := RulesEngine.legal_plays(p.hand, current_trick)
	var card := BotPlayer.choose_play(p, legal, current_trick, snake_color, players)
	submit_play(current_player, card)


func submit_play(player_index: int, card: Card) -> void:
	if phase != Phase.TRICK_PLAY or player_index != current_player:
		return
	var p: Player = players[player_index]
	var legal := RulesEngine.legal_plays(p.hand, current_trick)
	var ok := false
	for c in legal:
		if c.equals(card):
			ok = true
			card = c
			break
	if not ok:
		return

	waiting_human = false
	for i in p.hand.size():
		if p.hand[i].equals(card):
			p.hand.remove_at(i)
			break

	current_trick.add_play(player_index, card)
	trick_updated.emit(current_trick)
	refresh_ui.emit()

	if current_trick.plays.size() >= players.size():
		_finish_trick()
	else:
		current_player = RulesEngine.next_player(current_player, players.size())
		_prompt_play()


func _finish_trick() -> void:
	var winner := current_trick.winner_index()
	players[winner].tricks.append(current_trick.cards())
	var wname: String = players[winner].display_name
	if wname == "You":
		message.emit("You win the trick.")
	else:
		message.emit("%s wins the trick." % wname)
	trick_leader = winner
	current_player = winner
	trick_updated.emit(current_trick)
	if dwell_between_tricks:
		_trick_dwell_pending = true
		need_trick_dwell.emit(winner)
		return
	_continue_after_trick()


func continue_after_trick_dwell() -> void:
	if not _trick_dwell_pending:
		return
	_trick_dwell_pending = false
	_continue_after_trick()


func is_trick_dwell_pending() -> bool:
	return _trick_dwell_pending


func _continue_after_trick() -> void:
	current_trick = Trick.new()
	trick_updated.emit(current_trick)
	var remaining := 0
	for p in players:
		remaining += p.hand.size()
	if remaining == 0:
		_score_hand()
	else:
		_prompt_play()


func _score_hand() -> void:
	_set_phase(Phase.SCORE_HAND)
	var result := RulesEngine.score_hand(players, snake_color, variant.uses_teams())
	# Snapshot totals before apply so the reveal can animate from current scores.
	var scores_before: Dictionary = {}
	for p in players:
		scores_before[p.index] = p.score
	result["scores_before"] = scores_before
	result["scores_applied"] = false
	last_hand_result = result
	hand_scored.emit(result)
	refresh_ui.emit()
	waiting_human = true
	hand_complete_pause.emit(result)


func apply_hand_scores() -> void:
	## Apply deferred hand deltas after the score reveal finishes.
	if last_hand_result.is_empty():
		return
	if bool(last_hand_result.get("scores_applied", false)):
		return
	var deltas: Dictionary = last_hand_result.get("player_deltas", {})
	for p in players:
		var d: int = deltas.get(p.index, 0)
		p.score += d
	var totals: Dictionary = {}
	for p in players:
		totals[p.index] = p.score
	hand_history.append({
		"hand": hand_number,
		"snake": snake_color,
		"deltas": deltas.duplicate(),
		"totals": totals,
	})
	last_hand_result["scores_applied"] = true
	refresh_ui.emit()


func continue_after_hand_pause() -> void:
	waiting_human = false
	apply_hand_scores()
	var deltas: Dictionary = last_hand_result.get("player_deltas", {})
	if cash_mode:
		_cash_settle(deltas)
	else:
		_check_end()


func _wallet():
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	return tree.root.get_node_or_null("/root/Wallet")


func _cash_settle(deltas: Dictionary) -> void:
	_set_phase(Phase.CASH_SETTLE)
	var settle := CashSettlement.settle_hand(players, deltas, denomination, pot)
	pot = settle["pot"]
	var wallet = _wallet()
	for change in settle["wallet_changes"]:
		var idx: int = change["player"]
		var amount: int = change["amount"]
		if players[idx].kind != Player.Kind.HUMAN or wallet == null:
			continue
		if amount < 0:
			var paid: int = wallet.try_pay(-amount)
			if paid < -amount:
				players[idx].broke = true
		elif amount > 0:
			# Broke players collect nothing further until end-game pot handling.
			if players[idx].broke:
				continue
			wallet.add(amount)
	cash_settled.emit(settle)
	message.emit(settle["summary"])
	_check_end()


func _check_end() -> void:
	_set_phase(Phase.CHECK_END)
	if tiebreak_mode:
		_finish_game()
		return
	if Scoring.game_should_end(players):
		var winners := Scoring.lowest_score_indices(players)
		if winners.size() > 1:
			tiebreak_mode = true
			tiebreak_players = winners.duplicate()
			message.emit("Tie! Playing one more hand.")
			dealer = RulesEngine.left_of_dealer(dealer, players.size())
			_start_hand()
			return
		_finish_game()
	else:
		dealer = RulesEngine.left_of_dealer(dealer, players.size())
		_start_hand()


func _finish_game() -> void:
	_set_phase(Phase.RESULTS)
	var winners := Scoring.lowest_score_indices(players)
	var wallet = _wallet()
	if cash_mode and pot > 0:
		if winners.size() == 1 and players[winners[0]].kind == Player.Kind.HUMAN:
			if wallet:
				wallet.add(pot)
			message.emit("You collect the pot: %d coins!" % pot)
		elif winners.size() == 1:
			message.emit("%s collects the pot (%d)." % [players[winners[0]].display_name, pot])
		else:
			var human_winners: Array[int] = []
			for w in winners:
				if players[w].kind == Player.Kind.HUMAN:
					human_winners.append(w)
			if wallet and human_winners.size() == 1:
				wallet.add(pot)
			elif wallet and human_winners.size() > 1:
				var share := pot / human_winners.size()
				wallet.add(share)
		pot = 0

	if not cash_mode:
		if winners.size() == 1 and players[winners[0]].kind == Player.Kind.HUMAN:
			var reward := 25 * players.size()
			if wallet:
				wallet.add(reward)
			message.emit("Victory bonus: +%d coins" % reward)

	game_over.emit(winners)
	refresh_ui.emit()


func to_dict() -> Dictionary:
	var player_dicts: Array = []
	for p in players:
		player_dicts.append(p.to_dict())
	var pile_dicts: Array = []
	for pile in discard_piles:
		pile_dicts.append(Card.cards_to_dicts(pile))
	var pending: Dictionary = {}
	for k in pending_discards.keys():
		pending[str(k)] = Card.cards_to_dicts(pending_discards[k])
	return {
		"variant_id": int(variant.id) if variant else 0,
		"players": player_dicts,
		"dealer": dealer,
		"phase": int(phase),
		"discard_piles": pile_dicts,
		"pending_discards": pending,
		"partner_choices": partner_choices.duplicate(true),
		"partner_pick_queue": partner_pick_queue.duplicate(),
		"partner_pick_index": partner_pick_index,
		"snake_color": int(snake_color),
		"current_trick": current_trick.to_dict() if current_trick else {},
		"trick_leader": trick_leader,
		"current_player": current_player,
		"cash_mode": cash_mode,
		"denomination": denomination,
		"pot": pot,
		"tiebreak_mode": tiebreak_mode,
		"tiebreak_players": tiebreak_players.duplicate(),
		"last_hand_result": last_hand_result.duplicate(true),
		"hand_history": hand_history.duplicate(true),
		"hand_number": hand_number,
		"waiting_human": waiting_human,
		"kitty": Card.cards_to_dicts(deck.kitty),
	}


func from_dict(data: Dictionary) -> void:
	variant = VariantConfig.from_id(int(data.get("variant_id", 0)) as VariantConfig.Id)
	players.clear()
	for pd in data.get("players", []):
		if pd is Dictionary:
			players.append(Player.from_dict(pd))
	dealer = int(data.get("dealer", 0))
	phase = int(data.get("phase", Phase.IDLE)) as Phase
	discard_piles.clear()
	for pile in data.get("discard_piles", []):
		if pile is Array:
			discard_piles.append(Card.cards_from_dicts(pile))
	pending_discards.clear()
	var pending: Dictionary = data.get("pending_discards", {})
	for k in pending.keys():
		pending_discards[int(k)] = Card.cards_from_dicts(pending[k])
	partner_choices = data.get("partner_choices", {}).duplicate(true)
	partner_pick_queue = data.get("partner_pick_queue", []).duplicate()
	partner_pick_index = int(data.get("partner_pick_index", 0))
	snake_color = int(data.get("snake_color", 0)) as Card.ColorSuit
	current_trick = Trick.from_dict(data.get("current_trick", {}))
	trick_leader = int(data.get("trick_leader", 0))
	current_player = int(data.get("current_player", 0))
	cash_mode = bool(data.get("cash_mode", false))
	denomination = int(data.get("denomination", 1))
	pot = int(data.get("pot", 0))
	tiebreak_mode = bool(data.get("tiebreak_mode", false))
	tiebreak_players = data.get("tiebreak_players", []).duplicate()
	last_hand_result = _normalize_score_dict(data.get("last_hand_result", {}))
	hand_history = data.get("hand_history", []).duplicate(true)
	hand_number = int(data.get("hand_number", 0))
	waiting_human = bool(data.get("waiting_human", false))
	deck.apply_variant(variant)
	deck.cards.clear()
	deck.kitty = Card.cards_from_dicts(data.get("kitty", []))
	_trick_dwell_pending = false
	_deal_anim_pending = false
	_exchange_anim_pending = false


func _normalize_score_dict(raw: Dictionary) -> Dictionary:
	if raw.is_empty():
		return {}
	var out: Dictionary = raw.duplicate(true)
	if out.has("player_deltas"):
		out["player_deltas"] = _int_keyed(out["player_deltas"])
	if out.has("team_scores"):
		out["team_scores"] = _int_keyed(out["team_scores"])
	if out.has("details"):
		out["details"] = _int_keyed(out["details"])
	return out


func _int_keyed(d: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(d) != TYPE_DICTIONARY:
		return out
	for k in (d as Dictionary).keys():
		out[int(k)] = (d as Dictionary)[k]
	return out


func resume_prompts() -> void:
	## Re-emit UI prompts after loading a mid-hand save.
	refresh_ui.emit()
	if not waiting_human:
		if phase == Phase.TRICK_PLAY and not players[current_player].is_controlled():
			need_ai_action.emit()
		return
	match phase:
		Phase.DISCARD:
			need_human_discard.emit(current_player if current_player >= 0 else 0, 3)
			# Find first controlled without pending discard
			for p in players:
				if p.is_controlled() and not pending_discards.has(p.index):
					need_human_discard.emit(p.index, 3)
					break
		Phase.ASSIGN_PILES:
			need_human_assign_piles.emit(dealer)
		Phase.PARTNER_SELECT:
			if partner_pick_index < partner_pick_queue.size():
				var picker: int = partner_pick_queue[partner_pick_index]
				var need_count := 1
				# Approximate — UI uses stored partner_need from signal; emit with candidates
				var cands: Array = []
				for p in players:
					if p.index != picker:
						cands.append(p.index)
				need_human_partner.emit(picker, need_count, cands)
		Phase.SNAKE_COLOR:
			need_human_snake_color.emit(dealer)
		Phase.TRICK_PLAY:
			var p: Player = players[current_player]
			var legal := RulesEngine.legal_plays(p.hand, current_trick)
			need_human_play.emit(current_player, legal)
		Phase.SCORE_HAND:
			hand_complete_pause.emit(last_hand_result)
		Phase.RESULTS:
			game_over.emit(Scoring.lowest_score_indices(players))
		_:
			pass
