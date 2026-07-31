class_name Trick
extends RefCounted

var lead_color: Card.ColorSuit = Card.ColorSuit.BLACK
var plays: Array = []  ## Array of {player: int, card: Card}
var lead_set: bool = false


func add_play(player_index: int, card: Card) -> void:
	if not lead_set:
		lead_color = card.color
		lead_set = true
	plays.append({"player": player_index, "card": card})


func winner_index() -> int:
	var best_val := -1
	var winner := -1
	for play in plays:
		var c: Card = play["card"]
		if c.color != lead_color:
			continue
		if c.play_value() > best_val:
			best_val = c.play_value()
			winner = play["player"]
	return winner


func cards() -> Array[Card]:
	var out: Array[Card] = []
	for play in plays:
		out.append(play["card"])
	return out


func clear() -> void:
	plays.clear()
	lead_set = false


func to_dict() -> Dictionary:
	var play_dicts: Array = []
	for play in plays:
		play_dicts.append({
			"player": play["player"],
			"card": (play["card"] as Card).to_dict(),
		})
	return {
		"lead_color": int(lead_color),
		"lead_set": lead_set,
		"plays": play_dicts,
	}


static func from_dict(d: Dictionary) -> Trick:
	var t := Trick.new()
	t.lead_color = int(d.get("lead_color", 0)) as Card.ColorSuit
	t.lead_set = bool(d.get("lead_set", false))
	for play in d.get("plays", []):
		if play is Dictionary:
			t.plays.append({
				"player": int(play.get("player", 0)),
				"card": Card.from_dict(play.get("card", {})),
			})
	return t
