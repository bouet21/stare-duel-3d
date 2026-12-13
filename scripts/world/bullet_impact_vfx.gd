class_name BulletImpactVfx
extends Node3D

## Spawns persistent procedural bullet holes & directional sparks using shared cached
## meshes/materials so rapid firing creates minimal RAM/VRAM overhead.

const MAX_BULLET_HOLES: int = 60

static var _hole_texture: ImageTexture = null
static var _shared_hole_mat: StandardMaterial3D = null
static var _shared_hole_quad: QuadMesh = null
static var _shared_spark_box: BoxMesh = null
static var _spark_mats: Dictionary = {}
static var _active_holes: Array[MeshInstance3D] = []


static func clear_all_holes() -> void:
	for hole in _active_holes:
		if is_instance_valid(hole):
			hole.queue_free()
	_active_holes.clear()


static func _get_hole_quad() -> QuadMesh:
	if _shared_hole_quad == null:
		_shared_hole_quad = QuadMesh.new()
		_shared_hole_quad.size = Vector2(0.13, 0.13)
	return _shared_hole_quad


static func _get_hole_mat() -> StandardMaterial3D:
	if _shared_hole_mat == null:
		_shared_hole_mat = StandardMaterial3D.new()
		_shared_hole_mat.albedo_texture = _get_hole_texture()
		_shared_hole_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shared_hole_mat.roughness = 0.92
		_shared_hole_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_shared_hole_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _shared_hole_mat


static func _get_spark_box() -> BoxMesh:
	if _shared_spark_box == null:
		_shared_spark_box = BoxMesh.new()
		_shared_spark_box.size = Vector3(0.022, 0.022, 0.068)
	return _shared_spark_box


static func _get_spark_mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html(false)
	if _spark_mats.has(key):
		return _spark_mats[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.6
	_spark_mats[key] = mat
	return mat


static func spawn_bullet_hole(parent: Node, hit_pos: Vector3, hit_normal: Vector3) -> void:
	if hit_normal.length_squared() < 0.01:
		return
	var n := hit_normal.normalized()

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = _get_hole_quad()
	mesh_inst.material_override = _get_hole_mat()
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_inst.layers = 1
	parent.add_child(mesh_inst)

	mesh_inst.global_position = hit_pos + n * 0.008
	var up := Vector3.UP
	if absf(n.dot(up)) > 0.95:
		up = Vector3.FORWARD
	mesh_inst.look_at(hit_pos + n * 1.5, up)
	mesh_inst.rotate_object_local(Vector3.FORWARD, randf() * TAU)
	var s := randf_range(0.85, 1.18)
	mesh_inst.scale = Vector3(s, s, 1.0)

	_active_holes.append(mesh_inst)
	while _active_holes.size() > MAX_BULLET_HOLES:
		var oldest: MeshInstance3D = _active_holes.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()


static func spawn_sparks(
	parent: Node,
	hit_pos: Vector3,
	hit_normal: Vector3,
	color: Color = Color(1.0, 0.82, 0.35),
	spark_count: int = 5
) -> void:
	var burst := BulletImpactVfx.new()
	parent.add_child(burst)
	burst.global_position = hit_pos
	burst._init_sparks(hit_normal.normalized() if hit_normal.length_squared() > 0.01 else Vector3.UP, color, spark_count)


static func _get_hole_texture() -> ImageTexture:
	if _hole_texture != null:
		return _hole_texture

	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var center := Vector2(sz * 0.5, sz * 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242

	for y in range(sz):
		for x in range(sz):
			var p := Vector2(x, y) - center
			var dist := p.length() / (sz * 0.5)
			var angle := atan2(p.y, p.x)
			var jag := 0.08 * sin(angle * 7.0) + 0.05 * cos(angle * 13.0 + 1.2) + 0.04 * sin(angle * 19.0)
			var d := dist + jag

			if d < 0.28:
				img.set_pixel(x, y, Color(0.03, 0.03, 0.035, 0.98))
			elif d < 0.48:
				var f := (d - 0.28) / 0.20
				var shade := lerpf(0.08, 0.32, f)
				img.set_pixel(x, y, Color(shade, shade * 0.96, shade * 0.92, lerpf(0.95, 0.72, f)))
			elif d < 0.76:
				var crack_val := absf(sin(angle * 6.0 + 0.4))
				var is_crack := crack_val > 0.93 and d < 0.72
				if is_crack:
					img.set_pixel(x, y, Color(0.12, 0.11, 0.10, (0.76 - d) * 2.2))
				else:
					var f := (d - 0.48) / 0.28
					var alpha := (1.0 - f) * 0.45 * rng.randf_range(0.75, 1.0)
					img.set_pixel(x, y, Color(0.55, 0.53, 0.48, alpha))
			else:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))

	_hole_texture = ImageTexture.create_from_image(img)
	return _hole_texture


var _sparks: Array[MeshInstance3D] = []
var _velocities: Array[Vector3] = []
var _life: float = 0.22
var _max_life: float = 0.22


func _init_sparks(normal: Vector3, color: Color, count: int) -> void:
	var mat := _get_spark_mat(color)
	var mesh := _get_spark_box()

	for i in range(count):
		var sp := MeshInstance3D.new()
		sp.mesh = mesh
		sp.material_override = mat
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(sp)
		var spread := Vector3(randf_range(-1.0, 1.0), randf_range(-0.4, 1.2), randf_range(-1.0, 1.0))
		var vel := (normal * randf_range(2.2, 5.0) + spread * 2.6)
		_sparks.append(sp)
		_velocities.append(vel)


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	var scale_f := clampf(_life / _max_life, 0.05, 1.0)
	for i in range(_sparks.size()):
		_velocities[i].y -= 14.0 * delta
		_sparks[i].position += _velocities[i] * delta
		_sparks[i].scale = Vector3.ONE * scale_f
