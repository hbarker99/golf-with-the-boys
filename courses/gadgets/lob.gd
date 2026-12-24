extends RefCounted
## Not a gadget: others use it to throw a ball so that it comes down in a certain place.


## How fast a ball has to leave `from` to be at `to` after `time` seconds in the water.
static func through_water(from: Vector3, to: Vector3, time: float) -> Vector3:
	var slow := Tuning.value("water_drag") + Tuning.value("drag")
	var pull := Tuning.value("gravity") * Tuning.value("water_pull")
	var part := (1.0 - exp(-slow * time)) / slow
	var way := (to - from) / part
	way.y = (to.y - from.y + pull * time / slow) / part - pull / slow
	return way
