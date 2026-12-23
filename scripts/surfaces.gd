class_name Surfaces
## Ground types. The ball looks up what it is over and changes how it behaves.

## `bite` is the share of the spin that each bounce uses up. Low bite keeps the
## spin for longer, and high bite makes the ball check up straight away.
const TYPES := {
	"grass": {"color": Color("8d9490"), "bounce": 1.0, "roll": 1.0, "friction": 0.6, "bite": 0.5},
	"stone": {"color": Color("a7a3a0"), "bounce": 1.25, "roll": 1.0, "friction": 0.3, "bite": 0.12},
	"ice": {"color": Color("bfe3ee"), "bounce": 0.8, "roll": 0.08, "friction": 0.02, "bite": 0.01},
	"sand": {"color": Color("d9c48f"), "bounce": 0.15, "roll": 5.0, "friction": 1.0, "bite": 1.0},
	"rubber": {"color": Color("e08a7d"), "bounce": 1.45, "roll": 0.9, "friction": 0.9, "bite": 0.7},
}

static var zones: Array[Dictionary] = []


static func add_zone(type: String, rect: Rect2) -> void:
	zones.append({"type": type, "rect": rect})


static func at(point: Vector3) -> Dictionary:
	if absf(point.y) < 1.0:
		for zone in zones:
			if (zone.rect as Rect2).has_point(Vector2(point.x, point.z)):
				return TYPES[zone.type]
	return TYPES["grass"]
