extends RefCounted
## Bits that the lava world's rides share: balls that hop out of the cup, models, and a
## veil in front of the camera for the jumps from one place to another.
## Not a gadget itself. Others get at it with piece.course.gadget("ride_kit.gd").new()
## All of it is only to look at.

var course: Course
var _bones: RefCounted
var _veil: MeshInstance3D
var _paint: StandardMaterial3D


func start(on: Course) -> void:
	course = on
	_bones = on.gadget("bones.gd").new()


func balls(parent: Node, colors: Array[Color], radius := Ball.RADIUS) -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
	for color in colors:
		var ball := Build.mesh(parent, Build.sphere_mesh(radius, 14), Vector3.ZERO, Build.material(color, 0.2))
		ball.set_meta("ps1", "keep")
		ball.visible = false
		made.append(ball)
	return made


## Out of the cup one after another, onto a ring round it. `time` counts from the start
## of the ride. All of them are out after a second.
func hop_out(all: Array[MeshInstance3D], hole: Vector3, time: float, ring := 1.25) -> void:
	for i in all.size():
		var begun := 0.25 + 0.45 * i / maxf(1.0, all.size())
		var part := clampf((time - begun) / 0.5, 0.0, 1.0)
		all[i].visible = time >= begun
		all[i].global_position = (hole + Vector3.DOWN * 0.3).lerp(place(i, all.size(), hole, ring), part) + Vector3.UP * sin(part * PI) * 1.6


func place(i: int, count: int, hole: Vector3, ring := 1.25) -> Vector3:
	return hole + Vector3(ring, Ball.RADIUS, 0).rotated(Vector3.UP, TAU * i / count + 0.7)


## Something made in Blender, from the models folder. Null if it isn't there.
func model(parent: Node, file: String, kind := "painted", color := Color.WHITE) -> MeshInstance3D:
	var path := course.gadget_folder.path_join("../models").path_join(file).simplify_path()
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if not FileAccess.file_exists(path) or document.append_from_file(path, state) != OK:
		course.problem.emit("The model %s doesn't work" % file)
		return null
	var scene := document.generate_scene(state)
	var made: MeshInstance3D = null
	for each: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		made = _bones.mesh(parent, each.mesh, Transform3D(), color, kind)
	scene.free()
	return made


## Covers the whole picture, from not at all at 0 to completely at 1.
func veil(parent: Node, camera: Camera3D, color: Color, much: float) -> void:
	if _veil == null:
		_paint = StandardMaterial3D.new()
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_paint.disable_fog = true
		_paint.no_depth_test = true
		_paint.render_priority = 100
		_veil = Build.mesh(parent, Build.sphere_mesh(1.0, 12), Vector3.ZERO, _paint)
		_veil.set_meta("ps1", "keep")
		_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.albedo_color = Color(color, clampf(much, 0.0, 1.0))
	_veil.visible = much > 0.0
	_veil.global_position = camera.global_position


static func shake(time: float, much: float) -> Vector3:
	return Vector3(sin(time * 61.0), sin(time * 53.0), sin(time * 47.0)) * much


## The middle of the cup, level with the grass.
static func cup(green: Piece) -> Vector3:
	var at: Array = green.data.get("cup", [0, 0])
	return green.global_transform * Vector3(at[0], green.size(Vector3.ONE).y, at[1])


## The flag and its pole.
static func flag(green: Piece) -> Array[Node3D]:
	var found: Array[Node3D] = []
	var at: Array = green.data.get("cup", [0, 0])
	for each in green.get_children():
		if each is MeshInstance3D and Vector2(each.position.x - at[0], each.position.z - at[1]).length() < 2.0:
			found.append(each)
	return found
