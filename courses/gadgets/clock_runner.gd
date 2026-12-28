extends Node3D
## Somebody running the whole way down the marble run, over the bridge, and back up again. It
## goes with clock_run.gd, in the same place, and borrows its runner (`who`) from the `guests`
## piece, which has to come first and lend them: see lincoln_guests.gd. Without that private
## model there is nobody, and this gadget does nothing.
##
## Any rolling ball they reach gets booted the way they're going: on down on the way down, and
## a little way back up on the way up, once, after which they jump over it. They're never
## solid, so nothing can get stuck behind them. A ball lying still is jumped over too, and so
## is every ball on the landings and the bridge.
## How far along they are comes from the clock alone, and they always cross the bridge while the
## pendulum is out to one side. They do step over to meet a ball that comes by.

const SCALE := 1.6
const REACH := 0.95
## How hard the boot is, going down and going up.
const DOWN := Vector2(10.0, 14.0)
const UP := 6.0
## Too quick for anyone's foot.
const FAST := 21.0
const QUIET := 6.0
const JUMP := 0.7
## How far they step to the side for a ball, and how near it has to be first.
const ASIDE := 1.7
const NOTICE := 10.0
## The least time spent at each end, jogging on the spot.
const PUFF := 1.6

var _course: Course
var _run: GDScript
var _who := ""
var _speed := 5.5
var _size := 1.25
var _tall := 3.0
var _path := Curve3D.new()
var _long := 0.0
## When they set off back up, when they get back, and when it all starts again.
var _turned := 0.0
var _home := 0.0
var _cycle := 1.0
var _late := 0.0
var _body: Node3D
var _look: ShaderMaterial
var _lines: Array = []
var _heard := 0
var _said := -99.0
var _over := -9.0
var _aside := 0.0
## The balls that have had their boot on the way up. They can have another once they lie still.
var _booted := {}


func setup(piece: Piece) -> void:
	_course = piece.course
	_run = _course.gadget("clock_run.gd")
	_who = str(piece.data.get("who", "power_walker"))
	_speed = piece.number("speed", 5.5)
	_size = piece.number("size", 1.25)
	var guests := _course.pieces.get("guests") as Piece
	if guests == null or guests.get_child_count() == 0:
		return
	var from := guests.get_child(0)
	var lent: Variant = from.get("lent")
	if not lent is Dictionary or not lent.has(_who):
		return
	var said: Variant = from.get("_lines")
	if said is Dictionary:
		_lines = said.get(_who, [])
	_plan(piece.number("period", 4.8))
	var shape: Mesh = lent[_who]
	var size := shape.get_aabb().size.y
	_tall = size * SCALE * _size
	# The walk that everyone has, with a lot more effort in it.
	var walk: String = _course.gadget("lincoln_guests.gd").WALK
	for more: Array in [["* leg * 0.75", "* leg * 1.5"], ["-now * 0.50", "-now * 0.66"], ["now * 0.75", "now * 1.15"], ["0.014 * abs", "0.045 * abs"], ["smoothstep(0.53, 0.46, at.y)", "smoothstep(0.52, 0.40, at.y)"]]:
		walk = walk.replace(more[0], more[1])
	_look = ShaderMaterial.new()
	_look.shader = Shader.new()
	_look.shader.code = walk
	_look.set_shader_parameter("tall", size)
	_body = Node3D.new()
	add_child(_body)
	Build.mesh(_body, shape, Vector3.ZERO, _look).scale = Vector3.ONE * SCALE * _size
	_move()


func _plan(period: float) -> void:
	var middle: float = _run.SIDE / 2.0
	var landing: float = _run.LAP * 2.0 + middle
	var beyond: float = _run.LAP * 2.5 + middle
	var s := 4.0
	while s < landing - 2.0:
		_path.add_point(_run.place(s))
		s += 0.8
	_path.add_point(Vector3(-0.5, _run.LANDING, 8.4))
	for z: float in [7.4, 0.0, -7.4]:
		_path.add_point(Vector3(0, _run.LANDING, z))
	_path.add_point(Vector3(-0.5, _run.LANDING, -8.4))
	s = beyond + 2.0
	while s < _run.LAST.y - 3.0:
		_path.add_point(_run.place(s))
		s += 0.8
	_long = _path.get_baked_length()
	# The pendulum is furthest out twice in every period. Wait at the ends for as long as it
	# takes to be on the bridge just then, both ways.
	var swing := period / 2.0
	var there := _path.get_closest_offset(Vector3(0, _run.LANDING, 0)) / _speed
	var way := _long / _speed
	_turned = way + PUFF
	_turned += fposmod(there - (_turned + way - there), swing)
	_home = _turned + way
	_cycle = ceilf((_home + PUFF) / swing) * swing
	_late = fposmod(swing / 2.0 - there, swing)


## How far along they are, and 1 going down or -1 going up.
func _whereabouts() -> Vector2:
	var now := fposmod(_course.clock - _late, _cycle)
	if now < _turned:
		return Vector2(minf(now * _speed, _long), 1.0)
	return Vector2(maxf(_long - (now - _turned) * _speed, 0.0), -1.0)


func _move() -> void:
	var here := _whereabouts()
	var at := _path.sample_baked(here.x)
	var way := (_path.sample_baked(minf(here.x + 0.7, _long)) - _path.sample_baked(maxf(here.x - 0.7, 0.0))) * here.y
	var face := atan2(way.x, way.z)
	# Turns round on the spot at the ends.
	var now := fposmod(_course.clock - _late, _cycle)
	if now < _turned:
		face += PI * smoothstep(_turned - 0.7, _turned, now)
	else:
		face += PI * smoothstep(_cycle - 0.7, _cycle, now)
	var hop := sin(clampf((_course.clock - _over) / JUMP, 0.0, 1.0) * PI) if _course.clock >= _over else 0.0
	_body.position = at + _across(here.x) * _aside + Vector3.UP * hop * 1.1
	_body.rotation = Vector3(0.12, face, 0)
	_look.set_shader_parameter("stride", _course.clock * _speed / (_tall * 1.05) * TAU)


## To the outside of the run, when it isn't the bridge.
func _across(along: float) -> Vector3:
	var way := _path.sample_baked(minf(along + 0.7, _long)) - _path.sample_baked(maxf(along - 0.7, 0.0))
	return Vector3(-way.z, 0, way.x).normalized()


func _physics_process(delta: float) -> void:
	if _body == null:
		return
	_move()
	var here := _whereabouts()
	var way := (_path.sample_baked(minf(here.x + 0.7, _long)) - _path.sample_baked(maxf(here.x - 0.7, 0.0))).normalized() * here.y
	var across := _across(here.x)
	var want := 0.0
	var nearest := NOTICE
	# On the landings and the bridge it's hard enough as it is, so everyone gets jumped over.
	var fair := absf(_path.sample_baked(here.x).y - _run.LANDING) < 0.6
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		if ball.held or not ball.visible:
			continue
		var speed := ball.linear_velocity.length()
		if ball.settled or speed < 0.15:
			_booted.erase(ball)
		var apart := to_local(ball.global_position) - _path.sample_baked(here.x)
		if absf(apart.y) > 2.6:
			continue
		apart.y = 0.0
		if apart.length() < nearest and not ball.settled and not _booted.has(ball):
			nearest = apart.length()
			want = clampf(apart.dot(across), -ASIDE, ASIDE)
		apart -= across * _aside
		var far := apart.length()
		if ball.settled or speed < 0.15 or _booted.has(ball) or fair:
			if far < _speed * JUMP * 0.5 + 0.4 and apart.dot(way) > 0.0:
				_jump()
			continue
		if far > REACH * _size or speed > FAST or _course.clock - _over < JUMP and _course.clock >= _over:
			continue
		_booted[ball] = true
		var aim := (global_basis * way).rotated(Vector3.UP, deg_to_rad(_course.dice.randf_range(-9.0, 9.0)))
		ball.unsettle()
		ball.linear_velocity = aim * (clampf(speed * 1.1, DOWN.x, DOWN.y) if here.y > 0.0 else UP) + Vector3.UP * 0.4
		ball.angular_velocity = Vector3.UP.cross(aim) * ball.linear_velocity.length() / Ball.RADIUS
		if absf(_course.clock - _said) > QUIET:
			_said = _course.clock
			_course.announce(self, &"shout", [_heard])
			_heard += 1
		else:
			_course.announce(self, &"boot", [])
	if fair:
		want = 0.0
	_aside = move_toward(_aside, want, delta * 8.0)


func _jump() -> void:
	if absf(_course.clock - _over) > JUMP * 1.4:
		_over = _course.clock


func boot() -> void:
	_course.whoosh.emit(_body.global_position)


func shout(turn: int) -> void:
	boot()
	if _lines.is_empty():
		return
	var words := Label3D.new()
	words.text = str(_lines[turn % _lines.size()])
	words.font_size = 64
	words.outline_size = 18
	words.pixel_size = 0.0085
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.position = Vector3(0, _tall + 0.6, 0)
	_body.add_child(words)
	var gone := words.create_tween()
	gone.tween_interval(2.6)
	gone.tween_property(words, "modulate:a", 0.0, 0.4)
	gone.parallel().tween_property(words, "outline_modulate:a", 0.0, 0.4)
	gone.tween_callback(words.queue_free)
