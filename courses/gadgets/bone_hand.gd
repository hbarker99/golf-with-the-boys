extends AnimatableBody3D
## A giant's bony hand that reaches up out of the lava to make a ramp, holds
## still, shakes and sinks again. `at`, `turn` and `size` are the slab you roll on,
## which climbs towards its own -z. It is up for all but `gone` seconds of every
## `period`, and sinks `deep` metres straight down.

const RISE := 0.9
const SINK := 0.7
const WARN := 1.0

var _period := 8.0
var _gone := 5.0
var _deep := 9.5
var _time := 0.0
var _down := Vector3.DOWN
var _bones: Node3D


func setup(piece: Piece) -> void:
	_period = maxf(4.0, piece.number("period", 8.0))
	_gone = clampf(piece.number("gone", 5.0), RISE + SINK, _period - WARN)
	_deep = piece.number("deep", 9.5)
	_down = piece.basis.inverse() * Vector3.DOWN
	var slab := piece.size(Vector3(3.4, 0.5, 10.4))
	Build.collision(self, Build.box_shape(slab))
	_bones = Node3D.new()
	add_child(_bones)
	# The model is made for a slab of 3.4 x 0.5 x 10.4.
	var shape := _load_model(piece.course.gadget_folder.path_join("../models/graveyard-hand.glb").simplify_path())
	var look := Build.mesh(_bones, shape if shape else Build.box_mesh(slab), Vector3.ZERO, Build.material(Color.WHITE if shape else Color("e8dcc6")))
	if shape:
		look.scale = Vector3(slab.x / 3.4, 1.0, slab.z / 10.4)
		look.set_meta("ps1", "painted")


func _load_model(path: String) -> Mesh:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		return null
	var scene := document.generate_scene(state)
	var shape: Mesh = null
	for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		shape = each.mesh
	scene.free()
	return shape


func _physics_process(delta: float) -> void:
	_time += delta
	var phase := fposmod(_time, _period)
	var held := _period - _gone
	var under := 0.0
	if phase > held:
		under = minf(smoothstep(0.0, SINK, phase - held), smoothstep(0.0, RISE, _period - phase))
	position = _down * _deep * under
	# Only the bones shake, so that a ball on them isn't thrown off.
	var shaking := phase > held - WARN and phase < held
	_bones.position = Vector3(sin(_time * 55.0), sin(_time * 43.0), 0) * (0.06 if shaking else 0.0)
