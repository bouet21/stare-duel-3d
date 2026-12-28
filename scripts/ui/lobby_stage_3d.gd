class_name LobbyStage3D
extends SubViewportContainer

## Live Fortnite-style 3D Lobby Stage displaying up to 3 squad characters standing
## on illuminated holographic pedestals with interactive 360-degree drag rotation,
## smooth camera transitions (Squad View vs. Locker Close-Up), ambient light beams,
## and automatic zero-cost pause during active gameplay.

const MAX_SLOTS: int = 6
const SLOT_POSITIONS: Array[Vector3] = [
	Vector3(0.0, 0.08, 0.35),    # 0: Center Hero (Local player)
	Vector3(-1.68, 0.0, -0.78),  # 1: Left Inner
	Vector3(1.68, 0.0, -0.78),   # 2: Right Inner
	Vector3(-3.18, -0.04, -1.78),# 3: Left Outer
	Vector3(3.18, -0.04, -1.78), # 4: Right Outer
	Vector3(0.0, -0.04, -2.18),  # 5: Back Center
]
const SLOT_BASE_YAWS: Array[float] = [
	PI,
	PI + 0.24,
	PI - 0.24,
	PI + 0.36,
	PI - 0.36,
	PI,
]

var _viewport: SubViewport
var _world_root: Node3D
var _camera: Camera3D
var _world_env: WorldEnvironment
var _key_light: DirectionalLight3D
var _hero_spot: SpotLight3D
var _rim_light: OmniLight3D
var _warm_fill: OmniLight3D
var _motes_mmi: MultiMeshInstance3D
var _lobby_visible_requested: bool = true
var _mote_bases: Array[Vector3] = []
var _mote_phases: PackedFloat32Array = PackedFloat32Array()

# Per-slot cached scene state (up to 6 squad pedestals)
var _slot_anchors: Array[Node3D] = []
var _slot_rig_holders: Array[Node3D] = []
var _slot_rig_ctrls: Array[Variant] = [null, null, null, null, null, null]
var _slot_rig_dicts: Array[Dictionary] = [{}, {}, {}, {}, {}, {}]
var _slot_ring_mats: Array[StandardMaterial3D] = []
var _slot_name_labels: Array[Label3D] = []
var _slot_sub_labels: Array[Label3D] = []
var _slot_keys: Array[String] = ["", "", "", "", "", ""]

# Camera framing & interactive hero drag rotation
var _camera_mode: int = 0 # 0 = Squad JUGAR, 1 = Locker TAQUILLA
var _cam_pos_cur: Vector3 = Vector3(0.0, 1.56, 4.35)
var _cam_look_cur: Vector3 = Vector3(0.0, 1.02, -0.25)
var _hero_user_yaw: float = 0.0
var _hero_yaw_vel: float = 0.0
var _dragging: bool = false
var _time: float = 0.0
var _accent_target: Color = Color(0.24, 0.88, 1.0)
var _accent_cur: Color = Color(0.24, 0.88, 1.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_stage()
	GameState.video_settings_changed.connect(_apply_stage_graphics)
	_apply_stage_graphics()


func _exit_tree() -> void:
	if GameState.video_settings_changed.is_connected(_apply_stage_graphics):
		GameState.video_settings_changed.disconnect(_apply_stage_graphics)


func _build_stage() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "LobbyStageViewport"
	_viewport.own_world_3d = true
	_viewport.handle_input_locally = false
	_viewport.positional_shadow_atlas_size = 0
	_viewport.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED
	_viewport.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED
	_viewport.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED
	_viewport.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)

	_world_root = Node3D.new()
	_world_root.name = "StageRoot"
	_viewport.add_child(_world_root)

	# 1. Atmospheric Fortnite-style nocturnal twilight environment
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.015, 0.022, 0.052)
	sky_mat.sky_horizon_color = Color(0.075, 0.105, 0.195)
	sky_mat.ground_bottom_color = Color(0.012, 0.015, 0.028)
	sky_mat.ground_horizon_color = Color(0.045, 0.058, 0.115)
	sky_mat.sky_curve = 0.22
	sky_mat.sun_angle_max = 0.0
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.26, 0.34, 0.52)
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.18
	env.fog_enabled = true
	env.fog_light_color = Color(0.045, 0.062, 0.125)
	env.fog_density = 0.032
	_world_env.environment = env
	_world_root.add_child(_world_env)

	# 2. Studio 3-point lighting (Cool moonlight key + Hero spotlight + Colored rim light)
	_key_light = DirectionalLight3D.new()
	_key_light.rotation_degrees = Vector3(-34.0, 26.0, 0.0)
	_key_light.light_color = Color(0.84, 0.90, 1.0)
	_key_light.light_energy = 1.25
	_key_light.shadow_enabled = true
	_key_light.directional_shadow_max_distance = 18.0
	_world_root.add_child(_key_light)

	_hero_spot = SpotLight3D.new()
	_hero_spot.position = Vector3(0.0, 4.4, 1.85)
	_hero_spot.look_at_from_position(Vector3(0.0, 4.4, 1.85), Vector3(0.0, 0.95, 0.25))
	_hero_spot.light_color = Color(0.85, 0.95, 1.0)
	_hero_spot.light_energy = 3.8
	_hero_spot.spot_range = 10.5
	_hero_spot.spot_angle = 44.0
	_hero_spot.spot_attenuation = 1.15
	_world_root.add_child(_hero_spot)

	_rim_light = OmniLight3D.new()
	_rim_light.position = Vector3(0.0, 2.25, -2.4)
	_rim_light.light_color = Color(0.24, 0.85, 1.0)
	_rim_light.light_energy = 2.6
	_rim_light.omni_range = 11.0
	_world_root.add_child(_rim_light)

	_warm_fill = OmniLight3D.new()
	_warm_fill.position = Vector3(-3.2, 2.0, 2.2)
	_warm_fill.light_color = Color(1.0, 0.36, 0.52)
	_warm_fill.light_energy = 1.15
	_warm_fill.omni_range = 10.0
	_world_root.add_child(_warm_fill)

	# 3. Main circular glossy-obsidian stage floor + outer ring
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.038, 0.046, 0.072)
	floor_mat.roughness = 0.32
	floor_mat.metallic = 0.62

	var main_floor := MeshInstance3D.new()
	var fcyl := CylinderMesh.new()
	fcyl.top_radius = 12.0
	fcyl.bottom_radius = 12.6
	fcyl.height = 0.30
	fcyl.radial_segments = 48
	main_floor.mesh = fcyl
	main_floor.position = Vector3(0.0, -0.15, -0.5)
	main_floor.material_override = floor_mat
	_world_root.add_child(main_floor)

	# Outer glowing arena ring
	var outer_ring := MeshInstance3D.new()
	var or_mesh := TorusMesh.new()
	or_mesh.inner_radius = 4.65
	or_mesh.outer_radius = 4.74
	or_mesh.rings = 48
	or_mesh.ring_segments = 12
	outer_ring.mesh = or_mesh
	outer_ring.position = Vector3(0.0, 0.02, -0.35)
	var or_mat := StandardMaterial3D.new()
	or_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	or_mat.albedo_color = Color(0.18, 0.56, 0.88, 0.55)
	or_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_ring.material_override = or_mat
	_world_root.add_child(outer_ring)

	# 4. Dramatic Background Monolith Pillars & Vertical Neon Strips (Fortnite / Valorant vibe)
	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.albedo_color = Color(0.045, 0.055, 0.085)
	pillar_mat.roughness = 0.55
	pillar_mat.metallic = 0.45

	var strip_cyan := StandardMaterial3D.new()
	strip_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip_cyan.albedo_color = Color(0.24, 0.88, 1.0)
	strip_cyan.emission_enabled = true
	strip_cyan.emission = Color(0.24, 0.88, 1.0)
	strip_cyan.emission_energy_multiplier = 2.0

	var strip_red := StandardMaterial3D.new()
	strip_red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	strip_red.albedo_color = Color(1.0, 0.22, 0.36)
	strip_red.emission_enabled = true
	strip_red.emission = Color(1.0, 0.22, 0.36)
	strip_red.emission_energy_multiplier = 2.0

	var arch_x := [-5.6, -3.5, -1.6, 1.6, 3.5, 5.6]
	for idx in range(arch_x.size()):
		var px: float = arch_x[idx]
		var pz: float = -5.6 - absf(px) * 0.32
		var ph: float = 7.4 - absf(px) * 0.28
		var pil := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.68, ph, 0.72)
		pil.mesh = bm
		pil.position = Vector3(px, ph * 0.5 - 0.1, pz)
		pil.rotation.y = -px * 0.06
		pil.material_override = pillar_mat
		_world_root.add_child(pil)

		var strip := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.07, ph * 0.78, 0.06)
		strip.mesh = sm
		strip.position = Vector3(0.0, 0.15, 0.38)
		strip.material_override = strip_cyan if (idx % 2 == 0) else strip_red
		pil.add_child(strip)

	# 5. Three Illuminated Character Pedestals (Center Hero + Left + Right)
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color(0.062, 0.076, 0.115)
	ped_mat.roughness = 0.28
	ped_mat.metallic = 0.72

	for i in range(MAX_SLOTS):
		var anchor := Node3D.new()
		anchor.name = "Pedestal_%d" % i
		anchor.position = SLOT_POSITIONS[i]
		anchor.visible = (i < 3)
		_world_root.add_child(anchor)
		_slot_anchors.append(anchor)

		var rad := 0.82 if i == 0 else 0.70
		var ped_base := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = rad
		pc.bottom_radius = rad + 0.12
		pc.height = 0.14
		pc.radial_segments = 32
		ped_base.mesh = pc
		ped_base.position = Vector3(0.0, -0.07, 0.0)
		ped_base.material_override = ped_mat
		anchor.add_child(ped_base)

		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = rad - 0.04
		rm.outer_radius = rad + 0.03
		rm.rings = 32
		rm.ring_segments = 10
		ring.mesh = rm
		ring.position = Vector3(0.0, 0.01, 0.0)
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.albedo_color = Color(0.24, 0.88, 1.0)
		rmat.emission_enabled = true
		rmat.emission = Color(0.24, 0.88, 1.0)
		rmat.emission_energy_multiplier = 2.0
		ring.material_override = rmat
		anchor.add_child(ring)
		_slot_ring_mats.append(rmat)

		var holder := Node3D.new()
		holder.name = "RigHolder_%d" % i
		holder.rotation.y = SLOT_BASE_YAWS[i]
		anchor.add_child(holder)
		_slot_rig_holders.append(holder)

		# Floating Fortnite-style 3D nameplate above character's head
		var name_lbl := Label3D.new()
		name_lbl.position = Vector3(0.0, 2.08 if i == 0 else 2.02, 0.0)
		name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_lbl.font_size = 44 if i == 0 else 38
		name_lbl.outline_size = 10
		name_lbl.pixel_size = 0.0038
		name_lbl.modulate = Color(0.95, 0.97, 1.0)
		name_lbl.no_depth_test = true
		anchor.add_child(name_lbl)
		_slot_name_labels.append(name_lbl)

		var sub_lbl := Label3D.new()
		sub_lbl.position = Vector3(0.0, 1.90 if i == 0 else 1.85, 0.0)
		sub_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sub_lbl.font_size = 28
		sub_lbl.outline_size = 8
		sub_lbl.pixel_size = 0.0034
		sub_lbl.modulate = Color(0.32, 0.88, 1.0)
		sub_lbl.no_depth_test = true
		anchor.add_child(sub_lbl)
		_slot_sub_labels.append(sub_lbl)

	# 6. Subtle Floating Energy Motes (1 single lightweight MultiMesh drawcall!)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var mote_mesh := BoxMesh.new()
	mote_mesh.size = Vector3(0.032, 0.032, 0.032)
	mm.mesh = mote_mesh
	mm.instance_count = 36
	var rng := RandomNumberGenerator.new()
	rng.seed = 4040
	for m in range(36):
		var bp := Vector3(rng.randf_range(-5.5, 5.5), rng.randf_range(0.4, 4.2), rng.randf_range(-5.2, 1.8))
		_mote_bases.append(bp)
		_mote_phases.append(rng.randf_range(0.0, TAU))
		mm.set_instance_transform(m, Transform3D(Basis.IDENTITY, bp))
	_motes_mmi = MultiMeshInstance3D.new()
	_motes_mmi.multimesh = mm
	var mote_mat := StandardMaterial3D.new()
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.albedo_color = Color(0.42, 0.85, 1.0, 0.55)
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_motes_mmi.material_override = mote_mat
	_motes_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_root.add_child(_motes_mmi)

	# 7. Lobby Camera
	_camera = Camera3D.new()
	_camera.fov = 44.0
	_camera.near = 0.1
	_camera.far = 60.0
	_camera.current = true
	_world_root.add_child(_camera)
	_camera.look_at_from_position(_cam_pos_cur, _cam_look_cur, Vector3.UP)


func set_stage_active(active: bool) -> void:
	_lobby_visible_requested = active
	var effective_active := active and GameState.lobby_3d_enabled
	visible = effective_active
	set_process(effective_active)
	if _world_root != null:
		_world_root.process_mode = Node.PROCESS_MODE_INHERIT if effective_active else Node.PROCESS_MODE_DISABLED
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if effective_active else SubViewport.UPDATE_DISABLED


func set_camera_mode(mode: int) -> void:
	_camera_mode = clampi(mode, 0, 1)
	for i in range(1, _slot_anchors.size()):
		var vis := false
		if _camera_mode == 0:
			vis = (i < 3) or (_slot_keys[i] != "EMPTY" and not _slot_keys[i].is_empty())
		_slot_anchors[i].visible = vis
		_slot_anchors[i].process_mode = Node.PROCESS_MODE_INHERIT if vis else Node.PROCESS_MODE_DISABLED


func reset_hero_rotation() -> void:
	_hero_user_yaw = 0.0
	_hero_yaw_vel = 0.0


func _apply_stage_graphics() -> void:
	set_stage_active(_lobby_visible_requested)
	var potato := GameState.potato_shading
	var dyn := GameState.dynamic_lights_enabled
	stretch_shrink = 2 if (potato or GameState.render_scale <= 0.60) else 1
	if _viewport != null:
		var msaa_enum := Viewport.MSAA_DISABLED
		if GameState.msaa_mode == 1:
			msaa_enum = Viewport.MSAA_2X
		elif GameState.msaa_mode >= 2:
			msaa_enum = Viewport.MSAA_4X
		_viewport.msaa_3d = msaa_enum
		_viewport.scaling_3d_scale = clampf(GameState.render_scale, 0.50, 1.0)
		_viewport.mesh_lod_threshold = 4.0 if potato else 1.0
	if _key_light != null:
		_key_light.shadow_enabled = GameState.shadows_enabled
		_key_light.light_energy = 1.65 if not dyn else 1.25
	if _hero_spot != null:
		_hero_spot.visible = dyn
	if _rim_light != null:
		_rim_light.visible = dyn
	if _warm_fill != null:
		_warm_fill.visible = dyn
	if _motes_mmi != null:
		_motes_mmi.visible = dyn and not potato
	if _world_env != null and _world_env.environment != null:
		_world_env.environment.glow_enabled = GameState.glow_enabled and not potato
		_world_env.environment.fog_enabled = (not potato) and (GameState.graphics_preset >= 2)
		_world_env.environment.background_mode = Environment.BG_COLOR if potato else Environment.BG_SKY
		_world_env.environment.background_color = Color(0.022, 0.030, 0.055)
		_world_env.environment.ambient_light_energy = 0.92 if not dyn else 0.62
		_world_env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR if potato else Environment.TONE_MAPPER_ACES


## Updates all 3 pedestals cleanly; only rebuilds a 3D rig when its skin/role changes!
## Each entry in `slots` is: { "occupied": bool, "name": String, "sub": String, "role": int,
##   "shooter_skin": int, "entity_skin": int, "glove_skin": int, "accent": Color }
func update_squad_slots(slots: Array[Dictionary]) -> void:
	for i in range(MAX_SLOTS):
		var data: Dictionary = slots[i] if i < slots.size() else {"occupied": false}
		var occupied: bool = bool(data.get("occupied", false))
		var rmat := _slot_ring_mats[i]
		var n_lbl := _slot_name_labels[i]
		var s_lbl := _slot_sub_labels[i]
		var holder := _slot_rig_holders[i]

		if i >= 3:
			var vis_hi := occupied and (_camera_mode == 0)
			_slot_anchors[i].visible = vis_hi
			_slot_anchors[i].process_mode = Node.PROCESS_MODE_INHERIT if vis_hi else Node.PROCESS_MODE_DISABLED
		elif i >= 1:
			var vis_mid := (_camera_mode == 0)
			_slot_anchors[i].visible = vis_mid
			_slot_anchors[i].process_mode = Node.PROCESS_MODE_INHERIT if vis_mid else Node.PROCESS_MODE_DISABLED

		if not occupied:
			if _slot_keys[i] != "EMPTY":
				_slot_keys[i] = "EMPTY"
				_slot_rig_ctrls[i] = null
				_slot_rig_dicts[i] = {}
				for ch in holder.get_children():
					holder.remove_child(ch)
					ch.queue_free()
			rmat.albedo_color = Color(0.18, 0.24, 0.34)
			rmat.emission = Color(0.14, 0.20, 0.32)
			rmat.emission_energy_multiplier = 0.55
			n_lbl.text = ""
			s_lbl.text = "+ ESPERANDO JUGADOR" if i < 3 else ""
			s_lbl.position.y = 0.28
			s_lbl.modulate = Color(0.42, 0.52, 0.66, 0.72)
			continue

		var role: int = int(data.get("role", GameState.Role.SHOOTER))
		var s_skin: int = int(data.get("shooter_skin", 0))
		var e_skin: int = int(data.get("entity_skin", 0))
		var g_skin: int = int(data.get("glove_skin", 0))
		var accent: Color = data.get("accent", Color(0.24, 0.88, 1.0))

		if i == 0:
			_accent_target = accent

		rmat.albedo_color = accent
		rmat.emission = accent
		rmat.emission_energy_multiplier = 2.2 if i == 0 else 1.5
		n_lbl.text = str(data.get("name", "Jugador"))
		n_lbl.modulate = Color(0.96, 0.98, 1.0)
		s_lbl.text = str(data.get("sub", ""))
		s_lbl.position.y = 1.90 if i == 0 else 1.85
		s_lbl.modulate = accent.lightened(0.18)

		var cache_key := "%d_%d_%d_%d" % [role, s_skin, e_skin, g_skin]
		if _slot_keys[i] != cache_key:
			_slot_keys[i] = cache_key
			var rig_data := CharacterCatalog.build_character_rig(holder, role, s_skin, e_skin, g_skin)
			_slot_rig_ctrls[i] = rig_data.get("rig_controller", null)
			_slot_rig_dicts[i] = rig_data

		if role == GameState.Role.SHOOTER and not _slot_rig_dicts[i].is_empty():
			var show_knife := bool(data.get("preview_knife", false))
			var k_skin := int(data.get("knife_skin", GameState.knife_skin_id))
			CharacterCatalog.update_third_person_weapon(
				_slot_rig_dicts[i],
				GameState.selected_weapon,
				show_knife,
				k_skin,
				GameState.weapon_printstream_skin,
				(not show_knife) and GameState.is_no_shoot_mode()
			)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_hero_user_yaw += mm.relative.x * 0.011
		_hero_yaw_vel = mm.relative.x * 0.008


func _process(delta: float) -> void:
	_time += delta

	# Smoothly glide camera between Squad Lobby view and Locker Close-Up view
	var target_pos := Vector3(0.0, 1.54, 4.35) if _camera_mode == 0 else Vector3(-0.82, 1.54, 3.55)
	var target_look := Vector3(0.0, 1.02, -0.25) if _camera_mode == 0 else Vector3(-0.52, 1.12, 0.25)
	# Subtle breathing camera parallax so the lobby feels alive!
	target_pos.x += sin(_time * 0.45) * 0.05
	target_pos.y += cos(_time * 0.65) * 0.025
	var k := minf(delta * 6.0, 1.0)
	_cam_pos_cur = _cam_pos_cur.lerp(target_pos, k)
	_cam_look_cur = _cam_look_cur.lerp(target_look, k)
	_camera.look_at_from_position(_cam_pos_cur, _cam_look_cur, Vector3.UP)

	# Smoothly crossfade stage rim light color (Cyan for Agent / Crimson for Entity!)
	_accent_cur = _accent_cur.lerp(_accent_target, minf(delta * 5.0, 1.0))
	if _rim_light != null:
		_rim_light.light_color = _accent_cur

	# Interactive 360-degree drag rotation inertia on Center Hero
	if not _dragging:
		_hero_user_yaw += _hero_yaw_vel * delta * 18.0
		_hero_yaw_vel = lerpf(_hero_yaw_vel, 0.0, minf(delta * 6.0, 1.0))
	if _slot_rig_holders.size() > 0:
		_slot_rig_holders[0].rotation.y = SLOT_BASE_YAWS[0] + _hero_user_yaw

	# Drive live idle animations ONLY on visible 3D characters
	for i in range(MAX_SLOTS):
		if i < _slot_anchors.size() and not _slot_anchors[i].visible:
			continue
		var ctrl = _slot_rig_ctrls[i]
		if ctrl != null and is_instance_valid(ctrl) and ctrl.has_method("update_state"):
			ctrl.call("update_state", delta, Vector3.ZERO, 0.0, false, false, false)

	# Gently drift ambient background energy motes (skipped when disabled in Low/Ultra-Low!)
	if _motes_mmi != null and _motes_mmi.visible and _motes_mmi.multimesh != null:
		var mm := _motes_mmi.multimesh
		for m in range(_mote_bases.size()):
			var b := _mote_bases[m]
			var ph := _mote_phases[m]
			var y_off := fmod(b.y + _time * 0.14 + ph, 4.0)
			var pos := Vector3(b.x + sin(_time * 0.6 + ph) * 0.18, 0.25 + y_off, b.z)
			mm.set_instance_transform(m, Transform3D(Basis.IDENTITY, pos))
