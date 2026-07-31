extends Node
## Autoload GameProgress: tutorial flag, meta stats, lobby prefs, mid-hand resume, shareable export.

signal progress_changed

const SAVE_PATH := "user://progress.cfg"
const SESSION_PATH := "user://active_session.json"
const EXPORT_DIR := "user://exports"
const RULES_NOTE := "Official Snakes and Hawks scoring: snake-color numbers +1; snake +10 (+15 if snake color); hawk -3; all 4 snakes = -50 for snakes instead of +45."

var tutorial_complete: bool = false
var tutorial_step: int = 0  ## 0 discard, 1 lead, 2 follow, 3 done-steps
var games_won: int = 0
var games_lost: int = 0
var last_variant: int = 0
var last_cash_mode: bool = false
var last_denomination: int = 1
var last_seat_kinds: Array = []


func _ready() -> void:
	load_progress()


func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		save_progress()
		return
	tutorial_complete = bool(cfg.get_value("meta", "tutorial_complete", false))
	tutorial_step = int(cfg.get_value("meta", "tutorial_step", 0))
	games_won = int(cfg.get_value("meta", "games_won", 0))
	games_lost = int(cfg.get_value("meta", "games_lost", 0))
	last_variant = int(cfg.get_value("lobby", "variant_id", 0))
	last_cash_mode = bool(cfg.get_value("lobby", "cash_mode", false))
	last_denomination = int(cfg.get_value("lobby", "denomination", 1))
	last_seat_kinds = cfg.get_value("lobby", "seat_kinds", []) as Array
	progress_changed.emit()


func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "tutorial_complete", tutorial_complete)
	cfg.set_value("meta", "tutorial_step", tutorial_step)
	cfg.set_value("meta", "games_won", games_won)
	cfg.set_value("meta", "games_lost", games_lost)
	cfg.set_value("lobby", "variant_id", last_variant)
	cfg.set_value("lobby", "cash_mode", last_cash_mode)
	cfg.set_value("lobby", "denomination", last_denomination)
	cfg.set_value("lobby", "seat_kinds", last_seat_kinds)
	cfg.save(SAVE_PATH)
	progress_changed.emit()


func mark_tutorial_complete() -> void:
	tutorial_complete = true
	tutorial_step = 3
	save_progress()


func advance_tutorial_step(step: int) -> void:
	if tutorial_complete:
		return
	if step > tutorial_step:
		tutorial_step = step
		if tutorial_step >= 3:
			mark_tutorial_complete()
		else:
			save_progress()


func apply_lobby_from_game_state() -> void:
	last_variant = int(GameState.variant_id)
	last_cash_mode = GameState.cash_mode
	last_denomination = GameState.denomination
	last_seat_kinds = GameState.seat_kinds.duplicate()
	save_progress()


func restore_lobby_to_game_state() -> void:
	GameState.variant_id = last_variant as VariantConfig.Id
	GameState.cash_mode = last_cash_mode
	GameState.denomination = last_denomination
	if last_seat_kinds is Array and not last_seat_kinds.is_empty():
		var seats: Array[int] = []
		for k in last_seat_kinds:
			seats.append(int(k))
		GameState.seat_kinds = seats
	GameState.ensure_seats()


func has_active_session() -> bool:
	return FileAccess.file_exists(SESSION_PATH)


func clear_active_session() -> void:
	var dir := DirAccess.open("user://")
	if dir and dir.file_exists("active_session.json"):
		dir.remove("active_session.json")


func save_session(session: GameSession) -> void:
	if session == null:
		return
	var data: Dictionary = session.to_dict()
	data["saved_at"] = Time.get_datetime_string_from_system()
	data["wallet_balance"] = _wallet_balance()
	var json := JSON.stringify(data, "\t")
	var f := FileAccess.open(SESSION_PATH, FileAccess.WRITE)
	if f:
		f.store_string(json)


func load_session_dict() -> Dictionary:
	if not has_active_session():
		return {}
	var f := FileAccess.open(SESSION_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


func record_game_result(human_won: bool) -> void:
	if human_won:
		games_won += 1
	else:
		games_lost += 1
	clear_active_session()
	save_progress()


func export_review_json(session: GameSession, hand_result: Dictionary = {}) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(EXPORT_DIR))
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace(" ", "_")
	var path := "%s/snakes_save_%s.json" % [EXPORT_DIR, stamp]
	var payload: Dictionary = {
		"rules_note": RULES_NOTE,
		"exported_at": Time.get_datetime_string_from_system(),
		"wallet_balance": _wallet_balance(),
		"tutorial_complete": tutorial_complete,
		"games_won": games_won,
		"games_lost": games_lost,
		"hand_result": _sanitize_hand_result(hand_result),
		"session": session.to_dict() if session != null else {},
	}
	# Enrich with per-player scoring detail from current tricks if no hand_result.
	if session != null and hand_result.is_empty() and session.phase >= GameSession.Phase.TRICK_PLAY:
		payload["live_scoring_preview"] = _live_scoring_preview(session)
	var json := JSON.stringify(payload, "\t")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(json)
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(json)
	return path


func _wallet_balance() -> int:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return 0
	var w = tree.root.get_node_or_null("/root/Wallet")
	return int(w.balance) if w else 0


func _sanitize_hand_result(result: Dictionary) -> Dictionary:
	if result.is_empty():
		return {}
	var out: Dictionary = {
		"player_deltas": result.get("player_deltas", {}),
		"team_scores": result.get("team_scores", {}),
		"details": {},
	}
	var details: Dictionary = result.get("details", {})
	for k in details.keys():
		var d: Dictionary = details[k]
		out["details"][str(k)] = {
			"score": d.get("score", 0),
			"snakes": d.get("snakes", 0),
			"hawks": d.get("hawks", 0),
			"point_cards": d.get("point_cards", 0),
			"detail": d.get("detail", ""),
		}
	return out


func _live_scoring_preview(session: GameSession) -> Dictionary:
	var preview: Dictionary = {}
	for p in session.players:
		var won: Array[Card] = p.cards_won()
		var r: Dictionary = Scoring.score_cards(won, session.snake_color)
		var cards: Array = []
		for c in won:
			cards.append(c.id)
		preview[str(p.index)] = {
			"name": p.display_name,
			"won_card_ids": cards,
			"score": r.get("score", 0),
			"detail": r.get("detail", ""),
		}
	return preview
