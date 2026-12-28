extends Node3D
## Spinners spread over a pinball table, one for each letter of `word`. Go through one and
## it whirls round and lights up, for everyone, until the end of the hole. Once they are all
## lit it triggers the piece called `target`. `places` has a line for each letter:
## [x, z, turn in degrees]. `size` is the plate that spins. `row` is where the word is also
## spelled out, [x, z, turn, height], so that you can see what is still missing.

const COLORS: Array[Color] = [Color("ff4fa0"), Color("ff8a2a"), Color("ffd21f"), Color("5dff6a"), Color("2fd8ff")]
const DARK := Color("9a92d8")

var _course: Course
var _target := ""
var _left := 0
var _spinners: Array[Dictionary] = []
var _row: Node3D


func setup(piece: Piece) -> void:
	_course = piece.course
	_target = str(piece.data.get("target", ""))
	var word := str(piece.data.get("word", "LUCKY"))
	var places: Array = piece.data.get("places", [])
	var size := piece.size(Vector3(2.4, 1.5, 0.12))
	_left = mini(word.length(), places.size())
	var row: Array = piece.data.get("row", [0, 0, 0, 2])
	_row = Node3D.new()
	add_child(_row)
	_row.position = Vector3(row[0], row[3], row[1])
	_row.rotation_degrees.y = row[2]
	for i in _left:
		var frame := Node3D.new()
		add_child(frame)
		frame.position = Vector3(places[i][0], 0, places[i][1])
		frame.rotation_degrees.y = places[i][2]
		# The giant pinball rolls through the posts, or it would get wedged between them.
		var post := Build.material(Color("e8e0ff"), 0.2)
		var body := StaticBody3D.new()
		frame.add_child(body)
		body.add_to_group("steel_goes_through")
		var high := size.y + 0.55
		for side: float in [-1.0, 1.0]:
			var foot := Vector3(side * (size.x / 2.0 + 0.2), high / 2.0, 0)
			Build.collision(body, Build.cone_shape(0.12, high, 0.12), foot)
			Build.mesh(body, Build.cylinder_mesh(0.12, high), foot, post)
		var plate := Node3D.new()
		plate.position.y = 0.45 + size.y / 2.0
		frame.add_child(plate)
		var look := Build.material(DARK, 0.1)
		Build.mesh(plate, Build.box_mesh(size), Vector3.ZERO, look)
		for side: float in [-1.0, 1.0]:
			var letter := _letter(word[i], 0.0075)
			letter.position.z = side * (size.z / 2.0 + 0.02)
			letter.rotation.y = 0.0 if side > 0.0 else PI
			plate.add_child(letter)
		var lamp := _letter(word[i], 0.012)
		lamp.position.x = (i - (word.length() - 1) / 2.0) * 2.0
		lamp.modulate = DARK
		_row.add_child(lamp)
		var area := Build.area(frame, Vector3.UP * high / 2.0, Build.box_shape(Vector3(size.x, high, 0.5)))
		area.body_entered.connect(_on_through.bind(i))
		_spinners.append({"plate": plate, "look": look, "lamp": lamp, "lit": false, "spin": 0.6})


func _letter(text: String, pixel: float) -> Label3D:
	var made := Label3D.new()
	made.text = text
	made.font_size = 200
	made.pixel_size = pixel
	made.outline_size = 20
	return made


func _on_through(who: Node3D, i: int) -> void:
	if not who is Ball or who.held:
		return
	var it := _spinners[i]
	it.spin = clampf(who.linear_velocity.length() * 2.0, 8.0, 40.0)
	if it.lit:
		return
	it.lit = true
	it.look.albedo_color = COLORS[i % COLORS.size()]
	it.look.emission_enabled = true
	it.look.emission = COLORS[i % COLORS.size()]
	it.look.emission_energy_multiplier = 0.9
	it.lamp.modulate = COLORS[i % COLORS.size()]
	_left -= 1
	if _left == 0:
		_course.trigger(_target)


## They keep turning lazily, and wind down to that after a ball has been through.
func _physics_process(delta: float) -> void:
	for it in _spinners:
		it.spin = lerpf(it.spin, 0.6, 1.0 - exp(-delta * 0.9))
		it.plate.rotation.x -= it.spin * delta
	if _left == 0:
		_row.position.y = move_toward(_row.position.y, -3.0, delta * 2.0)
