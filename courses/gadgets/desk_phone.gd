extends StaticBody3D
## A desk phone. When something sets it off it rings, and everything on the desk near it
## hops about, a little towards `towards` ([x, z] in the course). `size` is how wide, high
## and deep it is, `rings` how many times it rings and `reach` how far away it is felt.

const RING := 0.9
const REST := 0.7

var _course: Course
var _reach := 9.0
var _rings := 5
var _towards := Vector3.ZERO
var _began := -1000.0
var _beat := -1
var _handset := Node3D.new()
var _sound := AudioStreamPlayer3D.new()


func setup(piece: Piece) -> void:
	_course = piece.course
	var size := piece.size(Vector3(8, 1.6, 7.6))
	_reach = piece.number("reach", _reach)
	_rings = int(piece.number("rings", _rings))
	var to: Array = piece.data.get("towards", [0, 0])
	_towards = Vector3(to[0], 0, to[1])
	Build.collision(self, Build.box_shape(size), Vector3.UP * size.y / 2.0)
	Build.mesh(self, Build.box_mesh(size), Vector3.UP * size.y / 2.0, Build.material(piece.color("ffe9c4")))
	_handset.position = Vector3(0, size.y, -size.z * 0.28)
	add_child(_handset)
	Build.mesh(_handset, Build.box_mesh(Vector3(size.x * 0.95, 0.7, 1.4)), Vector3.UP * 0.7, Build.material(Color("e8744f")))
	for side: float in [-1.0, 1.0]:
		Build.mesh(_handset, Build.cylinder_mesh(1.0, 0.7), Vector3(side * size.x * 0.4, 0.35, 0), Build.material(Color("e8744f")))
	for i in 12:
		Build.mesh(self, Build.box_mesh(Vector3(0.75, 0.2, 0.6)), Vector3((i % 4 - 1.5) * 1.1, size.y + 0.1, size.z * (0.05 + 0.13 * (i / 4))), Build.material(Color("fff8e6")))
	_sound.stream = _bell()
	_sound.unit_size = 16.0
	add_child(_sound)


## The last floppy disk calls this.
func trigger() -> void:
	_course.announce(self, &"ring", [_course.clock])


func ring(when: float) -> void:
	_began = when
	_beat = -1


func _physics_process(_delta: float) -> void:
	var since := _course.clock - _began
	var beat := int(since / (RING + REST))
	if since < 0.0 or beat >= _rings:
		_handset.rotation = Vector3.ZERO
		_handset.position.y = move_toward(_handset.position.y, 1.6, 0.05)
		return
	var ringing := fmod(since, RING + REST) < RING
	_handset.rotation.z = sin(since * 70.0) * 0.07 if ringing else 0.0
	_handset.rotation.y = sin(since * 53.0) * 0.05 if ringing else 0.0
	if beat != _beat:
		_beat = beat
		_sound.play()
		for body in get_tree().get_nodes_in_group("balls"):
			var ball := body as Ball
			if ball == null or ball.held or not ball.grounded:
				continue
			var from := ball.global_position - global_position
			if from.length() > _reach or absf(from.y) > 1.5:
				continue
			var way := (_towards - ball.global_position).slide(Vector3.UP)
			ball.linear_velocity += way.limit_length(1.0) * 1.6 + Vector3.UP * 2.2
			ball.unsettle()


func _bell() -> AudioStreamWAV:
	var rate := 22050
	var count := int(RING * rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / rate
		var tone := sin(TAU * 1050.0 * t) + 0.6 * sin(TAU * 1320.0 * t) + 0.3 * sin(TAU * 2640.0 * t)
		var loud := (0.55 + 0.45 * signf(sin(TAU * 22.0 * t))) * minf(1.0, (RING - t) * 8.0)
		data.encode_s16(i * 2, int(tone * loud * 6500.0))
	var made := AudioStreamWAV.new()
	made.format = AudioStreamWAV.FORMAT_16_BITS
	made.mix_rate = rate
	made.data = data
	return made
