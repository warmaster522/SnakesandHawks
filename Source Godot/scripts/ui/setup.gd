extends Control

@onready var panel: PanelContainer = %Panel
@onready var header: Label = %Header
@onready var coins_label: Label = %CoinsLabel
@onready var coins_chip: PanelContainer = %CoinsChip
@onready var players_lab: Label = %PlayersLab
@onready var players_row: HBoxContainer = %PlayersRow
@onready var kitty_row: HBoxContainer = %KittyRow
@onready var kitty_check: CheckButton = %KittyCheck
@onready var teams_row: HBoxContainer = %TeamsRow
@onready var teams_check: CheckButton = %TeamsCheck
@onready var team_layout_lab: Label = %TeamLayoutLab
@onready var team_layout_row: HBoxContainer = %TeamLayoutRow
@onready var cash_check: CheckButton = %CashCheck
@onready var denom_row: HBoxContainer = %DenomRow
@onready var denom_lab: Label = %DenomLab
@onready var denom_option: OptionButton = %DenomOption
@onready var seats_header: Label = %SeatsHeader
@onready var seats_box: VBoxContainer = %SeatsBox
@onready var warn_label: Label = %WarnLabel
@onready var summary_label: Label = %SummaryLabel
@onready var start_btn: Button = %StartButton
@onready var back_btn: Button = %BackButton

var _seat_options: Array[OptionButton] = []
var _player_btns: Array[Button] = []
var _layout_btns: Array[Button] = []
var _player_count: int = 2
var _six_layout: int = 0  ## 0 = 2of3, 1 = 3of2
var _updating_ui: bool = false


func _ready() -> void:
	_apply_chrome()
	_build_player_buttons()
	_build_layout_buttons()

	denom_option.clear()
	denom_option.add_item("1 Coin", 1)
	denom_option.add_item("5 Coins", 5)
	denom_option.add_item("10 Coins", 10)
	denom_option.add_item("25 Coins", 25)
	denom_option.add_item("100 Coins", 100)
	denom_option.select(0)

	kitty_check.toggled.connect(func(_on): _on_options_changed())
	teams_check.toggled.connect(func(_on): _on_options_changed())
	cash_check.toggled.connect(_on_cash_toggled)
	denom_option.item_selected.connect(func(_i): _update_warn())
	start_btn.pressed.connect(_on_start)
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	Wallet.balance_changed.connect(func(b): coins_label.text = "Coins: %d" % b)
	coins_label.text = "Coins: %d" % Wallet.balance
	get_viewport().size_changed.connect(_fit_panel_width)

	_restore_from_game_state()
	_apply_resolved_variant()
	_refresh_reactive_ui(true)
	_rebuild_seats()
	_update_warn()
	_fit_panel_width()
	MenuStyle.play_intro(self, header, panel)


func _fit_panel_width() -> void:
	var avail_w := get_viewport_rect().size.x - 32.0
	panel.custom_minimum_size.x = mini(780.0, avail_w)


func _apply_chrome() -> void:
	var bg := get_node_or_null("Background") as TextureRect
	if bg and ResourceLoader.exists("res://assets/ui/menu_bg.jpg"):
		bg.texture = load("res://assets/ui/menu_bg.jpg")
		bg.modulate = Color(0.9, 0.95, 0.88, 1.0)
	MenuStyle.style_panel(panel)
	MenuStyle.style_title(header, 32)
	coins_chip.add_theme_stylebox_override("panel", MenuStyle.chip_style())
	MenuStyle.style_body(coins_label)
	coins_label.add_theme_color_override("font_color", MenuStyle.GOLD)
	MenuStyle.style_body(players_lab)
	MenuStyle.style_body(team_layout_lab)
	MenuStyle.style_body(seats_header)
	seats_header.add_theme_font_size_override("font_size", 18)
	MenuStyle.style_body(denom_lab)
	MenuStyle.style_check(kitty_check)
	MenuStyle.style_check(teams_check)
	MenuStyle.style_check(cash_check)
	MenuStyle.style_option(denom_option)
	warn_label.add_theme_color_override("font_color", MenuStyle.WARN)
	summary_label.add_theme_color_override("font_color", MenuStyle.MUTED)
	MenuStyle.style_secondary_button(back_btn)
	MenuStyle.style_primary_button(start_btn)


func _build_player_buttons() -> void:
	while players_row.get_child_count() > 0:
		players_row.get_child(0).free()
	_player_btns.clear()
	var group := ButtonGroup.new()
	for n in range(2, 7):
		var btn := Button.new()
		btn.text = str(n)
		btn.custom_minimum_size = Vector2(56, 40)
		btn.toggle_mode = true
		btn.button_group = group
		var count := n
		btn.pressed.connect(func(): _set_player_count(count))
		players_row.add_child(btn)
		_player_btns.append(btn)
		MenuStyle.style_segment_button(btn, false)


func _build_layout_buttons() -> void:
	while team_layout_row.get_child_count() > 0:
		team_layout_row.get_child(0).free()
	_layout_btns.clear()
	var group := ButtonGroup.new()
	var specs := [
		{"text": "2 teams of 3", "layout": 0},
		{"text": "3 teams of 2", "layout": 1},
	]
	for s in specs:
		var btn := Button.new()
		btn.text = s["text"]
		btn.custom_minimum_size = Vector2(160, 40)
		btn.toggle_mode = true
		btn.button_group = group
		var layout: int = int(s["layout"])
		btn.pressed.connect(func(): _set_six_layout(layout))
		team_layout_row.add_child(btn)
		_layout_btns.append(btn)
		MenuStyle.style_segment_button(btn, false)


func _restore_from_game_state() -> void:
	var decoded: Dictionary = VariantConfig.decode_lobby(GameState.variant_id)
	_player_count = int(decoded.get("player_count", 2))
	_six_layout = int(decoded.get("six_layout", 0))
	kitty_check.button_pressed = bool(decoded.get("use_kitty", false))
	teams_check.button_pressed = bool(decoded.get("use_teams", false))
	cash_check.button_pressed = GameState.cash_mode
	var denom := GameState.denomination
	for i in denom_option.item_count:
		if denom_option.get_item_id(i) == denom:
			denom_option.select(i)
			break
	GameState.normalize_seat_kinds()


func _set_player_count(n: int) -> void:
	_player_count = n
	_on_options_changed()


func _set_six_layout(layout: int) -> void:
	_six_layout = layout
	_on_options_changed()


func _on_cash_toggled(on: bool) -> void:
	GameState.cash_mode = on
	_refresh_reactive_ui(false)
	_update_warn()


func _on_options_changed() -> void:
	_apply_resolved_variant()
	_refresh_reactive_ui(false)
	_rebuild_seats()
	_update_warn()


func _apply_resolved_variant() -> void:
	var use_kitty: bool = kitty_check.button_pressed and _player_count == 2
	var use_teams: bool = teams_check.button_pressed and _player_count >= 3
	GameState.variant_id = VariantConfig.resolve(_player_count, use_kitty, use_teams, _six_layout)
	GameState.ensure_seats()


func _refresh_reactive_ui(instant: bool) -> void:
	_updating_ui = true
	for i in _player_btns.size():
		var selected: bool = (i + 2) == _player_count
		_player_btns[i].button_pressed = selected
		MenuStyle.style_segment_button(_player_btns[i], selected)

	var show_kitty: bool = _player_count == 2
	var show_teams: bool = _player_count >= 3
	var show_layout: bool = _player_count == 6 and teams_check.button_pressed
	var show_denom: bool = cash_check.button_pressed

	_set_row_visible(kitty_row, show_kitty, instant)
	_set_row_visible(teams_row, show_teams, instant)
	_set_row_visible(team_layout_lab, show_layout, instant)
	_set_row_visible(team_layout_row, show_layout, instant)
	_set_row_visible(denom_row, show_denom, instant)

	for i in _layout_btns.size():
		var selected: bool = i == _six_layout
		_layout_btns[i].button_pressed = selected
		MenuStyle.style_segment_button(_layout_btns[i], selected)

	var v := GameState.get_variant()
	summary_label.text = v.display_name
	_updating_ui = false


func _set_row_visible(node: Control, show: bool, instant: bool) -> void:
	if instant:
		node.visible = show
		node.modulate.a = 1.0 if show else 0.0
		return
	if show:
		node.visible = true
		node.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(node, "modulate:a", 1.0, 0.22)
	else:
		if not node.visible:
			return
		var tw2 := create_tween()
		tw2.tween_property(node, "modulate:a", 0.0, 0.15)
		tw2.tween_callback(func(): node.visible = false)


func _rebuild_seats() -> void:
	while seats_box.get_child_count() > 0:
		seats_box.get_child(0).free()
	_seat_options.clear()
	GameState.ensure_seats()
	GameState.normalize_seat_kinds()
	var count := GameState.get_variant().player_count
	for i in count:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var lab := Label.new()
		lab.text = "Seat %d" % (i + 1)
		lab.custom_minimum_size = Vector2(64, 0)
		MenuStyle.style_body(lab)
		row.add_child(lab)
		var opt := OptionButton.new()
		opt.add_item("Player", Player.Kind.HUMAN)
		opt.add_item("Bot", Player.Kind.AI)
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt.custom_minimum_size = Vector2(0, 36)
		var kind: int = GameState.seat_kinds[i] if i < GameState.seat_kinds.size() else Player.Kind.AI
		if kind == Player.Kind.HOTSEAT:
			kind = Player.Kind.HUMAN
		for j in opt.item_count:
			if opt.get_item_id(j) == kind:
				opt.select(j)
				break
		MenuStyle.style_option(opt)
		var seat_i := i
		opt.item_selected.connect(func(_x): _on_seat_changed(seat_i, opt))
		row.add_child(opt)
		seats_box.add_child(row)
		_seat_options.append(opt)
		row.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(row, "modulate:a", 1.0, 0.2).set_delay(0.03 * float(i))
	_sync_player_option_labels()


func _human_seat_indices() -> Array[int]:
	var out: Array[int] = []
	for i in _seat_options.size():
		if _seat_options[i].get_selected_id() == Player.Kind.HUMAN:
			out.append(i)
	return out


func _sync_player_option_labels() -> void:
	var humans := _human_seat_indices()
	for i in _seat_options.size():
		var opt := _seat_options[i]
		if opt.item_count < 1:
			continue
		var text := "Player"
		var idx := humans.find(i)
		if idx >= 0 and humans.size() > 1:
			text = "Player %d" % (idx + 1)
		opt.set_item_text(0, text)


func _on_seat_changed(index: int, opt: OptionButton) -> void:
	GameState.ensure_seats()
	if index < GameState.seat_kinds.size():
		GameState.seat_kinds[index] = opt.get_selected_id()
	_sync_player_option_labels()
	_update_warn()


func _controlled_seat_count() -> int:
	return _human_seat_indices().size()


func _update_warn() -> void:
	warn_label.text = ""
	if _controlled_seat_count() < 1:
		warn_label.text = "Pick at least one Player seat to start."
		start_btn.disabled = true
		return
	if cash_check.button_pressed:
		var denom := denom_option.get_selected_id()
		if not Wallet.can_afford_buy_in(denom):
			warn_label.text = "Need at least %d coins for this stake." % (denom * 50)
			start_btn.disabled = true
			return
	start_btn.disabled = false


func _on_start() -> void:
	_apply_resolved_variant()
	GameState.cash_mode = cash_check.button_pressed
	GameState.denomination = denom_option.get_selected_id()
	GameState.ensure_seats()
	for i in _seat_options.size():
		GameState.seat_kinds[i] = _seat_options[i].get_selected_id()
	GameState.normalize_seat_kinds()
	if not GameState.has_controlled_seat():
		_update_warn()
		return
	if GameState.cash_mode and not Wallet.can_afford_buy_in(GameState.denomination):
		_update_warn()
		return
	GameProgress.apply_lobby_from_game_state()
	get_tree().change_scene_to_file("res://scenes/table.tscn")
