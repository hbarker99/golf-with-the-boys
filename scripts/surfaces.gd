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
## How far above a surface the ball already counts as being on it.
const REACH := 1.0

static var _zones := {}


## A box-shaped patch, which can sit at any height and angle.
static func add_zone(id: String, type: String, place: Transform3D, size: Vector3) -> void:
	_zones[id] = {
		"type": type, "inverse": place.affine_inverse(),
		"half": size / 2.0 + Vector3(0, REACH, 0)}


static func remove_zone(id: String) -> void:
	_zones.erase(id)


static func clear() -> void:
	_zones.clear()


static func at(point: Vector3) -> Dictionary:
	for zone: Dictionary in _zones.values():
		var local := ((zone.inverse as Transform3D) * point).abs()
		var half: Vector3 = zone.half
		if local.x <= half.x and local.y <= half.y and local.z <= half.z:
			return TYPES[zone.type]
	return TYPES["grass"]
