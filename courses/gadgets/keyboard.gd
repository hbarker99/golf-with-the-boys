extends StaticBody3D
## A keyboard that balls can type on. Every key a ball rolls over goes down, and its letter
## turns up in the email on the screen. ENTER sends the email, and the ball with it.
##
## It lies along the piece's own negative z, with the Q end nearest. `size` is how wide,
## high and long it is. `screen` is where the middle of the writing goes, measured from the
## piece, and `screen_turn` which way it faces. ENTER throws the ball `throw` along and
## `lift` up. The case has sloping sides, so balls can roll on and off anywhere.

const ROWS := ["1234567890-=", "QWERTYUIOP[]", "ASDFGHJKL;'#", "ZXCVBNM,./<>"]
const COLUMNS := 15.0
const KEYS_UP := 0.2
const SKIRT := 0.75
## Letters on a line, and lines you can see.
const WIDE := 24
const TALL := 4
const REPEAT := 0.35

var _course: Course
var _size := Vector3(7.7, 0.55, 19.2)
var _throw := 15.0
var _lift := 9.0
var _keys: Array[MeshInstance3D] = []
## What each key types, and where it is: x, z, width, length.
var _types: Array[String] = []
var _places: Array[Vector4] = []
var _down: Array[float] = []
var _on := {}
var _area: Area3D
var _mail: Label3D
var _title: Label3D
var _typed := ""
var _sent := 0
var _hold := 0.0
var _click := AudioStreamPlayer3D.new()


func setup(piece: Piece) -> void:
	_course = piece.course
	_size = piece.size(_size)
	_throw = piece.number("throw", _throw)
	_lift = piece.number("lift", _lift)
	var half := Vector2(_size.x / 2.0, _size.z / 2.0)
	_slab(half + Vector2.ONE * SKIRT, half, 0.0, _size.y, Build.material(piece.color("ffe9c4")))
	# Balls roll along the tops of the keys, so that is what is solid.
	var inside := half - Vector2(0.35, 0.35)
	_slab(inside, inside - Vector2.ONE * KEYS_UP * 1.4, _size.y - 0.02, _size.y + KEYS_UP, null)
	var pitch := Vector2((inside.x * 2.0 - 0.3) / 5.0, (inside.y * 2.0 - 0.3) / COLUMNS)
	for row in 4:
		for i in 12:
			_key(ROWS[row][i], row, i + row * 0.33, 1.0, pitch, inside)
	for i in 2:
		_key("<" if i == 0 else "#", i, 12.0 + i * 0.33, 2.9 - i * 0.33, pitch, inside)
	_key("ENTER", 2.5, 12.99, 2.0, pitch, inside, 2.0)
	_key(" ", 4, 3.0, 7.0, pitch, inside)
	for i in 3:
		_key("", 4, i, 1.0, pitch, inside)
	for i in 5:
		_key("", 4, 10.0 + i, 1.0, pitch, inside)
	_area = Build.area(self, Vector3.UP * (_size.y + 0.6), Build.box_shape(Vector3(inside.x * 2.0, 1.0, inside.y * 2.0)))
	var at := Piece.to_vector(piece.data.get("screen"), Vector3(-11, 6, 0))
	var screen := Node3D.new()
	screen.position = at
	screen.rotation = Piece.to_vector(piece.data.get("screen_turn"), Vector3.ZERO) * PI / 180.0
	add_child(screen)
	_title = _words(screen, Vector3(-3.9, 2.95, 0.0), 58, Color.WHITE)
	_mail = _words(screen, Vector3(-3.9, 2.2, 0.0), 64, Color("20242c"))
	_mail.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_write()
	_click.stream = _tick()
	_click.unit_size = 10.0
	add_child(_click)


func _slab(foot: Vector2, top: Vector2, low: float, high: float, look: Material) -> void:
	var points := PackedVector3Array()
	for each: Vector3 in [Vector3(foot.x, low, 0), Vector3(top.x, high, 1)]:
		var z := foot.y if each.z == 0 else top.y
		for corner: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			points.append(Vector3(each.x * corner.x, each.y, z * corner.y))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	Build.collision(self, shape)
	if look == null:
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for k: int in [4, 6, 5, 4, 7, 6, 0, 5, 1, 0, 4, 5, 1, 6, 2, 1, 5, 6, 2, 7, 3, 2, 6, 7, 3, 4, 0, 3, 7, 4]:
		tool.add_vertex(points[k])
	tool.generate_normals()
	Build.mesh(self, tool.commit(), Vector3.ZERO, look)


func _key(type: String, row: float, column: float, long: float, pitch: Vector2, inside: Vector2, rows := 1.0) -> void:
	var wide := pitch.x * rows
	var at := Vector3(-inside.x + 0.15 + (row + 0.5) * pitch.x, _size.y + KEYS_UP / 2.0, inside.y - 0.15 - (column + long / 2.0) * pitch.y)
	var size := Vector3(wide - 0.12, KEYS_UP, long * pitch.y - 0.12)
	var special := type == "" or type.length() > 1
	var key := Build.mesh(self, Build.box_mesh(size), at, Build.material(Color("ffb958") if special else Color("fff8e6")))
	if type.strip_edges() != "":
		var letter := Label3D.new()
		letter.text = type
		letter.font_size = 96
		letter.pixel_size = 0.0062
		letter.outline_size = 0
		letter.modulate = Color("24384f")
		letter.position.y = KEYS_UP / 2.0 + 0.012
		letter.rotation = Vector3(-PI / 2.0, -PI / 2.0, 0)
		key.add_child(letter)
	_keys.append(key)
	_types.append(type)
	_places.append(Vector4(at.x, at.z, wide, long * pitch.y))
	_down.append(0.0)


func _words(on: Node3D, at: Vector3, size: int, color: Color) -> Label3D:
	var made := Label3D.new()
	made.font_size = size
	made.pixel_size = 0.0088
	made.outline_size = 0
	made.modulate = color
	made.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.position = at
	made.double_sided = false
	on.add_child(made)
	return made


func _physics_process(delta: float) -> void:
	_hold = maxf(0.0, _hold - delta)
	for body in _area.get_overlapping_bodies():
		var ball := body as Ball
		if ball == null or ball.held:
			continue
		var at := to_local(ball.global_position)
		var key := _under(at) if at.y < _size.y + KEYS_UP + Ball.RADIUS * 1.6 else -1
		var before: Array = _on.get(ball.get_instance_id(), [-1, 0.0])
		if key < 0:
			_on.erase(ball.get_instance_id())
			continue
		if _types[key] == "ENTER":
			var way := -global_basis.z
			ball.linear_velocity = way * _throw + Vector3.UP * _lift
			ball.angular_velocity = Vector3.UP.cross(way) * _throw / Ball.RADIUS
			ball.unsettle()
			_on.erase(ball.get_instance_id())
			_course.announce(self, &"send", [key])
		elif key != before[0] or _course.clock - before[1] > REPEAT:
			# A ball that stops on a key leans on it.
			_on[ball.get_instance_id()] = [key, _course.clock]
			_course.announce(self, &"press", [key])


func _under(at: Vector3) -> int:
	for i in _places.size():
		var place := _places[i]
		if absf(at.x - place.x) <= place.z / 2.0 and absf(at.z - place.y) <= place.w / 2.0:
			return i
	return -1


func press(key: int) -> void:
	_down[key] = 1.0
	_click.position = _keys[key].position
	_click.pitch_scale = 0.9 + 0.2 * fposmod(key * 0.37, 1.0)
	_click.play()
	if _types[key] == "" or _hold > 0.0:
		return
	_typed = (_typed + _types[key].to_lower()).right(WIDE * TALL)
	_write()


func send(key: int) -> void:
	_down[key] = 1.0
	_click.position = _keys[key].position
	_click.play()
	_course.whoosh.emit(_keys[key].global_position)
	_sent += 1
	_typed = ""
	_title.text = "SENT"
	_mail.text = "\nYour message was sent to:\n\n   EVERYONE"
	_hold = 4.0


func _write() -> void:
	_title.text = "Re: ".repeat(mini(3 + _sent, 7)) + ("Quick question" if _sent < 3 else "Quick...")
	var lines := "Hi all,\n\nJust circling back on this\n"
	for i in range(0, maxi(_typed.length(), 1), WIDE):
		lines += _typed.substr(i, WIDE) + ("_" if i + WIDE >= _typed.length() else "") + "\n"
	_mail.text = lines + "\nKind regards\nGolf"


func _process(delta: float) -> void:
	var written := _hold <= 0.0 and _title.text == "SENT"
	if written:
		_write()
	for i in _keys.size():
		if _down[i] > 0.0:
			_down[i] = maxf(0.0, _down[i] - delta * 3.0)
			_keys[i].position.y = _size.y + KEYS_UP / 2.0 - KEYS_UP * 0.75 * smoothstep(0.0, 0.6, _down[i])


func _tick() -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(1200)
	var dice := RandomNumberGenerator.new()
	for i in 600:
		data.encode_s16(i * 2, int(dice.randf_range(-1.0, 1.0) * exp(-i / 70.0) * 11000.0))
	var made := AudioStreamWAV.new()
	made.format = AudioStreamWAV.FORMAT_16_BITS
	made.mix_rate = 22050
	made.data = data
	return made
