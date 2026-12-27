extends Node3D
## The trebuchet at the end of the wall, in plain blocks. It throws towards its own +x, which
## is the cathedral. `sling` is where the flag stands, [x, y, z] in the game's metres: the
## ropes run to there. The arm turns on `arm`, and the box of stones hangs from its short
## end, so that a ride can swing them: see `aim`. Nothing here can be hit, except its feet.

const OAK := Color("8a5a33")
const IRON := Color("4b4d52")
const AXLE := 8.2
const LONG := 11.5
const SHORT := 3.0
## How far the arm leans while it waits: its long end down over the platform behind it, high
## enough for a ball to roll below.
const READY := -0.6

var arm := Node3D.new()
var box := Node3D.new()
## The leather that everybody lands in, which goes with the ropes.
var leather := Node3D.new()

var _ropes: Array[MeshInstance3D] = []


func setup(piece: Piece) -> void:
	var wood := Build.material(OAK)
	var iron := Build.material(IRON)
	for z: float in [-1.7, 1.7]:
		for x: float in [-1.0, 1.0]:
			var leg := Build.mesh(self, Build.box_mesh(Vector3(0.6, 8.9, 0.6)), Vector3(x * 1.75, AXLE / 2.0, z), wood)
			leg.rotation.z = x * 0.40
		var foot := StaticBody3D.new()
		add_child(foot)
		foot.position = Vector3(0, 0.35, z)
		Build.mesh(foot, Build.box_mesh(Vector3(9.0, 0.7, 0.8)), Vector3.ZERO, wood)
		Build.collision(foot, Build.box_shape(Vector3(9.0, 0.7, 0.8)))
	Build.mesh(self, Build.cylinder_mesh(0.28, 4.4), Vector3(0, AXLE, 0), iron).rotation.x = PI / 2.0
	arm.position.y = AXLE
	add_child(arm)
	# Along -x is the long end.
	Build.mesh(arm, Build.box_mesh(Vector3(LONG + SHORT, 0.7, 0.7)), Vector3((SHORT - LONG) / 2.0, 0, 0), wood)
	for x: float in [-LONG + 0.4, -LONG / 2.0, SHORT - 0.3]:
		Build.mesh(arm, Build.box_mesh(Vector3(0.35, 0.82, 0.82)), Vector3(x, 0, 0), iron)
	box.position.x = SHORT
	arm.add_child(box)
	Build.mesh(box, Build.box_mesh(Vector3(2.6, 2.3, 2.4)), Vector3(0, -1.9, 0), wood)
	Build.mesh(box, Build.box_mesh(Vector3(0.3, 1.4, 0.3)), Vector3(0, -0.5, 0), iron)
	add_child(leather)
	leather.position = Piece.to_vector(piece.data.get("sling"), piece.position) - piece.position
	for i in 2:
		_ropes.append(Build.mesh(self, Build.cylinder_mesh(0.08, 1.0), Vector3.ZERO, Build.material(Color("d8c08a"))))
	aim(READY)


## Leans the arm. The box always hangs straight down, and the ropes follow the leather.
func aim(lean: float) -> void:
	arm.rotation.z = -lean
	box.rotation.z = lean
	var tip := arm.position + arm.basis * Vector3(-LONG, 0, 0)
	for i in 2:
		var end := leather.position + Vector3(1.0, 0.15, 3.2 * (i * 2 - 1))
		var rope := _ropes[i]
		var way := end - tip
		rope.position = (tip + end) / 2.0
		rope.basis = Basis(Quaternion(Vector3.UP, way.normalized())).scaled_local(Vector3(1, way.length(), 1))
