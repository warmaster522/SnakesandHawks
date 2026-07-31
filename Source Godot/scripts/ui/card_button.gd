class_name CardButton
extends Button

signal card_pressed(card: Card)

var card: Card
var selected: bool = false:
	set(v):
		selected = v
		_update_visual()

var playable: bool = true:
	set(v):
		playable = v
		disabled = not v
		_update_visual()

const CARD_SIZE := Vector2(72, 100)


func _ready() -> void:
	custom_minimum_size = CARD_SIZE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_on_pressed)
	_update_visual()


func setup(p_card: Card, face_up: bool = true) -> void:
	card = p_card
	if face_up and card != null:
		var tex := CardAtlas.card_texture(card)
		if tex:
			icon = tex
			expand_icon = true
			text = ""
		else:
			text = card.display_name()
			icon = null
		tooltip_text = card.display_name()
	else:
		var back := CardAtlas.back_texture()
		if back:
			icon = back
			expand_icon = true
			text = ""
		else:
			text = "🂠"
		tooltip_text = "Card"


func _on_pressed() -> void:
	if card != null:
		card_pressed.emit(card)


func _update_visual() -> void:
	if not playable:
		modulate = Color(0.55, 0.55, 0.55, 0.85)
	elif selected:
		modulate = Color(1.2, 1.15, 0.65)
	else:
		modulate = Color.WHITE
