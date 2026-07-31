class_name Player
extends RefCounted

enum Kind { HUMAN, AI, HOTSEAT }

var index: int
var display_name: String
var kind: Kind = Kind.AI
var hand: Array[Card] = []
var tricks: Array = []  ## Array of Array[Card]
var score: int = 0
var team_id: int = -1  ## -1 = solo / unassigned
var broke: bool = false


func _init(p_index: int = 0, p_name: String = "Player", p_kind: Kind = Kind.AI) -> void:
	index = p_index
	display_name = p_name
	kind = p_kind


func is_controlled() -> bool:
	return kind == Kind.HUMAN or kind == Kind.HOTSEAT


func clear_hand_state() -> void:
	hand.clear()
	tricks.clear()


func cards_won() -> Array[Card]:
	var all: Array[Card] = []
	for trick in tricks:
		for c in trick:
			all.append(c)
	return all


func sort_hand() -> void:
	hand.sort_custom(func(a: Card, b: Card) -> bool:
		if a.color != b.color:
			return int(a.color) < int(b.color)
		return a.rank < b.rank
	)


func to_dict() -> Dictionary:
	var trick_dicts: Array = []
	for t in tricks:
		trick_dicts.append(Card.cards_to_dicts(t))
	return {
		"index": index,
		"display_name": display_name,
		"kind": int(kind),
		"hand": Card.cards_to_dicts(hand),
		"tricks": trick_dicts,
		"score": score,
		"team_id": team_id,
		"broke": broke,
	}


static func from_dict(d: Dictionary) -> Player:
	var p := Player.new(int(d.get("index", 0)), str(d.get("display_name", "Player")), int(d.get("kind", Kind.AI)) as Kind)
	p.hand = Card.cards_from_dicts(d.get("hand", []))
	p.tricks.clear()
	for t in d.get("tricks", []):
		if t is Array:
			p.tricks.append(Card.cards_from_dicts(t))
	p.score = int(d.get("score", 0))
	p.team_id = int(d.get("team_id", -1))
	p.broke = bool(d.get("broke", false))
	return p
