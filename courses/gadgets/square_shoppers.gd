extends Node3D
## People walking round the market. Each goes round a loop of [east, north] places by the
## course's clock. A ball that comes close gets kicked the way they are walking, and one
## that is going too fast for that bounces off them without losing any speed. They step over
## a ball that is lying still, so nobody's lie is spoiled while they line up.
## `walkers` is a list of {"who", "loop", "speed" in real metres a second, "from" 0 to 1}.

const CLOSE := 1.5
const FAST := 17.0
## Kicks one ball can get before it has to lie still again.
const MOST := 3
const TALL := {"walker_a": 1.66, "walker_b": 1.80, "walker_c": 1.72, "walker_d": 1.77, "walker_e": 1.60, "walker_f": 1.24}
const LINES := ["Oi!", "Sorry, duck.", "Mind out!", "Was that yours?", "Goal.", "Ey up.", "Back you go.", "I only came for sausages.", "Who does that belong to?", "Not in the market."]

var _course: Course
var _kit: GDScript
var _file := {}
var _scale := 1.6
var _all: Array[Dictionary] = []
var _kicks := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_kit = _course.gadget("square_kit.gd")
	_file = _course.ground(str(piece.data.get("shapes", "")))
	if _kit == null or _file.is_empty():
		return
	_scale = float(_file.scale)
	for from: Dictionary in piece.data.get("walkers", []):
		var who := str(from.who)
		var tall: float = TALL[who]
		var curve := Curve2D.new()
		var corners: Array = from.loop
		var count := corners.size()
		for i in count + 1:
			var here := Vector2(corners[i % count][0], corners[i % count][1])
			var before := Vector2(corners[(i + count - 1) % count][0], corners[(i + count - 1) % count][1])
			var after := Vector2(corners[(i + 1) % count][0], corners[(i + 1) % count][1])
			var way := (after - before).normalized() * minf(here.distance_to(before), here.distance_to(after)) * 0.3
			curve.add_point(here, -way, way)
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = Build.SOLID
		add_child(body)
		var shape := CapsuleShape3D.new()
		shape.radius = 0.3 * _scale
		shape.height = tall * _scale
		Build.collision(body, shape, Vector3.UP * tall * _scale / 2.0)
		var look: ShaderMaterial = _kit.legs(tall)
		var shown := Build.mesh(body, _kit.mesh(_course, who), Vector3.ZERO, look)
		shown.scale = Vector3.ONE * _scale
		shown.visibility_range_end = 130.0
		_all.append({"body": body, "curve": curve, "long": curve.get_baked_length(), "speed": float(from.get("speed", 1.2)),
			"from": float(from.get("from", 0.0)), "look": look, "tall": tall, "kicked": -9.0, "over": -9.0})
	_walk()


## Where everyone is comes from the clock alone, so it can be wound back.
func _walk() -> void:
	for each in _all:
		var gone := fposmod(_course.clock * each.speed + each.from * each.long, each.long)
		var here: Vector2 = each.curve.sample_baked(gone)
		var next: Vector2 = each.curve.sample_baked(fposmod(gone + 0.35, each.long))
		var body: Node3D = each.body
		body.position = _kit.place(_file, here.x, here.y)
		body.rotation.y = atan2(next.x - here.x, here.y - next.y)
		var since: float = _course.clock - each.kicked
		var kick := sin(clampf(since / 0.5, 0.0, 1.0) * PI)
		var over := sin(clampf((_course.clock - each.over) / 0.7, 0.0, 1.0) * PI)
		body.position.y += over * 0.5
		each.look.set_shader_parameter("stride", gone / each.tall * TAU / 0.82)
		each.look.set_shader_parameter("kick", kick if since >= 0.0 else 0.0)


func _physics_process(_delta: float) -> void:
	if _all.is_empty():
		return
	_walk()
	var balls := get_tree().get_nodes_in_group("balls")
	for each in _all:
		var body: AnimatableBody3D = each.body
		var lying := false
		for ball: Ball in balls:
			if ball.held or not ball.visible:
				continue
			var apart := ball.global_position - body.global_position
			var high := apart.y
			apart.y = 0.0
			if apart.length() > CLOSE or high < -0.5 or high > float(each.tall) * _scale:
				continue
			var speed := ball.linear_velocity.length()
			if ball.settled or speed < 0.15:
				_kicks.erase(ball)
				lying = true
			elif _course.clock - float(each.kicked) > 0.9 or _course.clock < float(each.kicked):
				_meet(each, ball, apart, speed, high)
		body.collision_layer = 0 if lying else Build.SOLID
		if lying and (_course.clock - float(each.over) > 1.5 or _course.clock < float(each.over)):
			each.over = _course.clock


func _meet(each: Dictionary, ball: Ball, apart: Vector3, speed: float, high: float) -> void:
	var out := apart.normalized() if apart.length() > 0.05 else Vector3.RIGHT
	var body: Node3D = each.body
	if speed > FAST or high > 1.2:
		if ball.linear_velocity.dot(out) < 0.0 and apart.length() < 0.3 * _scale + 0.45 + speed / 60.0:
			ball.linear_velocity = ball.linear_velocity.bounce(out)
			each.kicked = _course.clock
			_course.announce(self, &"shout", [_all.find(each), _course.dice.randi() % LINES.size()])
		return
	if int(_kicks.get(ball, 0)) >= MOST:
		return
	_kicks[ball] = int(_kicks.get(ball, 0)) + 1
	each.kicked = _course.clock
	var way := body.global_basis.z.rotated(Vector3.UP, deg_to_rad(_course.dice.randf_range(-28.0, 28.0)))
	var hard := clampf(speed * 1.1, _course.dice.randf_range(10.0, 14.0), FAST)
	ball.unsettle()
	ball.linear_velocity = way * hard + Vector3.UP * 2.2
	ball.angular_velocity = Vector3.UP.cross(way) * hard / ball.RADIUS
	_course.announce(self, &"shout", [_all.find(each), _course.dice.randi() % LINES.size()])


func shout(index: int, line: int) -> void:
	_kit.say(_all[index].body, LINES[line], float(_all[index].tall) * _scale + 0.7)
	_course.whoosh.emit(_all[index].body.global_position)
