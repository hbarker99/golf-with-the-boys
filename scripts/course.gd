class_name Course
extends Node3D
## Builds a course from its file, and when the file changes rebuilds only the
## pieces that are different, so the rest of the mess stays as you left it.

signal ball_holed(ball: Ball)
signal boom(at: Vector3, explosive: bool)
signal cannon_fired(at: Vector3)
signal problem(text: String)
## A ball went in the lava.
signal burned(ball: Ball)
## A ball went somewhere it can't come back from, and what to say about it.
signal lost(ball: Ball, why: String)
signal whoosh(at: Vector3)
## Something big moved, so the ball may need rescuing.
signal shifted
## The clock went back a moment.
signal rewound

var data := {}
## Each takes a place and says whether that is inside a building, where the camera stays out.
var buildings: Array[Callable] = []
var _rooms: Array[AABB] = []
var _rooms_from := []
var pieces := {}
## The folder that gadget code is read from.
var gadget_folder := ""
## Rolls for what happens this time round.
var dice := RandomNumberGenerator.new()
## Switches the random events off, for checking the course itself.
var calm := false
## Seconds since the course was built. Anything that moves by the clock alone works out
## its place from this, so that everyone sees it in the same place. It carries on when
## a piece is rebuilt.
var clock := 0.0
## The bodies that can't touch anything just now, with their layers and masks.
var _ghosts := {}
var _solid_in := 0

var _gadgets := {}
## Gadget code outlives the course, so that the next hole doesn't have to read it all again,
## and what it keeps in a `static var`, such as shaders and textures, is there already.
## File path to what was in it and the script.
static var _kept := {}
## Which of the pieces with a `chance` turned up in this game.
var _rolled := {}


func _ready() -> void:
	Surfaces.clear()
	Water.clear()
	Crate.clear_pieces()


## A parent goes before its children, so for every piece this is already the new time.
func _physics_process(delta: float) -> void:
	clock += delta
	if _solid_in > 0:
		_solid_in -= 1
		if _solid_in == 0:
			_back_to_solid()


## Takes everything that runs on the clock back a moment, for a shot that somebody far away
## made when that is what they saw.
func rewind(seconds: float) -> void:
	clock = maxf(0.0, clock - seconds)
	# Something that jumps back counts as moving very fast, and would fire off whatever it is
	# next to. So for the jump itself nothing that moves can touch anything.
	for each: AnimatableBody3D in find_children("*", "AnimatableBody3D", true, false):
		if not _ghosts.has(each) and each.collision_layer | each.collision_mask:
			_ghosts[each] = [each.collision_layer, each.collision_mask]
			each.collision_layer = 0
			each.collision_mask = 0
	_solid_in = 3
	rewound.emit()


func _back_to_solid() -> void:
	for each: Variant in _ghosts:
		# Unless it has made up its own mind since.
		if is_instance_valid(each) and not each.collision_layer | each.collision_mask:
			each.collision_layer = _ghosts[each][0]
			each.collision_mask = _ghosts[each][1]
	_ghosts.clear()


## Shows something that has just been decided, such as a pane breaking, by calling `what`
## on `who`. Always go through here: when people play online, this is what will let
## everyone else see it too.
func announce(who: Node, what: StringName, args := []) -> void:
	who.callv(what, args)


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


## The rooms of a course under the ground, with nothing but earth behind their walls. In the
## file each is [x, y, z, how wide, high and deep], from its lowest corner.
func rooms() -> Array[AABB]:
	if _rooms_from != data.get("rooms", []):
		_rooms_from = data.get("rooms", [])
		_rooms.clear()
		for each: Array in _rooms_from:
			_rooms.append(AABB(Vector3(each[0], each[1], each[2]), Vector3(each[3], each[4], each[5])))
	return _rooms


## Whether a place is inside a building. Gadgets that make some add to `buildings`.
func in_building(at: Vector3) -> bool:
	for each in buildings:
		if each.is_valid() and each.call(at):
			return true
	return false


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


## Works whatever a lever is wired to.
func trigger(id: String) -> void:
	if not pieces.has(id):
		problem.emit("Nothing here is called %s" % id)
		return
	for part in pieces[id].get_children():
		if part.has_method("trigger"):
			part.trigger()


## Whether something that only happens in some games happens in this one.
## The answer stays the same until the course is rebuilt.
func happens(id: String, chance: float) -> bool:
	if not _rolled.has(id):
		_rolled[id] = dice.randf()
	return not calm and float(_rolled[id]) < chance


func in_lava(at: Vector3) -> bool:
	for lava: Hazards.Lava in get_tree().get_nodes_in_group("lava"):
		if lava.covers(at):
			return true
	return false


## The ground heights in a file next to the course.
func ground(file: String) -> Dictionary:
	var path := gadget_folder.path_join("..").path_join(file).simplify_path()
	if not file.is_valid_filename() or not FileAccess.file_exists(path):
		return {}
	var parser := JSON.new()
	return parser.data if parser.parse(FileAccess.get_file_as_string(path)) == OK and parser.data is Dictionary else {}


## Rebuild whatever uses gadget code or a ground file, after one has changed.
func refresh_gadgets() -> void:
	_gadgets.clear()
	for piece: Piece in pieces.values():
		if piece.data.get("type") in ["script", "ground"]:
			add_piece(piece.data)


func gadget(file: String) -> GDScript:
	if not _gadgets.has(file):
		var made: GDScript = null
		var path := gadget_folder.path_join(file)
		if file.is_valid_filename() and FileAccess.file_exists(path):
			var code := FileAccess.get_file_as_string(path)
			if _kept.has(path) and _kept[path][0] == code:
				made = _kept[path][1]
			else:
				made = GDScript.new()
				made.source_code = code
				if made.reload() != OK:
					made = null
					if _kept.has(path) and _kept[path][1]:
						# Better the one that was here than a hole in the course.
						made = _kept[path][1]
						problem.emit("The new %s doesn't work yet, so the old one stays" % file)
				_kept[path] = [code, made]
		_gadgets[file] = made
	return _gadgets[file]


func area() -> Rect2:
	var edges: Array = data.get("area", [-60, -60, 120, 120])
	return Rect2(edges[0], edges[1], edges[2], edges[3])


func lost_below() -> float:
	return data.get("lost_below", -8.0)


func lost_above() -> float:
	return data.get("lost_above", 300.0)


## Seconds a ball may keep going round planets after a hit. On a flat course it can
## take as long as it likes.
func lost_after() -> float:
	return data.get("lost_after", 25.0 if has_planets() else INF)


func has_planets() -> bool:
	return pieces.values().any(func(piece: Piece) -> bool: return piece.data.get("type") == "planet")


## Which way is up at a place.
func up_at(at: Vector3) -> Vector3:
	var planet := Planet.strongest(self, at)
	return planet.up_from(at) if planet else Vector3.UP


## Which clubs you get. Both of them, unless the course says otherwise.
func has_club(club_name: String) -> bool:
	return club_name in data.get("clubs", ["wedge", "putter"])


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
