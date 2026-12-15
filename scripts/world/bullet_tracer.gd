class_name BulletTracer
extends Node3D

## High-velocity CS2-style ballistic tracer streak using shared cached CylinderMesh
## to avoid per-shot VRAM/mesh allocations.

const SPEED: float = 250.0
const STREAK_LENGTH: float = 3.4

static var _shared_cyl: CylinderMesh = null
static var _shared_mats: Dictionary = {}

var _start_pos: Vector3
var _end_pos: Vector3
var _dir: Vector3
var _total_dist: float
var _traveled: float = 0.0
var _fade_timer: float = 0.05
var _arrived: bool = false

var _beam: MeshInstance3D


static func _get_shared_cyl() -> CylinderMesh:
	if _shared_cyl == null:
		_shared_cyl = CylinderMesh.new()
		_shared_cyl.top_radius = 0.007
		_shared_cyl.bottom_radius = 0.014
		_shared_cyl.height = 1.0
		_shared_cyl.radial_segments = 6
	return _shared_cyl


static func _get_shared_mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html(false)
	if _shared_mats.has(key):
		return _shared_mats[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 2.8
	_shared_mats[key] = mat
	return mat


static func spawn(
	parent: Node,
	start_pos: Vector3,
	end_pos: Vector3,
	color: Color = Color(1.0, 0.92, 0.55, 0.95)
) -> void:
	var dist := start_pos.distance_to(end_pos)
	if dist < 0.12:
		return

	var tracer := BulletTracer.new()
	tracer._start_pos = start_pos
	tracer._end_pos = end_pos
	tracer._dir = (end_pos - start_pos) / dist
	tracer._total_dist = dist

	var beam := MeshInstance3D.new()
	beam.mesh = _get_shared_cyl()
	beam.rotation.x = PI * 0.5
	beam.material_override = _get_shared_mat(color)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	tracer._beam = beam
	tracer.add_child(beam)
	parent.add_child(tracer)
	tracer._update_transform(0.0)


func _update_transform(head_dist: float) -> void:
	var seg_len := minf(STREAK_LENGTH, _total_dist)
	var clamped_head := minf(head_dist + seg_len * 0.5, _total_dist)
	var tail_dist := maxf(0.0, clamped_head - seg_len)
	var cur_len := maxf(0.08, clamped_head - tail_dist)
	var mid := _start_pos + _dir * ((clamped_head + tail_dist) * 0.5)

	global_position = mid
	var up := Vector3.UP
	if absf(_dir.dot(up)) > 0.98:
		up = Vector3.RIGHT
	look_at(_end_pos + _dir * 0.5, up)
	_beam.scale = Vector3(1.0, cur_len, 1.0)


func _process(delta: float) -> void:
	if not _arrived:
		_traveled += SPEED * delta
		if _traveled >= _total_dist:
			_traveled = _total_dist
			_arrived = true
		_update_transform(_traveled)
	else:
		_fade_timer -= delta
		if _fade_timer <= 0.0:
			queue_free()
			return
		var w := clampf(_fade_timer / 0.05, 0.05, 1.0)
		_beam.scale.x = w
		_beam.scale.z = w
