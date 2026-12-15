class_name CharacterRigController
extends Node

## Drives Skeleton3D humanoid characters with Godot 4 AnimationTree:
## - Shooters (Ch15 Mixamo Pistol Set): Full 2D directional BlendSpace2D (Idle, Walk, Run,
##   Run Backward, Strafe Left/Right) + Crouch (Kneeling Idle) + Jump/Air blend + SpineAimModifier!
## - Entity (Xbot): Smooth 1D BlendSpace (Idle <-> Walk <-> Run) + instant TimeScale=0 statue freeze!

class SpineAimModifier extends SkeletonModifier3D:
	var spine_bone_idx: int = -1
	var aim_pitch_rad: float = 0.0
	var pitch_sign: float = 1.0

	func _process_modification() -> void:
		var skel := get_skeleton()
		if skel == null or spine_bone_idx < 0:
			return
		var clamped := clampf(aim_pitch_rad * 0.50 * pitch_sign, -0.52, 0.52)
		if absf(clamped) < 0.002:
			return
		var cur := skel.get_bone_pose_rotation(spine_bone_idx)
		skel.set_bone_pose_rotation(spine_bone_idx, cur * Quaternion(Vector3.RIGHT, clamped))


var model_root: Node3D = null
var skeleton: Skeleton3D = null
var anim_player: AnimationPlayer = null
var anim_tree: AnimationTree = null
var spine_modifier: SpineAimModifier = null
var is_entity: bool = false

var _using_2d_tree: bool = false
var _using_1d_tree: bool = false
var _is_static_procedural: bool = false
var _static_base_scale: float = 1.0
var _base_scale_y: float = 1.0
var _static_bob_phase: float = 0.0
var _blend_2d: Vector2 = Vector2.ZERO
var _blend_1d: float = 0.0
var _crouch_blend: float = 0.0
var _air_blend: float = 0.0
var _anim_prefix: String = "pistol_"
var _has_crouch_anim: bool = false
var _has_jump_anim: bool = false
var _melee_lunge_t: float = 0.0


func setup(p_model_root: Node3D, p_skeleton: Skeleton3D, p_anim_player: AnimationPlayer, p_is_entity: bool) -> void:
	model_root = p_model_root
	skeleton = p_skeleton
	anim_player = p_anim_player
	is_entity = p_is_entity
	_base_scale_y = model_root.scale.y if model_root != null else (1.08 if is_entity else 1.0)
	_anim_prefix = "ghost_" if is_entity else "pistol_"

	if anim_player != null:
		if anim_player.has_animation(_anim_prefix + "idle") and anim_player.has_animation(_anim_prefix + "run"):
			_build_2d_locomotion_tree(_anim_prefix)
		else:
			_build_1d_locomotion_tree()

	if skeleton != null:
		_attach_spine_aim_modifier()


func trigger_melee_lunge() -> void:
	_melee_lunge_t = 1.0


func setup_static_procedural(p_model_root: Node3D, base_scale: float) -> void:
	model_root = p_model_root
	_is_static_procedural = true
	_static_base_scale = base_scale
	is_entity = false


func _build_2d_locomotion_tree(prefix: String) -> void:
	anim_tree = AnimationTree.new()
	anim_tree.name = "CharacterAnimTree"
	model_root.add_child(anim_tree)
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)

	# 2D Directional BlendSpace: X = strafe (-1 left .. +1 right), Y = forward (-1 back .. +1 fwd)
	var bs2d := AnimationNodeBlendSpace2D.new()
	bs2d.min_space = Vector2(-1.0, -1.0)
	bs2d.max_space = Vector2(1.0, 1.0)
	bs2d.blend_mode = AnimationNodeBlendSpace2D.BLEND_MODE_INTERPOLATED

	_add_2d_pt(bs2d, prefix + "idle", Vector2(0.0, 0.0), &"idle")
	if anim_player.has_animation(prefix + "walk"):
		_add_2d_pt(bs2d, prefix + "walk", Vector2(0.0, 0.45), &"walk_fwd")
	if anim_player.has_animation(prefix + "run"):
		_add_2d_pt(bs2d, prefix + "run", Vector2(0.0, 1.0), &"run_fwd")
	if anim_player.has_animation(prefix + "walk_back"):
		_add_2d_pt(bs2d, prefix + "walk_back", Vector2(0.0, -0.45), &"walk_back")
	if anim_player.has_animation(prefix + "run_back"):
		_add_2d_pt(bs2d, prefix + "run_back", Vector2(0.0, -1.0), &"run_back")
	if anim_player.has_animation(prefix + "strafe_left"):
		_add_2d_pt(bs2d, prefix + "strafe_left", Vector2(-1.0, 0.0), &"strafe_left")
	if anim_player.has_animation(prefix + "strafe_right"):
		_add_2d_pt(bs2d, prefix + "strafe_right", Vector2(1.0, 0.0), &"strafe_right")

	var root_tree := AnimationNodeBlendTree.new()
	root_tree.add_node(&"locomotion", bs2d, Vector2(-520, 0))

	var prev_node: StringName = &"locomotion"

	_has_crouch_anim = anim_player.has_animation(prefix + "crouch")
	if _has_crouch_anim:
		var crouch_anim := AnimationNodeAnimation.new()
		crouch_anim.animation = prefix + "crouch"
		var crouch_blend := AnimationNodeBlend2.new()
		root_tree.add_node(&"crouch_anim", crouch_anim, Vector2(-520, 220))
		root_tree.add_node(&"crouch_blend", crouch_blend, Vector2(-280, 60))
		root_tree.connect_node(&"crouch_blend", 0, prev_node)
		root_tree.connect_node(&"crouch_blend", 1, &"crouch_anim")
		prev_node = &"crouch_blend"

	_has_jump_anim = anim_player.has_animation(prefix + "jump")
	if _has_jump_anim:
		var jump_anim := AnimationNodeAnimation.new()
		jump_anim.animation = prefix + "jump"
		var air_blend := AnimationNodeBlend2.new()
		root_tree.add_node(&"jump_anim", jump_anim, Vector2(-280, 260))
		root_tree.add_node(&"air_blend", air_blend, Vector2(-60, 80))
		root_tree.connect_node(&"air_blend", 0, prev_node)
		root_tree.connect_node(&"air_blend", 1, &"jump_anim")
		prev_node = &"air_blend"

	var time_scale := AnimationNodeTimeScale.new()
	root_tree.add_node(&"time_scale", time_scale, Vector2(160, 80))
	root_tree.connect_node(&"time_scale", 0, prev_node)
	root_tree.connect_node(&"output", 0, &"time_scale")

	anim_tree.tree_root = root_tree
	anim_tree.active = true
	anim_tree.set("parameters/locomotion/blend_position", Vector2.ZERO)
	if anim_player.has_animation(prefix + "crouch"):
		anim_tree.set("parameters/crouch_blend/blend_amount", 0.0)
	if anim_player.has_animation(prefix + "jump"):
		anim_tree.set("parameters/air_blend/blend_amount", 0.0)
	anim_tree.set("parameters/time_scale/scale", 1.5 if is_entity else 1.0)
	_using_2d_tree = true


func _add_2d_pt(bs: AnimationNodeBlendSpace2D, anim_name: String, pos: Vector2, pt_name: StringName) -> void:
	var n := AnimationNodeAnimation.new()
	n.animation = anim_name
	bs.add_blend_point(n, pos, -1, pt_name)


func _build_1d_locomotion_tree() -> void:
	var all_anims: PackedStringArray = anim_player.get_animation_list()
	var idle_a := _pick_best_anim(all_anims, ["idle"])
	var walk_a := _pick_best_anim(all_anims, ["walk"])
	var run_a := _pick_best_anim(all_anims, ["run"])
	if idle_a.is_empty():
		return

	for a in [idle_a, walk_a, run_a]:
		if not a.is_empty() and anim_player.has_animation(a):
			anim_player.get_animation(a).loop_mode = Animation.LOOP_LINEAR

	anim_tree = AnimationTree.new()
	anim_tree.name = "CharacterAnimTree"
	model_root.add_child(anim_tree)
	anim_tree.anim_player = anim_tree.get_path_to(anim_player)

	var bs1d := AnimationNodeBlendSpace1D.new()
	bs1d.min_space = 0.0
	bs1d.max_space = 1.0
	bs1d.blend_mode = AnimationNodeBlendSpace1D.BLEND_MODE_INTERPOLATED

	var idle_node := AnimationNodeAnimation.new()
	idle_node.animation = idle_a
	bs1d.add_blend_point(idle_node, 0.0, -1, &"idle")

	if not walk_a.is_empty():
		var walk_node := AnimationNodeAnimation.new()
		walk_node.animation = walk_a
		bs1d.add_blend_point(walk_node, 0.45, -1, &"walk")

	if not run_a.is_empty():
		var run_node := AnimationNodeAnimation.new()
		run_node.animation = run_a
		bs1d.add_blend_point(run_node, 1.0, -1, &"run")

	var time_scale := AnimationNodeTimeScale.new()
	var root_tree := AnimationNodeBlendTree.new()
	root_tree.add_node(&"locomotion", bs1d, Vector2(-360, 0))
	root_tree.add_node(&"time_scale", time_scale, Vector2(-120, 0))
	root_tree.connect_node(&"time_scale", 0, &"locomotion")
	root_tree.connect_node(&"output", 0, &"time_scale")

	anim_tree.tree_root = root_tree
	anim_tree.active = true
	anim_tree.set("parameters/locomotion/blend_position", 0.0)
	anim_tree.set("parameters/time_scale/scale", 1.0)
	_using_1d_tree = true


func _pick_best_anim(all_anims: PackedStringArray, candidates: Array[String]) -> String:
	for cand in candidates:
		for raw in all_anims:
			if raw.to_lower().contains(cand):
				return raw
	return all_anims[0] if all_anims.size() > 0 else ""


func _attach_spine_aim_modifier() -> void:
	var spine_idx := -1
	for bone_name in ["mixamorig_Spine2", "Spine2", "UpperChest", "DEF-spine.002", "mixamorig_Spine1", "Spine1", "Chest"]:
		spine_idx = skeleton.find_bone(bone_name)
		if spine_idx >= 0:
			break
	if spine_idx < 0:
		return

	spine_modifier = SpineAimModifier.new()
	spine_modifier.name = "SpineAimModifier"
	spine_modifier.spine_bone_idx = spine_idx
	spine_modifier.pitch_sign = 1.0
	skeleton.add_child(spine_modifier)


func update_state(
	delta: float,
	local_vel: Vector3,
	aim_pitch_rad: float,
	is_frozen: bool,
	is_crouched: bool,
	is_in_air: bool = false
) -> void:
	var hspeed := Vector2(local_vel.x, local_vel.z).length()

	# Entity weeping-angel statue freeze: halt TimeScale to 0.0 mid-stride!
	if is_entity and is_frozen:
		if anim_tree != null:
			anim_tree.set("parameters/time_scale/scale", 0.0)
		elif anim_player != null and anim_player.is_playing():
			anim_player.pause()
		return

	if _melee_lunge_t > 0.0:
		_melee_lunge_t = maxf(0.0, _melee_lunge_t - delta * 3.8)

	if spine_modifier != null and is_instance_valid(spine_modifier):
		var lunge_lean := sin(_melee_lunge_t * PI) * 0.45 if is_entity else 0.0
		spine_modifier.aim_pitch_rad = aim_pitch_rad - lunge_lean

	if _using_2d_tree and anim_tree != null:
		# local_vel.x = right (+), local_vel.z = back (+), so forward = -local_vel.z
		var speed_ref := 7.2 if is_entity else 6.0
		var target_2d := Vector2(
			clampf(local_vel.x / speed_ref, -1.0, 1.0),
			clampf(-local_vel.z / speed_ref, -1.0, 1.0)
		)
		_blend_2d = _blend_2d.lerp(target_2d, minf(delta * 12.0, 1.0))
		anim_tree.set("parameters/locomotion/blend_position", _blend_2d)

		if _has_crouch_anim:
			_crouch_blend = lerpf(_crouch_blend, 1.0 if is_crouched else 0.0, minf(delta * 14.0, 1.0))
			anim_tree.set("parameters/crouch_blend/blend_amount", _crouch_blend)

		if _has_jump_anim:
			_air_blend = lerpf(_air_blend, 1.0 if is_in_air else 0.0, minf(delta * 14.0, 1.0))
			anim_tree.set("parameters/air_blend/blend_amount", _air_blend)

		var spd: float
		if is_entity:
			# Visible eerie horror sway when idle (1.55x), frantic chase stride when moving!
			spd = 1.55 if hspeed < 0.35 else clampf(hspeed / 4.8, 0.95, 2.25)
		else:
			spd = 1.0 if hspeed < 0.35 else clampf(hspeed / 5.4, 0.80, 1.75)
		anim_tree.set("parameters/time_scale/scale", spd)

	elif _using_1d_tree and anim_tree != null:
		if model_root != null and is_instance_valid(model_root):
			var base_y := _base_scale_y
			model_root.scale.y = lerpf(model_root.scale.y, base_y * (0.74 if is_crouched else 1.0), minf(delta * 14.0, 1.0))
		var target_1d := clampf(hspeed / 6.2, 0.0, 1.0)
		_blend_1d = lerpf(_blend_1d, target_1d, minf(delta * 12.0, 1.0))
		anim_tree.set("parameters/locomotion/blend_position", _blend_1d)
		# Ghost Girl Entity: slow eerie sway when idle, terrifying frantic stalk/chase when moving!
		var spd := (0.28 if is_entity else 1.0) if hspeed < 0.35 else clampf(hspeed / (3.2 if is_entity else 5.2), 0.95, 2.6 if is_entity else 1.8)
		anim_tree.set("parameters/time_scale/scale", spd)

	elif _is_static_procedural and model_root != null and is_instance_valid(model_root):
		# Clean procedural walk/run bob, strafe lean & crouch for unrigged static GLB models (Sir Bloody Darryl)
		var target_sy := _static_base_scale * (0.72 if is_crouched else 1.0)
		model_root.scale.y = lerpf(model_root.scale.y, target_sy, minf(delta * 14.0, 1.0))
		if hspeed > 0.35 and not is_in_air:
			_static_bob_phase += delta * clampf(hspeed * 2.1, 6.0, 14.0)
			model_root.position.y = absf(sin(_static_bob_phase)) * 0.065
			model_root.rotation.z = lerpf(model_root.rotation.z, clampf(local_vel.x * 0.014, -0.09, 0.09), minf(delta * 10.0, 1.0))
		else:
			model_root.position.y = lerpf(model_root.position.y, -0.004, minf(delta * 12.0, 1.0))
			model_root.rotation.z = lerpf(model_root.rotation.z, 0.0, minf(delta * 10.0, 1.0))
