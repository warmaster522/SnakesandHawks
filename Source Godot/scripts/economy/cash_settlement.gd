class_name CashSettlement
extends RefCounted


static func settle_hand(players: Array, deltas: Dictionary, denomination: int, pot: int) -> Dictionary:
	var wallet_changes: Array = []
	var summary_parts: PackedStringArray = []

	for p in players:
		var d: int = int(deltas.get(p.index, 0))
		if d > 0:
			var pay := d * denomination
			pot += pay
			wallet_changes.append({"player": p.index, "amount": -pay})
			summary_parts.append("%s pays %d" % [p.display_name, pay])

	var claims: Array = []
	var total_claims := 0
	for p in players:
		var d: int = int(deltas.get(p.index, 0))
		if d < 0:
			var claim := (-d) * denomination
			claims.append({"player": p.index, "claim": claim})
			total_claims += claim

	if total_claims > 0:
		if pot >= total_claims:
			for c in claims:
				pot -= c["claim"]
				wallet_changes.append({"player": c["player"], "amount": c["claim"]})
				summary_parts.append("%s collects %d" % [players[c["player"]].display_name, c["claim"]])
		else:
			summary_parts.append("Pot (%d) cannot cover claims (%d) — no negative payouts" % [pot, total_claims])

	var summary := "Cash: no payments"
	if summary_parts.size() > 0:
		summary = "Cash: " + "; ".join(summary_parts)

	return {
		"pot": pot,
		"wallet_changes": wallet_changes,
		"summary": summary,
	}
