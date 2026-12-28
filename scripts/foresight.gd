class_name Foresight
## Works out where a rolling ball is about to go, so that the crowd can react as it happens
## and not once it is over. It follows the floor and bounces off walls, but knows nothing of
## things that move. So look again every few steps, and don't look too far ahead.

const STEP := 1.0 / 60.0
## The hole is 0.7 across from the middle, but its very edge doesn't catch the ball.
const CUP := 0.63
## A ball that has dropped less than this by the far side rolls out again.
const LIP := 0.154
## Of the pull down a slope, a rolling ball turns this much into speed. The rest goes into spin.
const ROLLING := 5.0 / 7.0


## `cups` are the middles of the holes, level with the green.
## `is_lost` takes a place and says whether a ball there is gone.
## `end` is "in", "stops", "falls" (lost over an edge) or "rolls" (still going by then).
## `at` is when that is, in seconds. `near` is the closest it gets to the middle of a cup without
## dropping in, `near_at` when, and `near_speed` how fast it is going there. `rests` is how far
## from the nearest cup it ends up, and `left` how much further it would roll if it is still going.
static func look(ball: Ball, cups: Array[Vector3], seconds: float, is_lost: Callable) -> Dictionary:
	var space := ball.get_world_3d().direct_space_state
	var up := ball.up
	var at := ball.global_position
	var velocity := ball.linear_velocity
	var pull := Tuning.value("gravity")
	var seen := {"end": "rolls", "at": seconds, "near": INF, "near_at": 0.0, "near_speed": 0.0, "rests": INF, "left": 0.0}
	var fade := exp(-Ball.ROLL_FADE * (1.0 - ROLLING) * STEP)
	var over_for := 0.0
	var time := 0.0
	while time < seconds:
		time += STEP
		var way := velocity * STEP
		if way.length() > 0.0001:
			var ahead := PhysicsRayQueryParameters3D.create(at, at + way + way.normalized() * Ball.RADIUS, Build.SOLID)
			var wall := space.intersect_ray(ahead)
			if wall and (wall.normal as Vector3).dot(up) < 0.5 and velocity.dot(wall.normal) < 0.0:
				var bounce := clampf(Tuning.value("bounce") * float(Surfaces.at(at).bounce), 0.0, 0.98)
				velocity -= (wall.normal as Vector3) * velocity.dot(wall.normal) * (1.0 + bounce)
				way = velocity * STEP
		at += way

		var nearest := INF
		for cup in cups:
			if absf((at - cup).dot(up)) < 1.0:
				nearest = minf(nearest, (at - cup).slide(up).length())
		if nearest < seen.near:
			seen.near = nearest
			seen.near_at = time
			seen.near_speed = velocity.length()
		seen.rests = nearest
		if nearest < CUP:
			# Over the hole there is no floor to follow. It drops, unless it is across first.
			over_for += STEP
			if 0.5 * pull * over_for * over_for > LIP:
				seen.end = "in"
				seen.at = time
				return seen
			continue
		over_for = 0.0

		var ray := PhysicsRayQueryParameters3D.create(at + up * 0.3, at - up * (Ball.RADIUS + 0.12), Build.SOLID)
		var floor_hit := space.intersect_ray(ray)
		if floor_hit.is_empty() or velocity.dot(up) > 1.0 and velocity.dot(floor_hit.normal) > 0.5:
			velocity -= up * pull * STEP
			if is_lost.call(at):
				seen.end = "falls"
				seen.at = time
				return seen
			continue
		var normal: Vector3 = floor_hit.normal
		at += up * ((floor_hit.position - at).dot(up) + Ball.RADIUS / maxf(0.5, normal.dot(up)))
		velocity = velocity.slide(normal)
		velocity += (-up * pull).slide(normal) * ROLLING * STEP
		var speed := velocity.length()
		var slower := Tuning.value("roll") * float(Surfaces.at(at).roll) * STEP
		if speed <= slower and (-up * pull).slide(normal).length() * ROLLING * STEP <= slower:
			seen.end = "stops"
			seen.at = time
			return seen
		velocity *= fade * maxf(0.0, speed - slower) / maxf(speed, 0.0001)
	seen.left = velocity.length_squared() / (2.0 * Tuning.value("roll"))
	return seen
