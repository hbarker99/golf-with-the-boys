extends Node3D
## A buoy out in space that you aim at. It lights up while a ball waiting on the
## planet called `planet` has been carried to the right place to be hit towards it:
## between the two angles in `window`, in degrees round the planet's middle, seen from
## the side (0 is straight ahead towards -z, 90 is the top). `side` is how far off the
## middle line the ball may be, in metres.

var _course: Course
var _planet := ""
var _window := Vector2(0, 0)
var _side := 2.5
var _lamp: MeshInstance3D
var _ring: MeshInstance3D
var _dim: Material
var _lit: Material


func setup(piece: Piece) -> void:
	_course = piece.course
	_planet = str(piece.data.get("planet", ""))
	var window: Array = piece.data.get("window", [0, 0])
	_window = Vector2(window[0], window[1])
	_side = piece.number("side", 2.5)
	var color := piece.color("ffd23f")
	_dim = Build.material(color.darkened(0.55))
	_lit = Build.material(color, 1.6)
	var ring := TorusMesh.new()
	ring.inner_radius = 1.5
	ring.outer_radius = 1.9
	_ring = Build.mesh(self, ring, Vector3.ZERO, _dim)
	_lamp = Build.mesh(self, Build.sphere_mesh(0.7), Vector3.ZERO, _dim)


func _physics_process(_delta: float) -> void:
	var look := _lit if _ready_to_hit() else _dim
	_lamp.material_override = look
	_ring.material_override = look


func _ready_to_hit() -> bool:
	if not _course.pieces.has(_planet):
		return false
	var planet: Piece = _course.pieces[_planet]
	var reach := planet.number("radius", 1.0) + 1.0
	for ball: Ball in get_tree().get_nodes_in_group("balls"):
		var out := ball.global_position - planet.global_position
		if not ball.settled or out.length() > reach or absf(out.x) > _side:
			continue
		var angle := rad_to_deg(atan2(out.y, -out.z))
		if angle >= _window.x and angle <= _window.y:
			return true
	return false
