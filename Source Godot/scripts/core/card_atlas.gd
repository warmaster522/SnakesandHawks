class_name CardAtlas
extends RefCounted

const COLOR_FOLDER := {
	Card.ColorSuit.BLACK: "Black",
	Card.ColorSuit.BLUE: "Blue",
	Card.ColorSuit.RED: "Red",
	Card.ColorSuit.YELLOW: "Yellow",
}

static var _cache: Dictionary = {}
static var _back: Texture2D


static func card_texture(card: Card) -> Texture2D:
	var key := card.id
	if _cache.has(key):
		return _cache[key]
	var folder: String = COLOR_FOLDER[card.color]
	var path_jpg := "res://assets/cards/%s/%d.jpg" % [folder, card.rank]
	var path_png := "res://assets/cards/%s/%d.png" % [folder, card.rank]
	var tex: Texture2D = null
	if ResourceLoader.exists(path_jpg):
		tex = load(path_jpg)
	elif ResourceLoader.exists(path_png):
		tex = load(path_png)
	_cache[key] = tex
	return tex


static func back_texture() -> Texture2D:
	if _back == null and ResourceLoader.exists("res://assets/cards/back.png"):
		_back = load("res://assets/cards/back.png")
	return _back


static func color_tint(color: Card.ColorSuit) -> Color:
	match color:
		Card.ColorSuit.BLACK:
			return Color(0.2, 0.2, 0.22)
		Card.ColorSuit.BLUE:
			return Color(0.25, 0.45, 0.85)
		Card.ColorSuit.RED:
			return Color(0.85, 0.25, 0.28)
		Card.ColorSuit.YELLOW:
			return Color(0.9, 0.75, 0.2)
	return Color.WHITE
