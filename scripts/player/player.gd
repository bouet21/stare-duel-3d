class_name PlayerController
extends CharacterBody3D

signal local_hud_updated(data: Dictionary)

# ==============================================================================
# CS2-STYLE MOVEMENT & BUNNYHOPPING PARAMETERS (WITH SPEED CAP)
# ==============================================================================
const GRAVITY: float = 20.0
const JUMP_VELOCITY: float = 7.1

const MAX_RUN_SPEED_SHOOTER: float = 6.25      # 250 u/s (CS2 knife/pistol feel)
const MAX_RUN_SPEED_ENTITY: float = 9.75       # 390 u/s (explosive baseline stalk when unseen)
const CROUCH_SPEED: float = 2.6                # 104 u/s

# Hard horizontal speed cap when bunnyhopping
const MAX_BHOP_SPEED_SHOOTER: float = 9.5      # 380 u/s cap
const MAX_BHOP_SPEED_ENTITY: float = 16.0      # 640 u/s cap (high-skill terrifying chase ceiling!)

# Pilla-Pilla & Patata Caliente equalized parkour speed for ALL players (Runners & Entity identical!)
const TAG_RUN_SPEED: float = 8.25              # 330 u/s equal base speed
const TAG_BHOP_SPEED: float = 16.0             # 640 u/s equal high-speed bhop/walljump cap!
const TAG_GROUND_ACCEL: float = 16.5
const TAG_AIR_ACCEL: float = 165.0
const TAG_AIR_ACCEL_SHOOTER: float = 220.0
const TAG_AIR_WISH_CAP: float = 1.0
const TAG_AIR_WISH_CAP_SHOOTER: float = 1.16
const TAG_WALLJUMP_PUSH: float = 6.2
const TAG_WALLJUMP_STRAFE_BOOST: float = 1.85  # +74 u/s equal strafe walljump boost

const GROUND_ACCEL_SHOOTER: float = 11.5
const GROUND_ACCEL_ENTITY: float = 22.0        # Instant explosive burst the moment Shooter looks away!
const GROUND_FRICTION: float = 6.0
const STOP_SPEED: float = 2.4
const AIR_ACCEL_SHOOTER: float = 215.0         # Snappy, responsive Shooter air-strafing for fast bhop ramp-up
const AIR_ACCEL_ENTITY: float = 220.0          # Razor-sharp air-strafing for rapid bhop gain
const AIR_WISH_SPEED_CAP_SHOOTER: float = 1.14
const AIR_WISH_SPEED_CAP_ENTITY: float = 1.15
const SHOOTER_BHOP_HOP_BOOST: float = 0.95     # +38 u/s per clean timed bhop for Shooters (Classic)
const SHOOTER_TAG_BHOP_HOP_BOOST: float = 1.35 # +54 u/s per clean timed bhop for Runners (Parkour/Tag)
const JUMP_BUFFER_WINDOW: float = 0.055        # Tight ~55ms skill window (Space / Wheel Down)

# Skill Walljump parameters (strafing off a wall chains directly into bhop speed!)
const WALLJUMP_UP_VELOCITY: float = 6.75
const WALLJUMP_STRAFE_UP_VELOCITY: float = 7.05
const WALLJUMP_PUSH_SHOOTER: float = 5.2
const WALLJUMP_PUSH_ENTITY: float = 7.6
const WALLJUMP_STRAFE_BOOST_SHOOTER: float = 1.45   # +58 u/s added into bhop momentum
const WALLJUMP_STRAFE_BOOST_ENTITY: float = 2.45    # +98 u/s added into bhop momentum
const WALLJUMP_COOLDOWN: float = 0.24
const WALLJUMP_COYOTE_WINDOW: float = 0.095
const WALLJUMP_PROBE_DIST: float = 0.72
const AI_STEER_ANGLES: Array[float] = [0.42, -0.42, 0.88, -0.88, 1.38, -1.38, PI * 0.72, -PI * 0.72]

const STAND_HEIGHT: float = 1.8
const CROUCH_HEIGHT: float = 1.15
const STAND_EYE_Y: float = 1.60
const CROUCH_EYE_Y: float = 0.98

# ==============================================================================
# COMBAT PARAMETERS
# ==============================================================================
const MAX_HEALTH: int = 100
const PISTOL_MAG_SIZE: int = 12
const PISTOL_FIRE_COOLDOWN: float = 0.20
const PISTOL_RELOAD_TIME: float = 1.65
const ENTITY_MELEE_COOLDOWN: float = 0.45

# ==============================================================================
# STATE
# ==============================================================================
var peer_id: int = 1
var is_ai_bot: bool = false
var display_name: String = "Jugador"
var role: int = GameState.Role.SHOOTER
var shooter_skin_id: int = 0
var entity_skin_id: int = 0
var glove_skin_id: int = 0
var knife_skin_id: int = 0
var _equipped_weapon_id: int = 0
var health: int = MAX_HEALTH
var is_alive: bool = true
var is_downed: bool = false
var is_frozen: bool = false
var is_gaze_slowed: bool = false
var is_round_locked: bool = false
var is_crouched: bool = false
var flashlight_on: bool = true
var holding_knife: bool = false
var _footstep_accum: float = 0.0
var _ping_cooldown: float = 0.0
var _ai_think_timer: float = 0.0
var _ai_wander_dir: Vector3 = Vector3.FORWARD
var _ai_strafe_sign: float = 1.0
var _ai_fire_cd: float = 0.0
var _ai_jump_cd: float = 0.0
var _ai_climb_link: Dictionary = {}
var _ai_climb_phase: int = 0
var _ai_climb_timer: float = 0.0
var _ai_stuck_timer: float = 0.0
var _ai_stuck_origin: Vector3 = Vector3.ZERO
var _ai_unstuck_dir: Vector3 = Vector3.ZERO
var _ai_unstuck_timer: float = 0.0
var _ai_bhop_phase: float = 0.0
var _ai_ability_cd: float = 2.5
var _ai_ammo: int = PISTOL_MAG_SIZE
var _ai_reload_timer: float = 0.0
var _ai_steer_accum: float = 0.0
var _ai_last_steer_res: Dictionary = {}
var _ai_ray_query: PhysicsRayQueryParameters3D = null
var _cached_joypad_id: int = -1
var _cached_ability_info: Dictionary = {}
var _footstep_player_3d: AudioStreamPlayer3D = null
var _swap_lock_timer: float = 0.0
var _frozen_saved_velocity: Vector3 = Vector3.ZERO
var _frozen_saved_air_hspeed: float = 0.0
var _unfreeze_friction_grace: float = 0.0
var _remote_flashlight: SpotLight3D = null
var _downed_ring: MeshInstance3D = null

# Local-only combat/movement state
var ammo: int = PISTOL_MAG_SIZE
var is_reloading: bool = false
var _is_shotgun_reloading: bool = false
var _sg_reload_sfx_stage: int = 0
var _sg_pump_sfx_timer: float = 0.0
var _reload_timer: float = 0.0
var _fire_cooldown: float = 0.0
var _recoil_bloom: float = 0.0
var _jump_buffer: float = 0.0
var _walljump_cooldown: float = 0.0
var _wall_coyote_timer: float = 0.0
var _coyote_wall_normal: Vector3 = Vector3.ZERO
var _last_wall_normal: Vector3 = Vector3.ZERO
var _has_walljumped_in_air: bool = false
var _air_hspeed_memory: float = 0.0
var _cam_roll: float = 0.0
var _walljump_hud_timer: float = 0.0
var _walljump_hud_was_strafe: bool = false
var _spring_cooldown: float = 0.0
# Active character ability & status effect timers
var _ability_cooldown: float = 0.0
var _ability_max_cooldown: float = 7.0
var _speed_boost_timer: float = 0.0
var _speed_boost_mult: float = 1.0
var _slow_timer: float = 0.0
var _cloak_timer: float = 0.0
var _freeze_immune_timer: float = 0.0
var _low_grav_timer: float = 0.0
var _extra_air_jumps: int = 0
var _pos_history: Array[Vector3] = []
var _pos_history_accum: float = 0.0
var _spectate_target_id: int = 0
var _spectate_name: String = ""
var _spectate_first_person: bool = false
var _spec_orbit_yaw: float = 0.0
var _spec_orbit_pitch: float = 0.16
var _death_cam_timer: float = 0.0
var _death_cam_killer_id: int = 0
var _death_cam_pos: Vector3 = Vector3.ZERO
var _pov_hidden_target: PlayerController = null
var _view_pitch: float = 0.0
var _view_yaw: float = 0.0
var _claws_kick: float = 0.0
var _claw_slash_side: float = 1.0
var _claw_anim_time: float = 0.0
var _walk_anim_phase: float = 0.0
var _smooth_eye_y: float = STAND_EYE_Y
var _rig_pivots: Dictionary = {}
var _hud_state_dict: Dictionary = {}

# Remote interpolation targets
var _net_target_pos: Vector3 = Vector3.ZERO
var _net_target_vel: Vector3 = Vector3.ZERO
var _net_target_yaw: float = 0.0
var _net_target_pitch: float = 0.0
var _net_sync_accum: float = 0.0
var _burst_sync_ticks: int = 0
var _net_teleport_epoch: int = 0

var match_controller: Node = null
var viewmodel_camera: Camera3D = null

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var head_pivot: Node3D = $HeadPivot
@onready var camera: Camera3D = $HeadPivot/Camera3D
@onready var viewmodel_root: Node3D = $HeadPivot/Camera3D/ViewmodelRoot
@onready var pistol_viewmodel: PistolViewmodel = $HeadPivot/Camera3D/ViewmodelRoot/PistolViewmodel
@onready var claws_viewmodel: Node3D = $HeadPivot/Camera3D/ViewmodelRoot/ClawsViewmodel
@onready var visuals_root: Node3D = $Visuals
@onready var character_rig_root: Node3D = $Visuals/CharacterRig
@onready var xray_body_mesh: MeshInstance3D = $Visuals/XRayBodyMesh
@onready var xray_head_mesh: MeshInstance3D = $Visuals/XRayHeadMesh
@onready var head_hitbox: Area3D = $HeadHitbox
@onready var name_label: Label3D = $NameLabel3D
@onready var sfx_player: AudioStreamPlayer3D = $SfxPlayer3D
@onready var local_sfx_player: AudioStreamPlayer = $LocalSfxPlayer
var _hit_sfx_player: AudioStreamPlayer = null
var _kill_sfx_player: AudioStreamPlayer = null
var _tactical_flashlight: SpotLight3D = null
var _entity_night_glow: OmniLight3D = null
var _entity_vision_beam: SpotLight3D = null
var _viewmodel_fill_light: OmniLight3D = null
var _viewmodel_rim_light: OmniLight3D = null
var _viewmodel_bounce_light: OmniLight3D = null


func _ready() -> void:
	sfx_player.bus = &"SFX"
	local_sfx_player.bus = &"SFX"
	_hit_sfx_player = AudioStreamPlayer.new()
	_hit_sfx_player.bus = &"SFX"
	add_child(_hit_sfx_player)
	_kill_sfx_player = AudioStreamPlayer.new()
	_kill_sfx_player.bus = &"SFX"
	add_child(_kill_sfx_player)
	_footstep_player_3d = AudioStreamPlayer3D.new()
	_footstep_player_3d.name = "Footstep3D"
	_footstep_player_3d.bus = &"SFX"
	_footstep_player_3d.max_distance = 32.0
	_footstep_player_3d.unit_size = 4.0
	add_child(_footstep_player_3d)
	if head_hitbox != null:
		var hcol := head_hitbox.get_node_or_null("HeadCollision") as CollisionShape3D
		if hcol != null and hcol.shape != null:
			hcol.shape = hcol.shape.duplicate()
	claws_viewmodel.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if collision_shape.shape != null:
		collision_shape.shape = collision_shape.shape.duplicate()

	_setup_xray_materials()
	_net_target_pos = global_position
	_view_yaw = rotation.y
	_net_target_yaw = _view_yaw

	if _is_local_authority():
		var pads := Input.get_connected_joypads()
		_cached_joypad_id = pads[0] if not pads.is_empty() else -1
		if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
			Input.joy_connection_changed.connect(_on_joy_connection_changed)
		camera.current = true
		visuals_root.visible = false
		name_label.visible = false
		# Decouple local camera pivot from 60Hz CharacterBody3D physics ticks so mouse look
		# and interpolated movement render silky-smooth at 120-240Hz with zero jitter!
		head_pivot.top_level = true
		head_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		head_pivot.global_position = global_position + Vector3(0.0, STAND_EYE_Y, 0.0)
		head_pivot.rotation = Vector3(_view_pitch, _view_yaw, 0.0)
		_setup_local_horror_lights()
	else:
		camera.current = false
		viewmodel_root.visible = false
		name_label.visible = true

	if not GameState.video_settings_changed.is_connected(_apply_player_graphics):
		GameState.video_settings_changed.connect(_apply_player_graphics)
	apply_role_appearance()
	_apply_player_graphics()


func _setup_local_horror_lights() -> void:
	# 1. Tactical weapon-mounted flashlight for Shooters (illuminates dark alleys & frozen Ghost Girls!)
	_tactical_flashlight = SpotLight3D.new()
	_tactical_flashlight.name = "TacticalFlashlight"
	_tactical_flashlight.position = Vector3(0.12, -0.08, -0.15)
	_tactical_flashlight.light_color = Color(0.92, 0.96, 1.0)
	_tactical_flashlight.light_energy = 2.6
	_tactical_flashlight.spot_range = 26.0
	_tactical_flashlight.spot_angle = 36.0
	_tactical_flashlight.spot_angle_attenuation = 0.65
	_tactical_flashlight.spot_attenuation = 1.2
	_tactical_flashlight.light_cull_mask = 1
	_tactical_flashlight.shadow_enabled = false
	camera.add_child(_tactical_flashlight)

	# 2. Spectral night-vision aura + wide crimson vision beam when playing as the Entity (local-only!)
	_entity_night_glow = OmniLight3D.new()
	_entity_night_glow.name = "EntityNightVision"
	_entity_night_glow.light_color = Color(1.0, 0.36, 0.40)
	_entity_night_glow.light_energy = 0.75
	_entity_night_glow.omni_range = 16.0
	_entity_night_glow.omni_attenuation = 0.85
	_entity_night_glow.light_cull_mask = 1
	_entity_night_glow.visible = false
	camera.add_child(_entity_night_glow)

	_entity_vision_beam = SpotLight3D.new()
	_entity_vision_beam.name = "EntityVisionBeam"
	_entity_vision_beam.position = Vector3(0.0, 0.0, -0.10)
	_entity_vision_beam.light_color = Color(1.0, 0.44, 0.46)
	_entity_vision_beam.light_energy = 7.5
	_entity_vision_beam.spot_range = 34.0
	_entity_vision_beam.spot_angle = 56.0
	_entity_vision_beam.spot_angle_attenuation = 0.45
	_entity_vision_beam.spot_attenuation = 0.72
	_entity_vision_beam.light_cull_mask = 1
	_entity_vision_beam.shadow_enabled = false
	_entity_vision_beam.visible = false
	camera.add_child(_entity_vision_beam)

	# 3. Dedicated Layer-3-only 2-point studio rig positioned on the LEFT-TOP side (illuminating the camera-facing faces of gloves, Deagle Sakura, Shotgun PBR & M9 Bayonet!)
	_viewmodel_fill_light = OmniLight3D.new()
	_viewmodel_fill_light.name = "ViewmodelFillLight"
	_viewmodel_fill_light.position = Vector3(-0.20, 0.26, -0.22)
	_viewmodel_fill_light.light_color = Color(0.98, 0.99, 1.0)
	_viewmodel_fill_light.light_energy = 3.2
	_viewmodel_fill_light.omni_range = 4.5
	_viewmodel_fill_light.light_cull_mask = 4
	camera.add_child(_viewmodel_fill_light)

	_viewmodel_rim_light = OmniLight3D.new()
	_viewmodel_rim_light.name = "ViewmodelRimLight"
	_viewmodel_rim_light.position = Vector3(0.32, 0.16, -0.58)
	_viewmodel_rim_light.light_color = Color(0.86, 0.94, 1.0)
	_viewmodel_rim_light.light_energy = 1.9
	_viewmodel_rim_light.omni_range = 4.0
	_viewmodel_rim_light.light_cull_mask = 4
	camera.add_child(_viewmodel_rim_light)

	_viewmodel_bounce_light = OmniLight3D.new()
	_viewmodel_bounce_light.name = "ViewmodelBounceLight"
	_viewmodel_bounce_light.position = Vector3(-0.08, -0.06, 0.04)
	_viewmodel_bounce_light.light_color = Color(0.92, 0.95, 1.0)
	_viewmodel_bounce_light.light_energy = 1.65
	_viewmodel_bounce_light.omni_range = 3.2
	_viewmodel_bounce_light.light_cull_mask = 4
	camera.add_child(_viewmodel_bounce_light)


func _apply_player_graphics() -> void:
	if camera != null:
		camera.far = 95.0 if GameState.potato_shading else 240.0
	var dyn := GameState.dynamic_lights_enabled
	if _viewmodel_fill_light != null:
		_viewmodel_fill_light.light_energy = 4.3 if not dyn else 3.2
	if _viewmodel_rim_light != null:
		_viewmodel_rim_light.visible = dyn
	if _viewmodel_bounce_light != null:
		_viewmodel_bounce_light.visible = dyn
	_update_flashlight_visuals()


func _setup_xray_materials() -> void:
	var xray_mat := StandardMaterial3D.new()
	xray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	xray_mat.no_depth_test = true
	xray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	xray_mat.albedo_color = Color(1.0, 0.24, 0.16, 0.72)
	xray_mat.render_priority = 10
	xray_body_mesh.material_override = xray_mat
	xray_head_mesh.material_override = xray_mat
	xray_body_mesh.layers = 2
	xray_head_mesh.layers = 2


func configure_for_round(
	new_role: int,
	spawn_transform: Transform3D,
	p_name: String,
	p_shooter_skin: int = 0,
	p_entity_skin: int = 0,
	p_glove_skin: int = 0
) -> void:
	role = new_role
	display_name = p_name
	shooter_skin_id = p_shooter_skin
	entity_skin_id = p_entity_skin
	glove_skin_id = p_glove_skin
	var net_info: Dictionary = NetworkManager.players.get(peer_id, {})
	if net_info.has("knife_skin"):
		knife_skin_id = int(net_info["knife_skin"])
	elif _is_local_authority():
		knife_skin_id = GameState.knife_skin_id
	else:
		knife_skin_id = posmod(peer_id, GameState.KNIFE_SKINS.size())
	_equipped_weapon_id = GameState.selected_weapon
	name_label.text = display_name
	health = MAX_HEALTH
	is_alive = true
	is_downed = false
	is_frozen = false
	is_gaze_slowed = false
	is_crouched = false
	flashlight_on = true
	holding_knife = GameState.is_no_shoot_mode()
	_footstep_accum = 0.0
	_ping_cooldown = 0.0
	_ai_climb_link.clear()
	_ai_climb_phase = 0
	_ai_climb_timer = 0.0
	_ai_stuck_timer = 0.0
	_ai_stuck_origin = spawn_transform.origin
	_ai_unstuck_timer = 0.0
	_ai_bhop_phase = randf() * TAU
	_ai_ability_cd = randf_range(1.5, 3.2)
	_ai_ammo = get_pistol_mag_size()
	_ai_reload_timer = 0.0
	_swap_lock_timer = 0.0
	_death_cam_timer = 0.0
	_death_cam_killer_id = 0
	_spec_orbit_yaw = 0.0
	_spec_orbit_pitch = 0.16
	_restore_pov_hidden_target()
	_frozen_saved_velocity = Vector3.ZERO
	_frozen_saved_air_hspeed = 0.0
	_unfreeze_friction_grace = 0.0
	ammo = get_pistol_mag_size()
	is_reloading = false
	_is_shotgun_reloading = false
	_sg_reload_sfx_stage = 0
	_sg_pump_sfx_timer = 0.0
	_reload_timer = 0.0
	_fire_cooldown = 0.0
	_recoil_bloom = 0.0
	_jump_buffer = 0.0
	_walljump_cooldown = 0.0
	_wall_coyote_timer = 0.0
	_coyote_wall_normal = Vector3.ZERO
	_last_wall_normal = Vector3.ZERO
	_has_walljumped_in_air = false
	_air_hspeed_memory = 0.0
	_cam_roll = 0.0
	_walljump_hud_timer = 0.0
	_walljump_hud_was_strafe = false
	_spring_cooldown = 0.0
	_ability_cooldown = 0.0
	_speed_boost_timer = 0.0
	_speed_boost_mult = 1.0
	_slow_timer = 0.0
	_cloak_timer = 0.0
	_freeze_immune_timer = 0.0
	_low_grav_timer = 0.0
	_extra_air_jumps = 0
	_pos_history.clear()
	_pos_history_accum = 0.0
	_spectate_target_id = 0
	_spectate_name = ""
	velocity = Vector3.ZERO
	if pistol_viewmodel != null:
		pistol_viewmodel.reset_weapon_state()

	global_transform = spawn_transform
	reset_physics_interpolation()
	_net_target_pos = global_position
	_net_target_vel = Vector3.ZERO
	_net_teleport_epoch = 0
	_burst_sync_ticks = 0
	_view_yaw = spawn_transform.basis.get_euler().y
	_view_pitch = 0.0
	_net_target_yaw = _view_yaw
	_net_target_pitch = 0.0
	_smooth_eye_y = STAND_EYE_Y
	rotation = Vector3(0.0, _view_yaw, 0.0)
	if _is_local_authority():
		head_pivot.global_position = global_position + Vector3(0.0, _smooth_eye_y, 0.0)
		head_pivot.rotation = Vector3(0.0, _view_yaw, 0.0)
	else:
		head_pivot.rotation = Vector3.ZERO
	_apply_crouch_geometry(false)

	collision_layer = 2
	collision_mask = 1
	head_hitbox.collision_layer = 4
	head_hitbox.monitoring = true
	head_hitbox.monitorable = true

	apply_role_appearance()


func apply_role_appearance() -> void:
	# Optimization: local player never sees their own 3rd-person body (visuals_root is hidden),
	# so skip building/animating the 65-bone / 95k-vert 3rd-person rig on the local player!
	if not _is_local_authority():
		_rig_pivots = CharacterCatalog.build_character_rig(
			character_rig_root,
			role,
			shooter_skin_id,
			entity_skin_id,
			glove_skin_id
		)
		_sync_third_person_weapon()
	elif not _rig_pivots.is_empty():
		for child in character_rig_root.get_children():
			character_rig_root.remove_child(child)
			child.queue_free()
		_rig_pivots.clear()

	var shooter_skin := CharacterCatalog.get_shooter_skin(shooter_skin_id)
	var glove_skin := CharacterCatalog.get_glove_skin(glove_skin_id)
	if _is_local_authority() and pistol_viewmodel != null:
		pistol_viewmodel.apply_operative_and_glove_style(shooter_skin["sleeve_color"], glove_skin)
		pistol_viewmodel.set_weapon_mode(_equipped_weapon_id, holding_knife, false)

	# Big Heads mutator: scale head hitbox & visual head cleanly!
	var hcol := head_hitbox.get_node_or_null("HeadCollision") as CollisionShape3D
	if hcol != null and hcol.shape is SphereShape3D:
		(hcol.shape as SphereShape3D).radius = 0.48 if GameState.mut_big_heads else 0.24
	if xray_head_mesh != null:
		var hs := 1.95 if GameState.mut_big_heads else 1.0
		xray_head_mesh.scale = Vector3(hs, hs, hs)

	if role == GameState.Role.ENTITY:
		name_label.modulate = Color(1.0, 0.25, 0.3)
		var entity_skin := CharacterCatalog.get_entity_skin(entity_skin_id)
		var claw_mat := StandardMaterial3D.new()
		claw_mat.albedo_color = entity_skin["body"]
		claw_mat.emission_enabled = true
		claw_mat.emission = entity_skin["eyes"]
		claw_mat.emission_energy_multiplier = 0.85
		for child in claws_viewmodel.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).material_override = claw_mat
	else:
		name_label.modulate = shooter_skin["label_color"]

	# X-Ray silhouette ONLY appears on alive remote Shooters (Entity sees them through walls)
	var show_xray: bool = (role == GameState.Role.SHOOTER) and is_alive and (not _is_local_authority())
	xray_body_mesh.visible = show_xray
	xray_head_mesh.visible = show_xray

	if _is_local_authority():
		visuals_root.visible = false
		viewmodel_root.visible = is_alive and not is_downed
		pistol_viewmodel.visible = (role == GameState.Role.SHOOTER)
		claws_viewmodel.visible = (role == GameState.Role.ENTITY)
		# Put all viewmodel meshes exclusively on Render Layer 3 (mask 4) for CS2 anti-clipping SubViewport!
		_set_render_layers_recursive(viewmodel_root, 4)
		# World camera renders Layer 1 (World) + Layer 2 (X-Ray for Entity), NEVER Layer 3 (Viewmodel)
		var xray_ok := (role == GameState.Role.ENTITY) and ((not GameState.is_blackout_mode()) or GameState.blackout_xray_on)
		camera.cull_mask = (1 | 2) if xray_ok else 1
		_update_flashlight_visuals()
	else:
		visuals_root.visible = is_alive
		character_rig_root.visible = is_alive and (_cloak_timer <= 0.0)
		name_label.visible = is_alive and (role == GameState.Role.SHOOTER) and (_cloak_timer <= 0.0)
		_update_flashlight_visuals()
	_update_downed_ring_visual()
	_refresh_cached_ability_info()


func _refresh_cached_ability_info() -> void:
	var skin := CharacterCatalog.get_entity_skin(entity_skin_id) if role == GameState.Role.ENTITY else CharacterCatalog.get_shooter_skin(shooter_skin_id)
	_cached_ability_info = {
		"id": str(skin.get("ability_id", "dash")),
		"name": str(skin.get("ability_name", "Dash")),
		"cd": float(skin.get("ability_cd", 7.0)),
		"desc": str(skin.get("ability_desc", "")),
	}


func _on_joy_connection_changed(_dev: int, _connected: bool) -> void:
	var pads := Input.get_connected_joypads()
	_cached_joypad_id = pads[0] if not pads.is_empty() else -1


func get_pistol_mag_size() -> int:
	if GameState.game_mode == GameState.GameMode.ONE_BULLET:
		return 1
	return int(GameState.get_weapon_def().get("mag_size", PISTOL_MAG_SIZE))


func get_pistol_reload_time() -> float:
	if GameState.game_mode == GameState.GameMode.ONE_BULLET:
		return 2.8
	return float(GameState.get_weapon_def().get("reload_time", PISTOL_RELOAD_TIME))


func _get_map_footstep_sfx() -> String:
	match GameState.selected_map_id:
		8: # Fábrica de Madera
			return "footstep_wood"
		1, 5, 7, 9: # Warehouse, Neon Rooftops, Springs Lab, Metro
			return "footstep_metal"
		_:
			return "footstep_stone"


func _tick_footsteps(delta: float, hspeed: float, on_floor: bool, is_local: bool) -> void:
	if not is_alive or is_downed or is_crouched or not on_floor or hspeed < 1.8:
		_footstep_accum = minf(_footstep_accum, 0.12)
		return
	if role == GameState.Role.ENTITY and is_frozen:
		return
	var step_interval := clampf(2.25 / maxf(hspeed, 1.8), 0.22, 0.48)
	_footstep_accum += delta
	if _footstep_accum < step_interval:
		return
	_footstep_accum = 0.0
	var sfx_name := _get_map_footstep_sfx()
	if is_local:
		play_local_sfx(sfx_name, -15.5)
	elif _footstep_player_3d != null:
		_footstep_player_3d.stream = SfxSynth.get_sound(sfx_name)
		_footstep_player_3d.volume_db = -6.0 if role == GameState.Role.ENTITY else -8.0
		_footstep_player_3d.pitch_scale = randf_range(0.88, 1.12)
		_footstep_player_3d.play()


func _update_flashlight_visuals() -> void:
	var is_blackout := GameState.is_blackout_mode()
	var is_deep := GameState.is_deep_blackout_mode()
	var show_shooter_light := is_alive and not is_downed and (role == GameState.Role.SHOOTER) and flashlight_on
	var show_entity_light := is_alive and (role == GameState.Role.ENTITY) and flashlight_on
	if _is_local_authority():
		if _tactical_flashlight != null:
			_tactical_flashlight.visible = show_shooter_light
			_tactical_flashlight.light_energy = 9.5 if is_deep else (5.4 if is_blackout else 2.6)
			_tactical_flashlight.spot_range = 32.0 if is_deep else (34.0 if is_blackout else 28.0)
			_tactical_flashlight.spot_angle = 32.0 if is_deep else (34.0 if is_blackout else 36.0)
			_tactical_flashlight.spot_attenuation = 0.90 if is_deep else 1.2
		if _entity_night_glow != null:
			_entity_night_glow.visible = show_entity_light
			_entity_night_glow.light_energy = 1.65 if is_deep else (1.25 if is_blackout else 0.75)
			_entity_night_glow.omni_range = 18.0 if is_blackout else 14.0
		if _entity_vision_beam != null:
			_entity_vision_beam.visible = show_entity_light
			_entity_vision_beam.light_energy = 8.5 if is_deep else (5.5 if is_blackout else 1.8)
			_entity_vision_beam.spot_range = 34.0 if is_blackout else 24.0
			_entity_vision_beam.spot_angle = 56.0 if is_blackout else 48.0
	else:
		var allow_remote_light := is_deep or (is_blackout and GameState.dynamic_lights_enabled)
		if allow_remote_light and show_shooter_light:
			if _remote_flashlight == null:
				_remote_flashlight = SpotLight3D.new()
				_remote_flashlight.name = "RemoteFlashlight"
				_remote_flashlight.position = Vector3(0.0, 0.0, -0.35)
				_remote_flashlight.light_color = Color(0.95, 0.98, 1.0)
				_remote_flashlight.light_energy = 4.2
				_remote_flashlight.spot_range = 24.0
				_remote_flashlight.spot_angle = 32.0
				_remote_flashlight.light_cull_mask = 1
				head_pivot.add_child(_remote_flashlight)
			_remote_flashlight.light_energy = 5.0 if is_deep else 4.2
			_remote_flashlight.spot_angle = 28.0 if is_deep else 32.0
			_remote_flashlight.visible = true
		elif _remote_flashlight != null:
			_remote_flashlight.visible = false


func _update_downed_ring_visual() -> void:
	if is_downed and is_alive:
		if _downed_ring == null:
			_downed_ring = MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 1.05
			tm.outer_radius = 1.22
			tm.rings = 24
			tm.ring_segments = 8
			_downed_ring.mesh = tm
			_downed_ring.position = Vector3(0.0, 0.08, 0.0)
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color(1.0, 0.72, 0.14)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.72, 0.14)
			mat.emission_energy_multiplier = 2.6
			_downed_ring.material_override = mat
			_downed_ring.layers = 1
			_downed_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_downed_ring)
		_downed_ring.visible = true
		name_label.text = "🆘 %s (REVIVIR)" % display_name
		name_label.modulate = Color(1.0, 0.78, 0.18)
	else:
		if _downed_ring != null:
			_downed_ring.visible = false
		if name_label != null:
			name_label.text = display_name


func set_downed_state(downed: bool) -> void:
	is_downed = downed
	is_reloading = false
	_is_shotgun_reloading = false
	_sg_reload_sfx_stage = 0
	_sg_pump_sfx_timer = 0.0
	velocity = Vector3.ZERO
	if not downed:
		is_crouched = false
	_apply_crouch_geometry(downed)
	if not downed:
		health = MAX_HEALTH
		_speed_boost_mult = 1.22
		_speed_boost_timer = 1.6
		if _is_local_authority():
			play_local_sfx("ability_jump", -2.5)
	apply_role_appearance()


func swap_role_live(new_role: int, stun_seconds: float = 0.0) -> void:
	role = new_role
	is_frozen = false
	is_gaze_slowed = false
	is_downed = false
	is_reloading = false
	_is_shotgun_reloading = false
	_sg_reload_sfx_stage = 0
	_sg_pump_sfx_timer = 0.0
	_reload_timer = 0.0
	_ability_cooldown = 0.0
	_fire_cooldown = 0.35
	_swap_lock_timer = maxf(0.0, stun_seconds)
	_frozen_saved_velocity = Vector3.ZERO
	_frozen_saved_air_hspeed = 0.0
	_unfreeze_friction_grace = 0.0
	if _is_local_authority() and pistol_viewmodel != null:
		pistol_viewmodel.set_reloading(false, 0.0)
	if new_role == GameState.Role.SHOOTER:
		_speed_boost_mult = 1.25
		_speed_boost_timer = 1.8
	apply_role_appearance()


func _sync_third_person_weapon() -> void:
	if _is_local_authority() or _rig_pivots.is_empty():
		return
	var hide_wep: bool = (role != GameState.Role.SHOOTER) or is_downed or not is_alive
	CharacterCatalog.update_third_person_weapon(
		_rig_pivots,
		_equipped_weapon_id,
		holding_knife,
		knife_skin_id,
		GameState.weapon_printstream_skin,
		hide_wep
	)


func _broadcast_equipped_weapon() -> void:
	if not _is_local_authority():
		return
	if multiplayer.multiplayer_peer == null or NetworkManager.players.size() <= 1:
		return
	if NetworkManager.is_host():
		_rpc_host_relay_weapon.rpc(_equipped_weapon_id, holding_knife, GameState.knife_skin_id)
	else:
		_rpc_client_sync_weapon.rpc_id(1, _equipped_weapon_id, holding_knife, GameState.knife_skin_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_sync_weapon(w_id: int, is_knife: bool, k_skin: int) -> void:
	if not NetworkManager.is_host():
		return
	if multiplayer.get_remote_sender_id() != peer_id:
		return
	_equipped_weapon_id = clampi(w_id, 0, GameState.WEAPON_DEFS.size() - 1)
	holding_knife = is_knife
	knife_skin_id = clampi(k_skin, 0, GameState.KNIFE_SKINS.size() - 1)
	_sync_third_person_weapon()
	for other_pid in multiplayer.get_peers():
		if other_pid != peer_id:
			_rpc_host_relay_weapon.rpc_id(other_pid, _equipped_weapon_id, holding_knife, knife_skin_id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_host_relay_weapon(w_id: int, is_knife: bool, k_skin: int) -> void:
	if multiplayer.get_remote_sender_id() != 1 or _is_local_authority():
		return
	_equipped_weapon_id = clampi(w_id, 0, GameState.WEAPON_DEFS.size() - 1)
	holding_knife = is_knife
	knife_skin_id = clampi(k_skin, 0, GameState.KNIFE_SKINS.size() - 1)
	_sync_third_person_weapon()


func _set_local_flashlight(on: bool) -> void:
	flashlight_on = on
	_update_flashlight_visuals()
	if multiplayer.multiplayer_peer == null or NetworkManager.players.size() <= 1:
		return
	if NetworkManager.is_host():
		_rpc_host_relay_flashlight.rpc(on)
	else:
		_rpc_client_set_flashlight.rpc_id(1, on)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_set_flashlight(on: bool) -> void:
	if not NetworkManager.is_host():
		return
	if multiplayer.get_remote_sender_id() != peer_id:
		return
	flashlight_on = on
	_update_flashlight_visuals()
	for other_pid in multiplayer.get_peers():
		if other_pid != peer_id:
			_rpc_host_relay_flashlight.rpc_id(other_pid, on)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_host_relay_flashlight(on: bool) -> void:
	if multiplayer.get_remote_sender_id() != 1 or _is_local_authority():
		return
	flashlight_on = on
	_update_flashlight_visuals()


func _set_render_layers_recursive(node: Node, mask: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = mask
	for child in node.get_children():
		_set_render_layers_recursive(child, mask)


func set_frozen_state(frozen: bool) -> void:
	if role != GameState.Role.ENTITY:
		is_frozen = false
		return
	var changed := (is_frozen != frozen)
	is_frozen = frozen
	if is_frozen:
		if changed:
			# Preserve built-up bhop/walljump momentum while time-frozen!
			_frozen_saved_velocity = velocity
			_frozen_saved_air_hspeed = maxf(_air_hspeed_memory, Vector2(velocity.x, velocity.z).length())
			if _is_local_authority():
				play_local_sfx("freeze", -6.0)
				GameState.rumble_gamepad(0.55, 0.45, 0.14)
		velocity = Vector3.ZERO
	elif changed:
		# Unpause momentum cleanly the instant the Shooter looks away!
		velocity = _frozen_saved_velocity
		_air_hspeed_memory = maxf(_air_hspeed_memory, _frozen_saved_air_hspeed)
		_unfreeze_friction_grace = 0.14
		_frozen_saved_velocity = Vector3.ZERO
		_frozen_saved_air_hspeed = 0.0


func set_gaze_slowed_state(slowed: bool) -> void:
	if role != GameState.Role.ENTITY:
		is_gaze_slowed = false
		return
	var changed := (is_gaze_slowed != slowed)
	is_gaze_slowed = slowed
	if is_gaze_slowed and changed and _is_local_authority():
		# Instantly subtract 100 u/s (2.5 m/s) from horizontal momentum when looked at in Fácil mode!
		var hvel := Vector2(velocity.x, velocity.z)
		var hspd := hvel.length()
		if hspd > 0.01:
			var new_spd := maxf(0.0, hspd - GameState.ENTITY_GAZE_SLOW_MPS)
			var ratio := new_spd / hspd
			velocity.x *= ratio
			velocity.z *= ratio
			_air_hspeed_memory = maxf(0.0, _air_hspeed_memory - GameState.ENTITY_GAZE_SLOW_MPS)
		play_local_sfx("freeze", -10.0)


func set_dead_state() -> void:
	is_alive = false
	is_downed = false
	is_frozen = false
	is_reloading = false
	_is_shotgun_reloading = false
	_sg_reload_sfx_stage = 0
	_sg_pump_sfx_timer = 0.0
	_slow_timer = 0.0
	_cloak_timer = 0.0
	_low_grav_timer = 0.0
	_speed_boost_timer = 0.0
	_freeze_immune_timer = 0.0
	_frozen_saved_velocity = Vector3.ZERO
	_frozen_saved_air_hspeed = 0.0
	_unfreeze_friction_grace = 0.0
	velocity = Vector3.ZERO
	collision_layer = 0
	head_hitbox.collision_layer = 0
	head_hitbox.monitoring = false
	head_hitbox.monitorable = false
	apply_role_appearance()


func _is_local_authority() -> bool:
	if is_ai_bot:
		return false
	return multiplayer != null and multiplayer.has_multiplayer_peer() and is_multiplayer_authority()


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)
	if GameState.video_settings_changed.is_connected(_apply_player_graphics):
		GameState.video_settings_changed.disconnect(_apply_player_graphics)
	_restore_pov_hidden_target()


func _restore_pov_hidden_target() -> void:
	if _pov_hidden_target != null and is_instance_valid(_pov_hidden_target):
		_pov_hidden_target.apply_role_appearance()
	_pov_hidden_target = null


func begin_death_cam(killer_id: int) -> void:
	_death_cam_timer = 1.15
	_death_cam_killer_id = killer_id
	_death_cam_pos = global_position + Vector3(0.0, 0.55, 0.0)
	_spec_orbit_yaw = 0.0
	_spec_orbit_pitch = 0.16
	_restore_pov_hidden_target()
	# Start spectating the killer once the brief death cam finishes (if alive)
	if killer_id != 0 and killer_id != peer_id:
		_spectate_target_id = killer_id


func select_spectate_by_index(slot_idx: int) -> void:
	var alive_ids := _get_alive_spectate_ids()
	if slot_idx >= 0 and slot_idx < alive_ids.size():
		_death_cam_timer = 0.0
		_restore_pov_hidden_target()
		_spectate_target_id = alive_ids[slot_idx]
		_spec_orbit_yaw = 0.0


func toggle_spectate_camera_mode() -> void:
	_death_cam_timer = 0.0
	_spectate_first_person = not _spectate_first_person
	_restore_pov_hidden_target()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_local_authority():
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	# Rich CS2/Valorant Spectator Controls while dead:
	# - Click Izq / -> / RB: next player  |  Click Der / <- / LB: previous player
	# - Space / R / Y (gamepad): toggle 1st Person (POV) / 3rd Person Orbital
	# - Mouse motion (3rd person): orbit camera smoothly around watched player
	# - Keys 1..6: jump directly to alive player #1..#6
	if not is_alive:
		if event is InputEventMouseMotion and not _spectate_first_person and _death_cam_timer <= 0.0:
			var mm := event as InputEventMouseMotion
			_spec_orbit_yaw -= mm.relative.x * GameState.mouse_sensitivity * 1.15
			_spec_orbit_pitch = clampf(_spec_orbit_pitch + mm.relative.y * GameState.mouse_sensitivity * 0.9, -0.35, 0.85)
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			var mb := (event as InputEventMouseButton).button_index
			if _death_cam_timer > 0.0:
				_death_cam_timer = 0.0
				return
			if mb == MOUSE_BUTTON_LEFT:
				_cycle_spectate_target(1)
			elif mb == MOUSE_BUTTON_RIGHT:
				_cycle_spectate_target(-1)
		elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kc := (event as InputEventKey).keycode
			if kc >= KEY_1 and kc <= KEY_6:
				select_spectate_by_index(kc - KEY_1)
			elif kc == KEY_RIGHT or kc == KEY_D:
				_death_cam_timer = 0.0
				_cycle_spectate_target(1)
			elif kc == KEY_LEFT or kc == KEY_A:
				_death_cam_timer = 0.0
				_cycle_spectate_target(-1)
			elif kc == KEY_SPACE or kc == KEY_R:
				toggle_spectate_camera_mode()
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			var jb := (event as InputEventJoypadButton).button_index
			if jb == JOY_BUTTON_RIGHT_SHOULDER:
				_death_cam_timer = 0.0
				_cycle_spectate_target(1)
			elif jb == JOY_BUTTON_LEFT_SHOULDER:
				_death_cam_timer = 0.0
				_cycle_spectate_target(-1)
			elif jb == JOY_BUTTON_Y or jb == JOY_BUTTON_A:
				toggle_spectate_camera_mode()
		return

	if event is InputEventMouseMotion:
		if role == GameState.Role.ENTITY and is_frozen and is_alive:
			return
		var motion := event as InputEventMouseMotion
		_view_yaw -= motion.relative.x * GameState.mouse_sensitivity
		_view_pitch = clampf(_view_pitch - motion.relative.y * GameState.mouse_sensitivity, deg_to_rad(-88.0), deg_to_rad(88.0))
		head_pivot.rotation = Vector3(_view_pitch, _view_yaw, _cam_roll)
		if role == GameState.Role.SHOOTER:
			pistol_viewmodel.add_mouse_sway(motion.relative)

	elif event.is_action_pressed(&"jump"):
		_jump_buffer = JUMP_BUFFER_WINDOW


func _process(delta: float) -> void:
	if not _is_local_authority():
		return
	if not is_alive:
		_update_spectator_camera(delta)
		return
	if role == GameState.Role.ENTITY and GameState.is_blackout_mode():
		camera.cull_mask = (1 | 2) if GameState.blackout_xray_on else 1
	_process_gamepad_look(delta)
	var target_eye_y := CROUCH_EYE_Y if (is_crouched or is_downed) else STAND_EYE_Y
	_smooth_eye_y = lerpf(_smooth_eye_y, target_eye_y, minf(delta * 18.0, 1.0))
	_cam_roll = lerpf(_cam_roll, 0.0, minf(delta * 10.5, 1.0))
	var interp_origin := get_global_transform_interpolated().origin
	head_pivot.global_position = interp_origin + Vector3(0.0, _smooth_eye_y, 0.0)
	head_pivot.rotation = Vector3(_view_pitch, _view_yaw, _cam_roll)
	if viewmodel_camera != null and is_instance_valid(viewmodel_camera):
		viewmodel_camera.global_transform = camera.global_transform
		viewmodel_camera.fov = GameState.viewmodel_fov
	_animate_viewmodel(delta)


func _process_gamepad_look(delta: float) -> void:
	if _cached_joypad_id < 0:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if role == GameState.Role.ENTITY and is_frozen and is_alive:
		return
	var dev_id: int = _cached_joypad_id
	var rx := Input.get_joy_axis(dev_id, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(dev_id, JOY_AXIS_RIGHT_Y)
	var raw_vec := Vector2(rx, ry)
	var mag := raw_vec.length()
	var dz := GameState.gamepad_deadzone
	if mag <= dz:
		return
	# Radial deadzone + smooth non-linear FPS response curve (precise micro-aim + fast turn!)
	var norm_mag := clampf((mag - dz) / maxf(1.0 - dz, 0.01), 0.0, 1.0)
	var curved := pow(norm_mag, 1.85)
	var look := (raw_vec / mag) * curved
	var y_sign := -1.0 if GameState.gamepad_invert_y else 1.0
	var dyaw := -look.x * GameState.gamepad_sensitivity * delta
	var dpitch := -look.y * y_sign * GameState.gamepad_sensitivity * 0.78 * delta
	_view_yaw += dyaw
	_view_pitch = clampf(_view_pitch + dpitch, deg_to_rad(-88.0), deg_to_rad(88.0))
	if role == GameState.Role.SHOOTER and pistol_viewmodel != null:
		pistol_viewmodel.add_mouse_sway(Vector2(look.x * 16.0, look.y * 12.0))


func _get_alive_spectate_ids() -> Array[int]:
	var out: Array[int] = []
	if match_controller == null:
		return out
	var sp: Dictionary = match_controller.get("spawned_players")
	if sp == null:
		return out
	for pid_var in sp.keys():
		var pid: int = int(pid_var)
		if pid == peer_id:
			continue
		var cand := sp[pid] as PlayerController
		if cand != null and is_instance_valid(cand) and cand.is_alive:
			out.append(pid)
	out.sort()
	return out


func _cycle_spectate_target(step: int) -> void:
	_restore_pov_hidden_target()
	var alive_ids := _get_alive_spectate_ids()
	if alive_ids.is_empty():
		_spectate_target_id = 0
		_spectate_name = ""
		return
	var idx := alive_ids.find(_spectate_target_id)
	if idx < 0:
		idx = 0
	else:
		idx = posmod(idx + step, alive_ids.size())
	_spectate_target_id = alive_ids[idx]
	_spec_orbit_yaw = 0.0


func _update_spectator_camera(delta: float) -> void:
	# Brief 1.15s Death Cam: drops smoothly toward the floor and looks toward your killer!
	if _death_cam_timer > 0.0:
		_death_cam_timer = maxf(0.0, _death_cam_timer - delta)
		_restore_pov_hidden_target()
		camera.cull_mask = 1
		head_pivot.global_position = head_pivot.global_position.lerp(_death_cam_pos, minf(delta * 8.0, 1.0))
		var sp_dc: Dictionary = match_controller.get("spawned_players") if match_controller != null else {}
		var killer_node := sp_dc.get(_death_cam_killer_id, null) as PlayerController
		if killer_node != null and is_instance_valid(killer_node):
			var k_pt := killer_node.global_position + Vector3(0.0, 1.35, 0.0)
			if head_pivot.global_position.distance_squared_to(k_pt) > 0.05:
				head_pivot.look_at(k_pt, Vector3.UP)
		head_pivot.rotation.z = lerpf(head_pivot.rotation.z, deg_to_rad(16.0), minf(delta * 8.0, 1.0))
		return

	var alive_ids := _get_alive_spectate_ids()
	if alive_ids.is_empty():
		_restore_pov_hidden_target()
		_spectate_target_id = 0
		_spectate_name = ""
		return
	if not alive_ids.has(_spectate_target_id):
		_restore_pov_hidden_target()
		_spectate_target_id = alive_ids[0]
		_spec_orbit_yaw = 0.0
	var sp: Dictionary = match_controller.get("spawned_players")
	var target := sp.get(_spectate_target_id, null) as PlayerController
	if target == null or not is_instance_valid(target):
		_restore_pov_hidden_target()
		_spectate_name = ""
		return

	_spectate_name = target.display_name
	# Show X-Ray silhouettes when spectating the Entity!
	camera.cull_mask = (1 | 2) if (target.role == GameState.Role.ENTITY) else 1

	if _spectate_first_person:
		# 1st-Person POV Spectator: attach smoothly to target's eyes & hide their local body mesh so nothing clips!
		if _pov_hidden_target != target:
			_restore_pov_hidden_target()
			_pov_hidden_target = target
		if target.visuals_root.visible:
			target.visuals_root.visible = false
		if target.name_label.visible:
			target.name_label.visible = false
		var eye_h := CROUCH_EYE_Y if (target.is_crouched or target.is_downed) else STAND_EYE_Y
		var eye_pos := target.global_position + Vector3(0.0, eye_h, 0.0)
		head_pivot.global_position = head_pivot.global_position.lerp(eye_pos, minf(delta * 26.0, 1.0))
		head_pivot.rotation = Vector3(
			lerpf(head_pivot.rotation.x, target._view_pitch, minf(delta * 22.0, 1.0)),
			lerp_angle(head_pivot.rotation.y, target._view_yaw, minf(delta * 22.0, 1.0)),
			lerpf(head_pivot.rotation.z, 0.0, minf(delta * 16.0, 1.0))
		)
		return

	# 3rd-Person Orbital Spectator (mouse orbits around player smoothly with wall pullback!)
	_restore_pov_hidden_target()
	var orbit_yaw := target._view_yaw + _spec_orbit_yaw
	var orbit_pitch := clampf(_spec_orbit_pitch, -0.35, 0.85)
	var orbit_b := Basis.from_euler(Vector3(-orbit_pitch, orbit_yaw, 0.0))
	var anchor := target.global_position + Vector3(0.0, 1.52, 0.0)
	var desired_cam := anchor + orbit_b.z * 3.35 + Vector3(0.0, 0.35, 0.0)
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(anchor, desired_cam, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			var hn: Vector3 = hit["normal"]
			desired_cam = hp + hn * 0.28

	head_pivot.global_position = head_pivot.global_position.lerp(desired_cam, minf(delta * 15.0, 1.0))
	var look_at_pt := anchor - Basis.from_euler(Vector3(0.0, orbit_yaw, 0.0)).z * 3.0
	if head_pivot.global_position.distance_squared_to(look_at_pt) > 0.04:
		head_pivot.look_at(look_at_pt, Vector3.UP)


func _physics_process(delta: float) -> void:
	if multiplayer == null or not multiplayer.has_multiplayer_peer():
		return
	# Server-driven AI Bot update (runs ONLY on Host for peer_id in 8000..8999)
	if is_ai_bot:
		if NetworkManager.is_host():
			_tick_ai_bot(delta)
		else:
			if _cloak_timer > 0.0:
				_cloak_timer = maxf(0.0, _cloak_timer - delta)
				if _cloak_timer <= 0.0:
					_update_cloak_visibility(false)
			if _freeze_immune_timer > 0.0:
				_freeze_immune_timer = maxf(0.0, _freeze_immune_timer - delta)
			_interpolate_remote(delta)
			_animate_remote_character(delta)
			var r_hspd := Vector2(_net_target_vel.x, _net_target_vel.z).length()
			_tick_footsteps(delta, r_hspd, absf(_net_target_vel.y) < 0.45, false)
		return

	# Update remote cloak & freeze-immunity timers cleanly on non-authority peers (crucial on Host!)
	if not _is_local_authority():
		if _cloak_timer > 0.0:
			_cloak_timer = maxf(0.0, _cloak_timer - delta)
			if _cloak_timer <= 0.0:
				_update_cloak_visibility(false)
		if _freeze_immune_timer > 0.0:
			_freeze_immune_timer = maxf(0.0, _freeze_immune_timer - delta)
		_interpolate_remote(delta)
		_animate_remote_character(delta)
		var r_hspd := Vector2(_net_target_vel.x, _net_target_vel.z).length()
		_tick_footsteps(delta, r_hspd, absf(_net_target_vel.y) < 0.45, false)
		return

	rotation.y = _view_yaw
	_update_timers(delta)

	if not is_alive:
		_emit_hud_state()
		return

	if is_round_locked or is_downed or _swap_lock_timer > 0.0 or (role == GameState.Role.ENTITY and is_frozen):
		velocity = Vector3.ZERO
		move_and_slide()
		_emit_hud_state()
		_send_network_state(delta)
		return

	_process_crouch()
	_process_cs_movement(delta)
	_tick_footsteps(delta, Vector2(velocity.x, velocity.z).length(), is_on_floor(), true)
	_process_combat_input()
	_emit_hud_state()
	_send_network_state(delta)


func _tick_ai_bot(delta: float) -> void:
	if _cloak_timer > 0.0:
		_cloak_timer = maxf(0.0, _cloak_timer - delta)
		if _cloak_timer <= 0.0:
			_update_cloak_visibility(false)
	if _freeze_immune_timer > 0.0:
		_freeze_immune_timer = maxf(0.0, _freeze_immune_timer - delta)
	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
	if _speed_boost_timer > 0.0:
		_speed_boost_timer = maxf(0.0, _speed_boost_timer - delta)
		if _speed_boost_timer <= 0.0:
			_speed_boost_mult = 1.0
	if _low_grav_timer > 0.0:
		_low_grav_timer = maxf(0.0, _low_grav_timer - delta)
	if _unfreeze_friction_grace > 0.0:
		_unfreeze_friction_grace = maxf(0.0, _unfreeze_friction_grace - delta)
	if _swap_lock_timer > 0.0:
		_swap_lock_timer = maxf(0.0, _swap_lock_timer - delta)
	if _spring_cooldown > 0.0:
		_spring_cooldown = maxf(0.0, _spring_cooldown - delta)
	if _walljump_cooldown > 0.0:
		_walljump_cooldown = maxf(0.0, _walljump_cooldown - delta)
	if _ai_fire_cd > 0.0:
		_ai_fire_cd = maxf(0.0, _ai_fire_cd - delta)
	if _ai_jump_cd > 0.0:
		_ai_jump_cd = maxf(0.0, _ai_jump_cd - delta)
	if _ai_ability_cd > 0.0:
		_ai_ability_cd = maxf(0.0, _ai_ability_cd - delta)
	if _ai_reload_timer > 0.0:
		_ai_reload_timer = maxf(0.0, _ai_reload_timer - delta)
		if _ai_reload_timer <= 0.0:
			_ai_ammo = get_pistol_mag_size()

	if not is_alive or is_round_locked or is_downed or _swap_lock_timer > 0.0 or (role == GameState.Role.ENTITY and is_frozen):
		velocity = Vector3.ZERO
		if is_alive:
			move_and_slide()
		_net_target_pos = global_position
		_net_target_vel = Vector3.ZERO
		_animate_remote_character(delta)
		_broadcast_bot_transform(delta)
		return

	var sp: Dictionary = match_controller.get("spawned_players") if match_controller != null else {}
	var nearest_enemy: PlayerController = null
	var nearest_enemy_d: float = INF
	var nearest_entity: PlayerController = null
	var nearest_entity_d: float = INF
	for pid_v in sp.keys():
		var pid: int = int(pid_v)
		if pid == peer_id:
			continue
		var cand := sp[pid] as PlayerController
		if cand == null or not cand.is_alive or cand.is_downed or cand._cloak_timer > 0.0:
			continue
		var d := global_position.distance_to(cand.get_authoritative_position())
		if cand.role == GameState.Role.ENTITY and d < nearest_entity_d:
			nearest_entity_d = d
			nearest_entity = cand
		if role == GameState.Role.ENTITY and cand.role == GameState.Role.SHOOTER and d < nearest_enemy_d:
			nearest_enemy_d = d
			nearest_enemy = cand
		elif role == GameState.Role.SHOOTER and cand.role == GameState.Role.SHOOTER and not GameState.is_no_shoot_mode() and GameState.game_mode != GameState.GameMode.COOP_BEACONS and d < nearest_enemy_d:
			nearest_enemy_d = d
			nearest_enemy = cand

	_ai_think_timer -= delta
	if _ai_think_timer <= 0.0:
		_ai_think_timer = randf_range(0.55, 1.15)
		_ai_strafe_sign = -_ai_strafe_sign if randf() < 0.42 else _ai_strafe_sign
		var rand_ang := randf() * TAU
		_ai_wander_dir = Vector3(cos(rand_ang), 0.0, sin(rand_ang))

	var space := get_world_3d().direct_space_state
	var eye_now := global_position + Vector3(0.0, STAND_EYE_Y, 0.0)
	var goal_pos: Vector3 = Vector3.INF
	var desired_move := _ai_wander_dir
	var look_target := global_position + desired_move * 6.0 + Vector3(0.0, 1.35, 0.0)
	var want_bhop := true
	var fleeing_entity := false

	if role == GameState.Role.ENTITY:
		if nearest_enemy != null:
			var tpos := nearest_enemy.get_authoritative_position()
			goal_pos = tpos
			var to_t := tpos - global_position
			to_t.y = 0.0
			if to_t.length_squared() > 0.01:
				desired_move = to_t.normalized()
			look_target = tpos + Vector3(0.0, 1.15, 0.0)
			if nearest_enemy_d <= 2.38 and _ai_fire_cd <= 0.0 and match_controller != null:
				_ai_fire_cd = ENTITY_MELEE_COOLDOWN + 0.12
				match_controller.host_execute_bot_melee(peer_id, eye_now, (look_target - eye_now).normalized())
			elif _ai_ability_cd <= 0.0 and nearest_enemy_d >= 4.2 and nearest_enemy_d <= 15.0:
				_ai_try_use_ability(desired_move, (look_target - eye_now).normalized(), nearest_enemy_d)
	else:
		# Check mode objectives (Coop Beacons / Revive / Cursed Hill)
		var obj_pos := Vector3.INF
		if match_controller != null and match_controller.has_method("get_ai_objective_pos"):
			obj_pos = match_controller.call("get_ai_objective_pos", role, global_position)

		var entity_visible := false
		if nearest_entity != null and nearest_entity_d < 28.0 and space != null:
			var e_eye := nearest_entity.get_authoritative_position() + Vector3(0.0, 1.2, 0.0)
			entity_visible = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye_now, e_eye, 1)).is_empty()

		# High priority: flee & look at a nearby Entity to freeze/slow it!
		if nearest_entity != null and (nearest_entity_d < 19.0 or (entity_visible and nearest_entity_d < 26.0)):
			fleeing_entity = true
			var epos := nearest_entity.get_authoritative_position()
			var away := global_position - epos
			away.y = 0.0
			if away.length_squared() > 0.01:
				var side := Vector3(-away.z, 0.0, away.x).normalized() * _ai_strafe_sign * 0.42
				desired_move = (away.normalized() + side).normalized()
			# Glance straight at the Entity to freeze/slow it! (And ensure flashlight ON in Blackout!)
			look_target = epos + Vector3(0.0, 1.25, 0.0)
			if GameState.is_blackout_mode() and not flashlight_on:
				flashlight_on = true
			# Try escaping up nearby stairs/springs if Entity is close!
			if nearest_entity_d < 14.0 and _ai_climb_phase == 0:
				goal_pos = global_position + desired_move * 10.0 + Vector3(0.0, 3.2, 0.0)
			if _ai_ability_cd <= 0.0 and nearest_entity_d < 10.5:
				_ai_try_use_ability(desired_move, (look_target - eye_now).normalized(), nearest_entity_d)
		elif obj_pos != Vector3.INF:
			goal_pos = obj_pos
			var to_obj := obj_pos - global_position
			to_obj.y = 0.0
			if to_obj.length() > 1.35:
				desired_move = to_obj.normalized()
			else:
				desired_move = Vector3.ZERO
				want_bhop = false
			if nearest_enemy != null and nearest_enemy_d < 28.0:
				look_target = nearest_enemy.get_authoritative_position() + Vector3(0.0, 1.25, 0.0)
			else:
				look_target = obj_pos + Vector3(0.0, 1.2, 0.0)
		elif nearest_enemy != null:
			var rpos := nearest_enemy.get_authoritative_position()
			goal_pos = rpos
			var to_r := rpos - global_position
			to_r.y = 0.0
			if to_r.length_squared() > 0.01:
				var side := Vector3(-to_r.z, 0.0, to_r.x).normalized() * _ai_strafe_sign
				desired_move = (to_r.normalized() * (0.65 if nearest_enemy_d > 13.0 else -0.25) + side * 0.85).normalized()
			look_target = rpos + Vector3(0.0, 1.25, 0.0)

		# Shoot rival Shooters if we have LOS & ammo (even while holding hill!)
		if not fleeing_entity and nearest_enemy != null and _ai_fire_cd <= 0.0 and _ai_reload_timer <= 0.0 and nearest_enemy_d < 38.0 and match_controller != null:
			if not GameState.is_no_shoot_mode() and GameState.game_mode != GameState.GameMode.COOP_BEACONS:
				var r_aim := nearest_enemy.get_authoritative_position() + Vector3(0.0, 1.32, 0.0)
				if space != null and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye_now, r_aim, 1)).is_empty():
					if _ai_ammo <= 0:
						_ai_reload_timer = get_pistol_reload_time()
					else:
						_ai_ammo -= 1
						var wdef := GameState.get_weapon_def()
						_ai_fire_cd = float(wdef.get("fire_cd", 0.25)) + randf_range(0.22, 0.46)
						var aim_jitter := Vector3(randf_range(-0.042, 0.042), randf_range(-0.032, 0.032), randf_range(-0.042, 0.042))
						match_controller.host_execute_bot_fire(peer_id, eye_now, ((r_aim - eye_now).normalized() + aim_jitter).normalized())
						if _ai_ammo <= 0:
							_ai_reload_timer = get_pistol_reload_time()

	# ==========================================================================
	# SMART STAIRCASE / RAMP / SPRING MULTI-FLOOR NAVIGATION
	# ==========================================================================
	if _ai_climb_phase > 0:
		_ai_climb_timer -= delta
		if _ai_climb_timer <= 0.0 or _ai_climb_link.is_empty():
			_ai_climb_phase = 0
			_ai_climb_link.clear()
		else:
			var l_start: Vector3 = _ai_climb_link["start"]
			var l_end: Vector3 = _ai_climb_link["end"]
			var l_kind: String = str(_ai_climb_link.get("kind", "stair"))
			if _ai_climb_phase == 1:
				var to_s := l_start - global_position
				to_s.y = 0.0
				if to_s.length() <= 1.55 or (l_kind == "spring" and global_position.distance_to(l_start) <= 1.4):
					if l_kind == "spring":
						_ai_climb_phase = 0
						_ai_climb_link.clear()
					else:
						_ai_climb_phase = 2
						_ai_climb_timer = 4.2
				else:
					desired_move = to_s.normalized()
					if not fleeing_entity:
						look_target = l_start + Vector3(0.0, 1.3, 0.0)
			if _ai_climb_phase == 2:
				var to_e := l_end - global_position
				var horiz_e := Vector3(to_e.x, 0.0, to_e.z)
				if global_position.y >= l_end.y - 0.35 or horiz_e.length() <= 1.25:
					_ai_climb_phase = 0
					_ai_climb_link.clear()
				else:
					desired_move = horiz_e.normalized()
					want_bhop = false # Keep feet planted cleanly on stairs/ramps so we climb smoothly!
					if not fleeing_entity:
						look_target = l_end + Vector3(0.0, 1.15, 0.0)
	elif goal_pos != Vector3.INF and goal_pos.y > global_position.y + 1.35:
		var picked := _ai_pick_climb_link(goal_pos)
		if not picked.is_empty():
			_ai_climb_link = picked
			_ai_climb_phase = 1
			_ai_climb_timer = 5.0
			var to_s := (picked["start"] as Vector3) - global_position
			to_s.y = 0.0
			if to_s.length_squared() > 0.04:
				desired_move = to_s.normalized()

	# ==========================================================================
	# STUCK DETECTOR & SLOPE-AWARE 7-RAY OBSTACLE STEERING
	# ==========================================================================
	if _ai_unstuck_timer > 0.0:
		_ai_unstuck_timer -= delta
		desired_move = _ai_unstuck_dir
	else:
		_ai_stuck_timer += delta
		if _ai_stuck_timer >= 0.55:
			var moved_h := Vector2(global_position.x - _ai_stuck_origin.x, global_position.z - _ai_stuck_origin.z).length()
			_ai_stuck_origin = global_position
			_ai_stuck_timer = 0.0
			if desired_move.length_squared() > 0.2 and moved_h < 0.45:
				_ai_climb_phase = 0
				_ai_climb_link.clear()
				_ai_strafe_sign = -_ai_strafe_sign
				_ai_unstuck_dir = _ai_find_most_open_dir(desired_move)
				_ai_unstuck_timer = 0.65
				if is_on_floor() and _ai_jump_cd <= 0.0:
					velocity.y = JUMP_VELOCITY
					_ai_jump_cd = 0.55

	var on_slope := is_on_floor() and get_floor_normal().y < 0.96
	var climbing_stairs := (_ai_climb_phase == 2) or on_slope
	_ai_steer_accum += delta
	if _ai_steer_accum >= 0.05 or _ai_last_steer_res.is_empty():
		_ai_steer_accum = 0.0
		_ai_last_steer_res = _ai_steer_obstacles(desired_move, climbing_stairs)
	desired_move = _ai_last_steer_res["dir"]
	var clear_ahead: bool = bool(_ai_last_steer_res["clear_ahead"])
	var low_ledge_ahead: bool = bool(_ai_last_steer_res["low_ledge"])

	# ==========================================================================
	# REAL CS2 BUNNYHOP, AIR-STRAFE & WALLJUMP MOVEMENT FOR AI BOTS!
	# ==========================================================================
	var is_tag := GameState.is_chase_speed_mode()
	var max_run := TAG_RUN_SPEED if is_tag else (MAX_RUN_SPEED_ENTITY * 0.92 if role == GameState.Role.ENTITY else MAX_RUN_SPEED_SHOOTER)
	var max_bhop := (TAG_BHOP_SPEED if is_tag else (MAX_BHOP_SPEED_ENTITY if role == GameState.Role.ENTITY else MAX_BHOP_SPEED_SHOOTER)) * 0.88
	var spd_mult := 1.0
	if GameState.mut_hyper_speed:
		spd_mult *= 1.35
	if role == GameState.Role.SHOOTER and (is_tag or fleeing_entity):
		spd_mult *= 1.08 # Knife-out flee speed bonus
	if _speed_boost_timer > 0.0:
		spd_mult *= _speed_boost_mult
	if _slow_timer > 0.0:
		spd_mult *= 0.60
	max_run *= spd_mult
	max_bhop *= spd_mult
	if role == GameState.Role.ENTITY and is_gaze_slowed:
		max_run = maxf(2.0, max_run - GameState.ENTITY_GAZE_SLOW_MPS)
		max_bhop = maxf(3.0, max_bhop - GameState.ENTITY_GAZE_SLOW_MPS)

	var hvel_now := Vector3(velocity.x, 0.0, velocity.z)
	var hspd_now := hvel_now.length()

	if is_on_floor():
		_has_walljumped_in_air = false
		_last_wall_normal = Vector3.ZERO
		var should_bhop := want_bhop and clear_ahead and not climbing_stairs and desired_move.length_squared() > 0.25 and hspd_now >= max_run * 0.72 and _ai_jump_cd <= 0.0
		if low_ledge_ahead and _ai_jump_cd <= 0.0:
			velocity.y = JUMP_VELOCITY * 1.03
			_ai_jump_cd = 0.42
			_apply_air_accelerate(desired_move, max_run, delta)
		elif should_bhop:
			# Authentic timed CS2 bunnyhop on touchdown!
			velocity.y = JUMP_VELOCITY
			_ai_jump_cd = 0.08
			_ai_bhop_phase += 1.45
			var strafe_v := Vector3(-desired_move.z, 0.0, desired_move.x) * sin(_ai_bhop_phase)
			var bhop_dir := (desired_move + strafe_v * 0.36).normalized()
			var boost_target := minf(hspd_now + 1.35, max_bhop)
			velocity.x = bhop_dir.x * boost_target
			velocity.z = bhop_dir.z * boost_target
		else:
			_apply_ground_friction(delta)
			_apply_ground_accelerate(desired_move, max_run, delta)
			# Extra smooth climb assist on stairs so bots never lose speed going upstairs!
			if climbing_stairs and desired_move.length_squared() > 0.2:
				var climb_spd := maxf(hspd_now, max_run * 0.95)
				velocity.x = lerpf(velocity.x, desired_move.x * climb_spd, minf(delta * 12.0, 1.0))
				velocity.z = lerpf(velocity.z, desired_move.z * climb_spd, minf(delta * 12.0, 1.0))
	else:
		# Mid-air: real CS2 air-strafe curve + opportunistic walljump!
		_ai_bhop_phase += delta * 5.2
		var grav := GRAVITY * (0.45 if _low_grav_timer > 0.0 else (0.55 if GameState.mut_low_gravity else 1.0))
		velocity.y -= grav * delta

		# Opportunistic bot walljump when brushing a vertical wall in midair!
		if is_on_wall() and _walljump_cooldown <= 0.0 and not _has_walljumped_in_air and velocity.y < 3.5:
			var wn := get_wall_normal()
			if absf(wn.y) < 0.35:
				var wn_h := Vector3(wn.x, 0.0, wn.z).normalized()
				var kick_dir := (desired_move * 0.75 + wn_h * 0.65).normalized()
				var wj_spd := clampf(hspd_now + 1.8, max_run, max_bhop)
				velocity.x = kick_dir.x * wj_spd
				velocity.z = kick_dir.z * wj_spd
				velocity.y = WALLJUMP_STRAFE_UP_VELOCITY
				_has_walljumped_in_air = true
				_walljump_cooldown = WALLJUMP_COOLDOWN
				play_world_sfx("walljump", -6.0)
		else:
			var strafe_side := Vector3(-desired_move.z, 0.0, desired_move.x) * (sin(_ai_bhop_phase) * 0.42)
			var air_wish := (desired_move + strafe_side).normalized() if desired_move.length_squared() > 0.05 else Vector3.ZERO
			_apply_air_accelerate(air_wish, max_run, delta)
			# Gently steer velocity toward desired_move in midair (realistic air-strafe turning!)
			if desired_move.length_squared() > 0.05 and hspd_now > 1.0:
				var cur_dir := hvel_now / hspd_now
				var blended := cur_dir.lerp(desired_move, minf(delta * 3.8, 1.0)).normalized()
				var gained_spd := minf(hspd_now + delta * 1.15, max_bhop)
				velocity.x = blended.x * gained_spd
				velocity.z = blended.z * gained_spd

	var final_h := Vector3(velocity.x, 0.0, velocity.z)
	var final_spd := final_h.length()
	if final_spd > max_bhop:
		final_h = final_h * (max_bhop / final_spd)
		velocity.x = final_h.x
		velocity.z = final_h.z
		final_spd = max_bhop

	move_and_slide()

	# Report AI bot max bhop speed so MVP scoreboard displays real bot speeds!
	var bot_spd_u := int(round(final_spd * GameState.SPEED_DISPLAY_MULTIPLIER))
	if bot_spd_u > 260:
		NetworkManager.report_peer_max_bhop(peer_id, bot_spd_u)

	if role == GameState.Role.SHOOTER:
		var want_bot_knife := GameState.is_no_shoot_mode() or fleeing_entity
		if want_bot_knife != holding_knife:
			holding_knife = want_bot_knife
			_sync_third_person_weapon()
			if multiplayer.multiplayer_peer != null and not multiplayer.get_peers().is_empty():
				_rpc_host_relay_weapon.rpc(_equipped_weapon_id, holding_knife, knife_skin_id)

	var look_v := look_target - (global_position + Vector3(0.0, STAND_EYE_Y, 0.0))
	var horiz_d := Vector2(look_v.x, look_v.z).length()
	if horiz_d > 0.05:
		var tyaw := atan2(-look_v.x, -look_v.z)
		_view_yaw = lerp_angle(_view_yaw, tyaw, minf(delta * 11.0, 1.0))
		_view_pitch = clampf(atan2(look_v.y, horiz_d), deg_to_rad(-65.0), deg_to_rad(65.0))
	rotation.y = _view_yaw
	head_pivot.rotation.x = _view_pitch

	_net_target_pos = global_position
	_net_target_vel = velocity
	_net_target_yaw = _view_yaw
	_net_target_pitch = _view_pitch
	_animate_remote_character(delta)
	_tick_footsteps(delta, final_spd, is_on_floor(), false)
	_broadcast_bot_transform(delta)


func _ai_pick_climb_link(goal_pos: Vector3) -> Dictionary:
	if match_controller == null or not match_controller.has_method("get_climb_links"):
		return {}
	var links: Array = match_controller.call("get_climb_links")
	if links.is_empty():
		return {}
	var best: Dictionary = {}
	var best_score := INF
	for lv in links:
		var link: Dictionary = lv
		var s: Vector3 = link["start"]
		var e: Vector3 = link["end"]
		if absf(s.y - global_position.y) > 2.0:
			continue
		if e.y <= global_position.y + 0.85:
			continue
		var score := global_position.distance_to(s) + e.distance_to(goal_pos) * 0.72
		if score < best_score:
			best_score = score
			best = link
	return best


func _ai_is_walkable_hit(hit: Dictionary) -> bool:
	if hit.is_empty():
		return true
	var n: Vector3 = hit.get("normal", Vector3.ZERO)
	if n.y > 0.45:
		return true
	var col := hit.get("collider", null) as Node
	if col != null and col.is_in_group(&"walkable_slope"):
		return true
	return false


func _ai_steer_obstacles(desired_dir: Vector3, climbing_stairs: bool) -> Dictionary:
	var space := get_world_3d().direct_space_state
	if space == null or desired_dir.length_squared() < 0.01:
		return {"dir": desired_dir, "clear_ahead": true, "low_ledge": false}
	var base_d := Vector3(desired_dir.x, 0.0, desired_dir.z).normalized()
	var waist := global_position + Vector3(0.0, 1.05, 0.0)
	var low_o := global_position + Vector3(0.0, 0.36, 0.0)
	var probe_dist := 1.45 if climbing_stairs else 2.2

	if _ai_ray_query == null:
		_ai_ray_query = PhysicsRayQueryParameters3D.new()
		_ai_ray_query.collision_mask = 1
	_ai_ray_query.from = waist
	_ai_ray_query.to = waist + base_d * probe_dist
	var fwd_hit := space.intersect_ray(_ai_ray_query)
	var fwd_blocked := not _ai_is_walkable_hit(fwd_hit)

	# Check jumpable low crate / ledge (blocked at ankles, clear at waist!)
	var low_ledge := false
	if not fwd_blocked and not climbing_stairs:
		_ai_ray_query.from = low_o
		_ai_ray_query.to = low_o + base_d * 1.15
		var low_hit := space.intersect_ray(_ai_ray_query)
		if not _ai_is_walkable_hit(low_hit):
			low_ledge = true

	if not fwd_blocked:
		return {"dir": base_d, "clear_ahead": not low_ledge, "low_ledge": low_ledge}

	# 7-ray fan steering: find cleanest walkable direction around pillars/walls
	var best_dir := base_d
	var best_score := -999.0
	_ai_ray_query.from = waist
	for ang in AI_STEER_ANGLES:
		var cand_d := base_d.rotated(Vector3.UP, ang)
		_ai_ray_query.to = waist + cand_d * 3.2
		var h := space.intersect_ray(_ai_ray_query)
		var clearance := 3.2
		if not _ai_is_walkable_hit(h):
			clearance = waist.distance_to(h["position"])
		var score := cand_d.dot(base_d) * 1.35 + (clearance / 3.2) * 2.2
		if score > best_score:
			best_score = score
			best_dir = cand_d
	return {"dir": best_dir.normalized(), "clear_ahead": false, "low_ledge": false}


func _ai_find_most_open_dir(avoid_dir: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	if space == null:
		return -avoid_dir
	var waist := global_position + Vector3(0.0, 1.05, 0.0)
	var best_d := Vector3(-avoid_dir.z, 0.0, avoid_dir.x).normalized()
	var best_clear := -1.0
	for i in range(8):
		var a := float(i) * (TAU / 8.0)
		var d := Vector3(cos(a), 0.0, sin(a))
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(waist, waist + d * 5.0, 1))
		var clr := 5.0 if _ai_is_walkable_hit(h) else waist.distance_to(h["position"])
		if d.dot(avoid_dir) > 0.65:
			clr *= 0.45
		if clr > best_clear:
			best_clear = clr
			best_d = d
	return best_d


func _ai_try_use_ability(move_dir: Vector3, look_dir: Vector3, enemy_dist: float) -> void:
	var info := get_current_ability_info()
	var ab_id: String = str(info["id"])
	_ai_ability_cd = float(info["cd"]) * (0.5 if GameState.mut_fast_abilities else 1.0) + randf_range(0.6, 1.8)
	var f_dir := move_dir if move_dir.length_squared() > 0.01 else Vector3(look_dir.x, 0.0, look_dir.z).normalized()
	if f_dir.length_squared() < 0.01:
		f_dir = -global_transform.basis.z
	f_dir = f_dir.normalized()

	var ability_arg := look_dir
	match ab_id:
		"dash", "spectral_lunge", "shadow_surge":
			_speed_boost_timer = 0.65
			_speed_boost_mult = 1.40
			velocity.x = f_dir.x * 13.8
			velocity.z = f_dir.z * 13.8
			velocity.y = maxf(velocity.y, 2.8)
		"void_blink":
			var space_b := get_world_3d().direct_space_state
			var b_start := global_position + Vector3(0.0, 1.35, 0.0)
			var b_end := b_start + f_dir * 8.5
			if space_b != null:
				var bq := PhysicsRayQueryParameters3D.create(b_start, b_end, 1)
				bq.exclude = [get_rid()]
				var bh := space_b.intersect_ray(bq)
				if not bh.is_empty():
					b_end = (bh["position"] as Vector3) + (bh["normal"] as Vector3) * 0.75
			var feet_b := b_end - Vector3(0.0, 1.35, 0.0)
			if space_b != null:
				var fq := PhysicsRayQueryParameters3D.create(b_end, feet_b - Vector3(0.0, 1.5, 0.0), 1)
				fq.exclude = [get_rid()]
				var fh := space_b.intersect_ray(fq)
				if not fh.is_empty():
					feet_b.y = (fh["position"] as Vector3).y + 0.08
				else:
					feet_b.y = global_position.y
			global_position = feet_b
			reset_physics_interpolation()
			velocity.y = maxf(velocity.y, 1.4)
			ability_arg = feet_b + Vector3(0.0, 1.0, 0.0)
		"time_rewind":
			# Bots without recorded history do a safe defensive speed burst & keep valid world pos
			_slow_timer = 0.0
			_speed_boost_timer = 1.1
			_speed_boost_mult = 1.32
			velocity.x = f_dir.x * 12.0
			velocity.z = f_dir.z * 12.0
			velocity.y = maxf(velocity.y, 2.4)
			ability_arg = global_position + Vector3(0.0, 1.0, 0.0)
		"grapple_pull":
			var g_start := global_position + Vector3(0.0, 1.35, 0.0)
			var g_anchor := g_start + (f_dir + Vector3(0.0, 0.25, 0.0)).normalized() * 14.0
			_speed_boost_timer = 0.85
			_speed_boost_mult = 1.38
			velocity.x = f_dir.x * 13.5
			velocity.z = f_dir.z * 13.5
			velocity.y = maxf(velocity.y, 6.4)
			ability_arg = g_anchor
		"super_jump", "low_grav_surge", "lightning_chain":
			_low_grav_timer = 2.5 if ab_id == "low_grav_surge" else 0.0
			_speed_boost_timer = 1.4
			_speed_boost_mult = 1.25
			velocity.x = f_dir.x * 11.5
			velocity.z = f_dir.z * 11.5
			velocity.y = 10.6
		"blood_frenzy":
			_speed_boost_timer = 2.4
			_speed_boost_mult = 1.35
			_freeze_immune_timer = 1.2
		"cloak", "phase_shift":
			_cloak_timer = 2.8
			_speed_boost_timer = 2.8
			_speed_boost_mult = 1.20
		"shockwave", "frost_pulse", "acid_zone", "plague_cloud":
			if enemy_dist > 9.5:
				_ai_ability_cd = 1.2
				return
		_:
			_speed_boost_timer = 0.75
			_speed_boost_mult = 1.32
			velocity.x = f_dir.x * 12.2
			velocity.z = f_dir.z * 12.2
			velocity.y = maxf(velocity.y, 3.0)

	if match_controller != null and match_controller.has_method("host_execute_bot_ability"):
		match_controller.call("host_execute_bot_ability", peer_id, ab_id, global_position + Vector3(0.0, 1.0, 0.0), ability_arg)


func _broadcast_bot_transform(delta: float) -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.get_peers().is_empty():
		return
	_net_sync_accum += delta
	if _net_sync_accum < (1.0 / 30.0):
		return
	_net_sync_accum = 0.0
	_rpc_host_relay_transform.rpc(global_position, velocity, _view_yaw, _view_pitch, is_crouched, _net_teleport_epoch)


func _update_timers(delta: float) -> void:
	if _swap_lock_timer > 0.0:
		_swap_lock_timer = maxf(0.0, _swap_lock_timer - delta)
	if _unfreeze_friction_grace > 0.0:
		_unfreeze_friction_grace = maxf(0.0, _unfreeze_friction_grace - delta)
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	if _ping_cooldown > 0.0:
		_ping_cooldown = maxf(0.0, _ping_cooldown - delta)
	if _jump_buffer > 0.0:
		_jump_buffer = maxf(0.0, _jump_buffer - delta)
	if _walljump_cooldown > 0.0:
		_walljump_cooldown = maxf(0.0, _walljump_cooldown - delta)
	if _wall_coyote_timer > 0.0:
		_wall_coyote_timer = maxf(0.0, _wall_coyote_timer - delta)
	if _walljump_hud_timer > 0.0:
		_walljump_hud_timer = maxf(0.0, _walljump_hud_timer - delta)
	if _spring_cooldown > 0.0:
		_spring_cooldown = maxf(0.0, _spring_cooldown - delta)
	if _ability_cooldown > 0.0:
		_ability_cooldown = maxf(0.0, _ability_cooldown - delta)
	if _speed_boost_timer > 0.0:
		_speed_boost_timer = maxf(0.0, _speed_boost_timer - delta)
		if _speed_boost_timer <= 0.0:
			_speed_boost_mult = 1.0
	if _slow_timer > 0.0:
		_slow_timer = maxf(0.0, _slow_timer - delta)
	if _cloak_timer > 0.0:
		_cloak_timer = maxf(0.0, _cloak_timer - delta)
		if _cloak_timer <= 0.0:
			_update_cloak_visibility(false)
	if _freeze_immune_timer > 0.0:
		_freeze_immune_timer = maxf(0.0, _freeze_immune_timer - delta)
	if _low_grav_timer > 0.0:
		_low_grav_timer = maxf(0.0, _low_grav_timer - delta)
		if _low_grav_timer <= 0.0:
			_extra_air_jumps = 0
	# Record compact 2.4s position history (16 samples x 0.15s) for Time Rewind ability
	_pos_history_accum += delta
	if _pos_history_accum >= 0.15:
		_pos_history_accum = 0.0
		_pos_history.append(global_position)
		if _pos_history.size() > 16:
			_pos_history.remove_at(0)
	if _recoil_bloom > 0.0:
		_recoil_bloom = maxf(0.0, _recoil_bloom - delta * 0.14)
	if _sg_pump_sfx_timer > 0.0:
		_sg_pump_sfx_timer -= delta
		if _sg_pump_sfx_timer <= 0.0 and is_alive and not holding_knife:
			play_local_sfx("shotgun_pump", -3.0)

	if is_reloading:
		_reload_timer -= delta
		var r_dur := get_pistol_reload_time()
		var prog := 1.0 - clampf(_reload_timer / maxf(r_dur, 0.1), 0.0, 1.0)
		pistol_viewmodel.set_reloading(true, prog)
		if _is_shotgun_reloading:
			if _sg_reload_sfx_stage == 0 and prog >= 0.18:
				_sg_reload_sfx_stage = 1
				play_local_sfx("shotgun_shell", -2.5)
			elif _sg_reload_sfx_stage == 1 and prog >= 0.44:
				_sg_reload_sfx_stage = 2
				play_local_sfx("shotgun_shell", -2.5)
			elif _sg_reload_sfx_stage == 2 and prog >= 0.68:
				_sg_reload_sfx_stage = 3
				play_local_sfx("shotgun_shell", -2.5)
			elif _sg_reload_sfx_stage == 3 and prog >= 0.82:
				_sg_reload_sfx_stage = 4
				play_local_sfx("shotgun_pump", -2.2)
		if _reload_timer <= 0.0:
			var was_sg := _is_shotgun_reloading
			is_reloading = false
			_is_shotgun_reloading = false
			_sg_reload_sfx_stage = 0
			ammo = get_pistol_mag_size()
			pistol_viewmodel.set_reloading(false, 0.0)
			if not was_sg and not SfxSynth.has_custom_reload():
				play_local_sfx("reload_finish", -4.0)
	else:
		pistol_viewmodel.set_reloading(false, 0.0)


func _process_crouch() -> void:
	var want_crouch := Input.is_action_pressed(&"crouch")
	if want_crouch != is_crouched:
		is_crouched = want_crouch
		_apply_crouch_geometry(is_crouched)


func _apply_crouch_geometry(crouched: bool) -> void:
	var capsule := collision_shape.shape as CapsuleShape3D
	if capsule != null:
		capsule.height = CROUCH_HEIGHT if crouched else STAND_HEIGHT
		collision_shape.position.y = capsule.height * 0.5
	var eye_y := CROUCH_EYE_Y if crouched else STAND_EYE_Y
	if not _is_local_authority():
		head_pivot.position.y = eye_y
	head_hitbox.position.y = eye_y
	xray_head_mesh.position.y = eye_y


func _process_cs_movement(delta: float) -> void:
	var input_vec := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var wish_dir := (global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y))
	wish_dir.y = 0.0
	if wish_dir.length_squared() > 0.0001:
		wish_dir = wish_dir.normalized()

	var is_tag := GameState.is_chase_speed_mode()
	var max_run_speed := TAG_RUN_SPEED if is_tag else (MAX_RUN_SPEED_ENTITY if role == GameState.Role.ENTITY else MAX_RUN_SPEED_SHOOTER)
	if is_crouched:
		max_run_speed = CROUCH_SPEED
	var max_bhop_speed := TAG_BHOP_SPEED if is_tag else (MAX_BHOP_SPEED_ENTITY if role == GameState.Role.ENTITY else MAX_BHOP_SPEED_SHOOTER)

	# Apply active ability buffs / debuffs + Host mutators + CS2 knife-out speed bonus cleanly
	var spd_mult := 1.0
	if GameState.mut_hyper_speed:
		spd_mult *= 1.35
	if role == GameState.Role.SHOOTER and holding_knife and not is_crouched:
		spd_mult *= 1.10
	if _speed_boost_timer > 0.0:
		spd_mult *= _speed_boost_mult
	if _slow_timer > 0.0:
		spd_mult *= 0.60
	max_run_speed *= spd_mult
	max_bhop_speed *= spd_mult
	if role == GameState.Role.ENTITY and is_gaze_slowed:
		max_run_speed = maxf(2.0, max_run_speed - GameState.ENTITY_GAZE_SLOW_MPS)
		max_bhop_speed = maxf(3.0, max_bhop_speed - GameState.ENTITY_GAZE_SLOW_MPS)

	# Pure skill-based bhop: only jumps within the tight 55ms pre-land buffer (no auto-bhop holding Space)
	var want_jump := (_jump_buffer > 0.0)

	if is_on_floor():
		_has_walljumped_in_air = false
		_last_wall_normal = Vector3.ZERO
		_wall_coyote_timer = 0.0
		if want_jump:
			velocity.y = JUMP_VELOCITY
			_jump_buffer = 0.0
			# Shooters/Runners gain bhop speed noticeably faster on clean timed hops (Entity unchanged!)
			if role == GameState.Role.SHOOTER and not is_crouched and wish_dir.length_squared() > 0.01:
				var pre_h := Vector3(velocity.x, 0.0, velocity.z)
				var pre_spd := pre_h.length()
				if pre_spd >= max_run_speed * 0.72:
					var hop_add := SHOOTER_TAG_BHOP_HOP_BOOST if is_tag else SHOOTER_BHOP_HOP_BOOST
					var boosted_spd := minf(pre_spd + hop_add, max_bhop_speed)
					var hop_dir := (pre_h.normalized() * 0.78 + wish_dir * 0.22).normalized()
					velocity.x = hop_dir.x * boosted_spd
					velocity.z = hop_dir.z * boosted_spd
			_apply_air_accelerate(wish_dir, max_run_speed, delta)
			_air_hspeed_memory = Vector2(velocity.x, velocity.z).length()
		else:
			_apply_ground_friction(delta)
			_apply_ground_accelerate(wish_dir, max_run_speed, delta)
			_air_hspeed_memory = Vector2(velocity.x, velocity.z).length()
	else:
		# Track wall contact for forgiving coyote walljump timing & preserve pre-wall bhop speed
		if is_on_wall():
			var wn := get_wall_normal()
			if absf(wn.y) < 0.35:
				var wn_h := Vector3(wn.x, 0.0, wn.z)
				if wn_h.length_squared() > 0.01:
					_coyote_wall_normal = wn_h.normalized()
					_wall_coyote_timer = WALLJUMP_COYOTE_WINDOW
		else:
			var cur_hspd := Vector2(velocity.x, velocity.z).length()
			_air_hspeed_memory = maxf(cur_hspd, lerpf(_air_hspeed_memory, cur_hspd, minf(delta * 7.5, 1.0)))

		var did_walljump := false
		if want_jump and _walljump_cooldown <= 0.0:
			did_walljump = _try_walljump(input_vec, wish_dir, max_run_speed, max_bhop_speed)

		if not did_walljump:
			if want_jump and _extra_air_jumps > 0:
				_extra_air_jumps -= 1
				_jump_buffer = 0.0
				velocity.y = maxf(velocity.y, JUMP_VELOCITY * 1.08)
				play_local_sfx("ability_jump", -4.0)
			else:
				var grav := GRAVITY * (0.45 if _low_grav_timer > 0.0 else (0.55 if GameState.mut_low_gravity else 1.0))
				velocity.y -= grav * delta
			_apply_air_accelerate(wish_dir, max_run_speed, delta)

	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	var hspeed := hvel.length()
	if hspeed > max_bhop_speed:
		hvel = hvel * (max_bhop_speed / hspeed)
		velocity.x = hvel.x
		velocity.z = hvel.z

	move_and_slide()

	# Capture fresh wall contact immediately after move_and_slide so skimming walls feels ultra-responsive
	if not is_on_floor() and is_on_wall():
		var wn2 := get_wall_normal()
		if absf(wn2.y) < 0.35:
			var wn2_h := Vector3(wn2.x, 0.0, wn2.z)
			if wn2_h.length_squared() > 0.01:
				_coyote_wall_normal = wn2_h.normalized()
				_wall_coyote_timer = WALLJUMP_COYOTE_WINDOW


func _get_walljump_normal() -> Vector3:
	# 1. Direct current wall contact
	if is_on_wall():
		var wn := get_wall_normal()
		if absf(wn.y) < 0.35:
			var wn_h := Vector3(wn.x, 0.0, wn.z)
			if wn_h.length_squared() > 0.01:
				return wn_h.normalized()

	# 2. Short coyote grace window after brushing a wall
	if _wall_coyote_timer > 0.0 and _coyote_wall_normal.length_squared() > 0.01:
		return _coyote_wall_normal

	# 3. Short horizontal proximity probe around the player's torso (world geometry layer 1 only)
	var space := get_world_3d().direct_space_state
	if space == null:
		return Vector3.ZERO
	var origin := global_position + Vector3(0.0, 0.85, 0.0)
	var r := global_transform.basis.x
	var f := -global_transform.basis.z
	var dirs: Array[Vector3] = [
		r, -r,
		(f + r).normalized(), (f - r).normalized(),
		f, -f,
	]
	var best_normal := Vector3.ZERO
	var best_dist_sq := INF
	for d in dirs:
		var q := PhysicsRayQueryParameters3D.create(origin, origin + d * WALLJUMP_PROBE_DIST, 1)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var n: Vector3 = hit["normal"]
		if absf(n.y) >= 0.35:
			continue
		var nh := Vector3(n.x, 0.0, n.z)
		if nh.length_squared() < 0.01:
			continue
		var dsq := origin.distance_squared_to(hit["position"])
		if dsq < best_dist_sq:
			best_dist_sq = dsq
			best_normal = nh.normalized()
	return best_normal


func _try_walljump(input_vec: Vector2, wish_dir: Vector3, max_run_speed: float, max_bhop_speed: float) -> bool:
	var wall_normal := _get_walljump_normal()
	if wall_normal.length_squared() < 0.01:
		return false

	# Prevent endlessly climbing straight up the exact same flat wall; bouncing between different walls is allowed!
	if _has_walljumped_in_air and wall_normal.dot(_last_wall_normal) > 0.72:
		return false

	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	var wall_right := Vector3.UP.cross(wall_normal).normalized()

	# Find the tangential direction along the wall matching player velocity or look direction
	var tangent_dir := wall_right
	var vel_along := hvel.dot(wall_right)
	if absf(vel_along) > 0.35:
		tangent_dir = wall_right * signf(vel_along)
	else:
		var look_fwd := -global_transform.basis.z
		look_fwd.y = 0.0
		var look_along := look_fwd.dot(wall_right)
		if absf(look_along) > 0.15:
			tangent_dir = wall_right * signf(look_along)
		elif wish_dir.length_squared() > 0.01 and absf(wish_dir.dot(wall_right)) > 0.1:
			tangent_dir = wall_right * signf(wish_dir.dot(wall_right))

	# Strafing (holding A or D while air-strafing off the wall) chains directly into bunnyhop speed!
	var is_tag := GameState.is_chase_speed_mode()
	var is_strafing := absf(input_vec.x) > 0.15
	if is_strafing:
		var base_speed := maxf(hvel.length(), maxf(_air_hspeed_memory * 0.98, max_run_speed))
		var boost := TAG_WALLJUMP_STRAFE_BOOST if is_tag else (WALLJUMP_STRAFE_BOOST_ENTITY if role == GameState.Role.ENTITY else WALLJUMP_STRAFE_BOOST_SHOOTER)
		var target_speed := minf(base_speed + boost, max_bhop_speed)

		var launch_dir := (tangent_dir * 0.72 + wall_normal * 0.45 + wish_dir * 0.30)
		launch_dir.y = 0.0
		if launch_dir.length_squared() < 0.01:
			launch_dir = wall_normal
		else:
			launch_dir = launch_dir.normalized()

		velocity.x = launch_dir.x * target_speed
		velocity.z = launch_dir.z * target_speed
		velocity.y = WALLJUMP_STRAFE_UP_VELOCITY
		_air_hspeed_memory = target_speed
		_walljump_hud_timer = 0.75
		_walljump_hud_was_strafe = true
		play_local_sfx("walljump_strafe", -3.0)
	else:
		var push_spd := TAG_WALLJUMP_PUSH if is_tag else (WALLJUMP_PUSH_ENTITY if role == GameState.Role.ENTITY else WALLJUMP_PUSH_SHOOTER)
		var keep_tangent := tangent_dir * maxf(absf(vel_along), 0.0)
		var out_vel := keep_tangent + wall_normal * push_spd
		var out_spd := out_vel.length()
		if out_spd > max_bhop_speed:
			out_vel = out_vel * (max_bhop_speed / out_spd)
		velocity.x = out_vel.x
		velocity.z = out_vel.z
		velocity.y = WALLJUMP_UP_VELOCITY
		_air_hspeed_memory = out_vel.length()
		_walljump_hud_timer = 0.55
		_walljump_hud_was_strafe = false
		play_local_sfx("walljump", -4.0)

	# Tactile camera roll kick away from the wall (does not alter forward aim ray!)
	var wall_side := wall_normal.dot(global_transform.basis.x)
	_cam_roll = clampf(_cam_roll - wall_side * (0.085 if is_strafing else 0.06), -0.11, 0.11)

	_jump_buffer = 0.0
	_walljump_cooldown = WALLJUMP_COOLDOWN
	_wall_coyote_timer = 0.0
	_last_wall_normal = wall_normal
	_has_walljumped_in_air = true
	GameState.rumble_gamepad(0.24, 0.16, 0.06)
	return true


func _apply_ground_friction(delta: float) -> void:
	if _unfreeze_friction_grace > 0.0:
		return
	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	var speed := hvel.length()
	if speed < 0.001:
		velocity.x = 0.0
		velocity.z = 0.0
		return
	var control := maxf(speed, STOP_SPEED)
	var drop := control * GROUND_FRICTION * delta
	var new_speed := maxf(speed - drop, 0.0) / speed
	velocity.x *= new_speed
	velocity.z *= new_speed


func _apply_ground_accelerate(wish_dir: Vector3, wish_speed: float, delta: float) -> void:
	if wish_dir.length_squared() < 0.0001:
		return
	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	var current_speed := hvel.dot(wish_dir)
	var add_speed := wish_speed - current_speed
	if add_speed <= 0.0:
		return
	var is_tag := GameState.is_chase_speed_mode()
	var ground_accel := TAG_GROUND_ACCEL if is_tag else (GROUND_ACCEL_ENTITY if role == GameState.Role.ENTITY else GROUND_ACCEL_SHOOTER)
	var accel_speed := minf(ground_accel * delta * wish_speed, add_speed)
	velocity.x += wish_dir.x * accel_speed
	velocity.z += wish_dir.z * accel_speed


func _apply_air_accelerate(wish_dir: Vector3, wish_speed: float, delta: float) -> void:
	if wish_dir.length_squared() < 0.0001:
		return
	var is_tag := GameState.is_chase_speed_mode()
	var wish_cap := (TAG_AIR_WISH_CAP_SHOOTER if role == GameState.Role.SHOOTER else TAG_AIR_WISH_CAP) if is_tag else (AIR_WISH_SPEED_CAP_ENTITY if role == GameState.Role.ENTITY else AIR_WISH_SPEED_CAP_SHOOTER)
	var capped_wish := minf(wish_speed, wish_cap)
	var hvel := Vector3(velocity.x, 0.0, velocity.z)
	var current_speed := hvel.dot(wish_dir)
	var add_speed := capped_wish - current_speed
	if add_speed <= 0.0:
		return
	var air_accel := (TAG_AIR_ACCEL_SHOOTER if role == GameState.Role.SHOOTER else TAG_AIR_ACCEL) if is_tag else (AIR_ACCEL_ENTITY if role == GameState.Role.ENTITY else AIR_ACCEL_SHOOTER)
	var accel_speed := minf(air_accel * delta * wish_speed, add_speed)
	velocity.x += wish_dir.x * accel_speed
	velocity.z += wish_dir.z * accel_speed


func apply_local_damage_kick(dmg_taken: int, is_headshot: bool) -> void:
	if not _is_local_authority() or not is_alive:
		return
	var kick_sign := 1.0 if randf() >= 0.5 else -1.0
	var kick_amt := clampf(float(dmg_taken) / 60.0, 0.25, 1.0)
	_cam_roll = clampf(_cam_roll + kick_sign * (0.065 if is_headshot else 0.042) * kick_amt, -0.10, 0.10)
	play_hit_sfx("death_thud" if is_headshot else "hit", -6.0 if is_headshot else -8.0)
	GameState.rumble_gamepad(0.55 if is_headshot else 0.36, 0.42 if is_headshot else 0.24, 0.11 if is_headshot else 0.075)


func _process_combat_input() -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	# 3D Tactical Ping [Z / Middle Click / R3]
	if Input.is_action_just_pressed(&"ping_3d") and _ping_cooldown <= 0.0 and match_controller != null:
		_ping_cooldown = 1.2
		_cast_tactical_ping()

	# Active Character Ability [E / Q / RB / Y] (available in all modes; blocked while Entity is frozen)
	if Input.is_action_just_pressed(&"use_ability") and _ability_cooldown <= 0.0:
		if not (role == GameState.Role.ENTITY and is_frozen):
			_trigger_character_ability()

	if role == GameState.Role.SHOOTER:
		# Tactical Flashlight toggle (essential in Apagón mode, available anytime!)
		if Input.is_action_just_pressed(&"toggle_flashlight"):
			_set_local_flashlight(not flashlight_on)
			play_local_sfx("walljump", -9.0)

		# CS2 Weapon Slot Switching [1 = Primary Weapon, 2 = Tactical Knife] & [F = Inspect!]
		if Input.is_action_just_pressed(&"weapon_primary") and not GameState.is_no_shoot_mode() and holding_knife:
			holding_knife = false
			is_reloading = false
			_is_shotgun_reloading = false
			_sg_reload_sfx_stage = 0
			_equipped_weapon_id = GameState.selected_weapon
			if pistol_viewmodel != null:
				pistol_viewmodel.set_weapon_mode(_equipped_weapon_id, false, true)
			play_local_sfx("shotgun_pump" if _equipped_weapon_id == GameState.WeaponType.SHOTGUN else "knife_draw", -6.5)
			_broadcast_equipped_weapon()
		elif Input.is_action_just_pressed(&"weapon_knife") and not holding_knife:
			holding_knife = true
			is_reloading = false
			_is_shotgun_reloading = false
			_sg_reload_sfx_stage = 0
			_sg_pump_sfx_timer = 0.0
			if pistol_viewmodel != null:
				pistol_viewmodel.set_weapon_mode(_equipped_weapon_id, true, true)
			play_local_sfx("knife_draw", -4.0)
			_broadcast_equipped_weapon()

		if Input.is_action_just_pressed(&"inspect_weapon") and pistol_viewmodel != null:
			pistol_viewmodel.trigger_inspect()
			if holding_knife:
				play_local_sfx("knife_draw", -6.0)

		if holding_knife:
			if Input.is_action_just_pressed(&"fire") and _fire_cooldown <= 0.0:
				_fire_cooldown = 0.45
				if pistol_viewmodel != null:
					pistol_viewmodel.trigger_knife_slash()
				play_local_sfx("knife_slash", -3.0)
				GameState.rumble_gamepad(0.25, 0.15, 0.07)
			return

		# In Pilla-Pilla & Patata Caliente, Runners do not shoot — pure parkour, abilities & gaze-freeze!
		if GameState.is_no_shoot_mode():
			return

		if Input.is_action_just_pressed(&"reload") and not is_reloading and ammo < get_pistol_mag_size():
			_start_reload()
			return

		if Input.is_action_just_pressed(&"fire") and _fire_cooldown <= 0.0 and not is_reloading:
			if ammo <= 0:
				_start_reload()
				return
			_fire_pistol()
	else:
		if Input.is_action_just_pressed(&"toggle_flashlight"):
			flashlight_on = not flashlight_on
			_update_flashlight_visuals()
			play_local_sfx("walljump", -9.0)
		if Input.is_action_just_pressed(&"fire") and _fire_cooldown <= 0.0 and not is_frozen:
			_perform_entity_melee()


func get_current_ability_info() -> Dictionary:
	if _cached_ability_info.is_empty():
		_refresh_cached_ability_info()
	return _cached_ability_info


func _trigger_character_ability() -> void:
	var info := get_current_ability_info()
	var ab_id: String = str(info["id"])
	_ability_max_cooldown = float(info["cd"]) * (0.5 if GameState.mut_fast_abilities else 1.0)
	_ability_cooldown = _ability_max_cooldown
	GameState.rumble_gamepad(0.38, 0.30, 0.10)

	var input_vec := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var move_dir := (global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y))
	move_dir.y = 0.0
	if move_dir.length_squared() < 0.01:
		move_dir = -global_transform.basis.z
		move_dir.y = 0.0
	move_dir = move_dir.normalized()

	var look_dir := -camera.global_transform.basis.z

	match ab_id:
		"dash":
			# Sir Bloody Miami Darryl: High-speed directional dash that chains straight into bhop!
			_speed_boost_timer = 0.55
			_speed_boost_mult = 1.38
			var dash_spd := 13.5
			velocity.x = move_dir.x * dash_spd
			velocity.z = move_dir.z * dash_spd
			if is_on_floor():
				velocity.y = maxf(velocity.y, 2.2)
			_air_hspeed_memory = dash_spd
			play_local_sfx("ability_dash", -2.5)
		"shockwave":
			# Darryl Táctico: Tactical knockback + slow wave against nearby Entity/enemies
			play_local_sfx("ability_pulse", -2.0)
		"super_jump":
			# Agente SWAT Azul: Vertical boost to instantly scale staircases & high ledges
			velocity.y = 11.4
			velocity.x += move_dir.x * 2.4
			velocity.z += move_dir.z * 2.4
			play_local_sfx("ability_jump", -2.5)
		"cloak":
			# Agente Sombra: Invisible + hidden from Entity X-Ray wallhack for 3s + speed boost
			_cloak_timer = 3.0
			_speed_boost_timer = 3.0
			_speed_boost_mult = 1.18
			play_local_sfx("ability_cloak", -2.5)
		"spectral_lunge":
			# La Niña Espectro: Fast forward lunge dash
			_speed_boost_timer = 0.65
			_speed_boost_mult = 1.42
			var lunge_dir := Vector3(look_dir.x, 0.0, look_dir.z).normalized()
			if lunge_dir.length_squared() < 0.01:
				lunge_dir = move_dir
			velocity.x = lunge_dir.x * 14.2
			velocity.z = lunge_dir.z * 14.2
			velocity.y = maxf(velocity.y, 3.2)
			_air_hspeed_memory = 14.2
			play_local_sfx("ability_dash", -2.0)
		"blood_frenzy":
			# Espectro Sangriento: +25% speed for 3s + gaze-freeze immunity for 1.2s
			_speed_boost_timer = 3.0
			_speed_boost_mult = 1.25
			_freeze_immune_timer = 1.2
			play_local_sfx("ability_pulse", -2.5)
		"frost_pulse":
			# Aparición Glacial: 10m frost wave slowing nearby Runners by 40% for 2.2s
			play_local_sfx("ability_pulse", -2.0)
		"void_blink":
			# Sombra del Vacío: Instant blink teleport up to 11m along aim (safe wall stop)
			var old_blink_pos := global_position + Vector3(0.0, 1.0, 0.0)
			var space := get_world_3d().direct_space_state
			var start_p := camera.global_position
			var max_dist := 11.0
			var target_p := start_p + look_dir * max_dist
			if space != null:
				var q := PhysicsRayQueryParameters3D.create(start_p, target_p, 1)
				q.exclude = [get_rid()]
				var hit := space.intersect_ray(q)
				if not hit.is_empty():
					var hit_pos: Vector3 = hit["position"]
					var hit_n: Vector3 = hit["normal"]
					target_p = hit_pos + hit_n * 0.68
			# Convert eye target back to feet origin safely above ground
			var feet_p := target_p - Vector3(0.0, 1.35, 0.0)
			if space != null:
				var fl_q := PhysicsRayQueryParameters3D.create(target_p, feet_p - Vector3(0.0, 0.25, 0.0), 1)
				fl_q.exclude = [get_rid()]
				var fl_hit := space.intersect_ray(fl_q)
				if not fl_hit.is_empty():
					feet_p.y = maxf(feet_p.y, (fl_hit["position"] as Vector3).y + 0.08)
			global_position = feet_p
			reset_physics_interpolation()
			velocity.y = maxf(velocity.y, 1.5)
			play_local_sfx("ability_blink", -2.0)
			_send_teleport_snap_now()
			if match_controller != null:
				match_controller.request_use_ability.rpc_id(1, ab_id, old_blink_pos, global_position + Vector3(0.0, 1.0, 0.0), _net_teleport_epoch)
				return
		"grapple_pull":
			# Darryl Dorado VIP: Grapple cable pulls player toward aimed wall/bridge up to 22m!
			var space_g := get_world_3d().direct_space_state
			var start_g := camera.global_position
			var end_g := start_g + look_dir * 22.0
			var hit_pt := end_g
			var did_anchor := false
			if space_g != null:
				var qg := PhysicsRayQueryParameters3D.create(start_g, end_g, 1)
				qg.exclude = [get_rid()]
				var hg := space_g.intersect_ray(qg)
				if not hg.is_empty():
					var hc: Node = hg["collider"] as Node
					if hc == null or not hc.is_in_group(&"invisible_barrier"):
						hit_pt = hg["position"]
						did_anchor = true
			var pull_vec := (hit_pt - start_g).normalized()
			_speed_boost_timer = 0.9
			_speed_boost_mult = 1.45
			var pull_spd := 15.5 if did_anchor else 11.5
			velocity.x = pull_vec.x * pull_spd
			velocity.z = pull_vec.z * pull_spd
			velocity.y = clampf(pull_vec.y * pull_spd + 5.0, 4.8, 12.2)
			_has_walljumped_in_air = false
			_air_hspeed_memory = Vector2(velocity.x, velocity.z).length()
			play_local_sfx("ability_dash", -2.0)
			_burst_sync_ticks = 6
			_send_network_state(1.0)
			if match_controller != null:
				match_controller.request_use_ability.rpc_id(1, ab_id, start_g, hit_pt)
				return
		"time_rewind":
			# Agente Ciber Neón: Rewind ~2.4s back to recorded safe position!
			var old_pos := global_position + Vector3(0.0, 1.0, 0.0)
			if _pos_history.size() > 0:
				global_position = _pos_history[0]
				reset_physics_interpolation()
				_pos_history.clear()
			_slow_timer = 0.0
			_speed_boost_timer = 0.8
			_speed_boost_mult = 1.20
			velocity = Vector3(0.0, 1.8, 0.0)
			play_local_sfx("ability_blink", -2.0)
			_send_teleport_snap_now()
			if match_controller != null:
				match_controller.request_use_ability.rpc_id(1, ab_id, old_pos, global_position + Vector3(0.0, 1.0, 0.0), _net_teleport_epoch)
				return
		"acid_zone":
			# Agente Tóxico: Drops persistent slowing acid pool on the ground
			play_local_sfx("ability_pulse", -2.5)
		"low_grav_surge":
			# Agente Fénix: Low gravity + extra mid-air jump + 20% speed for 3.5s
			_low_grav_timer = 3.5
			_extra_air_jumps = 1
			_speed_boost_timer = 3.5
			_speed_boost_mult = 1.20
			velocity.y = maxf(velocity.y, 6.2)
			play_local_sfx("ability_jump", -2.0)
		"lightning_chain":
			# Espectro Áureo: High-speed electric aerial leap across multi-floor gaps
			var f_dir := Vector3(look_dir.x, 0.0, look_dir.z).normalized()
			if f_dir.length_squared() < 0.01:
				f_dir = move_dir
			_speed_boost_timer = 0.75
			_speed_boost_mult = 1.42
			velocity.x = f_dir.x * 15.0
			velocity.z = f_dir.z * 15.0
			velocity.y = clampf(look_dir.y * 9.5 + 6.8, 6.2, 11.5)
			_has_walljumped_in_air = false
			_air_hspeed_memory = 15.0
			play_local_sfx("ability_dash", -2.0)
		"plague_cloud":
			# Espectro Tóxico: Unleashes 6s slowing miasma cloud around Entity
			play_local_sfx("ability_pulse", -2.0)
		"void_pull":
			# Espectro Ceniza: Fires 16m infernal chain yanking aimed Runner toward Entity
			play_local_sfx("ability_blink", -2.0)
		"phase_shift":
			# Dama Fantasma: Invisible + low gravity + 22% speed + slow immune for 2.8s
			_cloak_timer = 2.8
			_low_grav_timer = 2.8
			_speed_boost_timer = 2.8
			_speed_boost_mult = 1.22
			_slow_timer = 0.0
			play_local_sfx("ability_cloak", -2.0)
		"shadow_surge":
			# El Intruso PSX: Relentless stalker surge (+32% speed for 2.4s + 1.0s gaze immunity + forward burst)
			_speed_boost_timer = 2.4
			_speed_boost_mult = 1.32
			_freeze_immune_timer = 1.0
			_slow_timer = 0.0
			var surge_dir := Vector3(look_dir.x, 0.0, look_dir.z).normalized()
			if surge_dir.length_squared() < 0.01:
				surge_dir = move_dir
			velocity.x = surge_dir.x * 13.8
			velocity.z = surge_dir.z * 13.8
			if is_on_floor():
				velocity.y = maxf(velocity.y, 2.6)
			_air_hspeed_memory = maxf(_air_hspeed_memory, 13.8)
			play_local_sfx("ability_dash", -2.0)

	_burst_sync_ticks = 6
	_send_network_state(1.0)
	if match_controller != null:
		match_controller.request_use_ability.rpc_id(1, ab_id, global_position + Vector3(0.0, 1.0, 0.0), look_dir)


func apply_spring_launch(launch_vel: Vector3, keep_horizontal_momentum: bool = true) -> void:
	var is_host_bot := is_ai_bot and NetworkManager.is_host()
	if (not _is_local_authority() and not is_host_bot) or not is_alive or is_round_locked:
		return
	if role == GameState.Role.ENTITY and is_frozen:
		return
	if _spring_cooldown > 0.0:
		return
	_spring_cooldown = 0.24
	_has_walljumped_in_air = false
	_last_wall_normal = Vector3.ZERO
	_jump_buffer = 0.0

	var horiz_launch := Vector3(launch_vel.x, 0.0, launch_vel.z)
	if horiz_launch.length_squared() > 0.25:
		# Directional booster spring: launches smoothly & chains into air-strafe / walljump!
		velocity.x = launch_vel.x
		velocity.z = launch_vel.z
		_speed_boost_timer = maxf(_speed_boost_timer, 0.85)
		_speed_boost_mult = maxf(_speed_boost_mult, 1.38)
	elif not keep_horizontal_momentum:
		velocity.x *= 0.5
		velocity.z *= 0.5

	velocity.y = maxf(velocity.y * 0.15 + launch_vel.y, launch_vel.y)
	_air_hspeed_memory = maxf(_air_hspeed_memory, Vector2(velocity.x, velocity.z).length())
	_burst_sync_ticks = 5
	if is_host_bot:
		play_world_sfx("spring_bounce", -4.5)
	else:
		play_local_sfx("spring_bounce", -2.5)
		GameState.rumble_gamepad(0.45, 0.40, 0.12)


func apply_ability_status(status_type: String, duration: float, knockback: Vector3 = Vector3.ZERO) -> void:
	match status_type:
		"slow":
			# Phase Shift grants immunity to slows & knockback!
			if _cloak_timer > 0.0 and role == GameState.Role.ENTITY:
				return
			_slow_timer = maxf(_slow_timer, duration)
			if knockback.length_squared() > 0.01:
				velocity += knockback
			if _is_local_authority() and duration >= 0.8:
				play_local_sfx("freeze", -3.0)
		"pull":
			if knockback.length_squared() > 0.01:
				velocity = knockback
			_slow_timer = maxf(_slow_timer, duration)
			if _is_local_authority():
				play_local_sfx("ability_blink", -2.5)
		"cloak":
			_cloak_timer = maxf(_cloak_timer, duration)
			_update_cloak_visibility(true)
		"freeze_immune":
			_freeze_immune_timer = maxf(_freeze_immune_timer, duration)


func _update_cloak_visibility(cloaked: bool) -> void:
	if _is_local_authority():
		return
	var show_body := is_alive and not cloaked
	character_rig_root.visible = show_body
	var show_xray := (role == GameState.Role.SHOOTER) and is_alive and not cloaked
	xray_body_mesh.visible = show_xray
	xray_head_mesh.visible = show_xray
	name_label.visible = show_body and (role == GameState.Role.SHOOTER)


func _start_reload() -> void:
	is_reloading = true
	_is_shotgun_reloading = (GameState.selected_weapon == GameState.WeaponType.SHOTGUN)
	_sg_reload_sfx_stage = 0
	_sg_pump_sfx_timer = 0.0
	var is_empty := (ammo <= 0)
	var base_t := get_pistol_reload_time()
	_reload_timer = base_t if (not is_empty or GameState.game_mode == GameState.GameMode.ONE_BULLET) else (base_t + 0.35)
	pistol_viewmodel.trigger_reload(is_empty, _reload_timer)
	if not _is_shotgun_reloading:
		play_local_sfx("reload_start", -1.5 if SfxSynth.has_custom_reload() else -5.0)


func get_current_spread_radians() -> float:
	var base := 0.0015 if is_crouched else 0.004
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var move_penalty := clampf(hspeed / MAX_RUN_SPEED_SHOOTER, 0.0, 1.5) * 0.036
	var air_penalty := 0.065 if not is_on_floor() else 0.0
	return base + move_penalty + air_penalty + _recoil_bloom


func _cast_tactical_ping() -> void:
	var space := get_world_3d().direct_space_state
	if space == null or match_controller == null:
		return
	var start_p := camera.global_position
	var dir := -camera.global_transform.basis.z
	var end_p := start_p + dir * 95.0
	var q := PhysicsRayQueryParameters3D.create(start_p, end_p, 1 | 2)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var ping_pos: Vector3 = hit["position"]
	var ping_kind := "spot"
	var col_node := hit["collider"] as Node
	if col_node is PlayerController and (col_node as PlayerController).role == GameState.Role.ENTITY:
		ping_kind = "entity"
	match_controller.request_spawn_ping.rpc_id(1, ping_pos, ping_kind)


func _fire_pistol() -> void:
	var wdef := GameState.get_weapon_def()
	ammo -= 1
	_fire_cooldown = float(wdef.get("fire_cd", PISTOL_FIRE_COOLDOWN))

	var spread := get_current_spread_radians() * float(wdef.get("spread_mult", 1.0))
	var pellets: int = int(wdef.get("pellets", 1))
	var forward := -camera.global_transform.basis.z
	var right := camera.global_transform.basis.x
	var up := camera.global_transform.basis.y
	var shot_dirs := PackedVector3Array()
	shot_dirs.resize(pellets)
	for pi in range(pellets):
		var rand_angle := randf() * TAU
		var rand_radius := randf() * spread
		shot_dirs[pi] = (forward + right * (cos(rand_angle) * rand_radius) + up * (sin(rand_angle) * rand_radius)).normalized()

	var recoil_deg := float(wdef.get("recoil_deg", 1.15))
	_recoil_bloom = minf(_recoil_bloom + 0.018 * clampf(recoil_deg / 1.15, 1.0, 2.4), 0.085)
	_view_pitch = clampf(_view_pitch + deg_to_rad(recoil_deg), deg_to_rad(-88.0), deg_to_rad(88.0))
	head_pivot.rotation = Vector3(_view_pitch, _view_yaw, _cam_roll)

	var vfx_node: Node = match_controller.get_node_or_null("Vfx") if match_controller != null else get_parent()
	pistol_viewmodel.trigger_fire_effect(vfx_node, ammo <= 0)
	var sfx_name := str(wdef.get("sfx", "pistol"))
	play_local_sfx(sfx_name, -2.5)
	if GameState.selected_weapon == GameState.WeaponType.SHOTGUN and ammo > 0:
		_sg_pump_sfx_timer = 0.16
	var r_str := 0.55 if pellets > 1 else (0.48 if recoil_deg > 2.0 else 0.32)
	GameState.rumble_gamepad(r_str, r_str * 0.65, 0.09 if r_str > 0.4 else 0.065)

	if match_controller != null:
		var muzzle := pistol_viewmodel.get_muzzle_world_position()
		match_controller.request_shooter_fire.rpc_id(1, camera.global_position, shot_dirs, muzzle)


func _perform_entity_melee() -> void:
	_fire_cooldown = ENTITY_MELEE_COOLDOWN
	_claws_kick = 1.0
	_claw_slash_side = -_claw_slash_side
	play_local_sfx("melee", -3.0)
	GameState.rumble_gamepad(0.55, 0.45, 0.11)
	if match_controller != null:
		match_controller.request_entity_melee.rpc_id(1, camera.global_position, -camera.global_transform.basis.z)


func play_remote_melee_lunge() -> void:
	if _rig_pivots.is_empty():
		return
	var rig_ctrl := _rig_pivots.get("rig_controller", null) as CharacterRigController
	if rig_ctrl != null and is_instance_valid(rig_ctrl):
		rig_ctrl.trigger_melee_lunge()


func _animate_viewmodel(delta: float) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if role == GameState.Role.SHOOTER:
		var strafe_speed := velocity.dot(global_transform.basis.x)
		pistol_viewmodel.update_animation(delta, hspeed, is_on_floor(), strafe_speed, velocity.y)
	else:
		if not is_frozen:
			_claw_anim_time += delta * (1.0 + clampf(hspeed / 6.0, 0.0, 2.2))
			_claws_kick = maxf(0.0, _claws_kick - delta * 3.6)

		var strafe_speed := velocity.dot(global_transform.basis.x)
		var move_ratio := clampf(hspeed / MAX_RUN_SPEED_ENTITY, 0.0, 1.4)
		var bob_x := sin(_claw_anim_time * 3.8) * (0.008 + move_ratio * 0.022)
		var bob_y := absf(cos(_claw_anim_time * 3.8)) * (0.006 + move_ratio * 0.026)
		var slash_arc := sin(_claws_kick * PI)
		var freeze_tremor := sin(Time.get_ticks_msec() * 0.075) * 0.004 if is_frozen else 0.0

		claws_viewmodel.position = Vector3(
			bob_x - clampf(strafe_speed / 12.0, -0.05, 0.05) + freeze_tremor,
			-0.24 - bob_y + slash_arc * 0.05,
			-0.45 - slash_arc * 0.16
		)
		claws_viewmodel.rotation = Vector3(
			-slash_arc * 0.24,
			slash_arc * 0.28 * _claw_slash_side,
			-clampf(strafe_speed * 0.012, -0.10, 0.10) + slash_arc * 0.22 * _claw_slash_side
		)

		var left_claw := claws_viewmodel.get_node_or_null("LeftClaw") as Node3D
		var right_claw := claws_viewmodel.get_node_or_null("RightClaw") as Node3D
		if left_claw != null and right_claw != null:
			var l_swing := slash_arc if _claw_slash_side < 0.0 else 0.0
			var r_swing := slash_arc if _claw_slash_side > 0.0 else 0.0
			left_claw.position = Vector3(-0.26 + l_swing * 0.22, l_swing * 0.06, -l_swing * 0.20)
			left_claw.rotation = Vector3(-l_swing * 0.48, 0.28 - l_swing * 0.75, -l_swing * 0.55)
			right_claw.position = Vector3(0.26 - r_swing * 0.22, r_swing * 0.06, -r_swing * 0.20)
			right_claw.rotation = Vector3(-r_swing * 0.48, -0.28 + r_swing * 0.75, r_swing * 0.55)


func _animate_remote_character(delta: float) -> void:
	if not is_alive or _rig_pivots.is_empty():
		return
	var rig_ctrl := _rig_pivots.get("rig_controller", null) as CharacterRigController
	if rig_ctrl == null or not is_instance_valid(rig_ctrl):
		return
	var local_vel := global_transform.basis.inverse() * _net_target_vel
	var in_air := absf(_net_target_vel.y) > 0.45
	rig_ctrl.update_state(delta, local_vel, _view_pitch, is_frozen, is_crouched, in_air)


func _emit_hud_state() -> void:
	var display_vel := _frozen_saved_velocity if (role == GameState.Role.ENTITY and is_frozen) else velocity
	var hspeed := Vector2(display_vel.x, display_vel.z).length()
	var is_tag := GameState.is_chase_speed_mode()
	var max_cap := TAG_BHOP_SPEED if is_tag else (MAX_BHOP_SPEED_ENTITY if role == GameState.Role.ENTITY else MAX_BHOP_SPEED_SHOOTER)
	if role == GameState.Role.ENTITY and is_gaze_slowed:
		max_cap = maxf(3.0, max_cap - GameState.ENTITY_GAZE_SLOW_MPS)
	var ab_info := get_current_ability_info()
	_hud_state_dict["role"] = role
	_hud_state_dict["health"] = health
	_hud_state_dict["is_alive"] = is_alive
	_hud_state_dict["is_downed"] = is_downed
	_hud_state_dict["is_frozen"] = is_frozen
	_hud_state_dict["is_gaze_slowed"] = is_gaze_slowed
	_hud_state_dict["flashlight_on"] = flashlight_on
	var speed_u_now := int(round(hspeed * GameState.SPEED_DISPLAY_MULTIPLIER))
	if is_alive and speed_u_now > 260:
		NetworkManager.report_local_max_bhop(speed_u_now)
	_hud_state_dict["ammo"] = ammo
	_hud_state_dict["holding_knife"] = holding_knife
	if holding_knife:
		var k_idx := clampi(GameState.knife_skin_id, 0, GameState.KNIFE_SKINS.size() - 1)
		_hud_state_dict["weapon_name"] = str(GameState.KNIFE_SKINS[k_idx]["name"])
	elif GameState.selected_weapon == GameState.WeaponType.USPS and GameState.weapon_printstream_skin:
		_hud_state_dict["weapon_name"] = "USP-S Printstream"
	else:
		_hud_state_dict["weapon_name"] = str(GameState.get_weapon_def()["name"])
	_hud_state_dict["mag_size"] = get_pistol_mag_size()
	_hud_state_dict["is_reloading"] = is_reloading
	_hud_state_dict["speed_units"] = int(round(hspeed * GameState.SPEED_DISPLAY_MULTIPLIER))
	_hud_state_dict["speed_cap_units"] = int(round(max_cap * GameState.SPEED_DISPLAY_MULTIPLIER))
	_hud_state_dict["speed_ratio"] = clampf(hspeed / max_cap, 0.0, 1.0)
	_hud_state_dict["spread_rad"] = get_current_spread_radians()
	_hud_state_dict["walljump_tag"] = (2 if _walljump_hud_was_strafe else 1) if _walljump_hud_timer > 0.0 else 0
	_hud_state_dict["ability_name"] = str(ab_info["name"])
	_hud_state_dict["ability_cd"] = _ability_cooldown
	_hud_state_dict["ability_max_cd"] = maxf(_ability_max_cooldown, float(ab_info["cd"]))
	_hud_state_dict["is_slowed"] = (_slow_timer > 0.0)
	_hud_state_dict["is_cloaked"] = (_cloak_timer > 0.0)
	_hud_state_dict["is_boosted"] = (_speed_boost_timer > 0.0)
	_hud_state_dict["tag_freeze_rem"] = GameState.tag_freeze_remaining
	_hud_state_dict["tag_freeze_cd"] = GameState.tag_freeze_cooldown
	_hud_state_dict["spectating_name"] = _spectate_name if not is_alive else ""
	_hud_state_dict["spectating_death_cam"] = (not is_alive) and (_death_cam_timer > 0.0)
	_hud_state_dict["spectating_first_person"] = _spectate_first_person
	if not is_alive and match_controller != null:
		var sp_map: Dictionary = match_controller.get("spawned_players")
		var spec_t := sp_map.get(_spectate_target_id, null) as PlayerController if sp_map != null else null
		if spec_t != null and is_instance_valid(spec_t):
			_hud_state_dict["spectating_id"] = spec_t.peer_id
			_hud_state_dict["spectating_role"] = spec_t.role
			_hud_state_dict["spectating_hp"] = spec_t.health
			var t_vel := spec_t._net_target_vel if not spec_t.is_ai_bot else spec_t.velocity
			_hud_state_dict["spectating_speed_u"] = int(round(Vector2(t_vel.x, t_vel.z).length() * GameState.SPEED_DISPLAY_MULTIPLIER))
			_hud_state_dict["spectating_is_bot"] = spec_t.is_ai_bot
			_hud_state_dict["spectating_frozen"] = spec_t.is_frozen
			_hud_state_dict["spectating_downed"] = spec_t.is_downed
			var sk_d := CharacterCatalog.get_entity_skin(spec_t.entity_skin_id) if spec_t.role == GameState.Role.ENTITY else CharacterCatalog.get_shooter_skin(spec_t.shooter_skin_id)
			_hud_state_dict["spectating_skin_name"] = str(sk_d.get("name", ""))
		var roster: Array[Dictionary] = []
		for aid in _get_alive_spectate_ids():
			var ap := sp_map.get(aid, null) as PlayerController if sp_map != null else null
			if ap != null and is_instance_valid(ap):
				roster.append({
					"id": aid,
					"name": ap.display_name,
					"role": ap.role,
					"hp": ap.health,
					"is_bot": ap.is_ai_bot,
					"selected": (aid == _spectate_target_id),
				})
		_hud_state_dict["spectate_roster"] = roster
	else:
		_hud_state_dict["spectating_id"] = 0
		_hud_state_dict["spectate_roster"] = []
	local_hud_updated.emit(_hud_state_dict)


# ==============================================================================
# NETWORK STATE SYNC (EXPLICIT HOST-RELAYED SO 3+ CLIENTS ALWAYS SYNC ON STEAM & LAN)
# ==============================================================================
func get_authoritative_position() -> Vector3:
	if _is_local_authority() or peer_id >= 9000 or (is_ai_bot and NetworkManager.is_host()):
		return global_position
	return _net_target_pos


func apply_server_teleport_snap(new_feet_pos: Vector3, epoch: int = 0) -> void:
	if epoch < _net_teleport_epoch:
		return
	if epoch > _net_teleport_epoch:
		_net_teleport_epoch = epoch
	if not _is_local_authority():
		global_position = new_feet_pos
		_net_target_pos = new_feet_pos
		reset_physics_interpolation()
	if NetworkManager.is_host() and multiplayer.multiplayer_peer != null:
		for other_pid in multiplayer.get_peers():
			if other_pid != peer_id:
				_rpc_host_relay_snap_transform.rpc_id(other_pid, new_feet_pos, velocity, _view_yaw, _view_pitch, is_crouched, _net_teleport_epoch)


func _send_teleport_snap_now() -> void:
	_net_teleport_epoch += 1
	if _is_local_authority():
		head_pivot.global_position = global_position + Vector3(0.0, _smooth_eye_y, 0.0)
	_net_target_pos = global_position
	_burst_sync_ticks = 4
	if multiplayer.multiplayer_peer == null or NetworkManager.players.size() <= 1:
		return
	if NetworkManager.is_host():
		_rpc_host_relay_snap_transform.rpc(global_position, velocity, _view_yaw, _view_pitch, is_crouched, _net_teleport_epoch)
	else:
		_rpc_client_snap_transform.rpc_id(1, global_position, velocity, _view_yaw, _view_pitch, is_crouched, _net_teleport_epoch)


func _send_network_state(delta: float) -> void:
	if multiplayer.multiplayer_peer == null or NetworkManager.players.size() <= 1:
		return
	if _burst_sync_ticks > 0:
		_burst_sync_ticks -= 1
		_net_sync_accum = 0.0
	else:
		_net_sync_accum += delta
		if _net_sync_accum < (1.0 / 45.0):
			return
		_net_sync_accum = 0.0
	if NetworkManager.is_host():
		_rpc_host_relay_transform.rpc(global_position, velocity, _view_yaw, _view_pitch, is_crouched, _net_teleport_epoch)
	else:
		_rpc_client_send_transform.rpc_id(1, global_position, velocity, _view_yaw, _view_pitch, is_crouched, _net_teleport_epoch)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_client_send_transform(pos: Vector3, vel: Vector3, yaw: float, pitch: float, crouched: bool, epoch: int = 0) -> void:
	if not NetworkManager.is_host():
		return
	if multiplayer.get_remote_sender_id() != peer_id:
		return
	if epoch < _net_teleport_epoch:
		return
	_apply_net_transform(pos, vel, yaw, pitch, crouched, false, epoch)
	for other_pid in multiplayer.get_peers():
		if other_pid != peer_id:
			_rpc_host_relay_transform.rpc_id(other_pid, pos, vel, yaw, pitch, crouched, _net_teleport_epoch)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_host_relay_transform(pos: Vector3, vel: Vector3, yaw: float, pitch: float, crouched: bool, epoch: int = 0) -> void:
	if multiplayer.get_remote_sender_id() != 1 or _is_local_authority():
		return
	if epoch < _net_teleport_epoch:
		return
	_apply_net_transform(pos, vel, yaw, pitch, crouched, false, epoch)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_snap_transform(pos: Vector3, vel: Vector3, yaw: float, pitch: float, crouched: bool, epoch: int = 0) -> void:
	if not NetworkManager.is_host():
		return
	if multiplayer.get_remote_sender_id() != peer_id:
		return
	if epoch < _net_teleport_epoch:
		return
	_apply_net_transform(pos, vel, yaw, pitch, crouched, true, epoch)
	for other_pid in multiplayer.get_peers():
		if other_pid != peer_id:
			_rpc_host_relay_snap_transform.rpc_id(other_pid, pos, vel, yaw, pitch, crouched, _net_teleport_epoch)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_host_relay_snap_transform(pos: Vector3, vel: Vector3, yaw: float, pitch: float, crouched: bool, epoch: int = 0) -> void:
	if multiplayer.get_remote_sender_id() != 1 or _is_local_authority():
		return
	if epoch < _net_teleport_epoch:
		return
	_apply_net_transform(pos, vel, yaw, pitch, crouched, true, epoch)


func _apply_net_transform(pos: Vector3, vel: Vector3, yaw: float, pitch: float, crouched: bool, force_snap: bool = false, epoch: int = 0) -> void:
	if epoch < _net_teleport_epoch:
		return
	var epoch_bumped := (epoch > _net_teleport_epoch)
	if epoch_bumped:
		_net_teleport_epoch = epoch
	var should_snap := force_snap or epoch_bumped or (global_position.distance_squared_to(pos) > 10.24)
	_net_target_pos = pos
	_net_target_vel = vel
	_net_target_yaw = yaw
	_net_target_pitch = pitch
	if should_snap:
		global_position = pos
		velocity = vel
		_view_yaw = yaw
		_view_pitch = pitch
		rotation.y = yaw
		head_pivot.rotation.x = pitch
		reset_physics_interpolation()
	if crouched != is_crouched:
		is_crouched = crouched
		_apply_crouch_geometry(crouched)


func _interpolate_remote(delta: float) -> void:
	var t := clampf(delta * 26.0, 0.0, 1.0)
	global_position = global_position.lerp(_net_target_pos, t)
	velocity = _net_target_vel
	_view_yaw = lerp_angle(_view_yaw, _net_target_yaw, t)
	_view_pitch = lerpf(_view_pitch, _net_target_pitch, t)
	rotation.y = _view_yaw
	head_pivot.rotation.x = _view_pitch


# ==============================================================================
# SERVER LINE-OF-SIGHT HELPERS
# ==============================================================================
func get_eye_position() -> Vector3:
	return head_pivot.global_position


func get_look_basis() -> Basis:
	return head_pivot.global_transform.basis


func get_los_sample_points() -> Array[Vector3]:
	var base := global_position
	var h := CROUCH_HEIGHT if is_crouched else STAND_HEIGHT
	var right := global_transform.basis.x * 0.18
	return [
		base + Vector3(0.0, h * 0.88, 0.0),
		base + Vector3(0.0, h * 0.56, 0.0),
		base + Vector3(0.0, h * 0.56, 0.0) + right,
		base + Vector3(0.0, h * 0.56, 0.0) - right,
		base + Vector3(0.0, h * 0.28, 0.0),
	]


func play_local_sfx(sound_name: String, volume_db: float = -4.0) -> void:
	local_sfx_player.stream = SfxSynth.get_sound(sound_name)
	local_sfx_player.volume_db = volume_db
	local_sfx_player.pitch_scale = randf_range(0.96, 1.04) if sound_name == "pistol" else 1.0
	local_sfx_player.play()


func play_hit_sfx(sound_name: String, volume_db: float = -1.5) -> void:
	if _hit_sfx_player == null:
		return
	_hit_sfx_player.stream = SfxSynth.get_sound(sound_name)
	_hit_sfx_player.volume_db = volume_db
	_hit_sfx_player.pitch_scale = randf_range(0.97, 1.04)
	_hit_sfx_player.play()


func play_kill_sfx(volume_db: float = -0.5) -> void:
	if _kill_sfx_player == null:
		return
	_kill_sfx_player.stream = SfxSynth.get_sound("kill")
	_kill_sfx_player.volume_db = volume_db
	_kill_sfx_player.pitch_scale = 1.0
	_kill_sfx_player.play()


func play_world_sfx(sound_name: String, volume_db: float = -4.0) -> void:
	sfx_player.stream = SfxSynth.get_sound(sound_name)
	sfx_player.volume_db = volume_db
	sfx_player.pitch_scale = randf_range(0.95, 1.05) if sound_name.begins_with("pistol") else 1.0
	sfx_player.play()
