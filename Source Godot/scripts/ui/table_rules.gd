extends ColorRect
## In-game variant summary overlay ("Table Rules") — sits above hand cards.

@onready var panel: PanelContainer = %RulesPanel
@onready var title_label: Label = %RulesTitle
@onready var body: RichTextLabel = %RulesBody
@onready var close_btn: Button = %CloseButton


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_as_relative = false
	z_index = 500
	color = Color(0.02, 0.05, 0.04, 0.78)
	MenuStyle.style_panel(panel)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	MenuStyle.style_title(title_label, 28)
	MenuStyle.style_primary_button(close_btn)
	body.add_theme_color_override("default_color", MenuStyle.CREAM)
	body.bbcode_enabled = true
	body.meta_clicked.connect(_on_meta_clicked)
	close_btn.pressed.connect(hide_rules)
	gui_input.connect(_on_bg_input)


func show_for_variant(variant: VariantConfig) -> void:
	if variant == null:
		return
	title_label.text = "Table Rules"
	body.text = _combined_bbcode(variant)
	visible = true
	move_to_front()
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.2)


func hide_rules() -> void:
	visible = false


func _combined_bbcode(variant: VariantConfig) -> String:
	var parts: PackedStringArray = []
	parts.append("[center][b]This hand — quick summary[/b][/center]")
	parts.append("")
	parts.append(variant.table_rules_bbcode())
	parts.append("")
	parts.append("[center]————————————————[/center]")
	parts.append("")
	parts.append(RulesCopy.full_rules_bbcode())
	return "\n".join(parts)


func _on_bg_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not panel.get_global_rect().has_point(event.global_position):
			hide_rules()


func _on_meta_clicked(meta: Variant) -> void:
	var url := str(meta)
	if url.begins_with("http"):
		OS.shell_open(url)
