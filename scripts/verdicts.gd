class_name Verdicts
## What the game says at the end of a round. Cocky for the winner, sincere for
## last place.

const WINNER := [
	"First place. The rest of you were also here.",
	"Undisputed champion of some people on a sofa.",
	"I'd say well played, but I was watching.",
	"A win's a win. Try not to look at how it happened.",
	"Best of the group. We've all seen the group.",
	"Somebody had to come first, and here we are.",
	"That was skill. The bit with the wall was skill too.",
	"The least bad golfer in the room, by some distance.",
	"Please hold your applause. You were going to anyway.",
	"Peaked tonight, on a sofa, holding a controller.",
	"Won with quiet dignity, which won't last the walk to the kitchen.",
	"A masterclass, if you missed most of it.",
]
const TIED := [
	"You drew. Everyone else gets to be smug about it.",
	"Joint first, which is a polite way of saying nobody won.",
	"Shared glory. Half each, and it wasn't much to begin with.",
	"Too close to call, so we won't.",
]
const LAST := [
	"This certifies that %s attended. We are all so glad you came.",
	"In recognition of %s, who took more shots than anyone and meant every one.",
	"%s was present from start to finish, which is more than can be said for the ball.",
	"Awarded to %s for seeing more of the course than anybody else.",
	"With warmest thanks to %s, without whom somebody else would have come last.",
	"%s kept going. That's the hard part, and it was hard to watch.",
	"To %s, for turning up, taking part and never once blaming the controller out loud.",
	"%s gave this everything. We have kept the receipt.",
	"Presented to %s. Golf is about the friends you slow down along the way.",
	"%s played every shot as though it might be the last. It never was.",
]
const WRECKER := "Structural Engineer: %s, who destroyed %d things."


## `order` is the players, best first.
static func write(order: Array[Round.Player]) -> String:
	var lines := PackedStringArray()
	var best := order[0].total()
	var first := order.filter(func(each: Round.Player) -> bool: return each.total() == best)
	if first.size() > 1:
		var names := PackedStringArray(first.map(func(each: Round.Player) -> String: return each.name))
		lines.append("%s: %s" % [" and ".join(names), TIED.pick_random()])
	else:
		lines.append("%s: %s" % [first[0].name, WINNER.pick_random()])
	var last: Round.Player = order[-1]
	var alone := order.size() < 2 or order[-2].total() < last.total()
	if last.total() > best and alone:
		lines.append("Certificate of attendance: " + LAST.pick_random() % last.name)
	var wrecker := order[0]
	for each in order:
		if each.smashed > wrecker.smashed:
			wrecker = each
	if wrecker.smashed >= 3:
		lines.append(WRECKER % [wrecker.name, wrecker.smashed])
	return "\n\n".join(lines)
