extends Node3D
## Drop targets, one for each letter of `word`. A ball knocks a letter down and it stays
## down for everyone. Once they are all down it triggers the piece called `target`.
## `gap` is how far apart their middles are, and `size` how big each one is.

const COLORS: Array[Color] = [Color("ff4fa0"), Color("ff8a2a"), Color("ffd21f"), Color("5dff6a"), Color("2fd8ff")]

var _course: Course
var _target := ""
var _up := 0
var _sinking: Array[Node3D] = []
var _high := 2.0


func setup(piece: Piece) -> void:
	_course = piece.course
	_target = str(piece.data.get("target", ""))
	var word := str(piece.data.get("word", "LUCKY"))
	var gap := piece.number("gap", 3.2)
	var size := piece.size(Vector3(2.7, 2.0, 0.5))
	_high = size.y
	_up = word.length()
	for i in word.length():
		var body := StaticBody3D.new()
		body.position = Vector3((i - (word.length() - 1) / 2.0) * gap, 0, 0)
		add_child(body)
		Build.collision(body, Build.box_shape(size), Vector3.UP * size.y / 2.0)
		Build.mesh(body, Build.box_mesh(size), Vector3.UP * size.y / 2.0, Build.material(COLORS[i % COLORS.size()], 0.45))
		var letter := Label3D.new()
		letter.text = word[i]
		letter.font_size = 200
		letter.pixel_size = 0.0085
		letter.outline_size = 30
		letter.position = Vector3(0, size.y / 2.0, size.z / 2.0 + 0.03)
		body.add_child(letter)
		var area := Build.area(body, Vector3(0, size.y / 2.0, 0.25), Build.box_shape(Vector3(size.x - 0.1, size.y, size.z + 0.35)))
		area.body_entered.connect(_on_hit.bind(body))
	set_physics_process(false)


func _on_hit(who: Node3D, letter: StaticBody3D) -> void:
	if not who is Ball or letter in _sinking:
		return
	_sinking.append(letter)
	_up -= 1
	set_physics_process(true)
	if _up == 0:
		_course.trigger(_target)


## Slow enough to start with that the ball bounces off it first.
func _physics_process(delta: float) -> void:
	for letter in _sinking:
		letter.position.y = move_toward(letter.position.y, -_high - 0.1, delta * (0.4 - letter.position.y * 4.0))
