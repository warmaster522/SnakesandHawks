class_name RulesEngine
extends RefCounted


static func legal_plays(hand: Array[Card], trick: Trick) -> Array[Card]:
	if hand.is_empty():
		return []
	if not trick.lead_set:
		return hand.duplicate()
	var following: Array[Card] = []
	for c in hand:
		if c.color == trick.lead_color:
			following.append(c)
	if following.is_empty():
		return hand.duplicate()
	return following


static func can_discard(card: Card, variant: VariantConfig) -> bool:
	if variant.forbid_special_discard and card.is_special():
		return false
	return true


static func legal_discards(hand: Array[Card], variant: VariantConfig) -> Array[Card]:
	var out: Array[Card] = []
	for c in hand:
		if can_discard(c, variant):
			out.append(c)
	# If the kitty rule leaves fewer than 3 legal cards, allow any card so the hand can proceed.
	if out.size() < 3:
		return hand.duplicate()
	return out


static func next_player(current: int, player_count: int) -> int:
	return (current + 1) % player_count


static func left_of_dealer(dealer: int, player_count: int) -> int:
	return (dealer + 1) % player_count


static func right_of_dealer(dealer: int, player_count: int) -> int:
	return (dealer - 1 + player_count) % player_count


## Build teams from partner selections.
## partner_map: Dictionary player_index -> Array[int] of chosen partner indices (not including self).
static func assign_teams(players: Array, variant: VariantConfig, dealer: int, partner_choices: Dictionary) -> void:
	for p in players:
		p.team_id = -1

	if not variant.uses_teams():
		for p in players:
			p.team_id = p.index
		return

	var next_team := 0
	var assigned: Dictionary = {}  ## index -> true

	match variant.team_mode:
		VariantConfig.TeamMode.DEALER_PICKS_ONE:
			var partner: int = partner_choices.get(dealer, [-1])[0]
			_set_team(players, [dealer, partner], next_team)
			assigned[dealer] = true
			assigned[partner] = true
			next_team += 1
			var remaining: Array[int] = []
			for p in players:
				if not assigned.has(p.index):
					remaining.append(p.index)
			if remaining.size() == 1:
				_set_team(players, remaining, next_team)
			elif remaining.size() >= 2:
				_set_team(players, remaining, next_team)

		VariantConfig.TeamMode.DEALER_PICKS_TWO:
			var partners: Array = partner_choices.get(dealer, [])
			var team0: Array[int] = [dealer]
			for pid in partners:
				team0.append(int(pid))
			_set_team(players, team0, 0)
			var rem: Array[int] = []
			for p in players:
				if p.index != dealer and p.index not in partners:
					rem.append(p.index)
			_set_team(players, rem, 1)

		VariantConfig.TeamMode.DEALER_AND_RIGHT_PICK:
			# First picker: dealer
			var d_partners: Array = partner_choices.get(dealer, [])
			var team_a: Array[int] = [dealer]
			for pid in d_partners:
				team_a.append(int(pid))
			_set_team(players, team_a, 0)
			for i in team_a:
				assigned[i] = true

			# Second picker: right of dealer, or next free player clockwise from right if already taken
			var picker := RulesEngine.right_of_dealer(dealer, players.size())
			var guard := 0
			while assigned.has(picker) and guard < players.size():
				picker = RulesEngine.next_player(picker, players.size())
				guard += 1

			var p_partners: Array = partner_choices.get(picker, [])
			var team_b: Array[int] = [picker]
			for pid in p_partners:
				team_b.append(int(pid))
			_set_team(players, team_b, 1)
			for i in team_b:
				assigned[i] = true

			var rem2: Array[int] = []
			for p in players:
				if not assigned.has(p.index):
					rem2.append(p.index)
			if not rem2.is_empty():
				_set_team(players, rem2, 2)


static func _set_team(players: Array, indices: Array, team_id: int) -> void:
	for idx in indices:
		for p in players:
			if p.index == int(idx):
				p.team_id = team_id
				break


## Official tie rule: tied players sit on opposite teams for the deciding hand.
static func assign_tiebreak_teams(players: Array, variant: VariantConfig, tied: Array) -> void:
	for p in players:
		p.team_id = -1
	if not variant.uses_teams() or tied.is_empty():
		for p in players:
			p.team_id = p.index
		return

	var n := players.size()
	var sizes: Array[int] = []
	match variant.team_mode:
		VariantConfig.TeamMode.DEALER_PICKS_ONE:
			if n == 3:
				sizes.assign([2, 1])
			else:
				sizes.assign([2, 2])
		VariantConfig.TeamMode.DEALER_PICKS_TWO:
			sizes.assign([3, 3])
		VariantConfig.TeamMode.DEALER_AND_RIGHT_PICK:
			if n == 5:
				sizes.assign([2, 2, 1])
			else:
				sizes.assign([2, 2, 2])
		_:
			for p in players:
				p.team_id = p.index
			return

	var team_members: Array = []
	for _s in sizes:
		team_members.append([] as Array[int])

	var assigned: Dictionary = {}
	var next_team := 0
	for tid in tied:
		var pid := int(tid)
		if assigned.has(pid):
			continue
		var placed := false
		for attempt in sizes.size():
			var t := (next_team + attempt) % sizes.size()
			if team_members[t].size() < sizes[t]:
				team_members[t].append(pid)
				assigned[pid] = true
				next_team = (t + 1) % sizes.size()
				placed = true
				break
		if not placed:
			for t in sizes.size():
				if team_members[t].size() < sizes[t]:
					team_members[t].append(pid)
					assigned[pid] = true
					break

	for p in players:
		if assigned.has(p.index):
			continue
		for t in sizes.size():
			if team_members[t].size() < sizes[t]:
				team_members[t].append(p.index)
				assigned[p.index] = true
				break

	for t in team_members.size():
		_set_team(players, team_members[t], t)


static func teammates(players: Array, player_index: int) -> Array[int]:
	var team := -1
	for p in players:
		if p.index == player_index:
			team = p.team_id
			break
	var out: Array[int] = []
	if team < 0:
		return out
	for p in players:
		if p.team_id == team:
			out.append(p.index)
	return out


## Aggregate won cards per team (or per player if no teams), return scores to apply per player.
static func score_hand(players: Array, snake_color: Card.ColorSuit, uses_teams: bool) -> Dictionary:
	## Returns { player_deltas: Dictionary index->int, team_scores: Dictionary team_id->int, details: Dictionary }
	var player_deltas: Dictionary = {}
	var team_scores: Dictionary = {}
	var details: Dictionary = {}

	if not uses_teams:
		for p in players:
			var won: Array[Card] = p.cards_won()
			var result: Dictionary = Scoring.score_cards(won, snake_color)
			player_deltas[p.index] = result["score"]
			details[p.index] = result
		return {"player_deltas": player_deltas, "team_scores": team_scores, "details": details}

	# Group tricks by team
	var team_cards: Dictionary = {}  ## team_id -> Array[Card]
	for p in players:
		if not team_cards.has(p.team_id):
			team_cards[p.team_id] = [] as Array[Card]
		for c in p.cards_won():
			team_cards[p.team_id].append(c)

	for team_id in team_cards.keys():
		var result := Scoring.score_cards(team_cards[team_id], snake_color)
		team_scores[team_id] = result["score"]
		details[team_id] = result

	for p in players:
		player_deltas[p.index] = team_scores.get(p.team_id, 0)

	return {"player_deltas": player_deltas, "team_scores": team_scores, "details": details}
