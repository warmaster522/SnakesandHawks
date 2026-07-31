extends Control

@onready var text: RichTextLabel = %RulesText
@onready var back_btn: Button = %BackButton


func _ready() -> void:
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	text.bbcode_enabled = true
	text.meta_clicked.connect(func(meta):
		var url := str(meta)
		if url.begins_with("http"):
			OS.shell_open(url)
	)
	text.text = RulesCopy.full_rules_bbcode()
