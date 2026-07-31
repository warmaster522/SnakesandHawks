class_name VariantConfig
extends RefCounted

enum Id {
	P2_NO_KITTY,
	P2_WITH_KITTY,
	P3_NO_TEAMS,
	P3_WITH_TEAMS,
	P4_NO_TEAMS,
	P4_WITH_TEAMS,
	P4_TEAMS_FULL_HAND,
	P5_NO_TEAMS,
	P5_WITH_TEAMS,
	P6_NO_TEAMS,
	P6_TWO_TEAMS_OF_3,
	P6_THREE_TEAMS_OF_2,
}

enum TeamMode {
	NONE,
	DEALER_PICKS_ONE,          ## 3P/4P teams: dealer picks 1 partner
	DEALER_AND_RIGHT_PICK,     ## 5P teams / 6P 3x2
	DEALER_PICKS_TWO,          ## 6P 2 teams of 3
}

enum DiscardMode {
	SWAP,           ## 2P no kitty
	KITTY,          ## 2P with kitty
	DEALER_ASSIGN,  ## 3+ players
}

var id: Id
var display_name: String
var player_count: int
var remove_ranks: Array[int] = []
var use_kitty: bool = false
var discard_mode: DiscardMode = DiscardMode.DEALER_ASSIGN
var forbid_special_discard: bool = false
var team_mode: TeamMode = TeamMode.NONE
var expected_hand_total: int = 46  ## Score sanity check (before all-snakes bonus)


static func all_presets() -> Array[VariantConfig]:
	var list: Array[VariantConfig] = []
	# Explicit range — avoids relying on enum Dictionary iteration order.
	for i in range(int(Id.P2_NO_KITTY), int(Id.P6_THREE_TEAMS_OF_2) + 1):
		list.append(from_id(i as Id))
	return list


static func from_id(preset_id: Id) -> VariantConfig:
	var v := VariantConfig.new()
	v.id = preset_id
	match preset_id:
		Id.P2_NO_KITTY:
			v.display_name = "2 Players — No Kitty"
			v.player_count = 2
			v.remove_ranks = [9, 10, 11, 12, 13, 14, 15]
			v.discard_mode = DiscardMode.SWAP
			v.team_mode = TeamMode.NONE
			v.expected_hand_total = 39
		Id.P2_WITH_KITTY:
			v.display_name = "2 Players — With Kitty"
			v.player_count = 2
			v.remove_ranks = [9, 10, 11, 12, 13, 14, 15]
			v.use_kitty = true
			v.discard_mode = DiscardMode.KITTY
			v.forbid_special_discard = true
			v.team_mode = TeamMode.NONE
			v.expected_hand_total = 39
		Id.P3_NO_TEAMS:
			v.display_name = "3 Players — No Teams"
			v.player_count = 3
			v.remove_ranks = [13, 14, 15]
			v.discard_mode = DiscardMode.DEALER_ASSIGN
			v.team_mode = TeamMode.NONE
			v.expected_hand_total = 43
		Id.P3_WITH_TEAMS:
			v.display_name = "3 Players — With Teams"
			v.player_count = 3
			v.remove_ranks = [13, 14, 15]
			v.discard_mode = DiscardMode.DEALER_ASSIGN
			v.team_mode = TeamMode.DEALER_PICKS_ONE
			v.expected_hand_total = 43
		Id.P4_NO_TEAMS:
			v.display_name = "4 Players — No Teams"
			v.player_count = 4
			v.discard_mode = DiscardMode.DEALER_ASSIGN
			v.team_mode = TeamMode.NONE
			v.expected_hand_total = 46
		Id.P4_WITH_TEAMS:
			v.display_name = "4 Players — With Teams"
			v.player_count = 4
			v.discard_mode = DiscardMode.DEALER_ASSIGN
			v.team_mode = TeamMode.DEALER_PICKS_ONE
			v.expected_hand_total = 46
		Id.P4_TEAMS_FULL_HAND:
			v.display_name = "4 Players — Teams Full Hand"
			v.player_count = 4
			v.discard_mode = DiscardMode.DEALER_ASSIGN
			v.team_mode = TeamMode.DEALER_PICKS_ONE
			v.expected_hand_total = 46
		Id.P5_NO_TEAMS:
			v.display_name = "5 Players — No Teams"
			v.player_count = 5
			v.discard_mode = DiscardMode.DEALER_ASSIGN
			v.team_mode = TeamMode.NONE
			v.expected_hand_total = 46
		Id.P5_WITH_TEAMS:
			v.display_name = "5 Players — With Teams"
			v.player_count = 5
			v.discard_mode = DiscardMode.DEALER_ASSIGN
			v.team_mode = TeamMode.DEALER_AND_RIGHT_PICK
			v.expected_hand_total = 46
		Id.P6_NO_TEAMS:
			v.display_name = "6 Players — No Teams"
			v.player_count = 6
			v.discard_mode = DiscardMode.DEALER_ASSIGN
			v.team_mode = TeamMode.NONE
			v.expected_hand_total = 46
		Id.P6_TWO_TEAMS_OF_3:
			v.display_name = "6 Players — 2 Teams of 3"
			v.player_count = 6
			v.discard_mode = DiscardMode.DEALER_ASSIGN
			v.team_mode = TeamMode.DEALER_PICKS_TWO
			v.expected_hand_total = 46
		Id.P6_THREE_TEAMS_OF_2:
			v.display_name = "6 Players — 3 Teams of 2"
			v.player_count = 6
			v.discard_mode = DiscardMode.DEALER_ASSIGN
			v.team_mode = TeamMode.DEALER_AND_RIGHT_PICK
			v.expected_hand_total = 46
	return v


func uses_teams() -> bool:
	return team_mode != TeamMode.NONE


## six_layout: 0 = 2 teams of 3, 1 = 3 teams of 2 (only used when player_count == 6 and use_teams).
static func resolve(player_count: int, use_kitty: bool, use_teams: bool, six_layout: int = 0) -> Id:
	match clampi(player_count, 2, 6):
		2:
			return Id.P2_WITH_KITTY if use_kitty else Id.P2_NO_KITTY
		3:
			return Id.P3_WITH_TEAMS if use_teams else Id.P3_NO_TEAMS
		4:
			return Id.P4_WITH_TEAMS if use_teams else Id.P4_NO_TEAMS
		5:
			return Id.P5_WITH_TEAMS if use_teams else Id.P5_NO_TEAMS
		6:
			if not use_teams:
				return Id.P6_NO_TEAMS
			return Id.P6_THREE_TEAMS_OF_2 if six_layout == 1 else Id.P6_TWO_TEAMS_OF_3
		_:
			return Id.P2_NO_KITTY


static func decode_lobby(id: Id) -> Dictionary:
	## Inverse of resolve for restoring setup UI from GameState.variant_id.
	var v := from_id(id)
	var six_layout := 0
	if id == Id.P6_THREE_TEAMS_OF_2:
		six_layout = 1
	return {
		"player_count": v.player_count,
		"use_kitty": v.use_kitty,
		"use_teams": v.uses_teams(),
		"six_layout": six_layout,
	}


## Player-facing name for the opening exchange (not a permanent discard).
func exchange_action_noun() -> String:
	match discard_mode:
		DiscardMode.SWAP:
			return "switch"
		DiscardMode.KITTY:
			return "replace"
		_:
			return "pass"


func exchange_confirm_label() -> String:
	match discard_mode:
		DiscardMode.SWAP:
			return "Confirm Switch"
		DiscardMode.KITTY:
			return "Confirm Replace"
		_:
			return "Confirm Pass"


func exchange_prompt_message() -> String:
	match discard_mode:
		DiscardMode.SWAP:
			return "Each player chooses 3 cards to switch with the opponent."
		DiscardMode.KITTY:
			return "Each player chooses 3 cards to replace from the kitty."
		_:
			return "Each player chooses 3 cards to pass; the dealer assigns the piles."


func exchange_coach_select(selected_count: int) -> String:
	match discard_mode:
		DiscardMode.SWAP:
			return "Tap 3 cards to switch  (%d/3 selected)" % selected_count
		DiscardMode.KITTY:
			return "Tap 3 cards to replace from the kitty  (%d/3 selected)" % selected_count
		_:
			return "Tap 3 cards to pass  (%d/3 selected)" % selected_count


func exchange_coach_ready() -> String:
	return "Ready — tap %s" % exchange_confirm_label()


func max_play_rank() -> int:
	var max_r := 15
	for r in range(15, 0, -1):
		if r in remove_ranks:
			continue
		max_r = r
		break
	return max_r


func deck_card_count() -> int:
	return 60 - remove_ranks.size() * 4


func deck_summary_line() -> String:
	var mx := max_play_rank()
	if remove_ranks.is_empty():
		return "Full deck — ranks 1–15 (%d cards). Highest number is 15; Hawk is 8; Snake is 3." % deck_card_count()
	var low_removed := 99
	for r in remove_ranks:
		low_removed = mini(low_removed, int(r))
	return "Ranks 1–%d in play (%d cards). Ranks %d–15 are out. Highest number is %d; Hawk is 8; Snake is 3." % [
		mx, deck_card_count(), low_removed, mx
	]


func team_summary_line() -> String:
	match team_mode:
		TeamMode.NONE:
			return "No teams — each player scores alone."
		TeamMode.DEALER_PICKS_ONE:
			return "Teams — dealer picks 1 partner for the hand."
		TeamMode.DEALER_PICKS_TWO:
			return "Teams — dealer picks 2 partners (two teams of 3)."
		TeamMode.DEALER_AND_RIGHT_PICK:
			return "Teams — dealer picks 1 partner, then the player to their right picks 1."
		_:
			return "Teams enabled."


func table_rules_bbcode() -> String:
	var lines: PackedStringArray = []
	lines.append("[center][b]%s[/b][/center]" % display_name)
	lines.append("")
	lines.append("[b]Players[/b]: %d" % player_count)
	lines.append("[b]Deck[/b]: %s" % deck_summary_line())
	if use_kitty:
		lines.append("[b]Kitty[/b]: Removed high ranks form a kitty. Each player replaces 3 cards from it. Snake and Hawk cannot be chosen for the exchange unless fewer than 3 legal cards remain.")
	else:
		lines.append("[b]Kitty[/b]: Not used in this variant.")
	lines.append("[b]Opening exchange[/b]: %s" % exchange_prompt_message())
	lines.append("[b]Teams[/b]: %s" % team_summary_line())
	lines.append("[b]Hand score total[/b]: Point cards in a normal hand sum to %d (before the all-four-snakes special case)." % expected_hand_total)
	lines.append("[b]All four snakes[/b]: Capturing every Snake scores −50 for the snakes instead of the usual positives, so the hand total often lands around −56.")
	lines.append("[b]Winning[/b]: Game ends when anyone reaches ≥200 or ≤−100. Lowest score wins.")
	return "\n".join(lines)
