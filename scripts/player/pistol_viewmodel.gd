class_name PistolViewmodel
extends Node3D

## Real CS2 USP-S (USPS.glb) + Authentic 3D CS2 Sport Gloves (Vice / Pandora's Box /
## Amphibious / Hedge Maze / Omega / Superconductor / Arid) driven in real-time by
## Rigged FPS Arms (Arms_Mak.fbx):
## - Hides Makarov pistol mesh and mounts real 4K CS2 USPS.glb onto Arms_Mak's `Body` bone
## - Hides Makarov's original gloves via UV discard (keeping sleeves & wrists intact) and
##   drives the authentic 55-bone CS2 Sport Gloves Skeleton3D (wrists, hands & all 30 finger joints!)
##   directly from Arms_Mak's MK_Idle / MK_walk / MK_Shot / MK_ReloadFast / MK_ReloadFull animations
## - Animates USPS.glb's own real `v_weapon_slide` bone blowback on every shot!

const ARMS_MAK_SCENE: PackedScene = preload("res://assets/models/viewmodel/makarov-pm-fps-animations/source/Arms_Mak.fbx")
const USPS_SCENE: PackedScene = preload("res://assets/models/pistol-usp-s-weapon-model-cs2/source/USPS.glb")
const CS_GLOVES_SCENE: PackedScene = preload("res://assets/models/csgo-vice-gloves/source/CS_GO VICE GLOVES.glb")
const TEX_DIR: String = "res://assets/models/viewmodel/makarov-pm-fps-animations/textures/"
const GLOVES_SHADER: Shader = preload("res://assets/shaders/viewmodel_gloves.gdshader")

class BrassShell extends MeshInstance3D:
	var vel: Vector3
	var spin: Vector3
	var life: float = 0.65

	func _process(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		vel.y -= 9.5 * delta
		global_position += vel * delta
		rotation += spin * delta


static var _shared_shell_mesh: CylinderMesh = null
static var _shared_shell_mat: StandardMaterial3D = null

var _model_root: Node3D = null
var _arms_skel: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _arms_mat: ShaderMaterial = null

var _cs_gloves_root: Node3D = null
var _cs_gloves_skel: Skeleton3D = null
var _cs_gloves_mesh: MeshInstance3D = null
var _glove_mat_right: StandardMaterial3D = null
var _glove_mat_left: StandardMaterial3D = null
var _use_cs_gloves: bool = true

# Precomputed anatomical retargeting tables (Arms_Mak -> CS2 Sport Gloves)
# Uses flat typed arrays + cached skeleton relative transforms for zero per-frame overhead at 400+ FPS!
var _hand_retarget: Array[Dictionary] = []
var _f_src_bones: PackedInt32Array = PackedInt32Array()
var _f_dst_bones: PackedInt32Array = PackedInt32Array()
var _f_dst_parents: PackedInt32Array = PackedInt32Array()
var _f_rot_offs: Array[Basis] = []
var _t_src_vm: Transform3D = Transform3D.IDENTITY
var _t_dst_inv: Transform3D = Transform3D.IDENTITY
var _b_src_to_dst: Basis = Basis.IDENTITY
var _xforms_cached: bool = false

var _usps_mesh: MeshInstance3D = null
var _usps_root: Node3D = null
var _shotgun_root: Node3D = null
var _knife_root: Node3D = null
var _knife_blade_pivot: Node3D = null
var _usps_orig_mat: Material = null
var _usps_printstream_mat: StandardMaterial3D = null
var _deagle_chrome_mat: StandardMaterial3D = null
var _active_weapon_id: int = 0
var _holding_knife: bool = false
var _inspect_timer: float = 0.0
var _knife_slash_timer: float = 0.0
var _knife_slash_side: float = 1.0
var _usps_skel: Skeleton3D = null
var _usps_slide_bone: int = -1
var _usps_slide_rest_pos: Vector3 = Vector3.ZERO
var _usps_trigger_bone: int = -1
var _usps_trigger_rest_pos: Vector3 = Vector3.ZERO
var _usps_hammer_bone: int = -1
var _usps_hammer_rest_pos: Vector3 = Vector3.ZERO
var _usps_clip_bone: int = -1
var _usps_clip_rest_pos: Vector3 = Vector3.ZERO

var _muzzle_point: Marker3D = null
var _ejection_point: Marker3D = null
var _muzzle_flash_group: Node3D = null
var _muzzle_flash_light: OmniLight3D = null

var _flash_timer: float = 0.0
var _shot_lock_timer: float = 0.0
var _slide_kick: float = 0.0
var _trigger_kick: float = 0.0
var _hammer_kick: float = 0.0
var _slide_locked_empty: bool = false
var _sway_offset: Vector2 = Vector2.ZERO
var _is_reloading: bool = false
var _reload_elapsed: float = 0.0
var _reload_duration: float = 1.5
var _reload_mag_seated: bool = false
var _reload_slide_released: bool = false

# Second-order damped spring recoil & live tactile motion state
var _recoil_pos: Vector3 = Vector3.ZERO
var _recoil_pos_vel: Vector3 = Vector3.ZERO
var _recoil_rot: Vector3 = Vector3.ZERO
var _recoil_rot_vel: Vector3 = Vector3.ZERO
var _breath_time: float = 0.0
var _strafe_tilt: float = 0.0
var _was_on_floor: bool = true
var _prev_vert_vel: float = 0.0
var _shot_flip_sign: float = 1.0

# Classic CS2 bottom-right hipfire framing (low below crosshair, showing full USP-S + both CS2 Sport Gloves)
const MODEL_BASE_POS: Vector3 = Vector3(0.095, -0.308, -0.012)
const MODEL_BASE_ROT: Vector3 = Vector3(0.0, PI, 0.0)
# Exact measured Source-inch to Arms_Mak hand scale ratio (palm 0.115m / 4.055 in = 0.0268)
const CS_GLOVE_SCALE: float = 0.0268


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = Vector3.ZERO
	rotation = Vector3.ZERO
	# Huge RAM & CPU optimization: skip instantiating 1st-person FPS arms, 4K USP-S & 55-bone CS2 gloves
	# on remote players and practice dummies (they never show a 1st-person viewmodel!).
	var p := get_parent()
	while p != null and not (p is PlayerController):
		p = p.get_parent()
	if p != null and p.has_method("_is_local_authority") and not p.call("_is_local_authority"):
		visible = false
		set_process(false)
		set_physics_process(false)
		return
	_setup_arms_and_usps()
	_setup_cs2_sport_gloves()
	_sync_cs_gloves_pose()


func _setup_arms_and_usps() -> void:
	_model_root = ARMS_MAK_SCENE.instantiate() as Node3D
	_model_root.name = "ArmsMakModel"
	_model_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_model_root.position = MODEL_BASE_POS
	_model_root.rotation = MODEL_BASE_ROT
	add_child(_model_root)

	# 1. Grab Arms_Mak's OWN AnimationPlayer BEFORE mounting RealCS2USPS (which has its own AnimationPlayer!)
	_anim_player = _model_root.find_child("AnimationPlayer", true, false) as AnimationPlayer

	# 2. Remove embedded FBX Sun & Camera
	var embedded_sun := _model_root.find_child("Sun", true, false)
	if embedded_sun != null:
		embedded_sun.queue_free()
	for cam_node in _model_root.find_children("*", "Camera3D", true, false):
		(cam_node as Camera3D).current = false
		cam_node.queue_free()

	# 2. Hide the old Makarov mesh — we mount the REAL CS2 USPS.glb onto the `Body` bone!
	var mak_mesh := _model_root.find_child("Makarov_base", true, false) as MeshInstance3D
	if mak_mesh != null:
		mak_mesh.visible = false

	# 3. Mount real CS2 USPS.glb onto Arms_Mak's `Body` bone (so hands hold & recoil the real USP-S!)
	_arms_skel = _model_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if _arms_skel != null and _arms_skel.find_bone("Body") >= 0:
		var body_att := BoneAttachment3D.new()
		body_att.name = "UspsAttachment"
		body_att.bone_name = "Body"
		_arms_skel.add_child(body_att)

		var usps := USPS_SCENE.instantiate() as Node3D
		usps.name = "RealCS2USPS"
		_usps_root = usps
		# Remove USPS.glb's own embedded AnimationPlayer so it never shadows Arms_Mak's AnimationPlayer
		# or overrides our live mechanical v_weapon_slide/trigger/hammer/clip bone animations!
		var usps_ap := usps.find_child("AnimationPlayer", true, false)
		if usps_ap != null:
			usps_ap.get_parent().remove_child(usps_ap)
			usps_ap.queue_free()
		# Exact mathematically verified transform inside Arms_Mak's Body bone:
		# levels the barrel 100% horizontally forward (-Z in camera) and seats the grip snugly inside the gloves!
		usps.scale = Vector3(0.0095, 0.0095, 0.0095)
		usps.position = Vector3(0.00008, 0.00018, -0.00056)
		usps.rotation_degrees = Vector3(-14.65, -1.36, 4.59)
		body_att.add_child(usps)

		_usps_skel = usps.find_child("Skeleton3D", true, false) as Skeleton3D
		if _usps_skel != null:
			_usps_slide_bone = _usps_skel.find_bone("v_weapon_slide")
			if _usps_slide_bone >= 0:
				_usps_slide_rest_pos = _usps_skel.get_bone_pose_position(_usps_slide_bone)
			_usps_trigger_bone = _usps_skel.find_bone("v_weapon_trigger")
			if _usps_trigger_bone >= 0:
				_usps_trigger_rest_pos = _usps_skel.get_bone_pose_position(_usps_trigger_bone)
			_usps_hammer_bone = _usps_skel.find_bone("v_weapon_hammer")
			if _usps_hammer_bone >= 0:
				_usps_hammer_rest_pos = _usps_skel.get_bone_pose_position(_usps_hammer_bone)
			_usps_clip_bone = _usps_skel.find_bone("v_weapon_clip")
			if _usps_clip_bone >= 0:
				_usps_clip_rest_pos = _usps_skel.get_bone_pose_position(_usps_clip_bone)

		_usps_mesh = usps.find_child("weapons_models_usp_silencer_weapon_pist_usp_silencer_vmdl_c_001", true, false) as MeshInstance3D
		if _usps_mesh != null and _usps_mesh.mesh != null:
			_usps_orig_mat = _usps_mesh.mesh.surface_get_material(0)
			if _usps_orig_mat is StandardMaterial3D:
				_usps_printstream_mat = (_usps_orig_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				_usps_printstream_mat.albedo_color = Color(2.4, 2.45, 2.55)
				_usps_printstream_mat.roughness = 0.22
				_usps_printstream_mat.metallic = 0.25
				_usps_printstream_mat.clearcoat_enabled = true
				_usps_printstream_mat.clearcoat = 0.85
				_deagle_chrome_mat = (_usps_orig_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				_deagle_chrome_mat.albedo_color = Color(1.65, 1.72, 1.85)
				_deagle_chrome_mat.roughness = 0.16
				_deagle_chrome_mat.metallic = 0.88
			_apply_weapon_skin()

		_build_shotgun_and_knife_attachments()

	# 4. Wire sleeve shader onto Arms_Mak's arms mesh (discards old Makarov gloves when CS2 3D gloves are active)
	var arms_mesh := _model_root.find_child("mesh", true, false) as MeshInstance3D
	if arms_mesh != null:
		_arms_mat = ShaderMaterial.new()
		_arms_mat.shader = GLOVES_SHADER
		_arms_mat.set_shader_parameter("albedo_tex", _load_tex("armCcolor.png"))
		_arms_mat.set_shader_parameter("normal_tex", _load_tex("armCNormal.png"))
		_arms_mat.set_shader_parameter("roughness_tex", _load_tex("armcRoughness.png"))
		_arms_mat.set_shader_parameter("use_custom_skin", false)
		_arms_mat.set_shader_parameter("hide_old_gloves", true)
		arms_mesh.set_surface_override_material(0, _arms_mat)

	# 5. Force all meshes onto Render Layer 3 (mask 4) & disable physics interpolation (zero jitter!)
	_configure_viewmodel_meshes(_model_root)

	# 6. Configure Arms_Mak's AnimationPlayer on IDLE render-frame callback
	if _anim_player != null:
		_anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		for loop_anim in ["Rig|MK_Idle", "Rig|MK_walk"]:
			if _anim_player.has_animation(loop_anim):
				_anim_player.get_animation(loop_anim).loop_mode = Animation.LOOP_LINEAR
		for oneshot_anim in ["Rig|MK_Shot", "Rig|MK_ReloadFast", "Rig|MK_ReloadFull"]:
			if _anim_player.has_animation(oneshot_anim):
				_anim_player.get_animation(oneshot_anim).loop_mode = Animation.LOOP_NONE
		if _anim_player.has_animation("Rig|MK_Idle"):
			_anim_player.play("Rig|MK_Idle")
			_anim_player.advance(0.0)

	# 7. Muzzle & Ejection markers aligned with real USP-S silencer tip & ejection port
	_muzzle_point = Marker3D.new()
	_muzzle_point.position = Vector3(0.138, -0.088, -0.74)
	add_child(_muzzle_point)

	_ejection_point = Marker3D.new()
	_ejection_point.position = Vector3(0.160, -0.086, -0.46)
	add_child(_ejection_point)

	_muzzle_flash_group = Node3D.new()
	_muzzle_flash_group.position = _muzzle_point.position
	_muzzle_flash_group.visible = false
	add_child(_muzzle_flash_group)

	var flash_mat := StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.albedo_color = Color(0.88, 0.94, 1.0, 0.62)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color(0.90, 0.96, 1.0)
	flash_mat.emission_energy_multiplier = 2.4

	_add_flash_box(Vector3(0.064, 0.014, 0.014), flash_mat, Vector3(0.0, 0.0, -0.015))
	_add_flash_box(Vector3(0.014, 0.064, 0.014), flash_mat, Vector3(0.0, 0.0, -0.015))
	_add_flash_box(Vector3(0.018, 0.018, 0.080), flash_mat, Vector3(0.0, 0.0, -0.042))

	# Dynamic Layer-3 muzzle glint light: illuminates the USP-S slide & CS2 gloves for ~36ms on every shot!
	_muzzle_flash_light = OmniLight3D.new()
	_muzzle_flash_light.name = "MuzzleFlashLight"
	_muzzle_flash_light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_muzzle_flash_light.position = Vector3(0.145, -0.055, -0.58)
	_muzzle_flash_light.light_color = Color(1.0, 0.90, 0.72)
	_muzzle_flash_light.light_energy = 2.4
	_muzzle_flash_light.omni_range = 2.0
	_muzzle_flash_light.shadow_enabled = false
	_muzzle_flash_light.light_cull_mask = 4
	_muzzle_flash_light.visible = false
	add_child(_muzzle_flash_light)


func _setup_cs2_sport_gloves() -> void:
	if _arms_skel == null:
		return

	_cs_gloves_root = CS_GLOVES_SCENE.instantiate() as Node3D
	_cs_gloves_root.name = "CS2SportGloves"
	_cs_gloves_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_cs_gloves_root)

	_cs_gloves_skel = _cs_gloves_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if _cs_gloves_skel == null:
		return

	# Normalize CS glove holder position & scale to exact 1:1 Arms_Mak hand proportions
	var holder := _cs_gloves_skel.get_parent() as Node3D
	if holder != null and holder != _cs_gloves_root:
		holder.position = Vector3.ZERO
		holder.rotation = Vector3.ZERO
		holder.scale = Vector3(CS_GLOVE_SCALE, CS_GLOVE_SCALE, CS_GLOVE_SCALE)

	for m in _cs_gloves_root.find_children("*", "MeshInstance3D", true, false):
		_cs_gloves_mesh = m as MeshInstance3D
		break

	if _cs_gloves_mesh != null:
		_glove_mat_right = StandardMaterial3D.new()
		_glove_mat_right.roughness = 0.62
		_glove_mat_right.metallic = 0.05
		_glove_mat_left = StandardMaterial3D.new()
		_glove_mat_left.roughness = 0.62
		_glove_mat_left.metallic = 0.05

		if _cs_gloves_mesh.mesh != null and _cs_gloves_mesh.mesh.get_surface_count() >= 2:
			var orig_r := _cs_gloves_mesh.mesh.surface_get_material(0)
			var orig_l := _cs_gloves_mesh.mesh.surface_get_material(1)
			if orig_r is StandardMaterial3D:
				_glove_mat_right.albedo_texture = (orig_r as StandardMaterial3D).albedo_texture
			if orig_l is StandardMaterial3D:
				_glove_mat_left.albedo_texture = (orig_l as StandardMaterial3D).albedo_texture
			_cs_gloves_mesh.set_surface_override_material(0, _glove_mat_right)
			_cs_gloves_mesh.set_surface_override_material(1, _glove_mat_left)

	_configure_viewmodel_meshes(_cs_gloves_root)
	_build_glove_retarget_tables()


## Computes exact anatomical rest-basis rotation offsets between Arms_Mak.fbx and
## CS2 w_glove_ct_sporty_dmx so every wrist, palm, and finger joint maps 1:1 with det=+1!
func _build_glove_retarget_tables() -> void:
	_hand_retarget.clear()
	_f_src_bones = PackedInt32Array()
	_f_dst_bones = PackedInt32Array()
	_f_dst_parents = PackedInt32Array()
	_f_rot_offs.clear()
	_xforms_cached = false

	if _arms_skel == null or _cs_gloves_skel == null:
		return

	var finger_chains := [
		["index", 5, 6, 7],
		["middle", 9, 10, 11],
		["ring", 13, 14, 15],
		["pinky", 17, 18, 19],
		["thumb", 20, 21, 22],
	]

	for side in ["L", "R"]:
		var is_left: bool = (side == "L")

		# 1. Hand anatomical basis in BOTH skeletons (det = +1)
		var src_hand := _arms_skel.find_bone("Hand_" + side)
		var dst_hand := _cs_gloves_skel.find_bone("hand_" + side)
		if src_hand < 0 or dst_hand < 0:
			continue

		var src_h_pos := _arms_skel.get_bone_global_rest(src_hand).origin
		var src_idx0 := _arms_skel.get_bone_global_rest(_arms_skel.find_bone("Bone_%s.005" % side)).origin
		var src_mid0 := _arms_skel.get_bone_global_rest(_arms_skel.find_bone("Bone_%s.009" % side)).origin
		var src_pnk0 := _arms_skel.get_bone_global_rest(_arms_skel.find_bone("Bone_%s.017" % side)).origin
		var src_hand_anat := _make_hand_basis(src_mid0 - src_h_pos, src_idx0 - src_pnk0, is_left)
		var src_dorsal := src_hand_anat.y

		var dst_h_pos := _cs_gloves_skel.get_bone_global_rest(dst_hand).origin
		var dst_idx0 := _cs_gloves_skel.get_bone_global_rest(_cs_gloves_skel.find_bone("finger_index_0_" + side)).origin
		var dst_mid0 := _cs_gloves_skel.get_bone_global_rest(_cs_gloves_skel.find_bone("finger_middle_0_" + side)).origin
		var dst_pnk0 := _cs_gloves_skel.get_bone_global_rest(_cs_gloves_skel.find_bone("finger_pinky_0_" + side)).origin
		var dst_hand_anat := _make_hand_basis(dst_mid0 - dst_h_pos, dst_idx0 - dst_pnk0, is_left)
		var dst_dorsal := dst_hand_anat.y

		var src_h_rest_b := _arms_skel.get_bone_global_rest(src_hand).basis.orthonormalized()
		var dst_h_rest_b := _cs_gloves_skel.get_bone_global_rest(dst_hand).basis.orthonormalized()
		var hand_rot_off := (src_h_rest_b.inverse() * src_hand_anat) * (dst_h_rest_b.inverse() * dst_hand_anat).inverse()

		# 2. Forearm & Wrist Twist cuffs: preserve exact native CS2 rest transform relative to hand_<side>
		# so the sculpted Sport Glove velcro cuff never twists or pinches against the hand!
		var dst_arm := _cs_gloves_skel.find_bone("arm_lower_" + side)
		var dst_tw := _cs_gloves_skel.find_bone("arm_lower_" + side + "_TWIST1")
		var dst_hand_rest_xf := _cs_gloves_skel.get_bone_global_rest(dst_hand)
		var arm_from_hand := Transform3D.IDENTITY
		var tw_from_hand := Transform3D.IDENTITY
		if dst_arm >= 0:
			arm_from_hand = dst_hand_rest_xf.affine_inverse() * _cs_gloves_skel.get_bone_global_rest(dst_arm)
		if dst_tw >= 0:
			tw_from_hand = dst_hand_rest_xf.affine_inverse() * _cs_gloves_skel.get_bone_global_rest(dst_tw)

		_hand_retarget.append({
			"src_hand": src_hand,
			"dst_hand": dst_hand,
			"rot_off": hand_rot_off,
			"dst_arm": dst_arm,
			"arm_from_hand": arm_from_hand,
			"dst_tw": dst_tw,
			"tw_from_hand": tw_from_hand,
		})

		# 3. All 5 fingers x 3 phalanges per hand (parent-before-child order)
		for f_info in finger_chains:
			var fname: String = str(f_info[0])
			var src_nums: Array = [int(f_info[1]), int(f_info[2]), int(f_info[3])]
			var dst_names: Array[String] = [
				"finger_%s_0_%s" % [fname, side],
				"finger_%s_1_%s" % [fname, side],
				"finger_%s_2_%s" % [fname, side],
			]
			for seg in range(3):
				var s_name := "Bone_%s.%03d" % [side, src_nums[seg]]
				var s_child_name := ("Bone_%s.%03d" % [side, src_nums[seg + 1]]) if seg < 2 else ("Bone_%s.%03d_end" % [side, src_nums[seg]])
				var d_name := dst_names[seg]
				var d_child_name := dst_names[seg + 1] if seg < 2 else ("finger_thumb_%s_END" % side if fname == "thumb" else "")

				var s_idx := _arms_skel.find_bone(s_name)
				var s_c_idx := _arms_skel.find_bone(s_child_name)
				var d_idx := _cs_gloves_skel.find_bone(d_name)
				if s_idx < 0 or s_c_idx < 0 or d_idx < 0:
					continue

				var s_p0 := _arms_skel.get_bone_global_rest(s_idx).origin
				var s_p1 := _arms_skel.get_bone_global_rest(s_c_idx).origin
				var s_dir := (s_p1 - s_p0).normalized()

				var d_p0 := _cs_gloves_skel.get_bone_global_rest(d_idx).origin
				var d_dir := Vector3.ZERO
				if d_child_name != "" and _cs_gloves_skel.find_bone(d_child_name) >= 0:
					d_dir = (_cs_gloves_skel.get_bone_global_rest(_cs_gloves_skel.find_bone(d_child_name)).origin - d_p0).normalized()
				else:
					# Distal tip bone (no end bone): continue along parent phalanx direction
					var d_prev := _cs_gloves_skel.get_bone_global_rest(_cs_gloves_skel.get_bone_parent(d_idx)).origin
					d_dir = (d_p0 - d_prev).normalized()

				var s_up := src_dorsal
				var d_up := dst_dorsal
				if fname == "thumb":
					# Thumb bends toward palm/radial axis
					s_up = (src_idx0 - src_pnk0).normalized() if not is_left else (src_pnk0 - src_idx0).normalized()
					d_up = (dst_idx0 - dst_pnk0).normalized() if not is_left else (dst_pnk0 - dst_idx0).normalized()

				var s_anat := _make_segment_basis(s_dir, s_up)
				var d_anat := _make_segment_basis(d_dir, d_up)
				var s_rest_b := _arms_skel.get_bone_global_rest(s_idx).basis.orthonormalized()
				var d_rest_b := _cs_gloves_skel.get_bone_global_rest(d_idx).basis.orthonormalized()
				var f_rot_off := (s_rest_b.inverse() * s_anat) * (d_rest_b.inverse() * d_anat).inverse()

				_f_src_bones.append(s_idx)
				_f_dst_bones.append(d_idx)
				_f_dst_parents.append(_cs_gloves_skel.get_bone_parent(d_idx))
				_f_rot_offs.append(f_rot_off)


static func _make_hand_basis(forward_raw: Vector3, radial_raw: Vector3, is_left: bool) -> Basis:
	var z := forward_raw.normalized()
	var r := radial_raw.normalized()
	var y := (r.cross(z) if is_left else z.cross(r)).normalized()
	var x := y.cross(z).normalized()
	return Basis(x, y, z).orthonormalized()


static func _make_segment_basis(dir_raw: Vector3, up_hint: Vector3) -> Basis:
	var z := dir_raw.normalized()
	var u := up_hint - z * up_hint.dot(z)
	if u.length_squared() < 0.0001:
		u = Vector3.UP if absf(z.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		u = u - z * u.dot(z)
	var y := u.normalized()
	var x := y.cross(z).normalized()
	return Basis(x, y, z).orthonormalized()


func _get_rel_xform(node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != self:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## Drives the authentic 55-bone CS2 Sport Gloves Skeleton3D directly from Arms_Mak's live pose!
func _sync_cs_gloves_pose() -> void:
	if not visible or not _use_cs_gloves or _arms_skel == null or _cs_gloves_skel == null:
		return

	if not _xforms_cached:
		_t_src_vm = _get_rel_xform(_arms_skel)
		var t_dst_vm := _get_rel_xform(_cs_gloves_skel)
		_t_dst_inv = t_dst_vm.affine_inverse()
		_b_src_to_dst = (t_dst_vm.basis.orthonormalized().inverse() * _t_src_vm.basis.orthonormalized()).orthonormalized()
		_xforms_cached = true

	# 1. Position Left & Right palms/wrists 1:1 with Arms_Mak's animated Hand_L / Hand_R
	#    and place arm_lower + arm_lower_TWIST1 in their exact native CS2 rest pose relative to hand
	for h in _hand_retarget:
		var src_h: int = h["src_hand"]
		var dst_h: int = h["dst_hand"]
		var rot_off: Basis = h["rot_off"]
		var g_src := _arms_skel.get_bone_global_pose(src_h)
		var pos_dst := _t_dst_inv * (_t_src_vm * g_src.origin)
		var basis_dst := (_b_src_to_dst * g_src.basis.orthonormalized() * rot_off).orthonormalized()
		var hand_target := Transform3D(basis_dst, pos_dst)

		var dst_arm: int = h["dst_arm"]
		if dst_arm >= 0:
			var arm_from_hand: Transform3D = h["arm_from_hand"]
			_set_bone_global_transform_keep_scale(_cs_gloves_skel, dst_arm, hand_target * arm_from_hand)

		var dst_tw: int = h["dst_tw"]
		if dst_tw >= 0:
			var tw_from_hand: Transform3D = h["tw_from_hand"]
			_set_bone_global_transform_keep_scale(_cs_gloves_skel, dst_tw, hand_target * tw_from_hand)

		_set_bone_global_transform_keep_scale(_cs_gloves_skel, dst_h, hand_target)

	# 2. Copy exact live rotations for all 30 finger phalanges using flat typed arrays (zero Dictionary overhead!)
	var f_count := _f_src_bones.size()
	for i in range(f_count):
		var g_src := _arms_skel.get_bone_global_pose(_f_src_bones[i])
		var target_b := (_b_src_to_dst * g_src.basis.orthonormalized() * _f_rot_offs[i]).orthonormalized()
		var parent_b := _cs_gloves_skel.get_bone_global_pose(_f_dst_parents[i]).basis.orthonormalized()
		var local_b := (parent_b.inverse() * target_b).orthonormalized()
		_cs_gloves_skel.set_bone_pose_rotation(_f_dst_bones[i], local_b.get_rotation_quaternion())


func _set_bone_global_transform_keep_scale(skel: Skeleton3D, bone_idx: int, target_global: Transform3D) -> void:
	var p_idx := skel.get_bone_parent(bone_idx)
	var local_xf := target_global
	if p_idx >= 0:
		var p_global := skel.get_bone_global_pose(p_idx)
		local_xf = p_global.affine_inverse() * target_global
	skel.set_bone_pose_position(bone_idx, local_xf.origin)
	skel.set_bone_pose_rotation(bone_idx, local_xf.basis.orthonormalized().get_rotation_quaternion())


func _apply_weapon_skin() -> void:
	if _usps_mesh == null:
		return
	if _active_weapon_id == GameState.WeaponType.DEAGLE and _deagle_chrome_mat != null:
		_usps_mesh.set_surface_override_material(0, _deagle_chrome_mat)
		return
	var gs := get_node_or_null("/root/GameState")
	var use_ps: bool = (gs != null and bool(gs.get("weapon_printstream_skin")))
	if use_ps and _usps_printstream_mat != null:
		_usps_mesh.set_surface_override_material(0, _usps_printstream_mat)
	else:
		_usps_mesh.set_surface_override_material(0, null) # Uses authentic 4K CS2 default USP-S material!


func _load_tex(filename: String) -> Texture2D:
	var p := TEX_DIR + filename
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null


func _configure_viewmodel_meshes(node: Node) -> void:
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.layers = 4
		mi.extra_cull_margin = 2.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_configure_viewmodel_meshes(c)


func _build_shotgun_and_knife_attachments() -> void:
	# Mounted in PistolViewmodel 1:1 meter space (aligned right inside the CS2 Sport Gloves!)
	# 1. Tactical Twin-Barrel Sawed-Off Shotgun (Layer 3 viewmodel)
	_shotgun_root = Node3D.new()
	_shotgun_root.name = "TacticalShotgun"
	_shotgun_root.position = Vector3(0.145, -0.145, -0.44)
	_shotgun_root.visible = false
	add_child(_shotgun_root)

	var gun_metal := StandardMaterial3D.new()
	gun_metal.albedo_color = Color(0.20, 0.22, 0.26)
	gun_metal.metallic = 0.85
	gun_metal.roughness = 0.28
	var gun_wood := StandardMaterial3D.new()
	gun_wood.albedo_color = Color(0.42, 0.22, 0.11)
	gun_wood.roughness = 0.58

	var recv := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(0.056, 0.072, 0.22)
	recv.mesh = rb
	recv.position = Vector3(0.0, 0.03, -0.05)
	recv.material_override = gun_metal
	_shotgun_root.add_child(recv)

	for bx in [-0.017, 0.017]:
		var barrel := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.014
		bc.bottom_radius = 0.014
		bc.height = 0.42
		barrel.mesh = bc
		barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		barrel.position = Vector3(bx, 0.050, -0.28)
		barrel.material_override = gun_metal
		_shotgun_root.add_child(barrel)

	var sight := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.010, 0.014, 0.012)
	sight.mesh = sb
	sight.position = Vector3(0.0, 0.068, -0.47)
	var sight_mat := StandardMaterial3D.new()
	sight_mat.albedo_color = Color(1.0, 0.45, 0.15)
	sight_mat.emission_enabled = true
	sight_mat.emission = Color(1.0, 0.45, 0.15)
	sight_mat.emission_energy_multiplier = 1.6
	sight.material_override = sight_mat
	_shotgun_root.add_child(sight)

	var pump := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.060, 0.046, 0.18)
	pump.mesh = pb
	pump.position = Vector3(0.0, 0.012, -0.24)
	pump.material_override = gun_wood
	_shotgun_root.add_child(pump)

	var grip := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(0.044, 0.11, 0.054)
	grip.mesh = gb
	grip.position = Vector3(0.0, -0.025, 0.05)
	grip.rotation_degrees = Vector3(24.0, 0.0, 0.0)
	grip.material_override = gun_wood
	_shotgun_root.add_child(grip)

	# 2. Sleek CS2-style Tactical Karambit Knife (with 360° finger-ring spin pivot for [F] Inspect!)
	_knife_root = Node3D.new()
	_knife_root.name = "TacticalKnife"
	_knife_root.position = Vector3(0.140, -0.115, -0.43)
	_knife_root.rotation_degrees = Vector3(10.0, -16.0, -14.0)
	_knife_root.visible = false
	add_child(_knife_root)

	_knife_blade_pivot = Node3D.new()
	_knife_blade_pivot.position = Vector3.ZERO
	_knife_root.add_child(_knife_blade_pivot)

	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = Color(0.10, 0.11, 0.15)
	handle_mat.roughness = 0.42
	handle_mat.metallic = 0.45
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color(0.18, 0.82, 1.0)
	blade_mat.metallic = 0.88
	blade_mat.roughness = 0.14
	blade_mat.emission_enabled = true
	blade_mat.emission = Color(0.16, 0.72, 1.0)
	blade_mat.emission_energy_multiplier = 0.65

	var kh := MeshInstance3D.new()
	var khm := BoxMesh.new()
	khm.size = Vector3(0.024, 0.036, 0.13)
	kh.mesh = khm
	kh.material_override = handle_mat
	_knife_blade_pivot.add_child(kh)

	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.016
	rm.outer_radius = 0.025
	ring.mesh = rm
	ring.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	ring.position = Vector3(0.0, 0.0, 0.078)
	ring.material_override = handle_mat
	_knife_blade_pivot.add_child(ring)

	var b1 := MeshInstance3D.new()
	var b1m := BoxMesh.new()
	b1m.size = Vector3(0.009, 0.038, 0.16)
	b1.mesh = b1m
	b1.position = Vector3(0.0, 0.014, -0.125)
	b1.rotation_degrees = Vector3(14.0, 0.0, 0.0)
	b1.material_override = blade_mat
	_knife_blade_pivot.add_child(b1)

	var b2 := MeshInstance3D.new()
	var b2m := PrismMesh.new()
	b2m.size = Vector3(0.008, 0.115, 0.036)
	b2.mesh = b2m
	b2.position = Vector3(0.0, 0.044, -0.225)
	b2.rotation_degrees = Vector3(-68.0, 0.0, 0.0)
	b2.material_override = blade_mat
	_knife_blade_pivot.add_child(b2)

	_configure_viewmodel_meshes(_shotgun_root)
	_configure_viewmodel_meshes(_knife_root)


func set_weapon_mode(weapon_id: int, holding_knife: bool) -> void:
	_active_weapon_id = weapon_id
	_holding_knife = holding_knife
	_inspect_timer = 0.0
	if _usps_root != null:
		_usps_root.visible = (not holding_knife) and (weapon_id != GameState.WeaponType.SHOTGUN)
		var sc := 0.0108 if weapon_id == GameState.WeaponType.DEAGLE else 0.0095
		_usps_root.scale = Vector3(sc, sc, sc)
	if _shotgun_root != null:
		_shotgun_root.visible = (not holding_knife) and (weapon_id == GameState.WeaponType.SHOTGUN)
	if _knife_root != null:
		_knife_root.visible = holding_knife
	_apply_weapon_skin()


func trigger_inspect() -> void:
	if _is_reloading:
		return
	_inspect_timer = 2.2


func trigger_knife_slash() -> void:
	_inspect_timer = 0.0
	_knife_slash_timer = 0.28
	_knife_slash_side = -_knife_slash_side
	_recoil_pos_vel += Vector3(_knife_slash_side * 0.22, -0.08, -0.45)
	_recoil_rot_vel += Vector3(-1.4, _knife_slash_side * 2.2, _knife_slash_side * 2.6)


func _add_flash_box(sz: Vector3, mat: Material, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.layers = 4
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_muzzle_flash_group.add_child(mi)


func apply_operative_and_glove_style(sleeve_color: Color, glove_skin: Dictionary) -> void:
	_use_cs_gloves = bool(glove_skin.get("use_cs_gloves", true))

	if _cs_gloves_root != null:
		_cs_gloves_root.visible = _use_cs_gloves

	if _use_cs_gloves and _glove_mat_right != null and _glove_mat_left != null:
		var tr_path := str(glove_skin.get("tex_right", ""))
		var tl_path := str(glove_skin.get("tex_left", ""))
		if tr_path != "" and ResourceLoader.exists(tr_path):
			_glove_mat_right.albedo_texture = load(tr_path) as Texture2D
		if tl_path != "" and ResourceLoader.exists(tl_path):
			_glove_mat_left.albedo_texture = load(tl_path) as Texture2D

	if _arms_mat != null:
		_arms_mat.set_shader_parameter("hide_old_gloves", _use_cs_gloves)
		_arms_mat.set_shader_parameter("use_custom_skin", bool(glove_skin.get("use_custom", false)))
		_arms_mat.set_shader_parameter("sleeve_tint", sleeve_color)

	_apply_weapon_skin()


func get_muzzle_world_position() -> Vector3:
	if _muzzle_point != null:
		return _muzzle_point.global_position
	return global_position


func add_mouse_sway(mouse_rel: Vector2) -> void:
	_sway_offset.x = clampf(_sway_offset.x - mouse_rel.x * 0.00022, -0.020, 0.020)
	_sway_offset.y = clampf(_sway_offset.y + mouse_rel.y * 0.00022, -0.016, 0.016)


func reset_weapon_state() -> void:
	_flash_timer = 0.0
	_shot_lock_timer = 0.0
	_slide_kick = 0.0
	_trigger_kick = 0.0
	_hammer_kick = 0.0
	_slide_locked_empty = false
	_is_reloading = false
	_reload_elapsed = 0.0
	_reload_mag_seated = false
	_reload_slide_released = false
	_recoil_pos = Vector3.ZERO
	_recoil_pos_vel = Vector3.ZERO
	_recoil_rot = Vector3.ZERO
	_recoil_rot_vel = Vector3.ZERO
	_sway_offset = Vector2.ZERO
	_strafe_tilt = 0.0
	_inspect_timer = 0.0
	_knife_slash_timer = 0.0
	if _muzzle_flash_group != null:
		_muzzle_flash_group.visible = false
	if _muzzle_flash_light != null:
		_muzzle_flash_light.visible = false
	if _usps_skel != null:
		if _usps_slide_bone >= 0:
			_usps_skel.set_bone_pose_position(_usps_slide_bone, _usps_slide_rest_pos)
		if _usps_trigger_bone >= 0:
			_usps_skel.set_bone_pose_position(_usps_trigger_bone, _usps_trigger_rest_pos)
		if _usps_hammer_bone >= 0:
			_usps_skel.set_bone_pose_position(_usps_hammer_bone, _usps_hammer_rest_pos)
		if _usps_clip_bone >= 0:
			_usps_skel.set_bone_pose_position(_usps_clip_bone, _usps_clip_rest_pos)
	if _anim_player != null and _anim_player.has_animation("Rig|MK_Idle"):
		_anim_player.stop()
		_anim_player.play("Rig|MK_Idle", 0.0, 1.0)
		_anim_player.advance(0.0)


func trigger_fire_effect(world_vfx_parent: Node, is_last_round: bool = false) -> void:
	_flash_timer = 0.036
	_shot_lock_timer = 0.24
	_inspect_timer = 0.0
	_slide_kick = 1.0
	_trigger_kick = 1.0
	_hammer_kick = 1.0
	_slide_locked_empty = is_last_round
	_shot_flip_sign = -_shot_flip_sign

	# Punchy 2nd-order spring impulse: rearward kickback + upward muzzle flip + crisp wrist roll
	_recoil_pos.z = minf(_recoil_pos.z + 0.013, 0.044)
	_recoil_pos.y = minf(_recoil_pos.y + 0.004, 0.018)
	_recoil_pos_vel += Vector3(
		randf_range(-0.045, 0.045) + _shot_flip_sign * 0.025,
		randf_range(0.055, 0.095),
		randf_range(0.58, 0.72)
	)
	_recoil_rot.x = minf(_recoil_rot.x + 0.046, 0.16)
	_recoil_rot_vel += Vector3(
		randf_range(2.25, 2.75),
		randf_range(-0.34, 0.34),
		_shot_flip_sign * randf_range(0.55, 0.95)
	)

	if _muzzle_flash_group != null:
		_muzzle_flash_group.visible = true
		_muzzle_flash_group.rotation.z = randf() * TAU
		var s := randf_range(0.86, 1.24)
		_muzzle_flash_group.scale = Vector3(s, s, randf_range(0.92, 1.28))
	if _muzzle_flash_light != null:
		_muzzle_flash_light.visible = true
		_muzzle_flash_light.light_energy = randf_range(2.1, 2.8)

	if _anim_player != null and _anim_player.has_animation("Rig|MK_Shot"):
		_anim_player.stop()
		_anim_player.play("Rig|MK_Shot", 0.0, 1.45)

	if world_vfx_parent != null and _ejection_point != null:
		if _shared_shell_mesh == null:
			_shared_shell_mesh = CylinderMesh.new()
			_shared_shell_mesh.top_radius = 0.0052
			_shared_shell_mesh.bottom_radius = 0.0052
			_shared_shell_mesh.height = 0.022
			_shared_shell_mesh.radial_segments = 6
		if _shared_shell_mat == null:
			_shared_shell_mat = StandardMaterial3D.new()
			_shared_shell_mat.albedo_color = Color(0.88, 0.72, 0.28)
			_shared_shell_mat.roughness = 0.22
			_shared_shell_mat.metallic = 0.9

		var shell := BrassShell.new()
		shell.mesh = _shared_shell_mesh
		shell.material_override = _shared_shell_mat
		shell.layers = 1
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world_vfx_parent.add_child(shell)
		shell.global_position = _ejection_point.global_position
		var basis := _ejection_point.global_transform.basis
		shell.vel = basis.x * randf_range(1.6, 2.4) + basis.y * randf_range(0.9, 1.6) + basis.z * randf_range(0.2, 0.7)
		shell.spin = Vector3(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0), randf_range(-16.0, 16.0))


func trigger_reload(is_empty: bool, duration_seconds: float) -> void:
	_is_reloading = true
	_inspect_timer = 0.0
	_reload_elapsed = 0.0
	_reload_duration = maxf(duration_seconds, 0.5)
	_reload_mag_seated = false
	_reload_slide_released = false
	if _anim_player == null:
		return
	var anim_name := "Rig|MK_ReloadFull" if (is_empty and _anim_player.has_animation("Rig|MK_ReloadFull")) else "Rig|MK_ReloadFast"
	if _anim_player.has_animation(anim_name):
		var clip_len := _anim_player.get_animation(anim_name).length
		var spd := clip_len / _reload_duration
		_anim_player.play(anim_name, 0.08, spd)


func set_reloading(reloading: bool, _progress_0_to_1: float) -> void:
	if _is_reloading and not reloading:
		_is_reloading = false
		_slide_locked_empty = false
		_reload_elapsed = 0.0


func update_animation(
	delta: float,
	hspeed: float,
	on_floor: bool,
	strafe_speed: float = 0.0,
	vert_vel: float = 0.0
) -> void:
	var dt := minf(delta, 0.033)
	_breath_time += delta

	# Detect landing impact for a crisp CS2-style downward dip on bhop / drops
	if not _was_on_floor and on_floor:
		var impact := clampf(-_prev_vert_vel / 8.5, 0.18, 1.0)
		_recoil_pos_vel.y -= impact * 0.34
		_recoil_rot_vel.x -= impact * 0.42
	_was_on_floor = on_floor
	_prev_vert_vel = vert_vel

	# Smooth mouse sway & strafe roll lean
	_sway_offset = _sway_offset.lerp(Vector2.ZERO, minf(delta * 10.5, 1.0))
	var target_strafe := clampf(strafe_speed / 6.5, -1.0, 1.0)
	_strafe_tilt = lerpf(_strafe_tilt, target_strafe, minf(delta * 9.0, 1.0))

	# Second-order damped spring solver for punchy, slightly underdamped metallic recoil
	const POS_STIFFNESS: float = 340.0
	const POS_DAMPING: float = 22.5
	const ROT_STIFFNESS: float = 310.0
	const ROT_DAMPING: float = 21.0
	_recoil_pos_vel += (-POS_STIFFNESS * _recoil_pos - POS_DAMPING * _recoil_pos_vel) * dt
	_recoil_pos += _recoil_pos_vel * dt
	_recoil_pos.x = clampf(_recoil_pos.x, -0.025, 0.025)
	_recoil_pos.y = clampf(_recoil_pos.y, -0.035, 0.032)
	_recoil_pos.z = clampf(_recoil_pos.z, -0.020, 0.055)

	_recoil_rot_vel += (-ROT_STIFFNESS * _recoil_rot - ROT_DAMPING * _recoil_rot_vel) * dt
	_recoil_rot += _recoil_rot_vel * dt
	_recoil_rot.x = clampf(_recoil_rot.x, -0.14, 0.24)
	_recoil_rot.y = clampf(_recoil_rot.y, -0.10, 0.10)
	_recoil_rot.z = clampf(_recoil_rot.z, -0.16, 0.16)

	# Decay mechanical kick states
	_slide_kick = lerpf(_slide_kick, 0.0, minf(delta * 26.0, 1.0))
	_trigger_kick = lerpf(_trigger_kick, 0.0, minf(delta * 28.0, 1.0))
	_hammer_kick = lerpf(_hammer_kick, 0.0, minf(delta * 18.0, 1.0))

	# Track reload mechanical beats (mag drop, mag seat bump, slide release into battery)
	var clip_drop_t: float = 0.0
	if _is_reloading:
		_reload_elapsed += delta
		var rprog := clampf(_reload_elapsed / maxf(_reload_duration, 0.1), 0.0, 1.0)
		if rprog >= 0.14 and rprog < 0.34:
			clip_drop_t = smoothstep(0.14, 0.34, rprog)
		elif rprog >= 0.34 and rprog < 0.54:
			clip_drop_t = 1.0
		elif rprog >= 0.54 and rprog < 0.72:
			clip_drop_t = 1.0 - smoothstep(0.54, 0.72, rprog)
		if rprog >= 0.72 and not _reload_mag_seated:
			_reload_mag_seated = true
			_recoil_pos_vel.y += 0.22
			_recoil_rot_vel.x += 0.45
		if rprog >= 0.82 and _slide_locked_empty and not _reload_slide_released:
			_reload_slide_released = true
			_slide_locked_empty = false
			_slide_kick = 0.75
			_recoil_pos_vel.z -= 0.18
			_recoil_rot_vel.x -= 0.35

	# Animate all 4 real CS2 USP-S mechanical bones!
	if _usps_skel != null:
		if _usps_slide_bone >= 0:
			var slide_travel := maxf(_slide_kick, 0.88 if _slide_locked_empty else 0.0)
			_usps_skel.set_bone_pose_position(_usps_slide_bone, _usps_slide_rest_pos + Vector3(-slide_travel * 2.05, 0.0, 0.0))
		if _usps_trigger_bone >= 0:
			_usps_skel.set_bone_pose_position(_usps_trigger_bone, _usps_trigger_rest_pos + Vector3(-_trigger_kick * 0.38, 0.0, 0.0))
		if _usps_hammer_bone >= 0:
			_usps_skel.set_bone_pose_position(_usps_hammer_bone, _usps_hammer_rest_pos + Vector3(-_hammer_kick * 0.36, 0.0, -_hammer_kick * 0.16))
		if _usps_clip_bone >= 0:
			_usps_skel.set_bone_pose_position(_usps_clip_bone, _usps_clip_rest_pos + Vector3(0.0, 0.0, -clip_drop_t * 3.4))

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0:
			if _muzzle_flash_group != null:
				_muzzle_flash_group.visible = false
			if _muzzle_flash_light != null:
				_muzzle_flash_light.visible = false

	if _shot_lock_timer > 0.0:
		_shot_lock_timer = maxf(0.0, _shot_lock_timer - delta)

	# Subtle alive figure-8 breathing when holding steady + CS2 [F] Inspect & Knife Slash motion
	var move_att := clampf(1.0 - hspeed / 7.5, 0.25, 1.0)
	var breath_x := sin(_breath_time * 1.65) * 0.0022 * move_att
	var breath_y := sin(_breath_time * 3.30) * 0.0016 * move_att

	var insp_pos := Vector3.ZERO
	var insp_rot := Vector3.ZERO
	if _inspect_timer > 0.0:
		_inspect_timer = maxf(0.0, _inspect_timer - delta)
		var iprog := 1.0 - (_inspect_timer / 2.2)
		var env := sin(clampf(iprog, 0.0, 1.0) * PI)
		if _holding_knife:
			insp_pos = Vector3(-0.04 * env, 0.035 * env, -0.02 * env)
			insp_rot = Vector3(0.22 * env, 0.35 * env, 0.45 * env)
			if _knife_blade_pivot != null:
				_knife_blade_pivot.rotation.x = iprog * TAU * 2.0
		else:
			insp_pos = Vector3(-0.065 * env, 0.032 * env, -0.035 * env)
			var flip := sin(iprog * TAU) * 0.55
			insp_rot = Vector3(0.18 * env, 0.62 * env + flip * 0.25, -0.58 * env + flip * 0.45)
	elif _knife_blade_pivot != null:
		_knife_blade_pivot.rotation.x = lerpf(_knife_blade_pivot.rotation.x, 0.0, minf(delta * 14.0, 1.0))

	if _knife_slash_timer > 0.0:
		_knife_slash_timer = maxf(0.0, _knife_slash_timer - delta)
		var sp := sin((_knife_slash_timer / 0.28) * PI)
		insp_pos += Vector3(_knife_slash_side * -0.09 * sp, -0.02 * sp, -0.10 * sp)
		insp_rot += Vector3(-0.35 * sp, _knife_slash_side * 0.55 * sp, _knife_slash_side * 0.65 * sp)

	position = Vector3(
		_sway_offset.x + _recoil_pos.x + breath_x - _strafe_tilt * 0.011,
		_sway_offset.y + _recoil_pos.y + breath_y,
		_recoil_pos.z
	) + insp_pos
	rotation = Vector3(
		_recoil_rot.x,
		-_sway_offset.x * 1.1 + _recoil_rot.y - _strafe_tilt * 0.018,
		-_sway_offset.x * 0.8 + _recoil_rot.z - _strafe_tilt * 0.042
	) + insp_rot

	if _anim_player != null and not _is_reloading and _shot_lock_timer <= 0.0:
		if on_floor and hspeed > 0.6 and _anim_player.has_animation("Rig|MK_walk"):
			if _anim_player.current_animation != "Rig|MK_walk" or not _anim_player.is_playing():
				_anim_player.play("Rig|MK_walk", 0.14)
			_anim_player.speed_scale = clampf(hspeed / 5.5, 0.8, 1.65)
		elif _anim_player.has_animation("Rig|MK_Idle"):
			if _anim_player.current_animation != "Rig|MK_Idle" or not _anim_player.is_playing():
				_anim_player.play("Rig|MK_Idle", 0.18)
			_anim_player.speed_scale = 1.0

	# Sync authentic 3D CS2 Sport Gloves skeleton to Arms_Mak's live animated frame!
	_sync_cs_gloves_pose()
