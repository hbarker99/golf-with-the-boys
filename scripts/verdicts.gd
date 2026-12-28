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
## When a ball goes in, in more than one shot.
const IN := [
	"Nobody saw that coming, least of all the ball.",
	"All according to plan, whatever the plan was.",
	"We'll say it was on purpose.",
	"The hole has been informed.",
	"A sensible result by unsensible means.",
	"That's going on the fridge.",
	"Somewhere, a real golfer felt a chill.",
	"Quietly brilliant. Loudly lucky.",
	"The ball would like a word.",
	"It counts. We checked.",
	"Straight in, if you ignore most of it.",
	"Do act like you've done this before.",
]
const IN_AT_LAST := [
	"Got there in the end. It was a long end.",
	"The scenic route, and why not.",
	"Persistence is also a kind of talent.",
	"Everybody is very relieved.",
	"The ball had almost given up.",
]
const LATE := 8
const WRECKER := "Structural Engineer: %s, who destroyed %d things."


static func score(shots: int) -> String:
	return "Hole in one" if shots == 1 else "In for %d" % shots


## `theirs` is whether they had just hit it.
static func holed(shots: int, theirs: bool) -> String:
	if shots == 0:
		return "Without touching the ball."
	if not theirs:
		return "It wasn't even their go."
	if shots == 1:
		return "Noted."
	return (IN_AT_LAST if shots >= LATE else IN).pick_random()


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
