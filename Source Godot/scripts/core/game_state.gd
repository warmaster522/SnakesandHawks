extends Node
## Autoload: persists lobby setup between menu and table.

signal setup_changed

var variant_id: VariantConfig.Id = VariantConfig.Id.P2_NO_KITTY
var cash_mode: bool = false
var denomination: int = 1  ## coin units per point
var seat_kinds: Array[int] = [Player.Kind.HUMAN, Player.Kind.AI]  ## sized to player_count on apply
var player_names: PackedStringArray = PackedStringArray(["You", "Bot 1", "Bot 2", "Bot 3", "Bot 4", "Bot 5"])

## Runtime session (set by table)
var session: GameSession = null
## When true, table restores GameProgress session instead of starting a new game.
var resume_pending: bool = false


func get_variant() -> VariantConfig:
	return VariantConfig.from_id(variant_id)


func ensure_seats() -> void:
	var count := get_variant().player_count
	while seat_kinds.size() < count:
		seat_kinds.append(Player.Kind.AI)
	if seat_kinds.size() > count:
		seat_kinds.resize(count)
	normalize_seat_kinds()


func normalize_seat_kinds() -> void:
	## Lobby no longer offers Hotseat; treat legacy hotseat seats as Player.
	for i in seat_kinds.size():
		if seat_kinds[i] == Player.Kind.HOTSEAT:
			seat_kinds[i] = Player.Kind.HUMAN


func has_controlled_seat() -> bool:
	normalize_seat_kinds()
	for k in seat_kinds:
		if k == Player.Kind.HUMAN:
			return true
	return false


func build_players() -> Array:
	ensure_seats()
	var human_total := 0
	for k in seat_kinds:
		if k == Player.Kind.HUMAN:
			human_total += 1
	var human_n := 0
	var players: Array = []
	for i in get_variant().player_count:
		var kind: Player.Kind = seat_kinds[i] as Player.Kind
		var pname: String
		if kind == Player.Kind.AI:
			pname = "Bot %d" % (i + 1)
		else:
			human_n += 1
			pname = "Player" if human_total <= 1 else "Player %d" % human_n
		players.append(Player.new(i, pname, kind))
	return players
