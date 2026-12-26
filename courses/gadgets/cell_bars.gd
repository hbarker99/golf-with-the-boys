extends StaticBody3D
## A row of iron bars. `at` is the floor under the middle and it runs along its own x:
## `size` is how wide and tall it is. With a `door` speed it is a door, which any ball
## going at least that fast knocks flat, for everyone; slower ones fit between its bars
## or bounce off them. Without, the bars are too close together to get through (`gap`,
## from one to the next). With a `fuse`, [x, y, z, reach],
## an explosion within reach of that spot brings it down instead, towards its own +z.

var _speed := 0.0
var _fuse: Array = []
var _down := false
var _bars: Node3D
var _course: Course


func setup(piece: Piece) -> void:
	_course = piece.course
	_speed = piece.number("door", 0.0)
	_fuse = piece.data.get("fuse", [])
	var size := piece.size(Vector3(4, 6, 0.4))
	var bones: RefCounted = piece.course.gadget("bones.gd").new()
	_bars = Node3D.new()
	add_child(_bars)
	var half := Vector3(size.x / 2.0, 0, 0)
	# A ball is 0.32 across and a bar 0.26, so you can see whether it fits.
	var gap := piece.number("gap", 0.9 if _speed > 0.0 else 0.5)
	bones.bars(_bars, -half, half, size.y, gap)
	if _speed > 0.0:
		var count := maxi(1, int(size.x / gap))
		var bar := CylinderShape3D.new()
		bar.radius = 0.13
		bar.height = size.y
		for i in count + 1:
			Build.collision(self, bar, Vector3(size.x * (float(i) / count - 0.5), size.y / 2.0, 0))
	else:
		Build.collision(self, Build.box_shape(size), Vector3.UP * size.y / 2.0)
	if _fuse.size() == 4:
		_course.boom.connect(_on_boom)
	if _speed <= 0.0:
		return
	bones.box(_bars, Vector3(size.x / 2.0 - 0.5, size.y * 0.45, 0), Vector3(0.9, 1.1, 0.5), Color("c9a040"), "metal")
	# Reaches out in front, so that the door is gone before the ball gets to it.
	var area := Build.area(self, Vector3(0, 1.0, 0), Build.box_shape(Vector3(size.x, 2.0, 3.0)))
	area.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _down or not body is Ball or body.held:
		return
	var through: float = body.linear_velocity.dot(global_basis.z)
	if absf(through) < _speed:
		return
	body.linear_velocity *= 0.8
	_fall(signf(through))


func _on_boom(at: Vector3, explosive: bool) -> void:
	if explosive and not _down and at.distance_to(Vector3(_fuse[0], _fuse[1], _fuse[2])) < float(_fuse[3]):
		_fall.call_deferred(1.0)


func _fall(way: float) -> void:
	_down = true
	for shape: CollisionShape3D in find_children("*", "CollisionShape3D", false, false):
		shape.set_deferred("disabled", true)
	_course.boom.emit(global_position, false)
	var fall := create_tween()
	fall.tween_property(_bars, "rotation_degrees:x", (88.0 if _fuse.is_empty() else 170.0) * way, 0.35 if _fuse.is_empty() else 0.9).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	fall.parallel().tween_property(_bars, "position:y", 0.06, 0.35)
