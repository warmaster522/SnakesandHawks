class_name RulesCopy
extends RefCounted
## Shared rules BBCode for the main menu Rules screen and in-table Table Rules.


static func full_rules_bbcode() -> String:
	return """[b]Snakes and Hawks — Full Rules[/b]

[b]Object[/b]
Lowest score wins. Game ends when any player reaches 200+ or −100 or below.

[b]Deck[/b]
60 cards, 4 colors (Black, Blue, Red, Yellow). Each color: 1,2,4,5,6,7,9–15 plus Snake (play value 3) and Hawk (play value 8).

[b]Play[/b]
1. Deal all cards (2P removes 9–15; 3P removes 13–15; 4+ uses the full deck).
2. Each player chooses 3 cards face down into piles (this is an exchange, not a permanent discard).
3. Piles are [b]switched[/b] (2P no kitty), [b]replaced from the kitty[/b] (2P kitty), or [b]assigned by the dealer[/b] (3–6P).
4. With teams, dealer (and sometimes others) choose partners for the hand.
5. Dealer declares the Snake color.
6. Left of dealer leads. Follow the lead color if able. Highest card of the lead color wins the trick.

[b]Scoring (per hand)[/b]
• Snake-color number cards: +1 each
• Snake: +10 (Snake of snake color: +15)
• Hawk: −3 each
• All 4 Snakes: −50 for the snakes instead of +45, then hawks and point cards as usual
• Hand totals: usually 39 (2P) / 43 (3P) / 46 (4+); with all-snakes the hand totals −56 instead. Opponent with no scoring cards scores 0 — that is correct.

Team hand points are added to each teammate’s score.

[b]Cash mode[/b]
Choose a denomination per point. After each hand, positive scorers pay that many coins × points into the pot (each teammate pays the full team amount). Negative scorers collect from the pot only if the pot can pay all claims in full. At game end, lowest score collects the remaining pot.

[b]Coins[/b]
Win non-cash games to earn coins (25 × player count). Use coins for cash games.

[b]Ties[/b]
If two or more players are tied for lowest when the game would end, one more hand is played. With teams, tied players are placed on opposite teams for that hand.

Official rules: [url]https://www.snakesandhawks.com/rules[/url]
"""
