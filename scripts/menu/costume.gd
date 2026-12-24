class_name Costume
extends Node3D
## Dresses a ball that is being played with. The skin turns with the ball. The hat
## stays the right way up whatever the ball is doing, and the trail follows behind.

const PUFFS := 45.0
## Slower than this leaves nothing behind.
const PACE := 1.2

var _ball: Ball
var _look := {}
var _bits: Bits
var _hat: Node3D
var _whirl: Node3D
var _heading := Vector3.BACK
var _owed := 0.0


static func put_on(ball: Ball, look: Dictionary, bits: Bits) -> Costume:
	# Only one set of clothes at a time.
	for old in ball.get_children():
		if old is Costume:
			old.queue_free()
	var made := Costume.new()
	made._ball = ball
	made._look = look
	made._bits = bits
	ball.add_child(made)
	return made


func _ready() -> void:
	top_level = true
	# Costs nothing in the game's own sums: only what you see is changed.
	var body := _ball.visual() as MeshInstance3D
	body.material_override = Looks.skin(_look)
	for each in body.get_children():
		(each as Node3D).visible = false
	_hat = Looks.hat(_look.hat)
	if _hat:
		add_child(_hat)
		_whirl = _hat.find_child("whirl", true, false)
	_follow(1.0)


func _process(delta: float) -> void:
	_follow(minf(1.0, delta * 6.0))
	if _whirl:
		_whirl.rotate_object_local(Vector3.UP, delta * (4.0 + _ball.linear_velocity.length()))
	var speed := _ball.linear_velocity.length()
	if _look.trail == "None" or _ball.held or speed < PACE or not is_visible_in_tree():
		_owed = 0.0
		return
	# Fast balls leave more, so that paint has no gaps in it.
	_owed = minf(_owed + delta * maxf(PUFFS, speed * (8.0 if _look.trail in ["Paint", "Loo roll"] else 3.0)), 12.0)
	var back := _ball.linear_velocity * delta
	var many := int(_owed)
	for i in many:
		_owed -= 1.0
		if _look.trail in ["Paint", "Loo roll"] and not _ball.grounded:
			continue
		Looks.trail(_bits, _look, global_position - back * i / many, _ball.up, _ball.linear_velocity, Ball.RADIUS)


func _follow(share: float) -> void:
	var up := _ball.up.normalized()
	var way := _ball.linear_velocity.slide(up)
	if way.length() > 0.5:
		_heading = _heading.slerp(way.normalized(), share) if _heading.dot(way.normalized()) > -0.95 else way.normalized()
	var ahead := _heading.slide(up)
	if ahead.length() < 0.05:
		ahead = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK)
	# Hats are made facing +z.
	global_transform = Transform3D(Basis.looking_at(-ahead.normalized(), up).scaled(Vector3.ONE * Ball.RADIUS), _ball.global_position)
