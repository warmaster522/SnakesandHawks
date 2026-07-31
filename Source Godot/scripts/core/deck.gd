class_name Deck
extends RefCounted

## Full deck ranks per color (Snake=3, Hawk=8 stand in for missing 3/8).
const ALL_RANKS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]

var cards: Array[Card] = []
var kitty: Array[Card] = []


func build_full() -> void:
	cards.clear()
	kitty.clear()
	for color in Card.ColorSuit.values():
		for rank in ALL_RANKS:
			cards.append(Card.new(color, rank))


func apply_variant(variant: VariantConfig) -> void:
	build_full()
	if variant.remove_ranks.is_empty():
		return
	var kept: Array[Card] = []
	var removed: Array[Card] = []
	for c in cards:
		if c.rank in variant.remove_ranks:
			removed.append(c)
		else:
			kept.append(c)
	cards = kept
	if variant.use_kitty:
		kitty = removed
		kitty.shuffle()
	else:
		kitty.clear()


func shuffle() -> void:
	cards.shuffle()


func deal(player_count: int) -> Array:
	## Returns Array of Array[Card] — one hand per player.
	shuffle()
	var hands: Array = []
	for _i in player_count:
		hands.append([] as Array[Card])
	var i := 0
	for c in cards:
		hands[i % player_count].append(c)
		i += 1
	cards.clear()
	return hands


func draw_from_kitty(count: int) -> Array[Card]:
	var drawn: Array[Card] = []
	for _i in count:
		if kitty.is_empty():
			break
		drawn.append(kitty.pop_front())
	return drawn
