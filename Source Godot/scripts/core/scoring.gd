class_name Scoring
extends RefCounted


## Point value a scoring card contributes when not part of the all-4-snakes bonus.
static func points_for_card(card: Card, snake_color: Card.ColorSuit) -> int:
	if card == null:
		return 0
	if card.is_hawk():
		return -3
	if card.is_snake():
		return 15 if card.color == snake_color else 10
	if card.color == snake_color:
		return 1
	return 0


static func _card_sort_key(card: Card, snake_color: Card.ColorSuit) -> Array:
	return [points_for_card(card, snake_color), int(card.color), card.rank]


## Score a pile of won cards for a declared snake color.
static func score_cards(won: Array[Card], snake_color: Card.ColorSuit) -> Dictionary:
	## Returns { score, snakes, hawks, point_cards, detail, events, scoring_card_ids }
	var snakes: Array[Card] = []
	var hawks: Array[Card] = []
	var number_cards: Array[Card] = []
	for c in won:
		if c.is_snake():
			snakes.append(c)
		elif c.is_hawk():
			hawks.append(c)
		elif c.color == snake_color:
			number_cards.append(c)

	var score := 0
	var detail_parts: PackedStringArray = []
	var events: Array = []
	var all_four := snakes.size() == 4

	if all_four:
		score -= 50
		detail_parts.append("All 4 snakes: −50")
		var snake_ids: Array = []
		for s in snakes:
			snake_ids.append(s.id)
		events.append({
			"kind": "all_snakes",
			"points": -50,
			"label": "All 4 snakes: −50",
			"card_ids": snake_ids,
		})
	else:
		for s in snakes:
			var pts := points_for_card(s, snake_color)
			score += pts
			var label := (
				"%s Snake (snake color): %+d" % [s.color_name(), pts]
				if s.color == snake_color
				else "%s Snake: %+d" % [s.color_name(), pts]
			)
			detail_parts.append(label)

	for n in number_cards:
		score += 1
	if number_cards.size() > 0:
		detail_parts.append("Snake-color numbers: +%d" % number_cards.size())

	for h in hawks:
		score -= 3
	if hawks.size() > 0:
		detail_parts.append("Hawks: %d" % (hawks.size() * -3))

	# Per-card events after optional all-snakes: lowest points → highest.
	var remainder: Array[Card] = []
	if not all_four:
		remainder.append_array(snakes)
	remainder.append_array(number_cards)
	remainder.append_array(hawks)
	remainder.sort_custom(func(a: Card, b: Card) -> bool:
		var ka: Array = _card_sort_key(a, snake_color)
		var kb: Array = _card_sort_key(b, snake_color)
		if ka[0] != kb[0]:
			return ka[0] < kb[0]
		if ka[1] != kb[1]:
			return ka[1] < kb[1]
		return ka[2] < kb[2]
	)
	for c in remainder:
		var pts := points_for_card(c, snake_color)
		var kind := "number"
		var label := "%s %d: %+d" % [c.color_name(), c.rank, pts]
		if c.is_hawk():
			kind = "hawk"
			label = "%s Hawk: −3" % c.color_name()
		elif c.is_snake():
			kind = "snake"
			label = (
				"%s Snake (snake color): %+d" % [c.color_name(), pts]
				if c.color == snake_color
				else "%s Snake: %+d" % [c.color_name(), pts]
			)
		events.append({
			"kind": kind,
			"card_id": c.id,
			"points": pts,
			"label": label,
		})

	var scoring_ids: Array = []
	for s in snakes:
		scoring_ids.append(s.id)
	for n in number_cards:
		scoring_ids.append(n.id)
	for h in hawks:
		scoring_ids.append(h.id)

	return {
		"score": score,
		"snakes": snakes.size(),
		"hawks": hawks.size(),
		"point_cards": number_cards.size(),
		"detail": ", ".join(detail_parts),
		"events": events,
		"scoring_card_ids": scoring_ids,
	}


static func is_scoring_card(card: Card, snake_color: Card.ColorSuit) -> bool:
	if card == null:
		return false
	return card.is_snake() or card.is_hawk() or card.color == snake_color


## Ordered scoring cards for reveal layout: all-4 snakes group first, then low→high points.
static func sorted_scoring_cards(won: Array[Card], snake_color: Card.ColorSuit) -> Array[Card]:
	var snakes: Array[Card] = []
	var others: Array[Card] = []
	for c in won:
		if not is_scoring_card(c, snake_color):
			continue
		if c.is_snake():
			snakes.append(c)
		else:
			others.append(c)
	var out: Array[Card] = []
	if snakes.size() == 4:
		snakes.sort_custom(func(a: Card, b: Card) -> bool:
			if int(a.color) != int(b.color):
				return int(a.color) < int(b.color)
			return a.rank < b.rank
		)
		out.append_array(snakes)
	else:
		others.append_array(snakes)
	others.sort_custom(func(a: Card, b: Card) -> bool:
		var ka: Array = _card_sort_key(a, snake_color)
		var kb: Array = _card_sort_key(b, snake_color)
		if ka[0] != kb[0]:
			return ka[0] < kb[0]
		if ka[1] != kb[1]:
			return ka[1] < kb[1]
		return ka[2] < kb[2]
	)
	out.append_array(others)
	return out


static func game_should_end(players: Array) -> bool:
	for p in players:
		if p.score >= 200 or p.score <= -100:
			return true
	return false


static func lowest_score_indices(players: Array) -> Array[int]:
	var best := 999999
	for p in players:
		best = mini(best, p.score)
	var idxs: Array[int] = []
	for p in players:
		if p.score == best:
			idxs.append(p.index)
	return idxs
