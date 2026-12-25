class_name Warmup
extends Node
## Draws everything on a new course once while the cover is down. The first time the
## graphics card meets a kind of surface it stops to work out how to draw it, which can
## take seconds. That is better done before you play than in the middle of a shot.
##
## The game is paused meanwhile. Things that are hidden, or that would only turn
## see-through later on, are drawn as well. Nothing in the game itself is changed.

signal finished

## How long one picture may take, in milliseconds, before the next does less.
const LONG := 120.0
const SHORT := 40.0

var active := false
## From 0 to 1.
var part := 0.0

var _sun: DirectionalLight3D
var _sun_reach := 0.0
var _camera := Camera3D.new()
var _camera_before: Camera3D
var _samples: Node3D
var _all := []
var _shown: Array[bool] = []
var _is_light: Array[bool] = []
## What still has to be drawn: [the thing, the material it gets for now or null].
var _jobs: Array[Array] = []
var _now: Array[Array] = []
var _lamps: Array[Light3D] = []
var _done := 0
var _at_once := 4
var _drawn_at := 0
var _set := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	add_child(_camera)


## `world` holds everything that can be seen, and `course` what the camera may look through.
## `at` is where the ball is.
func start(world: Node3D, course: Node3D, at: Vector3, peek: Peek, sun: DirectionalLight3D) -> void:
	if active:
		stop()
	_sun = sun
	active = true
	part = 0.0
	_done = 0
	_at_once = 4
	_jobs.clear()
	_now.clear()
	_samples = _make_samples(course)
	world.add_child(_samples)
	_samples.global_position = at
	_all.assign(world.find_children("*", "VisualInstance3D", true, false))
	_shown.clear()
	_is_light.clear()
	var box := AABB()
	for each in _all:
		_shown.append(each.is_visible_in_tree())
		_is_light.append(each is Light3D)
		each.force_update_transform()
		if each is GeometryInstance3D:
			var size: AABB = each.global_transform * each.get_aabb()
			box = size if box.size == Vector3.ZERO else box.merge(size)
		if each is MeshInstance3D and course.is_ancestor_of(each):
			peek.study(each)
	# Once with the lights as they are, and once with those that only flash now and then.
	var met := {}
	for flashing: bool in [false, true]:
		_find_lights(flashing)
		for each in _all:
			var shape := each as GeometryInstance3D
			if shape == null:
				continue
			var looks := _looks(shape)
			var lights := _lights_on(shape)
			if _is_new(met, shape, looks, lights):
				_jobs.append([shape, null, flashing])
			if shape is MeshInstance3D and course.is_ancestor_of(shape):
				for look in looks:
					var clear := Peek._see_through(look) if look else null
					if clear and _is_new(met, shape, [clear] as Array[Material], lights):
						_jobs.append([shape, clear, flashing])
	get_tree().paused = true
	_camera_before = get_viewport().get_camera_3d()
	var reach := maxf(10.0, box.size.length())
	_camera.fov = 75.0
	_camera.far = reach * 4.0
	var way := Vector3(0.5, 0.7, 0.5).normalized()
	_camera.look_at_from_position(box.get_center() + way * reach, box.get_center())
	_camera.make_current()
	_sun_reach = sun.directional_shadow_max_distance
	sun.directional_shadow_max_distance = _camera.far
	_set = false


## Puts everything back as it was.
func stop() -> void:
	if not active:
		return
	active = false
	_undress()
	for i in _all.size():
		if is_instance_valid(_all[i]):
			RenderingServer.instance_set_visible(_all[i].get_instance(), _all[i].is_visible_in_tree())
	_all.clear()
	_samples.queue_free()
	_sun.directional_shadow_max_distance = _sun_reach
	if is_instance_valid(_camera_before):
		_camera_before.make_current()
	get_tree().paused = false
	finished.emit()


func _process(_delta: float) -> void:
	if not active:
		return
	var took := Time.get_ticks_msec() - _drawn_at
	_drawn_at = Time.get_ticks_msec()
	if _set:
		if took < SHORT:
			_at_once *= 2
		elif took > LONG:
			_at_once = maxi(1, _at_once / 2)
	_set = true
	_next()


## A few new kinds of surface at a time, so that the screen keeps moving. The last picture
## has everything in it at once, as the game will show it.
func _next() -> void:
	_undress()
	if _done > _jobs.size():
		stop()
		return
	if _done == _jobs.size():
		for i in _all.size():
			_show(i, _shown[i])
		_done += 1
		return
	var flashing: bool = _jobs[_done][2]
	for i in _all.size():
		# Lights change how a surface is drawn.
		_show(i, _is_light[i] and (flashing or _shown[i]))
	for i in mini(_at_once, _jobs.size() - _done):
		var job := _jobs[_done]
		if job[2] != flashing:
			break
		_done += 1
		if is_instance_valid(job[0]):
			RenderingServer.instance_set_visible(job[0].get_instance(), true)
			if job[1]:
				RenderingServer.instance_geometry_set_material_override(job[0].get_instance(), job[1].get_rid())
				_now.append(job)
	part = float(_done) / _jobs.size()


## Some things take themselves away meanwhile, even though the game is paused.
func _show(i: int, on: bool) -> void:
	if is_instance_valid(_all[i]):
		RenderingServer.instance_set_visible(_all[i].get_instance(), on)


func _undress() -> void:
	for job in _now:
		if is_instance_valid(job[0]):
			var own: Material = job[0].material_override
			RenderingServer.instance_geometry_set_material_override(job[0].get_instance(), own.get_rid() if own else RID())
	_now.clear()


func _looks(shape: GeometryInstance3D) -> Array[Material]:
	var all: Array[Material] = []
	if shape.material_override:
		all.append(shape.material_override)
	elif shape is MeshInstance3D and shape.mesh:
		for i in shape.mesh.get_surface_count():
			all.append(shape.get_active_material(i))
	elif shape is MultiMeshInstance3D and shape.multimesh and shape.multimesh.mesh:
		for i in shape.multimesh.mesh.get_surface_count():
			all.append(shape.multimesh.mesh.surface_get_material(i))
	elif shape is CPUParticles3D and shape.mesh:
		for i in shape.mesh.get_surface_count():
			all.append(shape.mesh.surface_get_material(i))
	if shape.material_overlay:
		all.append(shape.material_overlay)
	return all


## Whether this way of drawing something hasn't come up yet. It depends on the material's
## code, what sort of thing wears it, and which lights reach it.
func _is_new(met: Dictionary, shape: GeometryInstance3D, looks: Array[Material], lights: Array) -> bool:
	var fresh := false
	for look in looks:
		var key := [shape.get_class(), shape.cast_shadow, lights, _kind(look)]
		if not met.has(key):
			met[key] = true
			fresh = true
	return fresh


func _find_lights(flashing: bool) -> void:
	_lamps.clear()
	for i in _all.size():
		if _all[i] is Light3D and not _all[i] is DirectionalLight3D and (flashing or _shown[i]):
			_lamps.append(_all[i])


func _lights_on(shape: GeometryInstance3D) -> Array:
	var size := shape.global_transform * shape.get_aabb()
	var found := {}
	for each in _lamps:
		if size.intersects(each.global_transform * each.get_aabb()):
			found[each.get_class() + str(each.shadow_enabled)] = true
	var kinds := found.keys()
	kinds.sort()
	return kinds


static func _kind(look: Material) -> Variant:
	if look is ShaderMaterial:
		return look.shader
	if look is BaseMaterial3D:
		return [look.transparency, look.shading_mode, look.blend_mode, look.cull_mode, look.depth_draw_mode, look.no_depth_test,
			look.diffuse_mode, look.specular_mode, look.vertex_color_use_as_albedo, look.emission_enabled, look.normal_enabled,
			look.rim_enabled, look.clearcoat_enabled, look.billboard_mode, look.texture_filter, look.uv1_triplanar, look.grow,
			look.proximity_fade_enabled, look.fixed_size, look.albedo_texture != null]
	return null


## Kinds of surface that only turn up while you play, such as the bits of a smashed crate:
## the usual plain ones, and whatever a gadget says it will need in `looks_later`.
func _make_samples(course: Node3D) -> Node3D:
	var all := Node3D.new()
	var looks: Array[Material] = []
	for color: Color in [Color.WHITE, Color(1, 1, 1, 0.5)]:
		for glow: float in [0.0, 1.0]:
			looks.append(Build.material(color, glow))
			var both_sides: StandardMaterial3D = Build.material(color, glow).duplicate()
			both_sides.cull_mode = BaseMaterial3D.CULL_DISABLED
			looks.append(both_sides)
	for each in course.find_children("*", "Node3D", true, false):
		if each.has_method("looks_later"):
			looks.append_array(each.looks_later())
	var shape := Build.box_mesh(Vector3.ONE * 0.1)
	for look in looks:
		Build.mesh(all, shape, Vector3.ZERO, look)
	# What a gadget lays over the whole picture, such as the view from under water.
	var flat := CanvasLayer.new()
	flat.layer = -1
	all.add_child(flat)
	for each: CanvasItem in course.find_children("*", "CanvasItem", true, false):
		if each.material is ShaderMaterial:
			var patch := ColorRect.new()
			patch.material = each.material
			patch.size = Vector2(8, 8)
			patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
			flat.add_child(patch)
	return all
