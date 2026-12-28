class_name ShowBall
extends Node3D
## A ball that is only there to be looked at, on the island behind the menus.

var radius := 1.0
var hat_holder := Node3D.new()
var body := MeshInstance3D.new()

var _hat_name := ""
var _whirl: Node3D


static func create(parent: Node, size: float) -> ShowBall:
	var made := ShowBall.new()
	made.radius = size
	made.scale = Vector3.ONE * size
	parent.add_child(made)
	return made


func _ready() -> void:
	var shape := SphereMesh.new()
	shape.radius = 1.0
	shape.height = 2.0
	shape.radial_segments = 48
	shape.rings = 24
	body.mesh = shape
	add_child(body)
	add_child(hat_holder)


func wear(look: Dictionary) -> void:
	body.material_override = Looks.skin(look)
	if look.hat == _hat_name:
		return
	_hat_name = look.hat
	_whirl = null
	for old in hat_holder.get_children():
		old.queue_free()
	var made := Looks.hat(look.hat)
	if made:
		hat_holder.add_child(made)
		_whirl = made.find_child("whirl", true, false)


func roll(by: Vector3) -> void:
	if by.length() > 0.00001:
		body.basis = Basis(Vector3.UP.cross(by).normalized(), by.length() / radius) * body.basis


func _process(delta: float) -> void:
	if _whirl and is_visible_in_tree():
		_whirl.rotate_object_local(Vector3.UP, delta * 9.0)
