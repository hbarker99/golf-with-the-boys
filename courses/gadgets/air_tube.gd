extends Node3D
## The office's air tube, sucking at the hole under it. Slow balls within `radius` are
## drawn in, up to `pull` metres a second each second. `high` is how far up its mouth is
## and `tall` how far it goes on. Little capsules go up it now and then.

var _course: Course
var _radius := 2.6
var _pull := 3.0
var _high := 3.4
var _tall := 26.0
var _posts: Array[MeshInstance3D] = []


func setup(piece: Piece) -> void:
	_course = piece.course
	_radius = piece.number("radius", _radius)
	_pull = piece.number("pull", _pull)
	_high = piece.number("high", _high)
	_tall = piece.number("tall", _tall)
	var glass := Build.material(Color(0.6, 0.85, 0.95, 0.35))
	Build.mesh(self, Build.cylinder_mesh(2.3, 2.2, 1.3), Vector3.UP * (_high + 1.1), glass)
	Build.mesh(self, Build.cylinder_mesh(1.3, _tall), Vector3.UP * (_high + 2.2 + _tall / 2.0), glass)
	for i in 3:
		var post := Build.mesh(self, Build.cylinder_mesh(0.75, 2.0), Vector3.ZERO, Build.material([Color("e8744f"), Color("ffb958"), Color("3a7fd0")][i]))
		post.add_to_group("lamp")
		_posts.append(post)


func _physics_process(delta: float) -> void:
	for i in _posts.size():
		var up := fposmod(_course.clock * 0.22 + i * 0.37, 1.0)
		_posts[i].position = Vector3.UP * (_high + 2.4 + up * up * (_tall - 3.0))
		_posts[i].rotation.y = up * 9.0
	for node in get_tree().get_nodes_in_group("balls"):
		var ball := node as Ball
		if ball.held:
			continue
		var way := global_position - ball.global_position
		if way.y > 0.6 or way.y < -1.2:
			continue
		way.y = 0.0
		var far := way.length()
		if far < _radius and far > 0.2 and ball.linear_velocity.length() < 7.0:
			ball.unsettle()
			ball.linear_velocity += way / far * _pull * delta
			ball.linear_velocity *= 1.0 - 0.7 * delta
