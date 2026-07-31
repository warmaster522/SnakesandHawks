extends Control

@onready var title: Label = %Title
@onready var subtitle: Label = %Subtitle
@onready var coins_label: Label = %CoinsLabel
@onready var coins_chip: PanelContainer = %CoinsChip
@onready var panel: PanelContainer = %Panel
@onready var play_btn: Button = %PlayButton
@onready var continue_btn: Button = %ContinueButton
@onready var export_btn: Button = %ExportButton
@onready var rules_btn: Button = %RulesButton
@onready var quit_btn: Button = %QuitButton


func _ready() -> void:
	play_btn.pressed.connect(_on_play)
	continue_btn.pressed.connect(_on_continue)
	export_btn.pressed.connect(_on_export)
	rules_btn.pressed.connect(_on_rules)
	quit_btn.pressed.connect(_on_quit)
	Wallet.balance_changed.connect(_on_balance)
	_apply_style()
	_on_balance(Wallet.balance)
	_refresh_continue()
	MenuStyle.play_intro(self, title, panel)


func _apply_style() -> void:
	var bg := get_node_or_null("Background") as TextureRect
	if bg and ResourceLoader.exists("res://assets/ui/menu_bg.jpg"):
		bg.texture = load("res://assets/ui/menu_bg.jpg")
		bg.modulate = Color(0.92, 0.95, 0.9, 1.0)
	MenuStyle.style_panel(panel)
	MenuStyle.style_title(title, 52)
	MenuStyle.style_subtitle(subtitle)
	coins_chip.add_theme_stylebox_override("panel", MenuStyle.chip_style())
	MenuStyle.style_body(coins_label)
	coins_label.add_theme_color_override("font_color", MenuStyle.GOLD)
	MenuStyle.style_primary_button(play_btn)
	MenuStyle.style_secondary_button(continue_btn)
	MenuStyle.style_secondary_button(export_btn)
	MenuStyle.style_secondary_button(rules_btn)
	MenuStyle.style_secondary_button(quit_btn)


func _refresh_continue() -> void:
	var has_save: bool = GameProgress.has_active_session()
	continue_btn.visible = has_save
	export_btn.visible = has_save
	continue_btn.disabled = not has_save
	export_btn.disabled = not has_save


func _on_balance(bal: int) -> void:
	coins_label.text = "Coins: %d  ·  W %d / L %d" % [bal, GameProgress.games_won, GameProgress.games_lost]


func _on_play() -> void:
	GameState.resume_pending = false
	GameProgress.restore_lobby_to_game_state()
	get_tree().change_scene_to_file("res://scenes/setup.tscn")


func _on_continue() -> void:
	if not GameProgress.has_active_session():
		_refresh_continue()
		return
	GameState.resume_pending = true
	get_tree().change_scene_to_file("res://scenes/table.tscn")


func _on_export() -> void:
	if not GameProgress.has_active_session():
		return
	var data: Dictionary = GameProgress.load_session_dict()
	var session := GameSession.new()
	session.from_dict(data)
	var path: String = GameProgress.export_review_json(session, session.last_hand_result)
	coins_label.text = "Exported to %s (also clipboard)" % path


func _on_rules() -> void:
	get_tree().change_scene_to_file("res://scenes/rules_help.tscn")


func _on_quit() -> void:
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_quit()
		get_viewport().set_input_as_handled()
