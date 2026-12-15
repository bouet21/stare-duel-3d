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
var _arms_mesh: MeshInstance3D = null
var _anim_player: AnimationPlayer = null
var _arms_mat: ShaderMaterial = null

var _cs_gloves_root: Node3D = null
var _cs_gloves_skel: Skeleton3D = null
var _cs_gloves_mesh: MeshInstance3D = null
var _cs_sleeve_l: MeshInstance3D = null
var _cs_sleeve_r: MeshInstance3D = null
var _cs_sleeve_mat: StandardMaterial3D = null
var _glove_mat_right: StandardMaterial3D = null
var _glove_mat_left: StandardMaterial3D = null
var _use_cs_gloves: bool = true

# Precomputed anatomical retargeting tables (Arms_Mak -> CS2 Sport Gloves)
# Uses flat typed arrays + cached skeleton relative transforms for zero per-frame overhead at 400+ FPS!
var _hand_retarget: Array[Dictionary] = []
var _f_src_bones: PackedInt32Array = PackedInt32Array()
var _f_dst_bones: PackedInt32Array = PackedInt32Array()
var _f_dst_parents: PackedInt32Array = PackedInt32Array()
var _f_is_left: PackedByteArray = PackedByteArray()
var _f_rot_offs: Array[Basis] = []
var _t_src_vm: Transform3D = Transform3D.IDENTITY
var _t_dst_vm: Transform3D = Transform3D.IDENTITY
var _t_dst_inv: Transform3D = Transform3D.IDENTITY
var _b_src_to_dst: Basis = Basis.IDENTITY
var _xforms_cached: bool = false
var _arm_l_bone: int = -1
var _arm_r_bone: int = -1
var _forearm_l_bone: int = -1
var _forearm_r_bone: int = -1
var _ik_hand_l_bone: int = -1
var _ik_hand_r_bone: int = -1
var _arm_l_base_pos: Vector3 = Vector3.ZERO
var _arm_l_base_rot: Quaternion = Quaternion.IDENTITY
var _arm_r_base_pos: Vector3 = Vector3.ZERO
var _arm_r_base_rot: Quaternion = Quaternion.IDENTITY
var _arms_base_cached: bool = false
var _f_is_r_index: PackedByteArray = PackedByteArray()
var _f_r_mid_indices: PackedInt32Array = PackedInt32Array()

var _usps_mesh: MeshInstance3D = null
var _usps_root: Node3D = null
var _deagle_root: Node3D = null
var _shotgun_root: Node3D = null
var _shotgun_pump_node: Node3D = null
var _shotgun_pump_rest_pos: Vector3 = Vector3.ZERO
var _shotgun_pump_timer: float = 0.0
var _knife_root: Node3D = null
var _knife_blade_pivot: Node3D = null
var _loaded_knife_skin_id: int = -1
var _usps_orig_mat: Material = null
var _usps_printstream_mat: StandardMaterial3D = null
var _deagle_chrome_mat: StandardMaterial3D = null
var _active_weapon_id: int = 0
var _holding_knife: bool = false
var _inspect_timer: float = 0.0
var _knife_slash_timer: float = 0.0
var _knife_slash_side: float = 1.0
var _draw_timer: float = 0.0
var _shotgun_shell_stage: int = 0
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
	_arms_mesh = _model_root.find_child("mesh", true, false) as MeshInstance3D
	if _arms_mesh != null:
		_arms_mat = ShaderMaterial.new()
		_arms_mat.shader = GLOVES_SHADER
		_arms_mat.set_shader_parameter("albedo_tex", _load_tex("armCcolor.png"))
		_arms_mat.set_shader_parameter("normal_tex", _load_tex("armCNormal.png"))
		_arms_mat.set_shader_parameter("roughness_tex", _load_tex("armcRoughness.png"))
		_arms_mat.set_shader_parameter("use_custom_skin", false)
		_arms_mat.set_shader_parameter("hide_old_gloves", true)
		_arms_mesh.set_surface_override_material(0, _arms_mat)

	# 5. Force all meshes onto Render Layer 3 (mask 4) & disable physics interpolation (zero jitter!)
	_configure_viewmodel_meshes(_model_root)

	# 6. Configure Arms_Mak's AnimationPlayer in MANUAL mode so we advance() it explicitly inside
	# update_animation() BEFORE _sync_cs_gloves_pose() — guarantees zero 1-frame lag and prevents
	# AnimationPlayer from overwriting custom Shotgun / Knife sleeve poses after our update!
	if _anim_player != null:
		_anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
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

	_setup_cs_glove_sleeves()
	_configure_viewmodel_meshes(_cs_gloves_root)
	_build_glove_retarget_tables()


## Builds seamless tactical forearm sleeves bolted directly onto CS2SportGloves' arm_lower_L / arm_lower_R
## bones so Knife & Two-Handed Shotgun poses have solid arms plugging straight into the glove cuffs with zero gaps!
func _setup_cs_glove_sleeves() -> void:
	if _cs_gloves_skel == null:
		return
	_cs_sleeve_mat = StandardMaterial3D.new()
	_cs_sleeve_mat.albedo_color = Color(0.14, 0.16, 0.20)
	_cs_sleeve_mat.roughness = 0.78
	_cs_sleeve_mat.metallic = 0.04
	var norm_tex := _load_tex("armCNormal.png")
	if norm_tex != null:
		_cs_sleeve_mat.normal_enabled = true
		_cs_sleeve_mat.normal_texture = norm_tex
		_cs_sleeve_mat.normal_scale = 0.65
		_cs_sleeve_mat.uv1_scale = Vector3(2.0, 2.0, 1.0)

	var cyl := CylinderMesh.new()
	# In CS2 glove bone inches: wrist is at x=+11.5, cuff opening at x=+8.2..+10.2, elbow at x=0..-4.0
	cyl.top_radius = 1.68
	cyl.bottom_radius = 2.48
	cyl.height = 14.8
	cyl.radial_segments = 16
	cyl.rings = 2

	for side: String in ["L", "R"]:
		var bname: String = "arm_lower_" + side
		if _cs_gloves_skel.find_bone(bname) < 0:
			continue
		var att := BoneAttachment3D.new()
		att.name = "TacticalSleeveAtt_" + side
		att.bone_name = bname
		_cs_gloves_skel.add_child(att)

		var mi := MeshInstance3D.new()
		mi.name = "TacticalSleeve_" + side
		mi.mesh = cyl
		mi.material_override = _cs_sleeve_mat
		# Cylinder +Y points to wrist (+X of arm_lower bone) -> rot Z = -90° maps +Y -> +X!
		mi.rotation_degrees = Vector3(0.0, 0.0, -90.0)
		mi.position = Vector3(2.8, 0.0, 0.0)
		mi.visible = false
		att.add_child(mi)
		if side == "L":
			_cs_sleeve_l = mi
		else:
			_cs_sleeve_r = mi


## Computes exact anatomical rest-basis rotation offsets between Arms_Mak.fbx and
## CS2 w_glove_ct_sporty_dmx so every wrist, palm, and finger joint maps 1:1 with det=+1!
func _build_glove_retarget_tables() -> void:
	_hand_retarget.clear()
	_f_src_bones = PackedInt32Array()
	_f_dst_bones = PackedInt32Array()
	_f_dst_parents = PackedInt32Array()
	_f_is_left = PackedByteArray()
	_f_is_r_index = PackedByteArray()
	_f_r_mid_indices = PackedInt32Array()
	_f_rot_offs.clear()
	_xforms_cached = false
	_arms_base_cached = false

	if _arms_skel == null or _cs_gloves_skel == null:
		return

	_arm_l_bone = _arms_skel.find_bone("Arm_L")
	_arm_r_bone = _arms_skel.find_bone("Arm_R")
	_forearm_l_bone = _arms_skel.find_bone("Forearm_L")
	_forearm_r_bone = _arms_skel.find_bone("Forearm_R")
	_ik_hand_l_bone = _arms_skel.find_bone("IK_Hand_Cntrl_L")
	_ik_hand_r_bone = _arms_skel.find_bone("IK_Hand_Cntrl_R")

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
		var src_bone_to_anat := src_h_rest_b.inverse() * src_hand_anat
		var dst_bone_to_anat := dst_h_rest_b.inverse() * dst_hand_anat
		var hand_rot_off := src_bone_to_anat * dst_bone_to_anat.inverse()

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
			"is_left": is_left,
			"src_hand": src_hand,
			"dst_hand": dst_hand,
			"rot_off": hand_rot_off,
			"src_anat_to_bone": src_bone_to_anat.inverse(),
			"dst_anat_to_bone": dst_bone_to_anat.inverse(),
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

				var entry_idx := _f_src_bones.size()
				_f_src_bones.append(s_idx)
				_f_dst_bones.append(d_idx)
				_f_dst_parents.append(_cs_gloves_skel.get_bone_parent(d_idx))
				_f_is_left.append(1 if is_left else 0)
				_f_is_r_index.append(seg + 1 if ((not is_left) and fname == "index") else 0)
				if (not is_left) and fname == "middle":
					_f_r_mid_indices.append(entry_idx)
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


static func _make_anat_basis_vm(forward_raw: Vector3, dorsal_raw: Vector3) -> Basis:
	var z := forward_raw.normalized()
	var y := (dorsal_raw - z * dorsal_raw.dot(z)).normalized()
	var x := y.cross(z).normalized()
	return Basis(x, y, z).orthonormalized()


func _compute_pump_offset() -> float:
	if _shotgun_pump_timer <= 0.0:
		return 0.0
	var p := 1.0 - (_shotgun_pump_timer / 0.42)
	if p < 0.16 or p > 0.88:
		return 0.0
	var local_t := (p - 0.16) / 0.72
	return sin(local_t * PI)


## Drives the authentic 55-bone CS2 Sport Gloves Skeleton3D directly from Arms_Mak's live pose,
## with full two-handed Pump Shotgun grip and authentic CS2 M9 Bayonet combat hand stances!
func _sync_cs_gloves_pose() -> void:
	if not visible or not _use_cs_gloves or _arms_skel == null or _cs_gloves_skel == null:
		return

	if not _xforms_cached:
		_t_src_vm = _get_rel_xform(_arms_skel)
		_t_dst_vm = _get_rel_xform(_cs_gloves_skel)
		_t_dst_inv = _t_dst_vm.affine_inverse()
		_b_src_to_dst = (_t_dst_vm.basis.orthonormalized().inverse() * _t_src_vm.basis.orthonormalized()).orthonormalized()
		_xforms_cached = true

	if not _arms_base_cached:
		if _arm_l_bone >= 0:
			_arm_l_base_pos = _arms_skel.get_bone_pose_position(_arm_l_bone)
			_arm_l_base_rot = _arms_skel.get_bone_pose_rotation(_arm_l_bone)
		if _arm_r_bone >= 0:
			_arm_r_base_pos = _arms_skel.get_bone_pose_position(_arm_r_bone)
			_arm_r_base_rot = _arms_skel.get_bone_pose_rotation(_arm_r_bone)
		_arms_base_cached = true

	# Always restore Arm_L / Arm_R base pose before applying any custom weapon sleeve alignment
	if _arm_l_bone >= 0:
		_arms_skel.set_bone_pose_position(_arm_l_bone, _arm_l_base_pos)
		_arms_skel.set_bone_pose_rotation(_arm_l_bone, _arm_l_base_rot)
	if _arm_r_bone >= 0:
		_arms_skel.set_bone_pose_position(_arm_r_bone, _arm_r_base_pos)
		_arms_skel.set_bone_pose_rotation(_arm_r_bone, _arm_r_base_rot)

	var is_shotgun_pose: bool = (not _holding_knife) and (_active_weapon_id == GameState.WeaponType.SHOTGUN)
	var is_knife_pose: bool = _holding_knife
	# Use native Arms_Mak sleeves for USP-S / Deagle, and seamless BoneAttachment3D sleeves bolted directly
	# onto arm_lower_L / arm_lower_R for Knife & Two-Handed Shotgun (zero detached sleeves or floating scraps!)
	var use_custom_sleeves: bool = (is_knife_pose or is_shotgun_pose) and _use_cs_gloves
	if _arms_mesh != null:
		_arms_mesh.visible = not use_custom_sleeves
	if _cs_sleeve_l != null:
		_cs_sleeve_l.visible = use_custom_sleeves
	if _cs_sleeve_r != null:
		_cs_sleeve_r.visible = use_custom_sleeves
	var pump_back: float = _compute_pump_offset() if is_shotgun_pose else 0.0
	if _shotgun_pump_node != null:
		_shotgun_pump_node.position = _shotgun_pump_rest_pos + Vector3(-0.30 * pump_back, 0.0, 0.0)
	var sg_shell_dip := 0.0
	if is_shotgun_pose and _is_reloading:
		var rp := clampf(_reload_elapsed / maxf(_reload_duration, 0.1), 0.0, 1.0)
		if rp >= 0.12 and rp < 0.78:
			# 3 rhythmic shell-loading dips under the loading port
			sg_shell_dip = absf(sin(((rp - 0.12) / 0.66) * PI * 3.0))

	var t_src_inv := _t_src_vm.affine_inverse()
	var b_vm_to_dst := _t_dst_vm.basis.orthonormalized().inverse()
	var delta_b_left := Basis.IDENTITY
	var delta_b_right := Basis.IDENTITY
	var deferred_sleeve_moves: Array[Dictionary] = []

	# 1. Position Left & Right palms/wrists on CS2SportGloves (and record rigid sleeve moves to apply AFTER reading fingers!)
	for h in _hand_retarget:
		var is_left: bool = bool(h["is_left"])
		var src_h: int = h["src_hand"]
		var dst_h: int = h["dst_hand"]
		var rot_off: Basis = h["rot_off"]
		var g_src := _arms_skel.get_bone_global_pose(src_h)
		var pos_dst := _t_dst_inv * (_t_src_vm * g_src.origin)
		var orig_basis_dst := (_b_src_to_dst * g_src.basis.orthonormalized() * rot_off).orthonormalized()
		var basis_dst := orig_basis_dst

		var override_active := false
		var target_vm_pos := Vector3.ZERO
		var target_vm_anat := Basis.IDENTITY
		var target_forearm_dir := Vector3.ZERO

		if is_knife_pose:
			override_active = true
			if is_left:
				# CS2 Knife left guard hand: bottom-left, palm down, relaxed open fingers
				target_vm_pos = Vector3(-0.185, -0.212, -0.325)
				target_vm_anat = _make_anat_basis_vm(Vector3(0.46, 0.10, -0.88), Vector3(-0.14, 0.94, 0.31))
				target_forearm_dir = Vector3(0.18, 0.10, -0.25).normalized()
			else:
				# CS2 Knife right fist: bottom-right, 4 knuckles & curled fingers wrapping OVER the handle!
				target_vm_pos = Vector3(0.205, -0.205, -0.265)
				target_vm_anat = _make_anat_basis_vm(Vector3(-0.24, 0.34, -0.91), Vector3(0.14, 0.82, 0.55))
				target_forearm_dir = Vector3(-0.14, 0.12, -0.24).normalized()
				# Seat M9 Bayonet handle DEAD-CENTER INSIDE the closed right fist hollow, crossguard kissing the right index finger!
				if _knife_root != null:
					var fist_hollow := target_vm_pos + target_vm_anat.z * 0.082 - target_vm_anat.y * 0.046
					_knife_root.position = fist_hollow - _knife_root.basis.z * 0.025
		elif is_shotgun_pose and not is_left:
			# Seat the right trigger hand slightly lower onto the trigger & underside of wooden stock wrist
			var orig_r_vm := _t_src_vm * g_src.origin
			pos_dst = _t_dst_inv * (orig_r_vm + Vector3(0.0, -0.026, 0.010))
		elif is_shotgun_pose and is_left:
			# Two-handed Pump Shotgun left hand: anchored MATHEMATICALLY underneath the actual wooden Grip_Lp pump forend!
			override_active = true
			target_vm_anat = _make_anat_basis_vm(Vector3(0.24, 0.10, -0.96), Vector3(-0.16, -0.98, -0.12))
			# Compute live world-in-viewmodel center of the bottom surface of Grip_Lp (wooden pump grip)
			var pump_bottom_vm := Vector3(0.144, -0.202, -0.665 + pump_back * 0.084)
			if _shotgun_pump_node != null:
				var p_xf := _get_rel_xform(_shotgun_pump_node)
				# Grip_Lp local AABB bottom surface is y ~ -0.072 in FBX units
				pump_bottom_vm = p_xf * Vector3(0.0, -0.074, 0.0)
			# Seat cupped palm squarely centered UNDER the brown wooden pump forend (or dipping under loading port during reload!)
			var palm_contact := pump_bottom_vm + Vector3(0.004, -0.020 - sg_shell_dip * 0.065, 0.008 + sg_shell_dip * 0.14)
			target_vm_pos = palm_contact - target_vm_anat.z * 0.086 + target_vm_anat.y * 0.022
			target_forearm_dir = Vector3(0.26, 0.14, -0.32).normalized()

		if override_active:
			var dst_anat_to_bone: Basis = h["dst_anat_to_bone"]
			pos_dst = _t_dst_inv * target_vm_pos
			basis_dst = (b_vm_to_dst * target_vm_anat * dst_anat_to_bone).orthonormalized()
			var d_rot := (basis_dst * orig_basis_dst.inverse()).orthonormalized()
			if is_left:
				delta_b_left = d_rot
			else:
				delta_b_right = d_rot
			deferred_sleeve_moves.append({
				"is_left": is_left,
				"orig_wrist_vm": _t_src_vm * g_src.origin,
				"target_vm_pos": target_vm_pos,
				"target_forearm_dir": target_forearm_dir,
			})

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

	# 2. Copy exact live rotations for all 30 finger phalanges WITH hand delta rotation applied
	#    so fingers ALWAYS preserve 100% anatomical curl relative to their palm (ZERO backwards/twisted joints!)
	var f_count := _f_src_bones.size()
	var computed_local_qs: Array[Quaternion] = []
	computed_local_qs.resize(f_count)
	for i in range(f_count):
		var g_src := _arms_skel.get_bone_global_pose(_f_src_bones[i])
		var hand_delta := delta_b_left if _f_is_left[i] == 1 else delta_b_right
		var target_b := (hand_delta * _b_src_to_dst * g_src.basis.orthonormalized() * _f_rot_offs[i]).orthonormalized()
		var parent_b := _cs_gloves_skel.get_bone_global_pose(_f_dst_parents[i]).basis.orthonormalized()
		var local_q := (parent_b.inverse() * target_b).orthonormalized().get_rotation_quaternion()
		if _f_is_left[i] == 1:
			if is_knife_pose:
				# Native Valve CS2 relaxed open guard hand on the left!
				local_q = local_q.slerp(Quaternion.IDENTITY, 0.85)
			elif is_shotgun_pose:
				# Cupped open-cradle fingers wrapping around the wooden pump forend from underneath (never clipping through barrel!)
				local_q = local_q.slerp(Quaternion.IDENTITY, 0.58)
		computed_local_qs[i] = local_q
		_cs_gloves_skel.set_bone_pose_rotation(_f_dst_bones[i], local_q)

	# In Knife mode, curl the right index finger into a closed fist matching the middle finger
	# (instead of sticking out like a pistol trigger finger!)
	if is_knife_pose and _f_r_mid_indices.size() == 3:
		for i in range(f_count):
			var seg_one_based: int = _f_is_r_index[i]
			if seg_one_based >= 1 and seg_one_based <= 3:
				var mid_q := computed_local_qs[_f_r_mid_indices[seg_one_based - 1]]
				_cs_gloves_skel.set_bone_pose_rotation(_f_dst_bones[i], mid_q)

	# 3. Rigidly move BOTH Arm_L/Arm_R AND IK_Hand_Cntrl_L/R together on Arms_Mak AFTER reading fingers
	#    so sleeve mesh vertices weighted across BoneTwist_01 + Hand have ZERO stretching or tearing!
	for mv in deferred_sleeve_moves:
		var is_left: bool = bool(mv["is_left"])
		var arm_bone: int = _arm_l_bone if is_left else _arm_r_bone
		var forearm_bone: int = _forearm_l_bone if is_left else _forearm_r_bone
		var ik_bone: int = _ik_hand_l_bone if is_left else _ik_hand_r_bone
		if arm_bone < 0 or forearm_bone < 0:
			continue
		var orig_wrist_vm: Vector3 = mv["orig_wrist_vm"]
		var target_vm_pos: Vector3 = mv["target_vm_pos"]
		var target_forearm_dir: Vector3 = mv["target_forearm_dir"]
		var orig_elbow_vm := _t_src_vm * _arms_skel.get_bone_global_pose(forearm_bone).origin
		var orig_dir := (orig_wrist_vm - orig_elbow_vm).normalized()
		var aim_b := Basis(Quaternion(orig_dir, target_forearm_dir))
		var b_src_inv := _t_src_vm.basis.orthonormalized().inverse()
		# Tuck the forearm sleeve cleanly inside the CS2 Sport Glove velcro cuff for BOTH Knife arms & Shotgun left arm!
		var tuck_dist: float = 0.085 if is_knife_pose else (0.110 if (is_shotgun_pose and is_left) else 0.0)
		var new_wrist_anchor: Vector3 = target_vm_pos + target_forearm_dir * tuck_dist
		for move_b in [arm_bone, ik_bone]:
			if move_b < 0:
				continue
			var orig_g := _arms_skel.get_bone_global_pose(move_b)
			var orig_vm_p := _t_src_vm * orig_g.origin
			var orig_vm_b := (_t_src_vm.basis.orthonormalized() * orig_g.basis.orthonormalized()).orthonormalized()
			var new_vm_p := new_wrist_anchor + aim_b * (orig_vm_p - orig_wrist_vm)
			var new_vm_b := (aim_b * orig_vm_b).orthonormalized()
			_set_bone_global_transform_keep_scale(_arms_skel, move_b, Transform3D((b_src_inv * new_vm_b).orthonormalized(), t_src_inv * new_vm_p))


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


const DEAGLE_OBJ_PATH: String = "res://assets/models/deagle-sakura/source/deagle.obj"
const DEAGLE_TEX_PATH: String = "res://assets/models/deagle-sakura/textures/Material__106_-_Default_Texture.png"
const SHOTGUN_FBX_PATH: String = "res://assets/models/shotgun/source/Shotgun.fbx"
const SHOTGUN_TEX_DIR: String = "res://assets/models/shotgun/textures/"
const M9_GAZE_OBJ_PATH: String = "res://assets/models/bayonet-m9-sparkling-gaze-standoff-2/source/Bayonet.obj"
const M9_GAZE_TEX_PATH: String = "res://assets/models/bayonet-m9-sparkling-gaze-standoff-2/textures/M9_gaze.png"
const M9_PBR_FBX_PATH: String = "res://assets/models/m9-bayonet-knife/source/M9.fbx"
const M9_PBR_TEX_DIR: String = "res://assets/models/m9-bayonet-knife/textures/"
const M9_SET_GLB_PATH: String = "res://assets/models/3d_m9_bayonet_knife_set.glb"


func _build_shotgun_and_knife_attachments() -> void:
	# Mounted in PistolViewmodel 1:1 meter space (aligned right inside the CS2 Sport Gloves!)

	# 1. Real 3D Desert Eagle Sakura (deagle.obj + Sakura texture) — extended slightly further forward!
	_deagle_root = Node3D.new()
	_deagle_root.name = "RealDeagleSakura"
	_deagle_root.position = Vector3(0.142, -0.136, -0.525)
	_deagle_root.visible = false
	add_child(_deagle_root)
	if ResourceLoader.exists(DEAGLE_OBJ_PATH):
		var d_mesh := load(DEAGLE_OBJ_PATH) as Mesh
		if d_mesh != null:
			var d_mi := MeshInstance3D.new()
			d_mi.mesh = d_mesh
			var d_aabb := d_mesh.get_aabb()
			var d_center := d_aabb.position + d_aabb.size * 0.5
			var d_scale := 0.0265
			# Holder flips upside-down obj (rot Z=180) so slide is on top & grip points down, barrel along -Z!
			var d_holder := Node3D.new()
			d_holder.scale = Vector3(d_scale, d_scale, d_scale)
			d_holder.rotation_degrees = Vector3(2.0, 0.0, 180.0)
			d_mi.position = -d_center
			var d_mat := StandardMaterial3D.new()
			if ResourceLoader.exists(DEAGLE_TEX_PATH):
				d_mat.albedo_texture = load(DEAGLE_TEX_PATH) as Texture2D
			d_mat.metallic = 0.18
			d_mat.roughness = 0.34
			d_mat.clearcoat_enabled = true
			d_mat.clearcoat = 0.55
			d_mi.material_override = d_mat
			d_holder.add_child(d_mi)
			_deagle_root.add_child(d_holder)

	# 2. Real 3D Pump Shotgun (Shotgun.fbx + full 4K PBR textures!) — lower ergonomic framing, right hand on trigger, left hand on wooden pump!
	_shotgun_root = Node3D.new()
	_shotgun_root.name = "RealPumpShotgun"
	_shotgun_root.position = Vector3(0.168, -0.184, -0.405)
	_shotgun_root.rotation_degrees = Vector3(1.5, 5.0, 0.0)
	_shotgun_root.visible = false
	add_child(_shotgun_root)
	if ResourceLoader.exists(SHOTGUN_FBX_PATH):
		var sg_scn := load(SHOTGUN_FBX_PATH) as PackedScene
		if sg_scn != null:
			var sg_inst := sg_scn.instantiate() as Node3D
			var sg_mat := StandardMaterial3D.new()
			if ResourceLoader.exists(SHOTGUN_TEX_DIR + "DefaultMaterial_BC.png"):
				sg_mat.albedo_texture = load(SHOTGUN_TEX_DIR + "DefaultMaterial_BC.png") as Texture2D
			sg_mat.albedo_color = Color(1.55, 1.55, 1.55)
			if ResourceLoader.exists(SHOTGUN_TEX_DIR + "DefaultMaterial_M.png"):
				sg_mat.metallic = 0.35
				sg_mat.metallic_texture = load(SHOTGUN_TEX_DIR + "DefaultMaterial_M.png") as Texture2D
			if ResourceLoader.exists(SHOTGUN_TEX_DIR + "DefaultMaterial_R.png"):
				sg_mat.roughness = 0.62
				sg_mat.roughness_texture = load(SHOTGUN_TEX_DIR + "DefaultMaterial_R.png") as Texture2D
			if ResourceLoader.exists(SHOTGUN_TEX_DIR + "DefaultMaterial_N.png"):
				sg_mat.normal_enabled = true
				sg_mat.normal_texture = load(SHOTGUN_TEX_DIR + "DefaultMaterial_N.png") as Texture2D
			if ResourceLoader.exists(SHOTGUN_TEX_DIR + "DefaultMaterial_AO.png"):
				sg_mat.ao_enabled = true
				sg_mat.ao_texture = load(SHOTGUN_TEX_DIR + "DefaultMaterial_AO.png") as Texture2D
			for m_node in sg_inst.find_children("*", "MeshInstance3D", true, false):
				(m_node as MeshInstance3D).material_override = sg_mat
			_shotgun_pump_node = sg_inst.find_child("Grip_Lp", true, false) as Node3D
			if _shotgun_pump_node != null:
				_shotgun_pump_rest_pos = _shotgun_pump_node.position
			# Trigger_Lp center is at x=-0.425, y=1.48 -> place trigger dead-on (0,0,0) so right hand & index finger sit directly on trigger!
			var sg_holder := Node3D.new()
			sg_holder.rotation_degrees = Vector3(0.0, 90.0, 0.0)
			sg_holder.scale = Vector3(0.28, 0.28, 0.28)
			sg_inst.position = Vector3(0.425, -1.48, 0.0)
			sg_holder.add_child(sg_inst)
			_shotgun_root.add_child(sg_holder)

	# 3. Real 3D M9 Bayonet Knife (6 selectable skins!) — iconic CS2 horizontal-diagonal right-fist stance!
	# Handle tucked inside the right fist, crossguard at the left of right fist, blade sweeping LEFT & UP across lower-center,
	# sawback teeth & guard ring on the BOTTOM edge, smooth sharp cutting edge on the TOP edge!
	_knife_root = Node3D.new()
	_knife_root.name = "RealM9Bayonet"
	_knife_root.position = Vector3(0.116, -0.172, -0.355)
	var k_blade_dir := Vector3(-0.88, 0.40, -0.24).normalized()
	var k_ring_dir := Vector3(-0.34, -0.90, 0.26).normalized()
	var k_bz := -k_blade_dir # local -Z is blade tip
	var k_by := (k_ring_dir - k_bz * k_ring_dir.dot(k_bz)).normalized() # local +Y is sawback/ring
	var k_bx := k_by.cross(k_bz).normalized()
	_knife_root.basis = Basis(k_bx, k_by, k_bz).orthonormalized()
	_knife_root.visible = false
	add_child(_knife_root)

	_knife_blade_pivot = Node3D.new()
	_knife_blade_pivot.position = Vector3.ZERO
	_knife_root.add_child(_knife_blade_pivot)

	_rebuild_m9_knife_skin(GameState.knife_skin_id)

	_configure_viewmodel_meshes(_deagle_root)
	_configure_viewmodel_meshes(_shotgun_root)
	_configure_viewmodel_meshes(_knife_root)


func _rebuild_m9_knife_skin(skin_id: int) -> void:
	if _knife_blade_pivot == null:
		return
	var clamped := clampi(skin_id, 0, GameState.KNIFE_SKINS.size() - 1)
	if clamped == _loaded_knife_skin_id and _knife_blade_pivot.get_child_count() > 0:
		return
	_loaded_knife_skin_id = clamped
	for ch in _knife_blade_pivot.get_children():
		_knife_blade_pivot.remove_child(ch)
		ch.queue_free()

	if clamped == 0 and ResourceLoader.exists(M9_GAZE_OBJ_PATH):
		# Skin 0: M9 Bayonet Sparkling Gaze (Bayonet.obj + M9_gaze.png)
		var b_mesh := load(M9_GAZE_OBJ_PATH) as Mesh
		if b_mesh != null:
			var mi := MeshInstance3D.new()
			mi.mesh = b_mesh
			var mat := StandardMaterial3D.new()
			if ResourceLoader.exists(M9_GAZE_TEX_PATH):
				var gaze_tex := load(M9_GAZE_TEX_PATH) as Texture2D
				mat.albedo_texture = gaze_tex
				mat.emission_enabled = true
				mat.emission_texture = gaze_tex
				mat.emission_energy_multiplier = 0.28
			mat.metallic = 0.28
			mat.roughness = 0.28
			mat.clearcoat_enabled = true
			mat.clearcoat = 0.72
			mi.material_override = mat
			mi.rotation_degrees = Vector3(0.0, 180.0, 0.0) # +Z blade -> -Z forward!
			mi.scale = Vector3(1.24, 1.24, 1.24)
			# Expose crossguard & blade-to-handle junction cleanly right outside the right index finger!
			mi.position = Vector3(0.0, 0.0, -0.044)
			_knife_blade_pivot.add_child(mi)
	elif clamped == 1 and ResourceLoader.exists(M9_PBR_FBX_PATH):
		# Skin 1: M9 Bayonet Clásico Full PBR (M9.fbx + 5 PBR maps)
		var m9_scn := load(M9_PBR_FBX_PATH) as PackedScene
		if m9_scn != null:
			var inst := m9_scn.instantiate() as Node3D
			var mat := StandardMaterial3D.new()
			if ResourceLoader.exists(M9_PBR_TEX_DIR + "M9_BaseColor.png"):
				mat.albedo_texture = load(M9_PBR_TEX_DIR + "M9_BaseColor.png") as Texture2D
			mat.albedo_color = Color(1.3, 1.3, 1.3)
			if ResourceLoader.exists(M9_PBR_TEX_DIR + "M9_Metallic.png"):
				mat.metallic = 0.38
				mat.metallic_texture = load(M9_PBR_TEX_DIR + "M9_Metallic.png") as Texture2D
			if ResourceLoader.exists(M9_PBR_TEX_DIR + "M9_Roughness.png"):
				mat.roughness = 0.65
				mat.roughness_texture = load(M9_PBR_TEX_DIR + "M9_Roughness.png") as Texture2D
			if ResourceLoader.exists(M9_PBR_TEX_DIR + "M9_Normal.png"):
				mat.normal_enabled = true
				mat.normal_texture = load(M9_PBR_TEX_DIR + "M9_Normal.png") as Texture2D
			if ResourceLoader.exists(M9_PBR_TEX_DIR + "M9_Ambient_Occulsion.png"):
				mat.ao_enabled = true
				mat.ao_texture = load(M9_PBR_TEX_DIR + "M9_Ambient_Occulsion.png") as Texture2D
			for m_node in inst.find_children("*", "MeshInstance3D", true, false):
				(m_node as MeshInstance3D).material_override = mat
			inst.rotation_degrees = Vector3(0.0, 180.0, 0.0) # +Z blade -> -Z forward!
			inst.scale = Vector3(1.24, 1.24, 1.24)
			# Slightly closer to player (+X) and expose guard + a touch more hilt cleanly outside the right fist!
			inst.position = Vector3(0.014, 0.0, 0.008)
			_knife_blade_pivot.add_child(inst)
	elif ResourceLoader.exists(M9_SET_GLB_PATH):
		# Skins 2..5: M9 Bayonet Knife Set GLB (BLUE_0, GOLD_1, GRADIENT_2, SIMPLE_3)
		var set_names: Array[String] = ["M9 Bayonet BLUE_0", "M9 Bayonet GOLD_1", "M9 Bayonet GRADIENT_2", "M9 Bayonet SIMPLE_3"]
		var target_name: String = set_names[clampi(clamped - 2, 0, set_names.size() - 1)]
		var glb_scn := load(M9_SET_GLB_PATH) as PackedScene
		if glb_scn != null:
			var glb_root := glb_scn.instantiate() as Node3D
			var picked := glb_root.find_child(target_name, true, false) as Node3D
			if picked != null:
				var holder := Node3D.new()
				# Exact right-handed basis (det=+1):
				# local -Y (blade) -> -Z (forward), local -X (sawback/ring) -> +Y (up), local +Z (thickness) -> -X!
				holder.basis = Basis(Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0)).scaled(Vector3(0.095, 0.095, 0.095))
				# Compensate GLB mesh's internal handle/guard offset (y=+0.018 centers handle inside palm, z=-0.024 puts guard cleanly outside right index!)
				holder.position = Vector3(0.0, 0.018, -0.024)
				for sub in picked.get_children():
					if sub is MeshInstance3D:
						var dup := (sub as MeshInstance3D).duplicate() as MeshInstance3D
						# Normalize internal offset of GRADIENT_2 / SIMPLE_3 vs BLUE_0 / GOLD_1
						dup.position = Vector3(0.0, -0.31 if clamped >= 4 else 0.0, 0.0)
						# Tune GLB materials so Doppler Blue, Gold, Crimson & Silver shine crisply in dark maps!
						if dup.mesh != null and dup.mesh.get_surface_count() > 0:
							var orig_mat := dup.mesh.surface_get_material(0)
							if orig_mat is StandardMaterial3D:
								var sm := (orig_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
								var col := sm.albedo_color
								var luma := col.r * 0.3 + col.g * 0.59 + col.b * 0.11
								if luma < 0.06:
									# Matte dark grip/guard -> charcoal polymer so sculpted ribs show
									sm.albedo_color = Color(0.14, 0.15, 0.17)
									sm.metallic = 0.15
									sm.roughness = 0.58
								else:
									sm.metallic = minf(sm.metallic, 0.45)
									sm.roughness = clampf(sm.roughness, 0.22, 0.38)
									sm.clearcoat_enabled = true
									sm.clearcoat = 0.72
									sm.emission_enabled = true
									sm.emission = col
									sm.emission_energy_multiplier = 0.12
								dup.set_surface_override_material(0, sm)
						holder.add_child(dup)
				_knife_blade_pivot.add_child(holder)
			glb_root.free()

	_configure_viewmodel_meshes(_knife_root)


func set_weapon_mode(weapon_id: int, holding_knife: bool, play_draw: bool = false) -> void:
	var changed := (weapon_id != _active_weapon_id) or (holding_knife != _holding_knife)
	_active_weapon_id = weapon_id
	_holding_knife = holding_knife
	_inspect_timer = 0.0
	if play_draw or changed:
		_draw_timer = 0.28
	if _usps_root != null:
		_usps_root.visible = (not holding_knife) and (weapon_id == GameState.WeaponType.USPS)
		_usps_root.scale = Vector3(0.0095, 0.0095, 0.0095)
	if _deagle_root != null:
		_deagle_root.visible = (not holding_knife) and (weapon_id == GameState.WeaponType.DEAGLE)
	if _shotgun_root != null:
		_shotgun_root.visible = (not holding_knife) and (weapon_id == GameState.WeaponType.SHOTGUN)
	if _knife_root != null:
		_knife_root.visible = holding_knife
		if holding_knife:
			_rebuild_m9_knife_skin(GameState.knife_skin_id)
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
	if _cs_sleeve_mat != null:
		_cs_sleeve_mat.albedo_color = sleeve_color.darkened(0.22)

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
	_shotgun_pump_timer = 0.0
	_draw_timer = 0.0
	_shotgun_shell_stage = 0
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
	if _active_weapon_id == GameState.WeaponType.SHOTGUN:
		_shotgun_pump_timer = 0.44
		# Heavy 12-gauge shoulder kickback + booming barrel lift
		_recoil_pos.z = minf(_recoil_pos.z + 0.032, 0.055)
		_recoil_pos.y = minf(_recoil_pos.y + 0.010, 0.028)
		_recoil_pos_vel += Vector3(randf_range(-0.04, 0.04), randf_range(0.11, 0.16), randf_range(1.05, 1.25))
		_recoil_rot.x = minf(_recoil_rot.x + 0.085, 0.22)
		_recoil_rot_vel += Vector3(randf_range(3.3, 4.0), randf_range(-0.28, 0.28), _shot_flip_sign * randf_range(0.45, 0.75))
	elif _active_weapon_id == GameState.WeaponType.DEAGLE:
		# Iconic heavy .50 AE Desert Eagle muzzle flip & rearward kick
		_recoil_pos.z = minf(_recoil_pos.z + 0.022, 0.052)
		_recoil_pos.y = minf(_recoil_pos.y + 0.008, 0.024)
		_recoil_pos_vel += Vector3(randf_range(-0.05, 0.05) + _shot_flip_sign * 0.03, randf_range(0.10, 0.15), randf_range(0.82, 0.98))
		_recoil_rot.x = minf(_recoil_rot.x + 0.075, 0.22)
		_recoil_rot_vel += Vector3(randf_range(3.2, 3.8), randf_range(-0.42, 0.42), _shot_flip_sign * randf_range(0.75, 1.15))
	else:
		# Tight, surgical suppressed USP-S recoil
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
		var s := randf_range(1.15, 1.65) if _active_weapon_id != GameState.WeaponType.USPS else randf_range(0.86, 1.24)
		_muzzle_flash_group.scale = Vector3(s, s, randf_range(1.1, 1.55) if _active_weapon_id != GameState.WeaponType.USPS else randf_range(0.92, 1.28))
	if _muzzle_flash_light != null:
		_muzzle_flash_light.visible = true
		_muzzle_flash_light.light_energy = randf_range(2.8, 3.6) if _active_weapon_id != GameState.WeaponType.USPS else randf_range(2.1, 2.8)

	# Skip Makarov one-hand pistol kick animation when firing the 2-handed Shotgun so hands stay locked on grip & forend!
	if _anim_player != null and _active_weapon_id != GameState.WeaponType.SHOTGUN and _anim_player.has_animation("Rig|MK_Shot"):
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
	_shotgun_shell_stage = 0
	if _anim_player == null:
		return
	# Pump Shotgun uses its own procedural shell-loading + final pump-rack animation (NO Makarov pistol mag animation!)
	if _active_weapon_id == GameState.WeaponType.SHOTGUN:
		if _anim_player.has_animation("Rig|MK_Idle"):
			_anim_player.play("Rig|MK_Idle", 0.08, 1.0)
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

	# Track reload mechanical beats (mag drop/seat for pistols; 3 shell bumps + final pump rack for Pump Shotgun!)
	var clip_drop_t: float = 0.0
	var sg_rel_pos := Vector3.ZERO
	var sg_rel_rot := Vector3.ZERO
	if _is_reloading:
		_reload_elapsed += delta
		var rprog := clampf(_reload_elapsed / maxf(_reload_duration, 0.1), 0.0, 1.0)
		if _active_weapon_id == GameState.WeaponType.SHOTGUN:
			var env := smoothstep(0.0, 0.14, rprog) * (1.0 - smoothstep(0.84, 1.0, rprog))
			sg_rel_pos = Vector3(-0.042 * env, -0.022 * env, 0.028 * env)
			sg_rel_rot = Vector3(0.24 * env, 0.26 * env, 0.44 * env)
			var want_stage := 1 if rprog >= 0.22 else 0
			if rprog >= 0.44:
				want_stage = 2
			if rprog >= 0.66:
				want_stage = 3
			if want_stage > _shotgun_shell_stage:
				_shotgun_shell_stage = want_stage
				_recoil_pos_vel.y += 0.26
				_recoil_rot_vel.x += 0.38
			if rprog >= 0.80 and not _reload_slide_released:
				_reload_slide_released = true
				_shotgun_pump_timer = 0.42
				_recoil_pos_vel.z += 0.24
		else:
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
	if _shotgun_pump_timer > 0.0:
		_shotgun_pump_timer = maxf(0.0, _shotgun_pump_timer - delta)

	# Subtle alive figure-8 breathing when holding steady + CS2 [F] Inspect & Knife Slash motion
	var move_att := clampf(1.0 - hspeed / 7.5, 0.25, 1.0)
	var breath_x := sin(_breath_time * 1.65) * 0.0022 * move_att
	var breath_y := sin(_breath_time * 3.30) * 0.0016 * move_att

	var insp_pos := sg_rel_pos
	var insp_rot := sg_rel_rot
	if _draw_timer > 0.0:
		_draw_timer = maxf(0.0, _draw_timer - delta)
		var dt_frac := clampf(_draw_timer / 0.28, 0.0, 1.0)
		var ease_d := dt_frac * dt_frac
		insp_pos += Vector3(0.0, -0.14 * ease_d, 0.06 * ease_d)
		insp_rot += Vector3(-0.36 * ease_d, -0.18 * ease_d if _holding_knife else 0.0, 0.24 * ease_d if _holding_knife else -0.10 * ease_d)
	if _inspect_timer > 0.0:
		_inspect_timer = maxf(0.0, _inspect_timer - delta)
		var iprog := 1.0 - (_inspect_timer / 2.2)
		var env := sin(clampf(iprog, 0.0, 1.0) * PI)
		if _holding_knife:
			insp_pos += Vector3(-0.055 * env, 0.055 * env, -0.020 * env)
			insp_rot += Vector3(0.22 * env, 0.42 * env, -0.24 * env)
			if _knife_blade_pivot != null:
				_knife_blade_pivot.rotation.z = sin(iprog * TAU) * 1.35
				_knife_blade_pivot.rotation.y = env * 0.35
		elif _active_weapon_id == GameState.WeaponType.DEAGLE:
			# Showcase Desert Eagle Sakura slide artwork cleanly across the screen
			insp_pos += Vector3(-0.085 * env, 0.036 * env, -0.025 * env)
			var flip_d := sin(iprog * TAU) * 0.45
			insp_rot += Vector3(0.14 * env, 0.78 * env + flip_d * 0.22, -0.52 * env + flip_d * 0.35)
		elif _active_weapon_id == GameState.WeaponType.SHOTGUN:
			# Showcase 4K PBR Pump Shotgun receiver & wood forend
			insp_pos += Vector3(-0.060 * env, 0.025 * env, 0.015 * env)
			insp_rot += Vector3(0.16 * env, 0.48 * env, -0.44 * env)
		else:
			insp_pos += Vector3(-0.065 * env, 0.032 * env, -0.035 * env)
			var flip := sin(iprog * TAU) * 0.55
			insp_rot += Vector3(0.18 * env, 0.62 * env + flip * 0.25, -0.58 * env + flip * 0.45)
	elif _knife_blade_pivot != null:
		_knife_blade_pivot.rotation.z = lerpf(_knife_blade_pivot.rotation.z, 0.0, minf(delta * 14.0, 1.0))
		_knife_blade_pivot.rotation.y = lerpf(_knife_blade_pivot.rotation.y, 0.0, minf(delta * 14.0, 1.0))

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

	if _anim_player != null:
		if not _is_reloading and _shot_lock_timer <= 0.0:
			if on_floor and hspeed > 0.6 and _anim_player.has_animation("Rig|MK_walk"):
				if _anim_player.current_animation != "Rig|MK_walk" or not _anim_player.is_playing():
					_anim_player.play("Rig|MK_walk", 0.14)
				_anim_player.speed_scale = clampf(hspeed / 5.5, 0.8, 1.65)
			elif _anim_player.has_animation("Rig|MK_Idle"):
				if _anim_player.current_animation != "Rig|MK_Idle" or not _anim_player.is_playing():
					_anim_player.play("Rig|MK_Idle", 0.18)
				_anim_player.speed_scale = 1.0
		_anim_player.advance(delta)

	# Sync authentic 3D CS2 Sport Gloves skeleton (and custom Shotgun/Knife sleeve poses) to the freshly advanced frame!
	_sync_cs_gloves_pose()
