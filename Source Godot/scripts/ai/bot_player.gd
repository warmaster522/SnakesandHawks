class_name BotPlayer
extends RefCounted


static func choose_discards(player: Player, variant: VariantConfig, count: int) -> Array[Card]:
	var legal := RulesEngine.legal_discards(player.hand, variant)
	var scored: Array = []
	for c in legal:
		var s := 0
		if c.is_hawk():
			s -= 20
		elif c.is_snake():
			s += 15
		elif c.rank >= 12:
			s += 8
		elif c.rank <= 2:
			s -= 5
		else:
			s += 3
		scored.append({"card": c, "score": s})
	scored.sort_custom(func(a, b): return a["score"] > b["score"])
	var out: Array[Card] = []
	for i in mini(count, scored.size()):
		out.append(scored[i]["card"])
	while out.size() < count and out.size() < player.hand.size():
		for c in player.hand:
			var already := false
			for o in out:
				if o.equals(c):
					already = true
					break
			if not already and RulesEngine.can_discard(c, variant):
				out.append(c)
				break
	return out


static func assign_piles(_dealer: int, players: Array, piles: Array) -> Array:
	var receivers: Array = []
	for p in players:
		receivers.append(p.index)
	receivers.shuffle()
	var assignment: Array = []
	for i in piles.size():
		assignment.append(receivers[i])
	return assignment


static func choose_partners(_picker: int, need: int, candidates: Array, _players: Array) -> Array:
	var picks: Array = []
	var pool := candidates.duplicate()
	pool.shuffle()
	for i in mini(need, pool.size()):
		picks.append(pool[i])
	return picks


static func choose_snake_color(player: Player) -> Card.ColorSuit:
	var counts := {
		Card.ColorSuit.BLACK: 0,
		Card.ColorSuit.BLUE: 0,
		Card.ColorSuit.RED: 0,
		Card.ColorSuit.YELLOW: 0,
	}
	for c in player.hand:
		if c.is_hawk():
			continue
		counts[c.color] = counts[c.color] + (5 if c.is_snake() else 1)
	var best: Card.ColorSuit = Card.ColorSuit.BLACK
	var best_n := 999
	for col in counts.keys():
		if counts[col] < best_n:
			best_n = counts[col]
			best = col
	return best


static func choose_play(player: Player, legal: Array[Card], trick: Trick, snake_color: Card.ColorSuit, players: Array) -> Card:
	if legal.is_empty():
		return player.hand[0]
	if not trick.lead_set:
		var best: Card = legal[0]
		var best_s := 999
		for c in legal:
			var s := c.rank
			if c.color == snake_color:
				s += 20
			if c.is_snake():
				s += 30
			if c.is_hawk():
				s -= 10
			if s < best_s:
				best_s = s
				best = c
		return best

	var current_winning := _winning_value(trick)
	var teammates := RulesEngine.teammates(players, player.index)
	var winner_so_far := trick.winner_index() if trick.plays.size() > 0 else -1
	var partner_winning := winner_so_far in teammates and winner_so_far != player.index

	var following := true
	for c in legal:
		if c.color != trick.lead_color:
			following = false
			break

	if following:
		var winners: Array[Card] = []
		var losers: Array[Card] = []
		for c in legal:
			if c.play_value() > current_winning:
				winners.append(c)
			else:
				losers.append(c)
		if partner_winning and not losers.is_empty():
			return _lowest(losers)
		if not winners.is_empty():
			winners.sort_custom(func(a: Card, b: Card): return a.play_value() < b.play_value())
			for c in winners:
				if c.is_hawk():
					return c
			return winners[0]
		return _highest_dump(losers, snake_color)

	return _highest_dump(legal, snake_color)


static func _winning_value(trick: Trick) -> int:
	var best := -1
	for play in trick.plays:
		var c: Card = play["card"]
		if c.color == trick.lead_color:
			best = maxi(best, c.play_value())
	return best


static func _lowest(cards: Array[Card]) -> Card:
	var best: Card = cards[0]
	for c in cards:
		if c.play_value() < best.play_value():
			best = c
	return best


static func _highest_dump(cards: Array[Card], snake_color: Card.ColorSuit) -> Card:
	var best: Card = cards[0]
	var best_s := -999
	for c in cards:
		var s := 0
		if c.is_hawk():
			s -= 50
		elif c.is_snake():
			s += 40
		elif c.color == snake_color:
			s += 20 + c.rank
		else:
			s += c.rank
		if s > best_s:
			best_s = s
			best = c
	return best
