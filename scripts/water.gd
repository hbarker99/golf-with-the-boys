class_name Water
## Where there is water. Anything in a course can say so, and in water the ball
## falls more gently and slows down sooner.

static var _places := {}


## `holds` takes a point and says whether it is under water.
static func add(id: String, holds: Callable) -> void:
	_places[id] = holds


static func remove(id: String) -> void:
	_places.erase(id)


static func clear() -> void:
	_places.clear()


static func at(point: Vector3) -> bool:
	for holds: Callable in _places.values():
		if holds.is_valid() and holds.call(point):
			return true
	return false
