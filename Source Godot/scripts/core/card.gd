class_name Card
extends RefCounted

enum ColorSuit { BLACK, BLUE, RED, YELLOW }

const COLOR_NAMES := {
	ColorSuit.BLACK: "Black",
	ColorSuit.BLUE: "Blue",
	ColorSuit.RED: "Red",
	ColorSuit.YELLOW: "Yellow",
}

## Display/play ranks: Snake=3, Hawk=8; numbers are face value.
var color: ColorSuit
var rank: int  ## 1,2,3(snake),4,5,6,7,8(hawk),9..15
var id: String


func _init(p_color: ColorSuit = ColorSuit.BLACK, p_rank: int = 1) -> void:
	color = p_color
	rank = p_rank
	id = "%s_%d" % [COLOR_NAMES[color], rank]


func is_snake() -> bool:
	return rank == 3


func is_hawk() -> bool:
	return rank == 8


func is_special() -> bool:
	return is_snake() or is_hawk()


func play_value() -> int:
	return rank


func color_name() -> String:
	return COLOR_NAMES[color]


func display_name() -> String:
	if is_snake():
		return "%s Snake" % color_name()
	if is_hawk():
		return "%s Hawk" % color_name()
	return "%s %d" % [color_name(), rank]


func duplicate_card() -> Card:
	return Card.new(color, rank)


func equals(other: Card) -> bool:
	return other != null and color == other.color and rank == other.rank


func to_dict() -> Dictionary:
	return {"color": int(color), "rank": rank}


static func from_dict(d: Dictionary) -> Card:
	return Card.new(int(d.get("color", 0)) as ColorSuit, int(d.get("rank", 1)))


static func cards_to_dicts(cards: Array) -> Array:
	var out: Array = []
	for c in cards:
		if c is Card:
			out.append((c as Card).to_dict())
	return out


static func cards_from_dicts(arr: Array) -> Array[Card]:
	var out: Array[Card] = []
	for d in arr:
		if d is Dictionary:
			out.append(from_dict(d))
	return out
