class_name Course
extends Node3D
## Builds a course from its file, and when the file changes rebuilds only the
## pieces that are different, so the rest of the mess stays as you left it.

signal ball_holed(ball: Ball)
signal boom(at: Vector3, explosive: bool)
signal cannon_fired(at: Vector3)
signal problem(text: String)

var data := {}
var pieces := {}
## The folder that gadget code is read from.
var gadget_folder := ""

var _gadgets := {}


func _ready() -> void:
	Surfaces.clear()
	Crate.clear_pieces()


## Returns the ids of the pieces that were added, changed or removed.
func apply(new_data: Dictionary) -> PackedStringArray:
	data = new_data
	var changed := PackedStringArray()
	var wanted := {}
	for each: Dictionary in new_data.get("pieces", []):
		wanted[each.id] = each
	for id: String in pieces.keys():
		if not wanted.has(id):
			remove_piece(id)
			changed.append(id)
	for id: String in wanted:
		if pieces.has(id):
			if pieces[id].data == wanted[id]:
				continue
			remove_piece(id)
		add_piece(wanted[id])
		changed.append(id)
	return changed


func add_piece(from: Dictionary) -> Piece:
	if pieces.has(from.id):
		remove_piece(from.id)
	var piece := Piece.make(from, self)
	add_child(piece)
	pieces[from.id] = piece
	piece.build()
	return piece


func remove_piece(id: String) -> void:
	var piece: Piece = pieces[id]
	pieces.erase(id)
	Surfaces.remove_zone(id)
	remove_child(piece)
	piece.queue_free()


## Rebuild whatever uses gadget code, after that code has changed.
func refresh_gadgets() -> void:
	_gadgets.clear()
	for piece: Piece in pieces.values():
		if piece.data.get("type") == "script":
			add_piece(piece.data)


func gadget(file: String) -> GDScript:
	if not _gadgets.has(file):
		var made: GDScript = null
		var path := gadget_folder.path_join(file)
		if file.is_valid_filename() and FileAccess.file_exists(path):
			made = GDScript.new()
			made.source_code = FileAccess.get_file_as_string(path)
			if made.reload() != OK:
				made = null
		_gadgets[file] = made
	return _gadgets[file]


func area() -> Rect2:
	var edges: Array = data.get("area", [-60, -60, 120, 120])
	return Rect2(edges[0], edges[1], edges[2], edges[3])


func lost_below() -> float:
	return data.get("lost_below", -8.0)


func spot_count() -> int:
	return data.get("spots", []).size()


## A place to start from: name, position and the direction to face in degrees.
func spot(index: int) -> Dictionary:
	var all: Array = data.get("spots", [])
	if all.is_empty():
		return {"name": "Start", "at": Vector3(0, 0.3, 0), "yaw": 0.0}
	var found: Array = all[posmod(index, all.size())]
	return {"name": found[0], "at": Piece.to_vector(found[1], Vector3.ZERO), "yaw": float(found[2])}


## What you would hit looking from `from` along `way`: {"piece", "at", "normal"}.
## Empty if there is nothing there.
func pick(from: Vector3, way: Vector3, reach := 250.0) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(from, from + way * reach, Build.SOLID | Build.LOOSE)
	ray.collide_with_areas = true
	var best := {}
	var nearest := reach
	var skip: Array[RID] = []
	# Balls and loose splinters aren't part of the course file, so look past them.
	for i in 8:
		ray.exclude = skip
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			break
		var piece := Piece.owner_of(hit.collider)
		if piece == null or not piece.is_inside_tree() or (hit.collider is RigidBody3D and not hit.collider is Crate):
			skip.append(hit.rid)
			continue
		best = {"piece": piece, "at": hit.position, "normal": hit.normal}
		nearest = from.distance_to(hit.position)
		break
	# Signs and painted ground have nothing solid to hit.
	for piece: Piece in pieces.values():
		if not piece.data.get("type") in ["label", "surface", "disc", "light"]:
			continue
		var inside := piece.global_transform.affine_inverse()
		var box := piece.bounds().grow(0.05)
		var start := inside * from
		var hit: Variant = box.intersects_ray(start, inside.basis * way)
		if hit == null or box.has_point(start):
			continue
		var at: Vector3 = piece.global_transform * (hit as Vector3)
		if from.distance_to(at) < nearest + 0.3:
			nearest = from.distance_to(at)
			best = {"piece": piece, "at": at, "normal": piece.global_basis.y}
	return best
