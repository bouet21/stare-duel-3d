class_name CharacterCatalog
extends RefCounted

## Real Skeleton3D rigged character catalog:
## - Shooters: User's Mixamo Tactical Agent (Ch15_nonPBR.fbx, 65 bones) with full directional
##   CS2 Pistol Animation Set (Idle, Walk, Run, Backward, Strafe L/R, Kneel Crouch, Jump),
##   automatic root-motion stripping (In-Place), 4 tactical colorways & BoneAttachment3D USP-S.
## - Entity: 67-bone sleek humanoid (xbot.glb) with obsidian/statue/void shaders & mid-stride freeze.
## - Gloves: 5 CS2-inspired first-person glove colorways.

const AGENT_SCENE: PackedScene = preload("res://assets/models/agents/Ch15_nonPBR.fbx")
const DARRYL_SCENE: PackedScene = preload("res://assets/models/agents/csgo-sir-bloody-miami-darryl/source/CSGO Sir Bloody Miami Darryl.glb")
const VICE_GLOVES_SCENE: PackedScene = preload("res://assets/models/csgo-vice-gloves/source/CS_GO VICE GLOVES.glb")
const USPS_SCENE: PackedScene = preload("res://assets/models/pistol-usp-s-weapon-model-cs2/source/USPS.glb")
const GHOST_GIRL_SCENE: PackedScene = preload("res://assets/models/ghost-girl-animated/source/shabannn.fbx")
const GHOST_HEAD_SHADER: Shader = preload("res://assets/shaders/ghost_head.gdshader")
const GHOST_HEAD_OPAQUE_SHADER: Shader = preload("res://assets/shaders/ghost_head_opaque.gdshader")
const GHOST_TEX_DIR: String = "res://assets/models/ghost-girl-animated/textures/"
const CUSTOM_ENTITY_SCENE: PackedScene = preload("res://assets/models/entenuevo/source/enteneuvopormi.fbx")
const CUSTOM_ENTITY_TEX: Texture2D = preload("res://assets/models/entenuevo/textures/psx2.png")

const PISTOL_ANIM_FILES: Dictionary = {
	"pistol_idle": "res://assets/models/agents/pistol idle.fbx",
	"pistol_walk": "res://assets/models/agents/pistol walk.fbx",
	"pistol_walk_back": "res://assets/models/agents/pistol walk backward.fbx",
	"pistol_run": "res://assets/models/agents/pistol run.fbx",
	"pistol_run_back": "res://assets/models/agents/pistol run backward.fbx",
	"pistol_strafe_left": "res://assets/models/agents/pistol strafe.fbx",
	"pistol_strafe_right": "res://assets/models/agents/pistol strafe (2).fbx",
	"pistol_crouch": "res://assets/models/agents/pistol kneeling idle.fbx",
	"pistol_jump": "res://assets/models/agents/pistol jump.fbx",
}

const SHOOTER_SKINS: Array[Dictionary] = [
	{
		"id": 0,
		"name": "Sir Bloody Miami Darryl",
		"type": "darryl_rigged",
		"armor_tint": Color(1.0, 1.0, 1.0),
		"sleeve_color": Color(0.14, 0.24, 0.28),
		"label_color": Color(1.0, 0.45, 0.78),
		"ability_id": "dash",
		"ability_name": "Dash Miami",
		"ability_cd": 7.0,
		"ability_desc": "Impulso horizontal rápido que encadena con bhop y walljump.",
	},
	{
		"id": 1,
		"name": "Darryl Táctico",
		"type": "ch15_masked",
		"armor_tint": Color(0.95, 0.92, 0.96),
		"sleeve_color": Color(0.18, 0.20, 0.26),
		"label_color": Color(0.95, 0.78, 0.35),
		"ability_id": "shockwave",
		"ability_name": "Pulso Repulsor",
		"ability_cd": 9.0,
		"ability_desc": "Onda de choque que empuja y ralentiza al Ente 1.6s.",
	},
	{
		"id": 2,
		"name": "Agente SWAT Azul",
		"type": "ch15",
		"armor_tint": Color(0.55, 0.72, 1.0),
		"sleeve_color": Color(0.14, 0.22, 0.36),
		"label_color": Color(0.45, 0.80, 1.0),
		"ability_id": "super_jump",
		"ability_name": "Salto Propulsado",
		"ability_cd": 6.5,
		"ability_desc": "Supersalto vertical para subir al instante a escaleras y muros altos.",
	},
	{
		"id": 3,
		"name": "Agente Sombra",
		"type": "ch15",
		"armor_tint": Color(0.36, 0.38, 0.42),
		"sleeve_color": Color(0.09, 0.10, 0.12),
		"label_color": Color(0.95, 0.48, 0.48),
		"ability_id": "cloak",
		"ability_name": "Velo de Sombra",
		"ability_cd": 10.0,
		"ability_desc": "Oculta tu silueta del Wallhack y te vuelve invisible 3s con extra de velocidad.",
	},
	{
		"id": 4,
		"name": "Darryl Dorado VIP",
		"type": "darryl_rigged",
		"armor_tint": Color(1.25, 1.02, 0.50),
		"sleeve_color": Color(0.45, 0.34, 0.12),
		"label_color": Color(1.0, 0.84, 0.28),
		"ability_id": "grapple_pull",
		"ability_name": "Gancho de Impulso",
		"ability_cd": 8.0,
		"ability_desc": "Lanza un gancho a una pared o puente y te catapulta hacia ella.",
	},
	{
		"id": 5,
		"name": "Agente Ciber Neón",
		"type": "ch15",
		"armor_tint": Color(0.28, 0.92, 0.96),
		"sleeve_color": Color(0.06, 0.30, 0.38),
		"label_color": Color(0.32, 0.98, 1.0),
		"ability_id": "time_rewind",
		"ability_name": "Retroceso Temporal",
		"ability_cd": 11.0,
		"ability_desc": "Retrocede en el tiempo a tu posición de hace 2.4 segundos.",
	},
	{
		"id": 6,
		"name": "Agente Tóxico",
		"type": "ch15_masked",
		"armor_tint": Color(0.45, 0.95, 0.36),
		"sleeve_color": Color(0.14, 0.32, 0.12),
		"label_color": Color(0.55, 1.0, 0.38),
		"ability_id": "acid_zone",
		"ability_name": "Zona Tóxica",
		"ability_cd": 9.5,
		"ability_desc": "Deja un charco ácido que ralentiza al Ente si lo pisa.",
	},
	{
		"id": 7,
		"name": "Agente Fénix",
		"type": "ch15",
		"armor_tint": Color(1.0, 0.42, 0.22),
		"sleeve_color": Color(0.34, 0.12, 0.08),
		"label_color": Color(1.0, 0.54, 0.22),
		"ability_id": "low_grav_surge",
		"ability_name": "Gravedad Cero",
		"ability_cd": 8.5,
		"ability_desc": "Baja gravedad, salto aéreo extra y más velocidad durante 3.5s.",
	},
]

const GLOVE_SKINS: Array[Dictionary] = [
	{
		"id": 0,
		"name": "Sport Gloves | Vice",
		"use_cs_gloves": true,
		"tex_right": "res://assets/models/csgo-vice-gloves/source/CS_GO VICE GLOVES_sport_right.png",
		"tex_left": "res://assets/models/csgo-vice-gloves/source/CS_GO VICE GLOVES_sport_left.png",
	},
	{
		"id": 1,
		"name": "Sport Gloves | Pandora's Box",
		"use_cs_gloves": true,
		"tex_right": "res://assets/models/csgo-pandoras-box-gloves/source/CS_GO PANDORA'S BOX GLOVES_sport_right.png",
		"tex_left": "res://assets/models/csgo-pandoras-box-gloves/source/CS_GO PANDORA'S BOX GLOVES_sport_left.png",
	},
	{
		"id": 2,
		"name": "Sport Gloves | Amphibious",
		"use_cs_gloves": true,
		"tex_right": "res://assets/models/csgo-amphibious-gloves/source/CS_GO AMPHIBIOUS GLOVES_sport_right.png",
		"tex_left": "res://assets/models/csgo-amphibious-gloves/source/CS_GO AMPHIBIOUS GLOVES_sport_left.png",
	},
	{
		"id": 3,
		"name": "Sport Gloves | Hedge Maze",
		"use_cs_gloves": true,
		"tex_right": "res://assets/models/csgo-hedge-maze-gloves/source/CS_GO HEDGE MAZE GLOVES_sport_right.png",
		"tex_left": "res://assets/models/csgo-hedge-maze-gloves/source/CS_GO HEDGE MAZE GLOVES_sport_left.png",
	},
	{
		"id": 4,
		"name": "Sport Gloves | Omega",
		"use_cs_gloves": true,
		"tex_right": "res://assets/models/csgo-omega-gloves/source/CS_GO OMEGA GLOVES_sport_right.png",
		"tex_left": "res://assets/models/csgo-omega-gloves/source/CS_GO OMEGA GLOVES_sport_left.png",
	},
	{
		"id": 5,
		"name": "Sport Gloves | Superconductor",
		"use_cs_gloves": true,
		"tex_right": "res://assets/models/csgo-super-conductor-gloves/source/CS_GO SUPER CONDUCTOR GLOVES_sport_right.png",
		"tex_left": "res://assets/models/csgo-super-conductor-gloves/source/CS_GO SUPER CONDUCTOR GLOVES_sport_left.png",
	},
	{
		"id": 6,
		"name": "Sport Gloves | Arid",
		"use_cs_gloves": true,
		"tex_right": "res://assets/models/cs-go-arid-gloves/source/CS_GO ARID GLOVES_sport_right.png",
		"tex_left": "res://assets/models/cs-go-arid-gloves/source/CS_GO ARID GLOVES_sport_left.png",
	},
	{
		"id": 7,
		"name": "Guantes Tácticos Negros",
		"use_cs_gloves": false,
		"use_custom": false,
	},
]

const ENTITY_SKINS: Array[Dictionary] = [
	{
		"id": 0,
		"name": "La Niña Espectro",
		"body": Color(0.92, 0.94, 0.96),
		"dress": Color(0.95, 0.93, 0.90),
		"hair": Color(0.07, 0.07, 0.09),
		"eyes": Color(0.75, 0.88, 1.0),
		"emission": Color(0.08, 0.11, 0.16),
		"emission_energy": 0.14,
		"translucent": false,
		"glow_eyes": false,
		"roughness": 0.82,
		"metallic": 0.0,
		"ability_id": "spectral_lunge",
		"ability_name": "Embestida Espectral",
		"ability_cd": 7.0,
		"ability_desc": "Impulso rasante hacia delante para acortar distancia tras descongelarte.",
	},
	{
		"id": 1,
		"name": "Espectro Sangriento",
		"body": Color(0.84, 0.72, 0.72),
		"dress": Color(0.62, 0.08, 0.10),
		"hair": Color(0.05, 0.03, 0.04),
		"eyes": Color(1.0, 0.08, 0.12),
		"emission": Color(0.32, 0.02, 0.03),
		"emission_energy": 0.18,
		"translucent": false,
		"glow_eyes": true,
		"roughness": 0.72,
		"metallic": 0.02,
		"ability_id": "blood_frenzy",
		"ability_name": "Frenesí Carmesí",
		"ability_cd": 10.0,
		"ability_desc": "Aumenta un 25% la velocidad 3s e inmunidad inicial a miradas.",
	},
	{
		"id": 2,
		"name": "Aparición Glacial",
		"body": Color(0.62, 0.88, 0.98),
		"dress": Color(0.68, 0.92, 1.0),
		"hair": Color(0.18, 0.36, 0.48),
		"eyes": Color(0.55, 0.98, 1.0),
		"emission": Color(0.18, 0.56, 0.82),
		"emission_energy": 0.42,
		"translucent": true,
		"glow_eyes": true,
		"roughness": 0.55,
		"metallic": 0.04,
		"ability_id": "frost_pulse",
		"ability_name": "Pulso Glacial",
		"ability_cd": 9.0,
		"ability_desc": "Onda helada que ralentiza un 40% a los corredores cercanos.",
	},
	{
		"id": 3,
		"name": "Sombra del Vacío",
		"body": Color(0.16, 0.14, 0.22),
		"dress": Color(0.09, 0.07, 0.14),
		"hair": Color(0.03, 0.02, 0.05),
		"eyes": Color(0.88, 0.20, 1.0),
		"emission": Color(0.30, 0.06, 0.55),
		"emission_energy": 0.22,
		"translucent": false,
		"glow_eyes": true,
		"roughness": 0.76,
		"metallic": 0.08,
		"ability_id": "void_blink",
		"ability_name": "Salto del Vacío",
		"ability_cd": 8.5,
		"ability_desc": "Teletransporte instantáneo hacia donde apuntas.",
	},
	{
		"id": 4,
		"name": "Espectro Áureo",
		"body": Color(0.96, 0.88, 0.62),
		"dress": Color(0.85, 0.68, 0.20),
		"hair": Color(0.16, 0.12, 0.04),
		"eyes": Color(1.0, 0.92, 0.18),
		"emission": Color(0.58, 0.44, 0.06),
		"emission_energy": 0.26,
		"translucent": false,
		"glow_eyes": true,
		"roughness": 0.58,
		"metallic": 0.22,
		"ability_id": "lightning_chain",
		"ability_name": "Salto de Relámpago",
		"ability_cd": 7.5,
		"ability_desc": "Impulso eléctrico aéreo en arco para saltar entre pisos.",
	},
	{
		"id": 5,
		"name": "Espectro Tóxico",
		"body": Color(0.56, 0.72, 0.52),
		"dress": Color(0.14, 0.34, 0.12),
		"hair": Color(0.04, 0.10, 0.04),
		"eyes": Color(0.38, 1.0, 0.20),
		"emission": Color(0.14, 0.48, 0.08),
		"emission_energy": 0.24,
		"translucent": false,
		"glow_eyes": true,
		"roughness": 0.78,
		"metallic": 0.04,
		"ability_id": "plague_cloud",
		"ability_name": "Niebla de Plaga",
		"ability_cd": 10.0,
		"ability_desc": "Libera una nube tóxica que ralentiza un 40% a los corredores.",
	},
	{
		"id": 6,
		"name": "Espectro Ceniza",
		"body": Color(0.24, 0.18, 0.16),
		"dress": Color(0.52, 0.16, 0.06),
		"hair": Color(0.06, 0.03, 0.02),
		"eyes": Color(1.0, 0.38, 0.06),
		"emission": Color(0.62, 0.18, 0.03),
		"emission_energy": 0.28,
		"translucent": false,
		"glow_eyes": true,
		"roughness": 0.84,
		"metallic": 0.10,
		"ability_id": "void_pull",
		"ability_name": "Cadena Infernal",
		"ability_cd": 9.5,
		"ability_desc": "Lanza una cadena que arrastra hacia ti al corredor en tu mira.",
	},
	{
		"id": 7,
		"name": "Dama Fantasma",
		"body": Color(0.88, 0.80, 0.98),
		"dress": Color(0.92, 0.86, 1.0),
		"hair": Color(0.30, 0.24, 0.42),
		"eyes": Color(1.0, 0.48, 0.94),
		"emission": Color(0.46, 0.26, 0.68),
		"emission_energy": 0.44,
		"translucent": true,
		"glow_eyes": true,
		"roughness": 0.50,
		"metallic": 0.05,
		"ability_id": "phase_shift",
		"ability_name": "Fase Etérea",
		"ability_cd": 9.0,
		"ability_desc": "Invisible, baja gravedad y más velocidad inmune a ralentizaciones.",
	},
	{
		"id": 8,
		"name": "El Intruso PSX",
		"model_type": "custom_psx",
		"body": Color(0.28, 0.30, 0.38),
		"dress": Color(0.22, 0.32, 0.52),
		"hair": Color(0.45, 0.45, 0.48),
		"eyes": Color(1.0, 0.22, 0.22),
		"emission": Color(0.18, 0.08, 0.10),
		"emission_energy": 0.14,
		"translucent": false,
		"glow_eyes": false,
		"roughness": 0.80,
		"metallic": 0.02,
		"ability_id": "shadow_surge",
		"ability_name": "Acecho PSX",
		"ability_cd": 8.0,
		"ability_desc": "Impulso cazador con +32% velocidad y 1s de inmunidad a miradas.",
	},
]

static var _cached_pistol_lib: AnimationLibrary = null
static var _cached_ghost_lib: AnimationLibrary = null
static var _cached_psx_entity_lib: AnimationLibrary = null
static var _cached_psx_entity_mat: StandardMaterial3D = null
static var _cached_ghost_tex: Dictionary = {}
static var _cached_ghost_mats: Dictionary = {}
static var _cached_darryl_rig_data: Dictionary = {}
static var _cached_darryl_mask_mesh: Mesh = null
static var _cached_agent_mats: Dictionary = {}
static var _cached_darryl_tinted_mats: Dictionary = {}
static var _cached_tp_deagle_mat: StandardMaterial3D = null
static var _cached_tp_shotgun_mat: StandardMaterial3D = null
static var _cached_tp_m9_gaze_mat: StandardMaterial3D = null
static var _cached_tp_m9_pbr_mat: StandardMaterial3D = null
static var _cached_tp_usps_ps_mat: StandardMaterial3D = null

const TP_DEAGLE_OBJ: String = "res://assets/models/deagle-sakura/source/deagle.obj"
const TP_DEAGLE_TEX: String = "res://assets/models/deagle-sakura/textures/Material__106_-_Default_Texture.png"
const TP_SHOTGUN_FBX: String = "res://assets/models/shotgun/source/Shotgun.fbx"
const TP_SHOTGUN_TEX_DIR: String = "res://assets/models/shotgun/textures/"
const TP_M9_GAZE_OBJ: String = "res://assets/models/bayonet-m9-sparkling-gaze-standoff-2/source/Bayonet.obj"
const TP_M9_GAZE_TEX: String = "res://assets/models/bayonet-m9-sparkling-gaze-standoff-2/textures/M9_gaze.png"
const TP_M9_PBR_FBX: String = "res://assets/models/m9-bayonet-knife/source/M9.fbx"
const TP_M9_PBR_TEX_DIR: String = "res://assets/models/m9-bayonet-knife/textures/"
const TP_M9_SET_GLB: String = "res://assets/models/3d_m9_bayonet_knife_set.glb"


static func get_shooter_skin(idx: int) -> Dictionary:
	return SHOOTER_SKINS[clampi(idx, 0, SHOOTER_SKINS.size() - 1)]


static func get_glove_skin(idx: int) -> Dictionary:
	return GLOVE_SKINS[clampi(idx, 0, GLOVE_SKINS.size() - 1)]


static func get_entity_skin(idx: int) -> Dictionary:
	return ENTITY_SKINS[clampi(idx, 0, ENTITY_SKINS.size() - 1)]


static func _get_pistol_anim_library() -> AnimationLibrary:
	if _cached_pistol_lib != null:
		return _cached_pistol_lib

	var lib := AnimationLibrary.new()
	for anim_key in PISTOL_ANIM_FILES.keys():
		var fbx_path: String = str(PISTOL_ANIM_FILES[anim_key])
		if not ResourceLoader.exists(fbx_path):
			continue
		var ps := load(fbx_path) as PackedScene
		if ps == null:
			continue
		var tmp := ps.instantiate()
		var ap := tmp.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap != null and ap.get_animation_list().size() > 0:
			var raw_anim := ap.get_animation(ap.get_animation_list()[0])
			var anim := raw_anim.duplicate(true) as Animation
			_strip_horizontal_root_motion(anim)
			anim.loop_mode = Animation.LOOP_NONE if anim_key == "pistol_jump" else Animation.LOOP_LINEAR
			lib.add_animation(anim_key, anim)
		tmp.free()

	_cached_pistol_lib = lib
	return _cached_pistol_lib


## Strips X/Z root-motion drift from Mixamo Hips position track so walk/run/strafe
## stay cleanly In-Place inside CharacterBody3D while preserving natural vertical Y bob!
static func _strip_horizontal_root_motion(anim: Animation) -> void:
	for t_idx in range(anim.get_track_count()):
		if anim.track_get_type(t_idx) != Animation.TYPE_POSITION_3D:
			continue
		var track_path := str(anim.track_get_path(t_idx))
		if not track_path.contains("Hips"):
			continue
		var key_count := anim.track_get_key_count(t_idx)
		if key_count <= 0:
			continue
		var base_pos: Vector3 = anim.track_get_key_value(t_idx, 0)
		for k in range(key_count):
			var p: Vector3 = anim.track_get_key_value(t_idx, k)
			anim.track_set_key_value(t_idx, k, Vector3(base_pos.x, p.y, base_pos.z))


static func build_character_rig(
	root: Node3D,
	role: int,
	shooter_skin_idx: int,
	entity_skin_idx: int,
	_glove_skin_idx: int = 0
) -> Dictionary:
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()

	if role == GameState.Role.ENTITY:
		return _build_entity_skeleton_rig(root, get_entity_skin(entity_skin_idx))
	var s_skin := get_shooter_skin(shooter_skin_idx)
	if str(s_skin.get("type", "ch15")) == "darryl_rigged":
		return _build_darryl_rigged_skeleton(root, s_skin)
	return _build_agent_skeleton_rig(root, s_skin)


## Automatically rigs CSGO Sir Bloody Miami Darryl.glb onto Ch15_nonPBR's 65-bone Mixamo
## skeleton using Darryl's exact A-pose bind transforms & anatomically partitioned capsule
## weights so he plays all 9 pistol animations (Idle, Walk, Run, Strafe, Crouch, Jump) cleanly!
static func _build_darryl_rigged_skeleton(root: Node3D, skin: Dictionary = {}) -> Dictionary:
	# Reuse Ch15's exact 65-bone Mixamo Skeleton3D & AnimationPlayer, hide Ch15's own meshes,
	# and attach our auto-skinned Miami Darryl meshes + real 4K USP-S!
	var model := AGENT_SCENE.instantiate() as Node3D
	model.name = "DarrylRiggedModel"
	model.rotation.y = PI
	root.add_child(model)

	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visible = false

	var anim_player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player == null:
		anim_player = AnimationPlayer.new()
		anim_player.name = "AnimationPlayer"
		model.add_child(anim_player)

	var lib := _get_pistol_anim_library()
	if anim_player.has_animation_library(""):
		anim_player.remove_animation_library("")
	anim_player.add_animation_library("", lib)

	var tp_weapon_rig: Dictionary = {}
	if skel != null:
		var rig_data := _get_or_build_darryl_skinned_meshes(skel)
		var darryl_skin: Skin = rig_data["skin"]
		var meshes: Array = rig_data["meshes"]
		var tint: Color = skin.get("armor_tint", Color(1.0, 1.0, 1.0))
		var use_tint := (not tint.is_equal_approx(Color(1.0, 1.0, 1.0)))
		for i in range(meshes.size()):
			var mi := MeshInstance3D.new()
			mi.name = "DarrylPart_" + str(i)
			mi.mesh = meshes[i] as ArrayMesh
			mi.skin = darryl_skin
			mi.layers = 1
			mi.extra_cull_margin = 0.5
			if use_tint and mi.mesh != null:
				var tint_key := tint.to_html(false)
				for s_idx in range(mi.mesh.get_surface_count()):
					var orig := mi.mesh.surface_get_material(s_idx)
					if orig is StandardMaterial3D:
						var m_key := "%s_%d_%d" % [tint_key, i, s_idx]
						var cached_m: StandardMaterial3D = _cached_darryl_tinted_mats.get(m_key, null) as StandardMaterial3D
						if cached_m == null:
							cached_m = (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
							cached_m.albedo_color = tint
							cached_m.metallic = maxf(cached_m.metallic, 0.25)
							cached_m.roughness = minf(cached_m.roughness, 0.52)
							_cached_darryl_tinted_mats[m_key] = cached_m
						mi.set_surface_override_material(s_idx, cached_m)
			skel.add_child(mi)
			mi.skeleton = NodePath("..")

		# Attach real 3rd-person weapons (USP-S, Deagle Sakura, Pump Shotgun PBR, M9 Bayonet 6 skins!) into Darryl's Right Hand!
		if skel.find_bone("mixamorig_RightHand") >= 0:
			var hand_att := BoneAttachment3D.new()
			hand_att.bone_name = "mixamorig_RightHand"
			skel.add_child(hand_att)
			var gun_holder := Node3D.new()
			gun_holder.position = Vector3(0.032, 0.088, 0.014)
			gun_holder.rotation_degrees = Vector3(78.5, -178.3, 93.2)
			hand_att.add_child(gun_holder)
			tp_weapon_rig = _build_third_person_weapon_rig(gun_holder)

	var rig_ctrl := CharacterRigController.new()
	rig_ctrl.name = "RigController"
	root.add_child(rig_ctrl)
	rig_ctrl.setup(model, skel, anim_player, false)

	return {
		"model_root": model,
		"skeleton": skel,
		"anim_player": anim_player,
		"rig_controller": rig_ctrl,
		"weapon_rig": tp_weapon_rig,
		"is_entity": false,
	}


static func _get_or_build_darryl_skinned_meshes(template_skel: Skeleton3D) -> Dictionary:
	if not _cached_darryl_rig_data.is_empty():
		return _cached_darryl_rig_data

	# 1. Compute exact deterministic forward kinematics (no SceneTree dependency!)
	#    for Darryl's measured A-pose:
	#    L elbow=(0.326, 1.229, -0.030), L wrist=(0.485, 1.035, 0.045), L fingertips=(0.546, 0.822, 0.073)
	var tmp_agent := AGENT_SCENE.instantiate() as Node3D
	var tmp_skel := tmp_agent.find_child("Skeleton3D", true, false) as Skeleton3D
	var bone_count := tmp_skel.get_bone_count()
	var local_xfs: Array[Transform3D] = []
	local_xfs.resize(bone_count)
	for b in range(bone_count):
		local_xfs[b] = tmp_skel.get_bone_rest(b)

	var l_arm_b := tmp_skel.find_bone("mixamorig_LeftArm")
	var r_arm_b := tmp_skel.find_bone("mixamorig_RightArm")
	var l_fa_b := tmp_skel.find_bone("mixamorig_LeftForeArm")
	var r_fa_b := tmp_skel.find_bone("mixamorig_RightForeArm")
	var l_hnd_b := tmp_skel.find_bone("mixamorig_LeftHand")
	var r_hnd_b := tmp_skel.find_bone("mixamorig_RightHand")

	_align_bone_fk(tmp_skel, local_xfs, l_arm_b, Vector3(0.551, -0.831, 0.067).normalized())
	_align_bone_fk(tmp_skel, local_xfs, r_arm_b, Vector3(-0.551, -0.831, 0.067).normalized())
	_align_bone_fk(tmp_skel, local_xfs, l_fa_b, Vector3(0.607, -0.740, 0.286).normalized())
	_align_bone_fk(tmp_skel, local_xfs, r_fa_b, Vector3(-0.607, -0.740, 0.286).normalized())
	_align_bone_fk(tmp_skel, local_xfs, l_hnd_b, Vector3(0.214, -0.976, 0.044).normalized())
	_align_bone_fk(tmp_skel, local_xfs, r_hnd_b, Vector3(-0.214, -0.976, 0.044).normalized())

	# 2. Build Skin with A-pose inverse bind matrices for all 65 Mixamo bones
	var global_xfs := _compute_all_global_xfs(tmp_skel, local_xfs)
	var skin := Skin.new()
	var a_pose_pos: PackedVector3Array = PackedVector3Array()
	a_pose_pos.resize(bone_count)
	for b in range(bone_count):
		var g_xf: Transform3D = global_xfs[b]
		a_pose_pos[b] = g_xf.origin
		skin.add_named_bind(tmp_skel.get_bone_name(b), g_xf.affine_inverse())

	# Helper bone indices
	var b_hips := tmp_skel.find_bone("mixamorig_Hips")
	var b_sp0 := tmp_skel.find_bone("mixamorig_Spine")
	var b_sp1 := tmp_skel.find_bone("mixamorig_Spine1")
	var b_sp2 := tmp_skel.find_bone("mixamorig_Spine2")
	var b_neck := tmp_skel.find_bone("mixamorig_Neck")
	var b_head := tmp_skel.find_bone("mixamorig_Head")
	var b_lsh := tmp_skel.find_bone("mixamorig_LeftShoulder")
	var b_larm := l_arm_b
	var b_lfa := l_fa_b
	var b_lhnd := tmp_skel.find_bone("mixamorig_LeftHand")
	var b_rsh := tmp_skel.find_bone("mixamorig_RightShoulder")
	var b_rarm := r_arm_b
	var b_rfa := r_fa_b
	var b_rhnd := tmp_skel.find_bone("mixamorig_RightHand")
	var b_lul := tmp_skel.find_bone("mixamorig_LeftUpLeg")
	var b_ll := tmp_skel.find_bone("mixamorig_LeftLeg")
	var b_lf := tmp_skel.find_bone("mixamorig_LeftFoot")
	var b_lt := tmp_skel.find_bone("mixamorig_LeftToeBase")
	var b_rul := tmp_skel.find_bone("mixamorig_RightUpLeg")
	var b_rl := tmp_skel.find_bone("mixamorig_RightLeg")
	var b_rf := tmp_skel.find_bone("mixamorig_RightFoot")
	var b_rt := tmp_skel.find_bone("mixamorig_RightToeBase")

	# Capsule segments: [bone_idx, start_pos, end_pos, falloff_sigma]
	var spine_segs := [
		[b_hips, a_pose_pos[b_hips] + Vector3(0, -0.08, 0), a_pose_pos[b_sp0], 0.11],
		[b_sp0, a_pose_pos[b_sp0], a_pose_pos[b_sp1], 0.11],
		[b_sp1, a_pose_pos[b_sp1], a_pose_pos[b_sp2], 0.12],
		[b_sp2, a_pose_pos[b_sp2], a_pose_pos[b_neck], 0.11],
		[b_neck, a_pose_pos[b_neck], a_pose_pos[b_head], 0.08],
	]
	var l_arm_segs := [
		[b_lsh, a_pose_pos[b_lsh], a_pose_pos[b_larm], 0.075],
		[b_larm, a_pose_pos[b_larm], a_pose_pos[b_lfa], 0.085],
		[b_lfa, a_pose_pos[b_lfa], a_pose_pos[b_lhnd], 0.080],
		[b_lhnd, a_pose_pos[b_lhnd], a_pose_pos[b_lhnd] + Vector3(0.08, -0.11, 0.02), 0.075],
	]
	var r_arm_segs := [
		[b_rsh, a_pose_pos[b_rsh], a_pose_pos[b_rarm], 0.075],
		[b_rarm, a_pose_pos[b_rarm], a_pose_pos[b_rfa], 0.085],
		[b_rfa, a_pose_pos[b_rfa], a_pose_pos[b_rhnd], 0.080],
		[b_rhnd, a_pose_pos[b_rhnd], a_pose_pos[b_rhnd] + Vector3(-0.08, -0.11, 0.02), 0.075],
	]
	var l_leg_segs := [
		[b_hips, a_pose_pos[b_hips], a_pose_pos[b_sp0], 0.10],
		[b_lul, a_pose_pos[b_lul], a_pose_pos[b_ll], 0.10],
		[b_ll, a_pose_pos[b_ll], a_pose_pos[b_lf], 0.09],
		[b_lf, a_pose_pos[b_lf], a_pose_pos[b_lt], 0.075],
		[b_lt, a_pose_pos[b_lt], a_pose_pos[b_lt] + Vector3(0, 0, 0.10), 0.065],
	]
	var r_leg_segs := [
		[b_hips, a_pose_pos[b_hips], a_pose_pos[b_sp0], 0.10],
		[b_rul, a_pose_pos[b_rul], a_pose_pos[b_rl], 0.10],
		[b_rl, a_pose_pos[b_rl], a_pose_pos[b_rf], 0.09],
		[b_rf, a_pose_pos[b_rf], a_pose_pos[b_rt], 0.075],
		[b_rt, a_pose_pos[b_rt], a_pose_pos[b_rt] + Vector3(0, 0, 0.10), 0.065],
	]

	# 3. Skin all 5 body meshes of CSGO Sir Bloody Miami Darryl.glb cleanly in meter space!
	const S := 0.0232
	var darryl_src := DARRYL_SCENE.instantiate() as Node3D
	var built_meshes: Array[ArrayMesh] = []

	for n in darryl_src.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name.contains("ak47") or (mi.get_parent() != null and mi.get_parent().name.contains("ak47")):
			continue
		if mi.name.contains("sporty"):
			# Skip unskinned static gloves — we attach authentic Valve-weighted 30-finger CS2 Vice gloves below!
			continue
		if mi.mesh == null:
			continue

		var rel_xf := _get_rel_xf(mi, darryl_src)
		var norm_basis := rel_xf.basis.orthonormalized()
		var out_mesh := ArrayMesh.new()
		var m_name := mi.name

		for s_idx in range(mi.mesh.get_surface_count()):
			var arr := mi.mesh.surface_get_arrays(s_idx)
			var raw_verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var raw_norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			var vcount := raw_verts.size()

			var new_verts := PackedVector3Array()
			new_verts.resize(vcount)
			var new_norms := PackedVector3Array()
			if raw_norms.size() == vcount:
				new_norms.resize(vcount)

			var bones_arr := PackedInt32Array()
			bones_arr.resize(vcount * 4)
			var weights_arr := PackedFloat32Array()
			weights_arr.resize(vcount * 4)

			for vi in range(vcount):
				var wp := (rel_xf * raw_verts[vi]) * S
				new_verts[vi] = wp
				if raw_norms.size() == vcount:
					new_norms[vi] = (norm_basis * raw_norms[vi]).normalized()

				# Anatomically partitioned bone weighting (zero cross-bleed!)
				var cands: Array = []
				if m_name == "Object_9":
					# Head + Jason Mask + Hair: keep mask 100% rigid on Head!
					if wp.y < 1.565:
						var t := clampf((wp.y - 1.50) / 0.065, 0.0, 1.0)
						cands = [[b_head, t], [b_neck, 1.0 - t]]
					else:
						cands = [[b_head, 1.0]]
				elif m_name.contains("sporty"):
					# Darryl's Vice Gloves: rigidly attached to LeftHand / RightHand (zero wrist stretching!)
					if wp.x >= 0.0:
						cands = [[b_lhnd, 1.0]]
					else:
						cands = [[b_rhnd, 1.0]]
				elif m_name == "Object_8":
					# Pants & Shoes: strict Left / Right leg separation below crotch!
					if wp.y > 0.87:
						cands = _score_segments(wp, spine_segs.slice(0, 2) + (l_leg_segs.slice(1, 2) if wp.x >= 0.0 else r_leg_segs.slice(1, 2)))
					elif wp.x >= 0.0:
						cands = _score_segments(wp, l_leg_segs)
					else:
						cands = _score_segments(wp, r_leg_segs)
				elif m_name == "Object_10":
					# Head straps (>1.53m) -> Head; Duffel bag & vest straps -> Spine chain!
					if wp.y > 1.53:
						cands = [[b_head, 1.0]]
					else:
						cands = _score_segments(wp, spine_segs)
				else:
					# Object_11: Hawaiian Shirt, Leather Vest, Arms & Gold Watches!
					# Torso is strictly inside |X| < 0.22; hanging arms & forearms extend from |X| = 0.22 -> 0.52 at ALL heights!
					var abs_x := absf(wp.x)
					if abs_x > 0.225:
						cands = _score_segments(wp, l_arm_segs if wp.x > 0.0 else r_arm_segs)
					elif abs_x < 0.175 or wp.y < 1.28:
						cands = _score_segments(wp, spine_segs)
					else:
						# Smooth deltoid/shoulder transition zone (|X| in [0.175, 0.225], Y >= 1.28)
						cands = _score_segments(wp, spine_segs.slice(2, 5) + (l_arm_segs.slice(0, 2) if wp.x > 0.0 else r_arm_segs.slice(0, 2)))

				# Pack top 4 normalized weights
				var w_sum := 0.0
				for k in range(mini(cands.size(), 4)):
					w_sum += float(cands[k][1])
				if w_sum <= 0.00001:
					bones_arr[vi * 4 + 0] = b_hips
					weights_arr[vi * 4 + 0] = 1.0
				else:
					for k in range(4):
						if k < cands.size():
							bones_arr[vi * 4 + k] = int(cands[k][0])
							weights_arr[vi * 4 + k] = float(cands[k][1]) / w_sum
						else:
							bones_arr[vi * 4 + k] = 0
							weights_arr[vi * 4 + k] = 0.0

			var out_arr: Array = []
			out_arr.resize(Mesh.ARRAY_MAX)
			out_arr[Mesh.ARRAY_VERTEX] = new_verts
			if new_norms.size() == vcount:
				out_arr[Mesh.ARRAY_NORMAL] = new_norms
			if arr[Mesh.ARRAY_TANGENT] != null:
				out_arr[Mesh.ARRAY_TANGENT] = arr[Mesh.ARRAY_TANGENT]
			if arr[Mesh.ARRAY_TEX_UV] != null:
				out_arr[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV]
			if arr[Mesh.ARRAY_INDEX] != null:
				out_arr[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
			out_arr[Mesh.ARRAY_BONES] = bones_arr
			out_arr[Mesh.ARRAY_WEIGHTS] = weights_arr

			out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr)
			var mat := mi.mesh.surface_get_material(s_idx)
			if mat != null:
				out_mesh.surface_set_material(out_mesh.get_surface_count() - 1, mat)

		built_meshes.append(out_mesh)

	# 4. Build authentic Valve-weighted 30-finger Vice Gloves mapped 1:1 onto Mixamo's finger bones!
	var vice_mesh := _build_darryl_rigged_vice_gloves(tmp_skel, global_xfs)
	if vice_mesh != null:
		built_meshes.append(vice_mesh)

	darryl_src.free()
	tmp_agent.free()

	_cached_darryl_rig_data = {
		"skin": skin,
		"meshes": built_meshes,
	}
	return _cached_darryl_rig_data


static func _compute_all_global_xfs(skel: Skeleton3D, local_xfs: Array[Transform3D]) -> Array[Transform3D]:
	var n := skel.get_bone_count()
	var globals: Array[Transform3D] = []
	globals.resize(n)
	var computed: PackedByteArray = PackedByteArray()
	computed.resize(n)
	for b in range(n):
		_resolve_global_xf(skel, local_xfs, globals, computed, b)
	return globals


static func _resolve_global_xf(
	skel: Skeleton3D,
	local_xfs: Array[Transform3D],
	globals: Array[Transform3D],
	computed: PackedByteArray,
	b: int
) -> Transform3D:
	if computed[b] != 0:
		return globals[b]
	var p := skel.get_bone_parent(b)
	var g := local_xfs[b]
	if p >= 0:
		g = _resolve_global_xf(skel, local_xfs, globals, computed, p) * local_xfs[b]
	globals[b] = g
	computed[b] = 1
	return g


static func _align_bone_fk(skel: Skeleton3D, local_xfs: Array[Transform3D], bone_idx: int, desired_dir: Vector3) -> void:
	if bone_idx < 0:
		return
	var children := skel.get_bone_children(bone_idx)
	if children.is_empty():
		return
	var globals := _compute_all_global_xfs(skel, local_xfs)
	var g_b: Transform3D = globals[bone_idx]
	var g_c: Transform3D = globals[children[0]]
	var cur_dir := (g_c.origin - g_b.origin).normalized()
	if cur_dir.length_squared() < 0.0001:
		return
	var delta_q := Quaternion(cur_dir, desired_dir.normalized())
	var target_global_b := (Basis(delta_q) * g_b.basis).orthonormalized()
	var p_idx := skel.get_bone_parent(bone_idx)
	var local_b := target_global_b
	if p_idx >= 0:
		var p_b: Basis = globals[p_idx].basis.orthonormalized()
		local_b = (p_b.inverse() * target_global_b).orthonormalized()
	local_xfs[bone_idx] = Transform3D(local_b, local_xfs[bone_idx].origin)


static func _score_segments(pt: Vector3, segs: Array) -> Array:
	var best: Array = []
	for seg in segs:
		var b_idx: int = seg[0]
		var a: Vector3 = seg[1]
		var b: Vector3 = seg[2]
		var sigma: float = seg[3]
		var ab := b - a
		var ab_len_sq := ab.length_squared()
		var t := clampf((pt - a).dot(ab) / maxf(ab_len_sq, 0.00001), 0.0, 1.0)
		var closest := a + ab * t
		var d2 := pt.distance_squared_to(closest)
		var w := exp(-d2 / (sigma * sigma))
		best.append([b_idx, w])
	best.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]) > float(y[1]))
	return best.slice(0, 4)


static func _get_rel_xf(node: Node3D, root_node: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != root_node:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


## Maps CS_GO VICE GLOVES.glb's authentic Valve-painted 30-finger vertex weights directly onto
## Ch15's Mixamo finger skeleton so Darryl's Vice-gloved fingers curl tightly around the USP-S grip!
static func _build_darryl_rigged_vice_gloves(mixamo_skel: Skeleton3D, mixamo_globals: Array[Transform3D]) -> ArrayMesh:
	var vice_root := VICE_GLOVES_SCENE.instantiate() as Node3D
	var v_skel := vice_root.find_child("Skeleton3D", true, false) as Skeleton3D
	if v_skel == null or v_skel.get_child_count() == 0:
		vice_root.free()
		return null
	var v_mi := v_skel.get_child(0) as MeshInstance3D
	if v_mi == null or v_mi.mesh == null or v_mi.skin == null:
		vice_root.free()
		return null

	# Build CS2 glove bone name -> Mixamo bone index lookup table (all 30 finger joints + wrists!)
	var cs_to_mixamo: Dictionary = {}
	for side_pair in [["L", "Left"], ["R", "Right"]]:
		var cs_s: String = side_pair[0]
		var mx_s: String = side_pair[1]
		var b_fa := mixamo_skel.find_bone("mixamorig_" + mx_s + "ForeArm")
		var b_h := mixamo_skel.find_bone("mixamorig_" + mx_s + "Hand")
		cs_to_mixamo["arm_lower_" + cs_s] = b_fa
		cs_to_mixamo["arm_lower_" + cs_s + "_TWIST1"] = b_fa
		cs_to_mixamo["hand_" + cs_s] = b_h
		for f_pair in [["thumb", "Thumb"], ["index", "Index"], ["middle", "Middle"], ["ring", "Ring"], ["pinky", "Pinky"]]:
			var cf: String = f_pair[0]
			var mf: String = f_pair[1]
			cs_to_mixamo["finger_" + cf + "_meta_" + cs_s] = b_h
			cs_to_mixamo["finger_" + cf + "_0_" + cs_s] = mixamo_skel.find_bone("mixamorig_" + mx_s + "Hand" + mf + "1")
			cs_to_mixamo["finger_" + cf + "_1_" + cs_s] = mixamo_skel.find_bone("mixamorig_" + mx_s + "Hand" + mf + "2")
			cs_to_mixamo["finger_" + cf + "_2_" + cs_s] = mixamo_skel.find_bone("mixamorig_" + mx_s + "Hand" + mf + "3")
		cs_to_mixamo["finger_thumb_" + cs_s + "_END"] = mixamo_skel.find_bone("mixamorig_" + mx_s + "HandThumb4")

	# Map each bind index in v_mi.skin -> Mixamo bone index
	var bind_to_mixamo: PackedInt32Array = PackedInt32Array()
	var bind_count := v_mi.skin.get_bind_count()
	bind_to_mixamo.resize(bind_count)
	for bi in range(bind_count):
		var bn := v_mi.skin.get_bind_name(bi)
		if bn == "":
			var sb := v_mi.skin.get_bind_bone(bi)
			if sb >= 0:
				bn = v_skel.get_bone_name(sb)
		bind_to_mixamo[bi] = int(cs_to_mixamo.get(bn, mixamo_skel.find_bone("mixamorig_RightHand")))

	# Compute exact anatomical alignment from CS_GO glove mesh space (scale 0.01) -> Mixamo A-pose Hand space!
	# surf[0] = Right glove, surf[1] = Left glove
	var surf_xforms: Array[Transform3D] = []
	for s_idx in range(2):
		var is_left := (s_idx == 1)
		var cs_s := "L" if is_left else "R"
		var mx_s := "Left" if is_left else "Right"

		# CS_GO glove rest landmarks in mesh-vertex space (1/100 of skeleton rest coords!)
		const CS_M := 0.01
		var cs_h := v_skel.get_bone_global_rest(v_skel.find_bone("hand_" + cs_s)).origin * CS_M
		var cs_idx := v_skel.get_bone_global_rest(v_skel.find_bone("finger_index_0_" + cs_s)).origin * CS_M
		var cs_mid := v_skel.get_bone_global_rest(v_skel.find_bone("finger_middle_0_" + cs_s)).origin * CS_M
		var cs_pnk := v_skel.get_bone_global_rest(v_skel.find_bone("finger_pinky_0_" + cs_s)).origin * CS_M
		# Note: CS_GO mesh vertices have Z negated relative to skeleton rest (mesh Z=+0.36..0.46 vs bone Z=-44..-37)!
		# Check bind_pose of hand to convert skeleton coords -> mesh vertex coords accurately!
		var hand_bind_idx := -1
		for bi in range(bind_count):
			var bname := v_mi.skin.get_bind_name(bi)
			if bname == "":
				var sbi := v_mi.skin.get_bind_bone(bi)
				if sbi >= 0:
					bname = v_skel.get_bone_name(sbi)
			if bname == "hand_" + cs_s:
				hand_bind_idx = bi
				break
		var cs_skel_to_mesh := Transform3D.IDENTITY
		if hand_bind_idx >= 0:
			cs_skel_to_mesh = v_mi.skin.get_bind_pose(hand_bind_idx).affine_inverse() * v_skel.get_bone_global_rest(v_skel.find_bone("hand_" + cs_s)).affine_inverse()
			# Wait: bind_pose * v_mesh = v_bone_local, and bone_global * v_bone_local = v_skel => v_mesh = bind_pose^-1 * bone_global^-1 * v_skel!
		cs_h = cs_skel_to_mesh * v_skel.get_bone_global_rest(v_skel.find_bone("hand_" + cs_s)).origin
		cs_idx = cs_skel_to_mesh * v_skel.get_bone_global_rest(v_skel.find_bone("finger_index_0_" + cs_s)).origin
		cs_mid = cs_skel_to_mesh * v_skel.get_bone_global_rest(v_skel.find_bone("finger_middle_0_" + cs_s)).origin
		cs_pnk = cs_skel_to_mesh * v_skel.get_bone_global_rest(v_skel.find_bone("finger_pinky_0_" + cs_s)).origin

		var cs_palm_len := cs_h.distance_to(cs_mid)
		var cs_anat := _make_hand_basis_strict(cs_mid - cs_h, cs_idx - cs_pnk, is_left)

		# Mixamo A-pose hand landmarks in meter space
		var mx_h: Vector3 = mixamo_globals[mixamo_skel.find_bone("mixamorig_" + mx_s + "Hand")].origin
		var mx_idx: Vector3 = mixamo_globals[mixamo_skel.find_bone("mixamorig_" + mx_s + "HandIndex1")].origin
		var mx_mid: Vector3 = mixamo_globals[mixamo_skel.find_bone("mixamorig_" + mx_s + "HandMiddle1")].origin
		var mx_pnk: Vector3 = mixamo_globals[mixamo_skel.find_bone("mixamorig_" + mx_s + "HandPinky1")].origin
		var mx_palm_len := mx_h.distance_to(mx_mid)
		var mx_anat := _make_hand_basis_strict(mx_mid - mx_h, mx_idx - mx_pnk, is_left)

		var scale_ratio := mx_palm_len / maxf(cs_palm_len, 0.001)
		var rot_b := (mx_anat * cs_anat.inverse()).orthonormalized()
		var scaled_b := rot_b.scaled(Vector3(scale_ratio, scale_ratio, scale_ratio))
		var xform := Transform3D(scaled_b, mx_h - scaled_b * cs_h)
		surf_xforms.append(xform)

	var out_mesh := ArrayMesh.new()
	for s_idx in range(mini(v_mi.mesh.get_surface_count(), 2)):
		var arr := v_mi.mesh.surface_get_arrays(s_idx)
		var raw_verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var raw_norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var raw_bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var raw_weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var vcount := raw_verts.size()
		var xf: Transform3D = surf_xforms[s_idx]
		var nb := xf.basis.orthonormalized()

		var new_verts := PackedVector3Array()
		new_verts.resize(vcount)
		var new_norms := PackedVector3Array()
		if raw_norms.size() == vcount:
			new_norms.resize(vcount)

		var new_bones := PackedInt32Array()
		new_bones.resize(vcount * 4)
		var new_weights := PackedFloat32Array()
		new_weights.resize(vcount * 4)
		var b_per_v := raw_bones.size() / maxi(vcount, 1)

		for vi in range(vcount):
			new_verts[vi] = xf * raw_verts[vi]
			if raw_norms.size() == vcount:
				new_norms[vi] = (nb * raw_norms[vi]).normalized()
			var w_sum := 0.0
			for k in range(4):
				if k < b_per_v:
					var sb := raw_bones[vi * b_per_v + k]
					var w := raw_weights[vi * b_per_v + k]
					var mb := bind_to_mixamo[sb] if (sb >= 0 and sb < bind_count) else 0
					new_bones[vi * 4 + k] = mb
					new_weights[vi * 4 + k] = w
					w_sum += w
				else:
					new_bones[vi * 4 + k] = 0
					new_weights[vi * 4 + k] = 0.0
			if w_sum > 0.0001:
				for k in range(4):
					new_weights[vi * 4 + k] /= w_sum

		var out_arr: Array = []
		out_arr.resize(Mesh.ARRAY_MAX)
		out_arr[Mesh.ARRAY_VERTEX] = new_verts
		if new_norms.size() == vcount:
			out_arr[Mesh.ARRAY_NORMAL] = new_norms
		if arr[Mesh.ARRAY_TEX_UV] != null:
			out_arr[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV]
		if arr[Mesh.ARRAY_INDEX] != null:
			out_arr[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
		out_arr[Mesh.ARRAY_BONES] = new_bones
		out_arr[Mesh.ARRAY_WEIGHTS] = new_weights

		out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out_arr)
		var mat := v_mi.mesh.surface_get_material(s_idx)
		if mat != null:
			out_mesh.surface_set_material(out_mesh.get_surface_count() - 1, mat)

	vice_root.free()
	return out_mesh


static func _make_hand_basis_strict(forward_raw: Vector3, radial_raw: Vector3, is_left: bool) -> Basis:
	var z := forward_raw.normalized()
	var r := radial_raw.normalized()
	var y := (r.cross(z) if is_left else z.cross(r)).normalized()
	var x := y.cross(z).normalized()
	return Basis(x, y, z).orthonormalized()


static func _set_layer_1_recursive(node: Node, disable_shadows: bool = false) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.layers = 1
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if disable_shadows:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_set_layer_1_recursive(c, disable_shadows)


static func _attach_darryl_mask_to_head(skel: Skeleton3D) -> void:
	if skel == null or skel.find_bone("mixamorig_Head") < 0:
		return
	if _cached_darryl_mask_mesh == null:
		var tmp := DARRYL_SCENE.instantiate()
		var mask_src := tmp.find_child("Object_9", true, false) as MeshInstance3D
		if mask_src != null and mask_src.mesh != null:
			_cached_darryl_mask_mesh = mask_src.mesh
		tmp.free()
	if _cached_darryl_mask_mesh == null:
		return

	var head_att := BoneAttachment3D.new()
	head_att.bone_name = "mixamorig_Head"
	skel.add_child(head_att)

	var mask_inst := MeshInstance3D.new()
	mask_inst.name = "DarrylRealMask"
	mask_inst.mesh = _cached_darryl_mask_mesh
	mask_inst.layers = 1
	mask_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# Scale Source inches -> meters & position Darryl's real mask cleanly in front of Ch15's face!
	const MS := 0.0235
	mask_inst.scale = Vector3(MS, MS, MS)
	mask_inst.position = Vector3(0.0, -30.52 * MS + 0.095, -2.44 * MS + 0.095)
	head_att.add_child(mask_inst)


static func _build_agent_skeleton_rig(root: Node3D, skin: Dictionary) -> Dictionary:
	var model := AGENT_SCENE.instantiate() as Node3D
	model.name = "AgentModel"
	# Mixamo FBX faces +Z; rotate 180 deg so the agent faces Godot forward (-Z)
	model.rotation.y = PI
	root.add_child(model)

	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var anim_player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player == null:
		anim_player = AnimationPlayer.new()
		anim_player.name = "AnimationPlayer"
		model.add_child(anim_player)

	# Register our In-Place Mixamo pistol animation library onto the agent's AnimationPlayer
	var lib := _get_pistol_anim_library()
	if anim_player.has_animation_library(""):
		anim_player.remove_animation_library("")
	anim_player.add_animation_library("", lib)

	# Fix Mixamo FBX 0.8 alpha & preserve full PBR textures + normal maps with subtle colorway tint
	var tint: Color = skin["armor_tint"]
	_configure_agent_materials(model, tint)

	# Attach real 3rd-person weapons (USP-S, Deagle Sakura, Pump Shotgun PBR, M9 Bayonet 6 skins!) into mixamorig_RightHand!
	var tp_weapon_rig: Dictionary = {}
	if skel != null and skel.find_bone("mixamorig_RightHand") >= 0:
		var hand_att := BoneAttachment3D.new()
		hand_att.bone_name = "mixamorig_RightHand"
		skel.add_child(hand_att)
		var gun_holder := Node3D.new()
		gun_holder.position = Vector3(0.032, 0.088, 0.014)
		gun_holder.rotation_degrees = Vector3(78.5, -178.3, 93.2)
		hand_att.add_child(gun_holder)
		tp_weapon_rig = _build_third_person_weapon_rig(gun_holder)

	if str(skin.get("type", "ch15")) == "ch15_masked":
		_attach_darryl_mask_to_head(skel)

	var rig_ctrl := CharacterRigController.new()
	rig_ctrl.name = "RigController"
	root.add_child(rig_ctrl)
	rig_ctrl.setup(model, skel, anim_player, false)

	return {
		"model_root": model,
		"skeleton": skel,
		"anim_player": anim_player,
		"rig_controller": rig_ctrl,
		"weapon_rig": tp_weapon_rig,
		"is_entity": false,
	}


static func _configure_agent_materials(node: Node, tint: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.layers = 1
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if mi.mesh != null:
			var tkey := tint.to_html(false)
			for s in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s)
				if orig is StandardMaterial3D:
					var mkey := "%s_%d_%d" % [tkey, orig.get_instance_id(), s]
					var dup: StandardMaterial3D = _cached_agent_mats.get(mkey, null) as StandardMaterial3D
					if dup == null:
						dup = (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
						dup.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
						dup.albedo_color = Color(tint.r, tint.g, tint.b, 1.0)
						dup.roughness = clampf(dup.roughness, 0.45, 0.88)
						_cached_agent_mats[mkey] = dup
					mi.set_surface_override_material(s, dup)
	for c in node.get_children():
		_configure_agent_materials(c, tint)


const _GHOST_UPPER_BONES: Array[String] = [
	"mixamorig_LeftShoulder", "mixamorig_RightShoulder",
	"mixamorig_LeftArm", "mixamorig_RightArm",
	"mixamorig_LeftForeArm", "mixamorig_RightForeArm",
	"mixamorig_LeftHand", "mixamorig_RightHand",
	"mixamorig_Neck", "mixamorig_Head",
]


static func _is_ghost_upper_bone(bone_name: String) -> bool:
	for b in _GHOST_UPPER_BONES:
		if bone_name == b or bone_name.begins_with("mixamorig_LeftHand") or bone_name.begins_with("mixamorig_RightHand"):
			return true
	return false


static func _get_ghost_anim_library(src_ap: AnimationPlayer) -> AnimationLibrary:
	if _cached_ghost_lib != null:
		return _cached_ghost_lib
	var lib := AnimationLibrary.new()

	var ghost_idle_anim: Animation = null
	var ghost_hips_base := Vector3(-0.0003, 0.149342, -0.001116)
	var ghost_rot_tracks: Dictionary = {}

	if src_ap != null and src_ap.get_animation_list().size() > 0:
		var raw_name: String = src_ap.get_animation_list()[0]
		ghost_idle_anim = src_ap.get_animation(raw_name).duplicate(true) as Animation
		_strip_horizontal_root_motion(ghost_idle_anim)
		ghost_idle_anim.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation("ghost_idle", ghost_idle_anim)

		for ti in range(ghost_idle_anim.get_track_count()):
			var tp := str(ghost_idle_anim.track_get_path(ti))
			var colon := tp.find(":")
			if colon < 0:
				continue
			var bname := tp.substr(colon + 1)
			if bname == "mixamorig_Hips" and ghost_idle_anim.track_get_type(ti) == Animation.TYPE_POSITION_3D:
				if ghost_idle_anim.track_get_key_count(ti) > 0:
					ghost_hips_base = ghost_idle_anim.track_get_key_value(ti, 0)
			elif ghost_idle_anim.track_get_type(ti) == Animation.TYPE_ROTATION_3D:
				ghost_rot_tracks[bname] = ti

	# Retarget full Mixamo 65-bone locomotion set onto Ghost Girl's native mixamorig_* skeleton:
	# - Lower body & Spine use real Mixamo walk/run/strafe/back/crouch/jump cycles (full 3D stride!)
	# - Arms, Shoulders, Hands, Neck & Head sample Ghost Girl's native horror reach/sway seamlessly
	var pistol_lib := _get_pistol_anim_library()
	const LOCO_MAP: Dictionary = {
		"pistol_walk": "ghost_walk",
		"pistol_run": "ghost_run",
		"pistol_walk_back": "ghost_walk_back",
		"pistol_run_back": "ghost_run_back",
		"pistol_strafe_left": "ghost_strafe_left",
		"pistol_strafe_right": "ghost_strafe_right",
		"pistol_crouch": "ghost_crouch",
		"pistol_jump": "ghost_jump",
	}
	const SRC_STAND_HIPS_Y: float = 0.8754

	for src_key in LOCO_MAP.keys():
		if not pistol_lib.has_animation(src_key):
			continue
		var dst_key: String = str(LOCO_MAP[src_key])
		var anim := pistol_lib.get_animation(src_key).duplicate(true) as Animation
		var clip_len := maxf(anim.length, 0.1)

		for ti in range(anim.get_track_count()):
			var tp := str(anim.track_get_path(ti))
			var colon := tp.find(":")
			if colon < 0:
				continue
			var bname := tp.substr(colon + 1)
			anim.track_set_path(ti, NodePath("zombie_Walk/Skeleton3D:" + bname))

			if bname == "mixamorig_Hips" and anim.track_get_type(ti) == Animation.TYPE_POSITION_3D:
				var kc := anim.track_get_key_count(ti)
				for k in range(kc):
					var p: Vector3 = anim.track_get_key_value(ti, k)
					var dy := p.y - SRC_STAND_HIPS_Y
					anim.track_set_key_value(ti, k, Vector3(ghost_hips_base.x, ghost_hips_base.y + dy, ghost_hips_base.z))
			elif anim.track_get_type(ti) == Animation.TYPE_ROTATION_3D and _is_ghost_upper_bone(bname):
				if ghost_idle_anim != null and ghost_rot_tracks.has(bname):
					var g_ti: int = int(ghost_rot_tracks[bname])
					var kc := anim.track_get_key_count(ti)
					var g_len := maxf(ghost_idle_anim.length, 1.0)
					for k in range(kc):
						var kt := anim.track_get_key_time(ti, k)
						var phase := (kt / clip_len) * TAU
						# Seamless cyclic sample of Ghost Girl's eerie reaching arms & tilted head
						var sample_t := clampf(4.6 + sin(phase) * 1.35, 0.0, g_len - 0.01)
						var q: Quaternion = ghost_idle_anim.rotation_track_interpolate(g_ti, sample_t)
						anim.track_set_key_value(ti, k, q)

		anim.loop_mode = Animation.LOOP_NONE if dst_key == "ghost_jump" else Animation.LOOP_LINEAR
		lib.add_animation(dst_key, anim)

	_cached_ghost_lib = lib
	return _cached_ghost_lib


static func _load_ghost_tex(filename: String) -> Texture2D:
	if _cached_ghost_tex.has(filename):
		return _cached_ghost_tex[filename] as Texture2D
	var p := GHOST_TEX_DIR + filename
	if ResourceLoader.exists(p):
		var tex := load(p) as Texture2D
		_cached_ghost_tex[filename] = tex
		return tex
	return null


static func _get_or_build_ghost_materials(skin: Dictionary) -> Dictionary:
	var sid: int = int(skin.get("id", 0))
	if _cached_ghost_mats.has(sid):
		return _cached_ghost_mats[sid] as Dictionary

	var is_translucent: bool = bool(skin.get("translucent", false))
	var alpha_val: float = 0.62 if is_translucent else 1.0
	var em_col: Color = skin.get("emission", Color(0.1, 0.14, 0.2))
	var em_energy: float = float(skin.get("emission_energy", 0.18))
	var rough: float = float(skin.get("roughness", 0.75))
	var metal: float = float(skin.get("metallic", 0.0))

	var body_col: Color = skin["body"]
	var dress_col: Color = skin.get("dress", body_col)
	var hair_col: Color = skin.get("hair", Color(0.08, 0.08, 0.10))

	var body_mat := _make_ghost_mat(
		_load_ghost_tex("ghost_dress_d.png"),
		_load_ghost_tex("ghost_dress_n.png"),
		Color(body_col.r, body_col.g, body_col.b, alpha_val),
		em_col, em_energy, rough, metal, is_translucent, false
	)
	var dress_mat := _make_ghost_mat(
		_load_ghost_tex("ghost_dress_d.png"),
		_load_ghost_tex("ghost_dress_n.png"),
		Color(dress_col.r, dress_col.g, dress_col.b, alpha_val),
		em_col, em_energy * 1.15, clampf(rough + 0.1, 0.3, 0.95), metal, is_translucent, true
	)
	var head_mat := ShaderMaterial.new()
	head_mat.shader = GHOST_HEAD_SHADER if is_translucent else GHOST_HEAD_OPAQUE_SHADER
	head_mat.set_shader_parameter("albedo_tex", _load_ghost_tex("ghost_head_d1.png"))
	head_mat.set_shader_parameter("normal_tex", _load_ghost_tex("ghost_head_n1.png"))
	head_mat.set_shader_parameter("body_tint", Color(body_col.r, body_col.g, body_col.b, alpha_val))
	head_mat.set_shader_parameter("base_emission", em_col)
	head_mat.set_shader_parameter("base_emission_energy", em_energy)
	head_mat.set_shader_parameter("roughness_val", rough)
	head_mat.set_shader_parameter("metallic_val", metal)
	head_mat.set_shader_parameter("glow_eyes", bool(skin.get("glow_eyes", false)))
	head_mat.set_shader_parameter("eye_color", skin.get("eyes", Color(1.0, 0.1, 0.14)))
	head_mat.set_shader_parameter("eye_glow_energy", 4.5)

	var hair_mat := _make_ghost_mat(
		_load_ghost_tex("hair_02_d.png"),
		_load_ghost_tex("hair_02_n.png"),
		Color(hair_col.r, hair_col.g, hair_col.b, 0.85 if is_translucent else 1.0),
		em_col, em_energy * 0.55, 0.65, 0.05, is_translucent, true
	)
	if is_translucent:
		# Avoid heavy transparent overdraw on 50k-vert hair strands by using hashed alpha!
		hair_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
		hair_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY

	var mats := {
		"body": body_mat,
		"dress": dress_mat,
		"head": head_mat,
		"hair": hair_mat,
	}
	_cached_ghost_mats[sid] = mats
	return mats


static func _build_entity_skeleton_rig(root: Node3D, skin: Dictionary) -> Dictionary:
	if str(skin.get("model_type", "")) == "custom_psx":
		return _build_custom_psx_entity_rig(root, skin)
	var model := GHOST_GIRL_SCENE.instantiate() as Node3D
	model.name = "EntityModel"
	# Bare feet rest cleanly on Y=0 during CINEMA_4D_Main animation, face -Z, scale ~1.08 (~1.78m tall)
	model.rotation.y = PI
	model.scale = Vector3(1.08, 1.08, 1.08)
	model.position = Vector3(0.0, 0.04, 0.0)
	root.add_child(model)

	# 1. Strip embedded Cinema4D camera, OmniLights & helper empties!
	for cam in model.find_children("*", "Camera3D", true, false):
		(cam as Camera3D).current = false
		cam.queue_free()
	for lgt in model.find_children("*", "Light3D", true, false):
		lgt.queue_free()
	for junk_name in ["Sky", "Turbulence", "Gravity"]:
		var jn := model.find_child(junk_name, true, false)
		if jn != null:
			jn.queue_free()

	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var anim_player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player != null:
		var ghost_lib := _get_ghost_anim_library(anim_player)
		for lib_name in anim_player.get_animation_library_list():
			anim_player.remove_animation_library(lib_name)
		anim_player.add_animation_library("", ghost_lib)

	# 2. Apply cached variant-styled 2K PBR horror materials (zero duplicate shaders/loads!)
	var mats := _get_or_build_ghost_materials(skin)
	var body_mat: Material = mats["body"]
	var dress_mat: Material = mats["dress"]
	var head_mat: Material = mats["head"]
	var hair_mat: Material = mats["hair"]

	var vucut_mi := model.find_child("vucut", true, false) as MeshInstance3D
	if vucut_mi != null and vucut_mi.mesh != null:
		vucut_mi.layers = 1
		vucut_mi.extra_cull_margin = 0.5
		vucut_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if vucut_mi.mesh.get_surface_count() >= 1:
			vucut_mi.set_surface_override_material(0, body_mat) # vucut (body/limbs)
		if vucut_mi.mesh.get_surface_count() >= 2:
			vucut_mi.set_surface_override_material(1, head_mat) # kafa (face + UV-exact glowing eyeballs!)
		if vucut_mi.mesh.get_surface_count() >= 3:
			vucut_mi.set_surface_override_material(2, hair_mat) # saclar (scalp)
		if vucut_mi.mesh.get_surface_count() >= 4:
			vucut_mi.set_surface_override_material(3, dress_mat) # sutgen (undergarment)

	for m_node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m_node as MeshInstance3D
		mi.layers = 1
		mi.extra_cull_margin = 0.5
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if mi.name == "elbise":
			mi.set_surface_override_material(0, dress_mat)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif mi.name == "saclar_2":
			# 50k-vert hair strands: skip shadow-map pass (vucut body still casts full human shadow -> huge GPU win!)
			mi.set_surface_override_material(0, hair_mat)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var rig_ctrl := CharacterRigController.new()
	rig_ctrl.name = "RigController"
	root.add_child(rig_ctrl)
	rig_ctrl.setup(model, skel, anim_player, true)

	return {
		"model_root": model,
		"skeleton": skel,
		"anim_player": anim_player,
		"rig_controller": rig_ctrl,
		"is_entity": true,
	}


static func _get_psx_entity_anim_library(src_player: AnimationPlayer) -> AnimationLibrary:
	if _cached_psx_entity_lib != null:
		return _cached_psx_entity_lib

	var lib := AnimationLibrary.new()
	var walk_name := "RIG-Male_01|Walk"
	var idle_name := "RIG-Male_01|Animations"
	if not src_player.has_animation(walk_name):
		for an in src_player.get_animation_list():
			if an.to_lower().contains("walk"):
				walk_name = an
				break
	if not src_player.has_animation(idle_name):
		idle_name = walk_name

	if src_player.has_animation(idle_name):
		var idle_a := src_player.get_animation(idle_name).duplicate(true) as Animation
		idle_a.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation("idle", idle_a)
	if src_player.has_animation(walk_name):
		var walk_a := src_player.get_animation(walk_name).duplicate(true) as Animation
		walk_a.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation("walk", walk_a)
		var run_a := walk_a.duplicate(true) as Animation
		run_a.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation("run", run_a)

	_cached_psx_entity_lib = lib
	return _cached_psx_entity_lib


static func _build_custom_psx_entity_rig(root: Node3D, skin: Dictionary) -> Dictionary:
	var model := CUSTOM_ENTITY_SCENE.instantiate() as Node3D
	model.name = "EntityModel"
	# enteneuvopormi.fbx faces -X at ~0.84m height -> rotate -90 deg Y to face -Z (forward) and scale 2.12x (~1.79m tall)
	model.rotation.y = -PI * 0.5
	model.scale = Vector3(2.12, 2.12, 2.12)
	model.position = Vector3.ZERO
	root.add_child(model)

	var empty_n := model.get_node_or_null("Empty")
	if empty_n != null:
		empty_n.queue_free()

	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var anim_player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player != null:
		var psx_lib := _get_psx_entity_anim_library(anim_player)
		for lib_name in anim_player.get_animation_library_list():
			anim_player.remove_animation_library(lib_name)
		anim_player.add_animation_library("", psx_lib)

	if _cached_psx_entity_mat == null:
		_cached_psx_entity_mat = StandardMaterial3D.new()
		_cached_psx_entity_mat.albedo_texture = CUSTOM_ENTITY_TEX
		_cached_psx_entity_mat.albedo_color = Color(1.0, 1.0, 1.0)
		_cached_psx_entity_mat.roughness = float(skin.get("roughness", 0.80))
		_cached_psx_entity_mat.metallic = float(skin.get("metallic", 0.02))
		_cached_psx_entity_mat.rim_enabled = true
		_cached_psx_entity_mat.rim = 0.35
		_cached_psx_entity_mat.rim_tint = 0.6
		_cached_psx_entity_mat.emission_enabled = true
		_cached_psx_entity_mat.emission = Color(0.08, 0.06, 0.08)
		_cached_psx_entity_mat.emission_energy_multiplier = 0.12

	for m_node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m_node as MeshInstance3D
		mi.layers = 1
		mi.extra_cull_margin = 0.5
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				mi.set_surface_override_material(si, _cached_psx_entity_mat)

	var rig_ctrl := CharacterRigController.new()
	rig_ctrl.name = "RigController"
	root.add_child(rig_ctrl)
	rig_ctrl.setup(model, skel, anim_player, true)

	return {
		"model_root": model,
		"skeleton": skel,
		"anim_player": anim_player,
		"rig_controller": rig_ctrl,
		"is_entity": true,
	}


static func _make_ghost_mat(
	albedo_tex: Texture2D,
	normal_tex: Texture2D,
	tint: Color,
	em_col: Color,
	em_energy: float,
	rough: float,
	metal: float,
	translucent: bool,
	double_sided: bool
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = albedo_tex
	mat.albedo_color = tint
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = 0.85
	mat.roughness = rough
	mat.metallic = metal
	mat.rim_enabled = true
	mat.rim = 0.45
	mat.rim_tint = 0.65
	if em_energy > 0.01:
		mat.emission_enabled = true
		mat.emission = em_col
		mat.emission_energy_multiplier = em_energy
	if translucent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _build_third_person_weapon_rig(parent: Node3D) -> Dictionary:
	# 1. Real 4K CS2 USP-S (default visible)
	var usps := USPS_SCENE.instantiate() as Node3D
	usps.name = "ThirdPersonUSPS"
	usps.rotation.y = PI
	usps.position = Vector3(0.0, -0.052, 0.085)
	for ap in usps.find_children("*", "AnimationPlayer", true, false):
		ap.queue_free()
	parent.add_child(usps)
	_set_layer_1_recursive(usps, true)
	var usps_mi := usps.find_child("weapons_models_usp_silencer_weapon_pist_usp_silencer_vmdl_c_001", true, false) as MeshInstance3D

	# 2. Real 3D Desert Eagle Sakura (built lazily on first equip or prebuilt lightweight)
	var deagle := Node3D.new()
	deagle.name = "ThirdPersonDeagle"
	deagle.visible = false
	parent.add_child(deagle)

	# 3. Real 3D Pump Shotgun 4K PBR (built lazily on first equip to save memory when unused!)
	var shotgun := Node3D.new()
	shotgun.name = "ThirdPersonShotgun"
	shotgun.visible = false
	parent.add_child(shotgun)

	# 4. Real 3D M9 Bayonet (6 selectable skins, built lazily on equip in exact CS2 1st-person diagonal combat hold!)
	var knife := Node3D.new()
	knife.name = "ThirdPersonKnife"
	var k_blade_dir := Vector3(-0.86, 0.36, -0.36).normalized()
	var k_ring_dir := Vector3(-0.34, -0.90, 0.26).normalized()
	var k_bz := -k_blade_dir
	var k_by := (k_ring_dir - k_bz * k_ring_dir.dot(k_bz)).normalized()
	var k_bx := k_by.cross(k_bz).normalized()
	knife.basis = Basis(k_bx, k_by, k_bz).orthonormalized()
	knife.position = Vector3(-0.032, -0.004, -0.030)
	knife.visible = false
	parent.add_child(knife)

	return {
		"root": parent,
		"usps": usps,
		"usps_mesh": usps_mi,
		"deagle": deagle,
		"deagle_built": false,
		"shotgun": shotgun,
		"shotgun_built": false,
		"knife": knife,
		"knife_skin": -1,
	}


static func _ensure_tp_deagle_built(w_rig: Dictionary) -> void:
	if bool(w_rig.get("deagle_built", false)):
		return
	w_rig["deagle_built"] = true
	var holder := w_rig.get("deagle", null) as Node3D
	if holder == null or not ResourceLoader.exists(TP_DEAGLE_OBJ):
		return
	var d_mesh := load(TP_DEAGLE_OBJ) as Mesh
	if d_mesh == null:
		return
	if _cached_tp_deagle_mat == null:
		_cached_tp_deagle_mat = StandardMaterial3D.new()
		if ResourceLoader.exists(TP_DEAGLE_TEX):
			_cached_tp_deagle_mat.albedo_texture = load(TP_DEAGLE_TEX) as Texture2D
		_cached_tp_deagle_mat.metallic = 0.22
		_cached_tp_deagle_mat.roughness = 0.34
	var d_aabb := d_mesh.get_aabb()
	var d_center := d_aabb.position + d_aabb.size * 0.5
	var piv := Node3D.new()
	piv.scale = Vector3(0.022, 0.022, 0.022)
	piv.rotation_degrees = Vector3(0.0, 0.0, 180.0)
	piv.position = Vector3(0.0, -0.024, -0.032)
	var mi := MeshInstance3D.new()
	mi.mesh = d_mesh
	mi.position = -d_center
	mi.material_override = _cached_tp_deagle_mat
	piv.add_child(mi)
	holder.add_child(piv)
	_set_layer_1_recursive(holder, true)


static func _ensure_tp_shotgun_built(w_rig: Dictionary) -> void:
	if bool(w_rig.get("shotgun_built", false)):
		return
	w_rig["shotgun_built"] = true
	var holder := w_rig.get("shotgun", null) as Node3D
	if holder == null or not ResourceLoader.exists(TP_SHOTGUN_FBX):
		return
	var sg_scn := load(TP_SHOTGUN_FBX) as PackedScene
	if sg_scn == null:
		return
	if _cached_tp_shotgun_mat == null:
		_cached_tp_shotgun_mat = StandardMaterial3D.new()
		if ResourceLoader.exists(TP_SHOTGUN_TEX_DIR + "DefaultMaterial_BC.png"):
			_cached_tp_shotgun_mat.albedo_texture = load(TP_SHOTGUN_TEX_DIR + "DefaultMaterial_BC.png") as Texture2D
		_cached_tp_shotgun_mat.albedo_color = Color(1.35, 1.35, 1.35)
		if ResourceLoader.exists(TP_SHOTGUN_TEX_DIR + "DefaultMaterial_M.png"):
			_cached_tp_shotgun_mat.metallic = 0.35
			_cached_tp_shotgun_mat.metallic_texture = load(TP_SHOTGUN_TEX_DIR + "DefaultMaterial_M.png") as Texture2D
		if ResourceLoader.exists(TP_SHOTGUN_TEX_DIR + "DefaultMaterial_R.png"):
			_cached_tp_shotgun_mat.roughness = 0.65
			_cached_tp_shotgun_mat.roughness_texture = load(TP_SHOTGUN_TEX_DIR + "DefaultMaterial_R.png") as Texture2D
		if ResourceLoader.exists(TP_SHOTGUN_TEX_DIR + "DefaultMaterial_N.png"):
			_cached_tp_shotgun_mat.normal_enabled = true
			_cached_tp_shotgun_mat.normal_texture = load(TP_SHOTGUN_TEX_DIR + "DefaultMaterial_N.png") as Texture2D
	var sg_inst := sg_scn.instantiate() as Node3D
	for m_node in sg_inst.find_children("*", "MeshInstance3D", true, false):
		(m_node as MeshInstance3D).material_override = _cached_tp_shotgun_mat
	var piv := Node3D.new()
	piv.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	piv.scale = Vector3(0.28, 0.28, 0.28)
	piv.position = Vector3(0.0, 0.002, 0.005)
	sg_inst.position = Vector3(0.425, -1.48, 0.0)
	piv.add_child(sg_inst)
	holder.add_child(piv)
	_set_layer_1_recursive(holder, true)


static func _ensure_tp_knife_skin(w_rig: Dictionary, skin_id: int) -> void:
	var clamped := clampi(skin_id, 0, GameState.KNIFE_SKINS.size() - 1)
	if int(w_rig.get("knife_skin", -1)) == clamped:
		return
	w_rig["knife_skin"] = clamped
	var holder := w_rig.get("knife", null) as Node3D
	if holder == null:
		return
	for ch in holder.get_children():
		holder.remove_child(ch)
		ch.queue_free()

	if clamped == 0 and ResourceLoader.exists(TP_M9_GAZE_OBJ):
		var b_mesh := load(TP_M9_GAZE_OBJ) as Mesh
		if b_mesh != null:
			if _cached_tp_m9_gaze_mat == null:
				_cached_tp_m9_gaze_mat = StandardMaterial3D.new()
				if ResourceLoader.exists(TP_M9_GAZE_TEX):
					var gt := load(TP_M9_GAZE_TEX) as Texture2D
					_cached_tp_m9_gaze_mat.albedo_texture = gt
					_cached_tp_m9_gaze_mat.emission_enabled = true
					_cached_tp_m9_gaze_mat.emission_texture = gt
					_cached_tp_m9_gaze_mat.emission_energy_multiplier = 0.22
				_cached_tp_m9_gaze_mat.metallic = 0.30
				_cached_tp_m9_gaze_mat.roughness = 0.28
			var mi := MeshInstance3D.new()
			mi.mesh = b_mesh
			mi.material_override = _cached_tp_m9_gaze_mat
			mi.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			mi.scale = Vector3(1.24, 1.24, 1.24)
			mi.position = Vector3(0.0, 0.0, -0.044)
			holder.add_child(mi)
	elif clamped == 1 and ResourceLoader.exists(TP_M9_PBR_FBX):
		var m9_scn := load(TP_M9_PBR_FBX) as PackedScene
		if m9_scn != null:
			if _cached_tp_m9_pbr_mat == null:
				_cached_tp_m9_pbr_mat = StandardMaterial3D.new()
				if ResourceLoader.exists(TP_M9_PBR_TEX_DIR + "M9_BaseColor.png"):
					_cached_tp_m9_pbr_mat.albedo_texture = load(TP_M9_PBR_TEX_DIR + "M9_BaseColor.png") as Texture2D
				_cached_tp_m9_pbr_mat.albedo_color = Color(1.25, 1.25, 1.25)
				if ResourceLoader.exists(TP_M9_PBR_TEX_DIR + "M9_Metallic.png"):
					_cached_tp_m9_pbr_mat.metallic = 0.42
					_cached_tp_m9_pbr_mat.metallic_texture = load(TP_M9_PBR_TEX_DIR + "M9_Metallic.png") as Texture2D
				if ResourceLoader.exists(TP_M9_PBR_TEX_DIR + "M9_Roughness.png"):
					_cached_tp_m9_pbr_mat.roughness = 0.65
					_cached_tp_m9_pbr_mat.roughness_texture = load(TP_M9_PBR_TEX_DIR + "M9_Roughness.png") as Texture2D
			var inst := m9_scn.instantiate() as Node3D
			for m_node in inst.find_children("*", "MeshInstance3D", true, false):
				(m_node as MeshInstance3D).material_override = _cached_tp_m9_pbr_mat
			inst.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			inst.scale = Vector3(1.24, 1.24, 1.24)
			inst.position = Vector3(0.014, 0.0, 0.008)
			holder.add_child(inst)
	elif ResourceLoader.exists(TP_M9_SET_GLB):
		var set_names: Array[String] = ["M9 Bayonet BLUE_0", "M9 Bayonet GOLD_1", "M9 Bayonet GRADIENT_2", "M9 Bayonet SIMPLE_3"]
		var target_name: String = set_names[clampi(clamped - 2, 0, set_names.size() - 1)]
		var glb_scn := load(TP_M9_SET_GLB) as PackedScene
		if glb_scn != null:
			var glb_root := glb_scn.instantiate() as Node3D
			var picked := glb_root.find_child(target_name, true, false) as Node3D
			if picked != null:
				var piv := Node3D.new()
				piv.basis = Basis(Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0)).scaled(Vector3(0.095, 0.095, 0.095))
				piv.position = Vector3(0.0, 0.018, -0.024)
				for sub in picked.get_children():
					if sub is MeshInstance3D:
						var dup := (sub as MeshInstance3D).duplicate() as MeshInstance3D
						dup.position = Vector3(0.0, -0.31 if clamped >= 4 else 0.0, 0.0)
						if dup.mesh != null and dup.mesh.get_surface_count() > 0:
							var orig_mat := dup.mesh.surface_get_material(0)
							if orig_mat is StandardMaterial3D:
								var sm := (orig_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
								var col := sm.albedo_color
								var luma := col.r * 0.3 + col.g * 0.59 + col.b * 0.11
								if luma < 0.06:
									sm.albedo_color = Color(0.14, 0.15, 0.17)
									sm.metallic = 0.15
									sm.roughness = 0.58
								else:
									sm.metallic = minf(sm.metallic, 0.45)
									sm.roughness = clampf(sm.roughness, 0.22, 0.38)
									sm.emission_enabled = true
									sm.emission = col
									sm.emission_energy_multiplier = 0.12
								dup.set_surface_override_material(0, sm)
						piv.add_child(dup)
				holder.add_child(piv)
			glb_root.free()

	_set_layer_1_recursive(holder, true)


static func update_third_person_weapon(
	rig_dict: Dictionary,
	weapon_id: int,
	holding_knife: bool,
	knife_skin_id: int = 0,
	printstream: bool = false,
	hide_all: bool = false
) -> void:
	var w_rig: Dictionary = rig_dict.get("weapon_rig", {})
	if w_rig.is_empty():
		return
	var usps := w_rig.get("usps", null) as Node3D
	var deagle := w_rig.get("deagle", null) as Node3D
	var shotgun := w_rig.get("shotgun", null) as Node3D
	var knife := w_rig.get("knife", null) as Node3D
	if usps == null or not is_instance_valid(usps):
		return

	if hide_all:
		usps.visible = false
		if deagle != null: deagle.visible = false
		if shotgun != null: shotgun.visible = false
		if knife != null: knife.visible = false
		return

	if holding_knife:
		_ensure_tp_knife_skin(w_rig, knife_skin_id)
		usps.visible = false
		if deagle != null: deagle.visible = false
		if shotgun != null: shotgun.visible = false
		if knife != null: knife.visible = true
		return

	if knife != null:
		knife.visible = false

	if weapon_id == GameState.WeaponType.DEAGLE:
		_ensure_tp_deagle_built(w_rig)
		usps.visible = false
		if deagle != null: deagle.visible = true
		if shotgun != null: shotgun.visible = false
	elif weapon_id == GameState.WeaponType.SHOTGUN:
		_ensure_tp_shotgun_built(w_rig)
		usps.visible = false
		if deagle != null: deagle.visible = false
		if shotgun != null: shotgun.visible = true
	else:
		usps.visible = true
		if deagle != null: deagle.visible = false
		if shotgun != null: shotgun.visible = false
		var usps_mi := w_rig.get("usps_mesh", null) as MeshInstance3D
		if usps_mi != null and usps_mi.mesh != null:
			if printstream:
				if _cached_tp_usps_ps_mat == null:
					var orig := usps_mi.mesh.surface_get_material(0)
					if orig is StandardMaterial3D:
						_cached_tp_usps_ps_mat = (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
						_cached_tp_usps_ps_mat.albedo_color = Color(2.4, 2.45, 2.55)
						_cached_tp_usps_ps_mat.roughness = 0.22
						_cached_tp_usps_ps_mat.metallic = 0.25
				usps_mi.set_surface_override_material(0, _cached_tp_usps_ps_mat)
			else:
				usps_mi.set_surface_override_material(0, null)
