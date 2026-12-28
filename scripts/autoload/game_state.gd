extends Node

signal video_settings_changed
signal audio_settings_changed
signal controls_changed
signal crosshair_settings_changed
signal voice_settings_changed

enum Role {
	SHOOTER = 0,
	ENTITY = 1,
}

enum GameMode {
	CLASSIC_DUEL = 0,
	TAG_PILLA = 1,
	HOT_POTATO = 2,
	COOP_BEACONS = 3,
	BLACKOUT = 4,
	ONE_BULLET = 5,
	CURSED_HILL = 6,
	BLACKOUT_TAG = 7,
}

const MODE_NAMES: Array[String] = [
	"Duelo Clásico",
	"Pilla-Pilla",
	"Patata Caliente",
	"Cooperativo: Balizas",
	"Apagón",
	"Una Bala",
	"Zona Maldita",
	"Apagón: Pilla-Pilla",
]

enum MatchPhase {
	LOBBY = 0,
	FREEZE_TIME = 1,
	LIVE = 2,
	ROUND_END = 3,
	MATCH_END = 4,
}

enum EntitySelectMode {
	RANDOM_EACH_ROUND = 0,
	HOST_CHOSEN = 1,
}

enum EntityGazeMode {
	CLASSIC_STARE = 0,
	HARD_FREEZE_2S = 1,
	EASY_SLOW_100 = 2,
	NONE_UNSTOPPABLE = 3,
}

enum TransportMode {
	NONE = 0,
	ENET_LOCAL = 1,
	STEAM = 2,
	SOLO_PRACTICE = 3,
}

enum WeaponType {
	USPS = 0,
	DEAGLE = 1,
	SHOTGUN = 2,
}

const WEAPON_DEFS: Array[Dictionary] = [
	{
		"id": 0,
		"name": "USP-S",
		"body_dmg": 20,
		"head_dmg": 50,
		"mag_size": 12,
		"fire_cd": 0.20,
		"reload_time": 1.65,
		"pellets": 1,
		"spread_mult": 1.0,
		"recoil_deg": 1.15,
		"sfx": "pistol",
	},
	{
		"id": 1,
		"name": "Desert Eagle",
		"body_dmg": 45,
		"head_dmg": 100,
		"mag_size": 7,
		"fire_cd": 0.42,
		"reload_time": 2.10,
		"pellets": 1,
		"spread_mult": 1.25,
		"recoil_deg": 3.4,
		"sfx": "deagle",
	},
	{
		"id": 2,
		"name": "Escopeta Pump",
		"body_dmg": 12,
		"head_dmg": 22,
		"mag_size": 4,
		"fire_cd": 0.78,
		"reload_time": 2.25,
		"pellets": 7,
		"spread_mult": 4.2,
		"recoil_deg": 4.2,
		"sfx": "shotgun",
	},
]

const CROSSHAIR_COLORS: Array[Dictionary] = [
	{"name": "Verde CS2", "color": Color(0.22, 1.0, 0.45)},
	{"name": "Cian Neón", "color": Color(0.22, 0.92, 1.0)},
	{"name": "Blanco", "color": Color(1.0, 1.0, 1.0)},
	{"name": "Amarillo", "color": Color(1.0, 0.90, 0.18)},
	{"name": "Rojo", "color": Color(1.0, 0.22, 0.26)},
	{"name": "Magenta", "color": Color(1.0, 0.30, 0.88)},
]

const KNIFE_SKINS: Array[Dictionary] = [
	{"id": 0, "name": "M9 Bayonet · Sparkling Gaze"},
	{"id": 1, "name": "M9 Bayonet · Clásico PBR"},
	{"id": 2, "name": "M9 Bayonet · Doppler Azul"},
	{"id": 3, "name": "M9 Bayonet · Oro (Gold)"},
	{"id": 4, "name": "M9 Bayonet · Crimson Red"},
	{"id": 5, "name": "M9 Bayonet · Acero Táctico"},
]

const SETTINGS_PATH: String = "user://settings.cfg"
const MAX_PLAYERS: int = 6
const ENTITY_ROUNDS_TO_WIN: int = 5
const FREEZE_TIME_SECONDS: float = 3.0
const ROUND_TIME_SECONDS: float = 90.0
const TAG_ROUND_TIME_SECONDS: float = 75.0
const HOT_POTATO_TIME_SECONDS: float = 40.0
const COOP_BEACONS_TIME_SECONDS: float = 120.0
const COOP_BEACONS_TOTAL: int = 5
const COOP_BEACON_CHARGE_TIME: float = 3.0
const COOP_REVIVE_TIME: float = 2.0
const CURSED_HILL_GOAL_SECONDS: float = 25.0
const CURSED_HILL_ROTATE_SECONDS: float = 20.0
const LAST_SHOOTER_TIME_CAP: float = 25.0
const ROUND_END_DELAY: float = 4.0
const TAG_FREEZE_DURATION: float = 2.0
const TAG_FREEZE_COOLDOWN: float = 2.0
const ENTITY_GAZE_SLOW_MPS: float = 2.5 # 2.5 m/s * 40 = 100 u/s speed penalty in Fácil mode

# CS2-style unit conversion for HUD speedometer (1m/s * 40 = ~250 u/s run speed)
const SPEED_DISPLAY_MULTIPLIER: float = 40.0

# Local user preferences (persisted in user://settings.cfg)
var mouse_sensitivity: float = 0.0022
var viewmodel_fov: float = 62.0
var gamepad_sensitivity: float = 2.6
var gamepad_deadzone: float = 0.14
var gamepad_invert_y: bool = false
var gamepad_vibration: bool = true
var weapon_printstream_skin: bool = false
var knife_skin_id: int = 0
var saved_shooter_skin: int = 0
var saved_entity_skin: int = 0
var saved_glove_skin: int = 0

# Audio volumes (0.0 .. 1.0 linear, persisted in user://settings.cfg)
var sfx_volume: float = 0.85
var music_volume: float = 0.45
var voice_volume: float = 1.0
var voice_mode: int = 0 # 0 = Push-to-Talk [V], 1 = Voz abierta, 2 = Silenciado
var voice_proximity: bool = true

# CS2-style Crosshair Editor preferences (persisted in user://settings.cfg)
var crosshair_color_idx: int = 0
var crosshair_size: float = 7.0
var crosshair_thickness: float = 2.0
var crosshair_gap: float = 4.0
var crosshair_dot: bool = false
var crosshair_dynamic: bool = true

# Video & performance preferences (0 = Unlimited FPS)
var fps_limit: int = 0
var vsync_enabled: bool = false
var show_fps_counter: bool = true
var fullscreen_enabled: bool = false
# Graphics quality preferences (for running smoothly on any PC, including Intel HD iGPUs!)
var graphics_preset: int = 3 # 0 = Ultra-Bajo (iGPU), 1 = Bajo, 2 = Medio, 3 = Alto, 4 = Personalizado
var msaa_mode: int = 1       # 0 = OFF, 1 = 2x, 2 = 4x
var render_scale: float = 1.0 # 0.50 .. 1.0
var shadows_enabled: bool = true
var glow_enabled: bool = true
var dynamic_lights_enabled: bool = true
var potato_shading: bool = false
var lobby_3d_enabled: bool = true
var auto_low_spec_applied: bool = false

const REBINDABLE_ACTIONS: Array[Dictionary] = [
	{"action": &"move_forward", "label": "Avanzar", "type": "key", "default": KEY_W},
	{"action": &"move_back", "label": "Retroceder", "type": "key", "default": KEY_S},
	{"action": &"move_left", "label": "Izquierda", "type": "key", "default": KEY_A},
	{"action": &"move_right", "label": "Derecha", "type": "key", "default": KEY_D},
	{"action": &"jump", "label": "Saltar / Bhop", "type": "key", "default": KEY_SPACE},
	{"action": &"crouch", "label": "Agacharse", "type": "key", "default": KEY_CTRL},
	{"action": &"fire", "label": "Disparar / Pillar", "type": "mouse", "default": MOUSE_BUTTON_LEFT},
	{"action": &"reload", "label": "Recargar", "type": "key", "default": KEY_R},
	{"action": &"use_ability", "label": "Habilidad", "type": "key", "default": KEY_E},
	{"action": &"toggle_flashlight", "label": "Linterna", "type": "mouse", "default": MOUSE_BUTTON_RIGHT},
	{"action": &"inspect_weapon", "label": "Inspeccionar arma", "type": "key", "default": KEY_F},
	{"action": &"ping_3d", "label": "Ping 3D rápido", "type": "key", "default": KEY_Z},
	{"action": &"voice_ptt", "label": "Hablar (Voz PTT)", "type": "key", "default": KEY_V},
	{"action": &"scoreboard", "label": "Marcador", "type": "key", "default": KEY_TAB},
]

# Match configuration (set by host, synced to clients)
var game_mode: int = GameMode.CLASSIC_DUEL
var rounds_to_win: int = 5
var round_duration_seconds: int = 90
var entity_gaze_mode: int = EntityGazeMode.CLASSIC_STARE
var entity_select_mode: int = EntitySelectMode.RANDOM_EACH_ROUND
var chosen_entity_peer_id: int = 0
var selected_map_id: int = 0
var entity_count: int = 1
var selected_weapon: int = WeaponType.USPS
var bot_fill_count: int = 0
var mut_low_gravity: bool = false
var mut_hyper_speed: bool = false
var mut_fast_abilities: bool = false
var mut_big_heads: bool = false

# Live match state
var current_phase: int = MatchPhase.LOBBY
var current_round: int = 0
var phase_timer: float = 0.0
var is_last_shooter_alert: bool = false
var tag_freeze_remaining: float = 0.0
var tag_freeze_cooldown: float = 0.0
var mode_objective_text: String = ""
var mode_objective_progress: float = -1.0
var blackout_xray_on: bool = true


func _ready() -> void:
	_setup_input_actions()
	_setup_audio_buses()
	var had_saved := load_user_settings()
	if not had_saved:
		_auto_configure_for_hardware()
	apply_video_settings()
	apply_audio_settings()


func is_low_end_gpu_detected() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	var method := RenderingServer.get_current_rendering_method().to_lower()
	if method == "gl_compatibility":
		return true
	for kw in [
		"intel(r) hd", "intel hd", "hd graphics", "intel(r) uhd", "uhd graphics",
		"gma ", "mesa intel", "llvmpipe", "softpipe", "swiftshader", "microsoft basic",
		"radeon(tm) graphics", "vega 3", "vega 6", "vega 8",
		"geforce gt ", "geforce 6", "geforce 7", "geforce 8", "geforce 9", "quadro nvs"
	]:
		if gpu.contains(kw):
			return true
	return false


func get_renderer_summary() -> String:
	if DisplayServer.get_name() == "headless":
		return "Headless"
	var gpu := RenderingServer.get_video_adapter_name()
	if gpu.is_empty():
		gpu = "GPU desconocida"
	var method := RenderingServer.get_current_rendering_method()
	var api := "OpenGL 3 (Compat)" if method == "gl_compatibility" else ("Vulkan Mobile" if method == "mobile" else "Vulkan Forward+")
	return "%s · %s" % [gpu, api]


func _auto_configure_for_hardware() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	var method := RenderingServer.get_current_rendering_method().to_lower()
	var is_very_old := (method == "gl_compatibility")
	for kw in ["intel(r) hd", "intel hd", "hd graphics", "gma ", "llvmpipe", "softpipe", "swiftshader", "microsoft basic"]:
		if gpu.contains(kw):
			is_very_old = true
			break
	if is_very_old:
		auto_low_spec_applied = true
		set_graphics_preset(0) # Ultra-Bajo (PC Patata / Intel HD)
		return
	if is_low_end_gpu_detected():
		auto_low_spec_applied = true
		set_graphics_preset(1) # Bajo (iGPU moderna)


func get_default_round_duration(mode: int = -1) -> int:
	var m := game_mode if mode < 0 else mode
	match m:
		GameMode.TAG_PILLA, GameMode.BLACKOUT_TAG:
			return int(TAG_ROUND_TIME_SECONDS)
		GameMode.HOT_POTATO:
			return int(HOT_POTATO_TIME_SECONDS)
		GameMode.COOP_BEACONS:
			return int(COOP_BEACONS_TIME_SECONDS)
		GameMode.ONE_BULLET:
			return 65
		GameMode.CURSED_HILL:
			return 120
		_:
			return int(ROUND_TIME_SECONDS)


func get_effective_round_duration(mode: int = -1) -> float:
	if round_duration_seconds >= 15:
		return float(clampi(round_duration_seconds, 15, 300))
	return float(get_default_round_duration(mode))


func get_default_entity_gaze_mode(mode: int = -1) -> int:
	var m := game_mode if mode < 0 else mode
	if is_chase_speed_mode(m):
		return EntityGazeMode.HARD_FREEZE_2S
	return EntityGazeMode.CLASSIC_STARE


func _setup_audio_buses() -> void:
	for bname in [&"SFX", &"Music", &"Voice"]:
		if AudioServer.get_bus_index(bname) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, &"Master")


func apply_audio_settings() -> void:
	_setup_audio_buses()
	var sfx_idx := AudioServer.get_bus_index(&"SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, sfx_volume <= 0.005)
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(sfx_volume, 0.001)))
	var mus_idx := AudioServer.get_bus_index(&"Music")
	if mus_idx >= 0:
		AudioServer.set_bus_mute(mus_idx, music_volume <= 0.005)
		AudioServer.set_bus_volume_db(mus_idx, linear_to_db(maxf(music_volume, 0.001)))
	var vox_idx := AudioServer.get_bus_index(&"Voice")
	if vox_idx >= 0:
		AudioServer.set_bus_mute(vox_idx, voice_volume <= 0.005)
		AudioServer.set_bus_volume_db(vox_idx, linear_to_db(maxf(voice_volume, 0.001)))
	audio_settings_changed.emit()


func set_voice_volume(v: float) -> void:
	voice_volume = clampf(v, 0.0, 1.5)
	apply_audio_settings()
	voice_settings_changed.emit()
	save_user_settings()


func get_weapon_def(weapon_id: int = -1) -> Dictionary:
	var wid := selected_weapon if weapon_id < 0 else weapon_id
	return WEAPON_DEFS[clampi(wid, 0, WEAPON_DEFS.size() - 1)]


func get_crosshair_color() -> Color:
	return CROSSHAIR_COLORS[clampi(crosshair_color_idx, 0, CROSSHAIR_COLORS.size() - 1)]["color"]


func get_match_options_dict() -> Dictionary:
	return {
		"entity_count": entity_count,
		"selected_weapon": selected_weapon,
		"bot_fill_count": bot_fill_count,
		"mut_low_gravity": mut_low_gravity,
		"mut_hyper_speed": mut_hyper_speed,
		"mut_fast_abilities": mut_fast_abilities,
		"mut_big_heads": mut_big_heads,
	}


func apply_match_options_dict(opts: Dictionary) -> void:
	entity_count = clampi(int(opts.get("entity_count", 1)), 1, 2)
	selected_weapon = clampi(int(opts.get("selected_weapon", 0)), 0, WEAPON_DEFS.size() - 1)
	bot_fill_count = clampi(int(opts.get("bot_fill_count", 0)), 0, 5)
	mut_low_gravity = bool(opts.get("mut_low_gravity", false))
	mut_hyper_speed = bool(opts.get("mut_hyper_speed", false))
	mut_fast_abilities = bool(opts.get("mut_fast_abilities", false))
	mut_big_heads = bool(opts.get("mut_big_heads", false))


func set_sfx_volume(v: float) -> void:
	sfx_volume = clampf(v, 0.0, 1.0)
	apply_audio_settings()
	save_user_settings()


func set_music_volume(v: float) -> void:
	music_volume = clampf(v, 0.0, 1.0)
	apply_audio_settings()
	save_user_settings()


func load_user_settings() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return false
	mouse_sensitivity = clampf(float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity)), 0.0005, 0.006)
	viewmodel_fov = clampf(float(cfg.get_value("controls", "viewmodel_fov", viewmodel_fov)), 54.0, 78.0)
	gamepad_sensitivity = clampf(float(cfg.get_value("controls", "gamepad_sensitivity", gamepad_sensitivity)), 0.8, 6.5)
	gamepad_deadzone = clampf(float(cfg.get_value("controls", "gamepad_deadzone", gamepad_deadzone)), 0.05, 0.35)
	gamepad_invert_y = bool(cfg.get_value("controls", "gamepad_invert_y", gamepad_invert_y))
	gamepad_vibration = bool(cfg.get_value("controls", "gamepad_vibration", gamepad_vibration))
	weapon_printstream_skin = bool(cfg.get_value("loadout", "weapon_printstream_skin", weapon_printstream_skin))
	knife_skin_id = clampi(int(cfg.get_value("loadout", "knife_skin_id", 0)), 0, KNIFE_SKINS.size() - 1)
	saved_shooter_skin = clampi(int(cfg.get_value("loadout", "shooter_skin", 0)), 0, CharacterCatalog.SHOOTER_SKINS.size() - 1)
	saved_entity_skin = clampi(int(cfg.get_value("loadout", "entity_skin", 0)), 0, CharacterCatalog.ENTITY_SKINS.size() - 1)
	saved_glove_skin = clampi(int(cfg.get_value("loadout", "glove_skin", 0)), 0, CharacterCatalog.GLOVE_SKINS.size() - 1)
	fps_limit = clampi(int(cfg.get_value("video", "fps_limit", 0)), 0, 1000)
	vsync_enabled = bool(cfg.get_value("video", "vsync_enabled", false))
	show_fps_counter = bool(cfg.get_value("video", "show_fps_counter", true))
	fullscreen_enabled = bool(cfg.get_value("video", "fullscreen_enabled", false))
	var has_v2 := bool(cfg.get_value("graphics", "schema_v2", false))
	if has_v2:
		graphics_preset = clampi(int(cfg.get_value("graphics", "preset", 3)), 0, 4)
	else:
		# Migrate legacy v1 presets (0=Bajo, 1=Medio, 2=Alto, 3=Personalizado) -> v2 (+1)
		var old_p := clampi(int(cfg.get_value("graphics", "preset", 2)), 0, 3)
		graphics_preset = old_p + 1
	msaa_mode = clampi(int(cfg.get_value("graphics", "msaa_mode", 1)), 0, 2)
	render_scale = clampf(float(cfg.get_value("graphics", "render_scale", 1.0)), 0.50, 1.0)
	shadows_enabled = bool(cfg.get_value("graphics", "shadows_enabled", true))
	glow_enabled = bool(cfg.get_value("graphics", "glow_enabled", true))
	dynamic_lights_enabled = bool(cfg.get_value("graphics", "dynamic_lights_enabled", graphics_preset >= 2))
	potato_shading = bool(cfg.get_value("graphics", "potato_shading", graphics_preset == 0))
	lobby_3d_enabled = bool(cfg.get_value("graphics", "lobby_3d_enabled", graphics_preset != 0))
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", 0.85)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", 0.45)), 0.0, 1.0)
	voice_volume = clampf(float(cfg.get_value("audio", "voice_volume", 1.0)), 0.0, 1.5)
	voice_mode = clampi(int(cfg.get_value("audio", "voice_mode", 0)), 0, 2)
	voice_proximity = bool(cfg.get_value("audio", "voice_proximity", true))
	crosshair_color_idx = clampi(int(cfg.get_value("crosshair", "color_idx", 0)), 0, CROSSHAIR_COLORS.size() - 1)
	crosshair_size = clampf(float(cfg.get_value("crosshair", "size", 7.0)), 3.0, 16.0)
	crosshair_thickness = clampf(float(cfg.get_value("crosshair", "thickness", 2.0)), 1.0, 5.0)
	crosshair_gap = clampf(float(cfg.get_value("crosshair", "gap", 4.0)), 0.0, 14.0)
	crosshair_dot = bool(cfg.get_value("crosshair", "dot", false))
	crosshair_dynamic = bool(cfg.get_value("crosshair", "dynamic", true))

	# Restore saved custom keybinds
	for spec in REBINDABLE_ACTIONS:
		var act: StringName = spec["action"]
		var k_key := str(act)
		if cfg.has_section_key("keybinds", k_key):
			var raw: String = str(cfg.get_value("keybinds", k_key, ""))
			var parts := raw.split(":")
			if parts.size() == 2 and parts[1].is_valid_int():
				var code := int(parts[1])
				var ev: InputEvent = null
				if parts[0] == "key":
					var kev := InputEventKey.new()
					kev.physical_keycode = code as Key
					ev = kev
				elif parts[0] == "mouse":
					var mev := InputEventMouseButton.new()
					mev.button_index = code as MouseButton
					ev = mev
				if ev != null:
					_apply_primary_bind(act, ev)
	return true


func save_user_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "viewmodel_fov", viewmodel_fov)
	cfg.set_value("controls", "gamepad_sensitivity", gamepad_sensitivity)
	cfg.set_value("controls", "gamepad_deadzone", gamepad_deadzone)
	cfg.set_value("controls", "gamepad_invert_y", gamepad_invert_y)
	cfg.set_value("controls", "gamepad_vibration", gamepad_vibration)
	cfg.set_value("loadout", "weapon_printstream_skin", weapon_printstream_skin)
	cfg.set_value("loadout", "knife_skin_id", knife_skin_id)
	cfg.set_value("loadout", "shooter_skin", saved_shooter_skin)
	cfg.set_value("loadout", "entity_skin", saved_entity_skin)
	cfg.set_value("loadout", "glove_skin", saved_glove_skin)
	cfg.set_value("video", "fps_limit", fps_limit)
	cfg.set_value("video", "vsync_enabled", vsync_enabled)
	cfg.set_value("video", "show_fps_counter", show_fps_counter)
	cfg.set_value("video", "fullscreen_enabled", fullscreen_enabled)
	cfg.set_value("graphics", "schema_v2", true)
	cfg.set_value("graphics", "preset", graphics_preset)
	cfg.set_value("graphics", "msaa_mode", msaa_mode)
	cfg.set_value("graphics", "render_scale", render_scale)
	cfg.set_value("graphics", "shadows_enabled", shadows_enabled)
	cfg.set_value("graphics", "glow_enabled", glow_enabled)
	cfg.set_value("graphics", "dynamic_lights_enabled", dynamic_lights_enabled)
	cfg.set_value("graphics", "potato_shading", potato_shading)
	cfg.set_value("graphics", "lobby_3d_enabled", lobby_3d_enabled)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "music_volume", music_volume)
	cfg.set_value("audio", "voice_volume", voice_volume)
	cfg.set_value("audio", "voice_mode", voice_mode)
	cfg.set_value("audio", "voice_proximity", voice_proximity)
	cfg.set_value("crosshair", "color_idx", crosshair_color_idx)
	cfg.set_value("crosshair", "size", crosshair_size)
	cfg.set_value("crosshair", "thickness", crosshair_thickness)
	cfg.set_value("crosshair", "gap", crosshair_gap)
	cfg.set_value("crosshair", "dot", crosshair_dot)
	cfg.set_value("crosshair", "dynamic", crosshair_dynamic)

	for spec in REBINDABLE_ACTIONS:
		var act: StringName = spec["action"]
		var ev := get_primary_action_event(act)
		if ev is InputEventKey:
			var kc: int = int((ev as InputEventKey).physical_keycode)
			if kc == 0:
				kc = int((ev as InputEventKey).keycode)
			cfg.set_value("keybinds", str(act), "key:%d" % kc)
		elif ev is InputEventMouseButton:
			cfg.set_value("keybinds", str(act), "mouse:%d" % int((ev as InputEventMouseButton).button_index))
	cfg.save(SETTINGS_PATH)


func apply_video_settings() -> void:
	# 0 = completely uncapped FPS; any positive integer caps Engine.max_fps internally
	Engine.max_fps = maxi(0, fps_limit)

	var vp := get_viewport()
	if vp != null:
		var msaa_enum := Viewport.MSAA_DISABLED
		if msaa_mode == 1:
			msaa_enum = Viewport.MSAA_2X
		elif msaa_mode >= 2:
			msaa_enum = Viewport.MSAA_4X
		vp.msaa_3d = msaa_enum
		vp.scaling_3d_scale = clampf(render_scale, 0.50, 1.0)
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.mesh_lod_threshold = 4.0 if potato_shading else (2.0 if graphics_preset <= 1 else 1.0)
		# Zero positional lights in Stare Duel 3D cast shadows -> disable unused 4096x4096 shadow atlas (~64 MB VRAM!)
		vp.positional_shadow_atlas_size = 0
		vp.positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED
		vp.positional_shadow_atlas_quad_1 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED
		vp.positional_shadow_atlas_quad_2 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED
		vp.positional_shadow_atlas_quad_3 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_DISABLED

	if DisplayServer.get_name() != "headless":
		var dir_shd_size := 512 if not shadows_enabled else (1024 if graphics_preset <= 2 else 2048)
		RenderingServer.directional_shadow_atlas_set_size(dir_shd_size, true)
		var mode := DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
		DisplayServer.window_set_vsync_mode(mode)
		var target_win_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen_enabled else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != target_win_mode:
			DisplayServer.window_set_mode(target_win_mode)

	video_settings_changed.emit()


func set_graphics_preset(preset_idx: int) -> void:
	graphics_preset = clampi(preset_idx, 0, 3)
	match graphics_preset:
		0: # Ultra-Bajo (PC Patata / Intel HD integrados)
			msaa_mode = 0
			render_scale = 0.55
			shadows_enabled = false
			glow_enabled = false
			dynamic_lights_enabled = false
			potato_shading = true
			lobby_3d_enabled = false
		1: # Bajo (Portátil / iGPU moderna)
			msaa_mode = 0
			render_scale = 0.70
			shadows_enabled = false
			glow_enabled = false
			dynamic_lights_enabled = false
			potato_shading = false
			lobby_3d_enabled = true
		2: # Medio (Equilibrado)
			msaa_mode = 1
			render_scale = 0.85
			shadows_enabled = true
			glow_enabled = false
			dynamic_lights_enabled = true
			potato_shading = false
			lobby_3d_enabled = true
		3: # Alto (Máxima calidad)
			msaa_mode = 2
			render_scale = 1.0
			shadows_enabled = true
			glow_enabled = true
			dynamic_lights_enabled = true
			potato_shading = false
			lobby_3d_enabled = true
	apply_video_settings()
	save_user_settings()


func set_msaa_mode(mode_idx: int) -> void:
	msaa_mode = clampi(mode_idx, 0, 2)
	graphics_preset = 4
	apply_video_settings()
	save_user_settings()


func set_render_scale(scale_val: float) -> void:
	render_scale = clampf(scale_val, 0.50, 1.0)
	graphics_preset = 4
	apply_video_settings()
	save_user_settings()


func set_shadows_enabled(enabled: bool) -> void:
	shadows_enabled = enabled
	graphics_preset = 4
	apply_video_settings()
	save_user_settings()


func set_glow_enabled(enabled: bool) -> void:
	glow_enabled = enabled
	graphics_preset = 4
	apply_video_settings()
	save_user_settings()


func set_dynamic_lights_enabled(enabled: bool) -> void:
	dynamic_lights_enabled = enabled
	graphics_preset = 4
	apply_video_settings()
	save_user_settings()


func set_potato_shading(enabled: bool) -> void:
	potato_shading = enabled
	graphics_preset = 4
	apply_video_settings()
	save_user_settings()


func set_lobby_3d_enabled(enabled: bool) -> void:
	lobby_3d_enabled = enabled
	graphics_preset = 4
	apply_video_settings()
	save_user_settings()


func set_fps_limit(new_limit: int) -> void:
	fps_limit = 0 if new_limit <= 0 else clampi(new_limit, 30, 500)
	apply_video_settings()
	save_user_settings()


func set_vsync_enabled(enabled: bool) -> void:
	vsync_enabled = enabled
	apply_video_settings()
	save_user_settings()


func set_show_fps_counter(enabled: bool) -> void:
	show_fps_counter = enabled
	video_settings_changed.emit()
	save_user_settings()


func set_fullscreen_enabled(enabled: bool) -> void:
	fullscreen_enabled = enabled
	apply_video_settings()
	save_user_settings()


func _setup_input_actions() -> void:
	_ensure_key_action(&"move_forward", [KEY_W])
	_ensure_key_action(&"move_back", [KEY_S])
	_ensure_key_action(&"move_left", [KEY_A])
	_ensure_key_action(&"move_right", [KEY_D])
	_ensure_key_action(&"jump", [KEY_SPACE])
	_ensure_mouse_action(&"jump", [MOUSE_BUTTON_WHEEL_DOWN])
	_ensure_key_action(&"crouch", [KEY_CTRL])
	_ensure_mouse_action(&"fire", [MOUSE_BUTTON_LEFT])
	_ensure_key_action(&"reload", [KEY_R])
	_ensure_key_action(&"use_ability", [KEY_E, KEY_Q])
	_ensure_mouse_action(&"toggle_flashlight", [MOUSE_BUTTON_RIGHT])
	_ensure_key_action(&"toggle_flashlight", [KEY_L])
	_ensure_key_action(&"scoreboard", [KEY_TAB])
	_ensure_key_action(&"pause_menu", [KEY_ESCAPE])
	_ensure_key_action(&"inspect_weapon", [KEY_F])
	_ensure_key_action(&"debug_toggle_role", [KEY_G])
	_ensure_key_action(&"weapon_primary", [KEY_1])
	_ensure_key_action(&"weapon_knife", [KEY_2])
	_ensure_key_action(&"ping_3d", [KEY_Z])
	_ensure_mouse_action(&"ping_3d", [MOUSE_BUTTON_MIDDLE])
	_ensure_key_action(&"chat_open", [KEY_T])
	_ensure_key_action(&"voice_ptt", [KEY_V])
	_ensure_all_gamepad_bindings()


func _ensure_all_gamepad_bindings() -> void:
	# Left Stick movement (360 analog, clean deadzone)
	_ensure_joy_axis_action(&"move_forward", JOY_AXIS_LEFT_Y, -1.0, 0.16)
	_ensure_joy_axis_action(&"move_back", JOY_AXIS_LEFT_Y, 1.0, 0.16)
	_ensure_joy_axis_action(&"move_left", JOY_AXIS_LEFT_X, -1.0, 0.16)
	_ensure_joy_axis_action(&"move_right", JOY_AXIS_LEFT_X, 1.0, 0.16)
	# Pro FPS + Bumper-Jumper buttons (Xbox / PlayStation / Switch / Steam Deck)
	_ensure_joy_button_action(&"jump", [JOY_BUTTON_A, JOY_BUTTON_LEFT_SHOULDER])
	_ensure_joy_button_action(&"crouch", [JOY_BUTTON_B, JOY_BUTTON_LEFT_STICK])
	_ensure_joy_axis_action(&"fire", JOY_AXIS_TRIGGER_RIGHT, 1.0, 0.35)
	_ensure_joy_button_action(&"reload", [JOY_BUTTON_X])
	_ensure_joy_button_action(&"use_ability", [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_Y])
	_ensure_joy_axis_action(&"toggle_flashlight", JOY_AXIS_TRIGGER_LEFT, 1.0, 0.35)
	_ensure_joy_button_action(&"toggle_flashlight", [JOY_BUTTON_DPAD_UP])
	_ensure_joy_button_action(&"weapon_primary", [JOY_BUTTON_DPAD_LEFT])
	_ensure_joy_button_action(&"weapon_knife", [JOY_BUTTON_DPAD_RIGHT])
	_ensure_joy_button_action(&"ping_3d", [JOY_BUTTON_RIGHT_STICK])
	_ensure_joy_button_action(&"scoreboard", [JOY_BUTTON_BACK])
	_ensure_joy_button_action(&"pause_menu", [JOY_BUTTON_START])
	_ensure_joy_button_action(&"debug_toggle_role", [JOY_BUTTON_DPAD_DOWN])


func _ensure_joy_button_action(action_name: StringName, buttons: Array[JoyButton]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for btn in buttons:
		var ev := InputEventJoypadButton.new()
		ev.button_index = btn
		if not _action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)


func _ensure_joy_axis_action(action_name: StringName, axis: JoyAxis, axis_val: float, deadzone: float = 0.2) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, deadzone)
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = axis_val
	if not _action_has_event(action_name, ev):
		InputMap.action_add_event(action_name, ev)


func rumble_gamepad(weak: float, strong: float, duration: float) -> void:
	if not gamepad_vibration:
		return
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	Input.start_joy_vibration(pads[0], clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), clampf(duration, 0.02, 0.6))


func get_connected_gamepad_name() -> String:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return ""
	return Input.get_joy_name(pads[0])


func _ensure_key_action(action_name: StringName, keys: Array[Key]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		if not _action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)


func _ensure_mouse_action(action_name: StringName, buttons: Array[MouseButton]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for btn in buttons:
		var ev := InputEventMouseButton.new()
		ev.button_index = btn
		if not _action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)


func _action_has_event(action_name: StringName, target: InputEvent) -> bool:
	for existing in InputMap.action_get_events(action_name):
		if existing.is_match(target):
			return true
	return false


func _apply_primary_bind(action_name: StringName, new_event: InputEvent) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	InputMap.action_erase_events(action_name)
	InputMap.action_add_event(action_name, new_event)
	# Always preserve mouse-wheel-down secondary bhop bind for jump!
	if action_name == &"jump":
		var wheel_ev := InputEventMouseButton.new()
		wheel_ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
		if not _action_has_event(action_name, wheel_ev):
			InputMap.action_add_event(action_name, wheel_ev)
	elif action_name == &"toggle_flashlight":
		var l_ev := InputEventKey.new()
		l_ev.physical_keycode = KEY_L
		if not _action_has_event(action_name, l_ev):
			InputMap.action_add_event(action_name, l_ev)
	# Always preserve full gamepad bindings when rebinding keyboard/mouse keys!
	_ensure_all_gamepad_bindings()


func rebind_action_event(action_name: StringName, raw_event: InputEvent) -> bool:
	var clean_ev: InputEvent = null
	if raw_event is InputEventKey:
		var kev := raw_event as InputEventKey
		var kc := kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
		if kc == KEY_NONE or kc == KEY_ESCAPE:
			return false
		var copy_k := InputEventKey.new()
		copy_k.physical_keycode = kc
		clean_ev = copy_k
	elif raw_event is InputEventMouseButton:
		var mev := raw_event as InputEventMouseButton
		var copy_m := InputEventMouseButton.new()
		copy_m.button_index = mev.button_index
		clean_ev = copy_m
	else:
		return false
	_apply_primary_bind(action_name, clean_ev)
	save_user_settings()
	controls_changed.emit()
	return true


func reset_default_keybinds() -> void:
	for spec in REBINDABLE_ACTIONS:
		var act: StringName = spec["action"]
		if str(spec["type"]) == "mouse":
			var mev := InputEventMouseButton.new()
			mev.button_index = int(spec["default"]) as MouseButton
			_apply_primary_bind(act, mev)
		else:
			var kev := InputEventKey.new()
			kev.physical_keycode = int(spec["default"]) as Key
			_apply_primary_bind(act, kev)
	save_user_settings()
	controls_changed.emit()


func get_primary_action_event(action_name: StringName) -> InputEvent:
	if not InputMap.has_action(action_name):
		return null
	var evs := InputMap.action_get_events(action_name)
	if evs.is_empty():
		return null
	return evs[0]


func get_action_key_label(action_name: StringName) -> String:
	var ev := get_primary_action_event(action_name)
	if ev == null:
		return "---"
	if ev is InputEventKey:
		var kev := ev as InputEventKey
		var kc := kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
		match kc:
			KEY_SPACE: return "Espacio"
			KEY_CTRL: return "Ctrl"
			KEY_SHIFT: return "Shift"
			KEY_ALT: return "Alt"
			KEY_TAB: return "Tab"
			_: return OS.get_keycode_string(kc)
	if ev is InputEventMouseButton:
		match (ev as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: return "Click Izq"
			MOUSE_BUTTON_RIGHT: return "Click Der"
			MOUSE_BUTTON_MIDDLE: return "Click Rueda"
			MOUSE_BUTTON_WHEEL_UP: return "Rueda Arriba"
			MOUSE_BUTTON_WHEEL_DOWN: return "Rueda Abajo"
			MOUSE_BUTTON_XBUTTON1: return "Ratón Lateral 1"
			MOUSE_BUTTON_XBUTTON2: return "Ratón Lateral 2"
			_: return "Ratón %d" % int((ev as InputEventMouseButton).button_index)
	return ev.as_text()


func get_mode_name(mode_id: int = -1) -> String:
	var idx := game_mode if mode_id < 0 else mode_id
	return MODE_NAMES[clampi(idx, 0, MODE_NAMES.size() - 1)]


func is_chase_speed_mode(mode_id: int = -1) -> bool:
	var m := game_mode if mode_id < 0 else mode_id
	return m == GameMode.TAG_PILLA or m == GameMode.HOT_POTATO or m == GameMode.BLACKOUT_TAG


func does_entity_win_at_five(mode_id: int = -1) -> bool:
	var m := game_mode if mode_id < 0 else mode_id
	return m == GameMode.CLASSIC_DUEL or m == GameMode.BLACKOUT or m == GameMode.ONE_BULLET or m == GameMode.CURSED_HILL


func is_no_shoot_mode(mode_id: int = -1) -> bool:
	var m := game_mode if mode_id < 0 else mode_id
	return m == GameMode.TAG_PILLA or m == GameMode.HOT_POTATO or m == GameMode.BLACKOUT_TAG


func is_blackout_mode(mode_id: int = -1) -> bool:
	var m := game_mode if mode_id < 0 else mode_id
	return m == GameMode.BLACKOUT or m == GameMode.BLACKOUT_TAG


func is_deep_blackout_mode(mode_id: int = -1) -> bool:
	var m := game_mode if mode_id < 0 else mode_id
	return m == GameMode.BLACKOUT_TAG


func is_tag_rules_mode(mode_id: int = -1) -> bool:
	var m := game_mode if mode_id < 0 else mode_id
	return m == GameMode.TAG_PILLA or m == GameMode.BLACKOUT_TAG


func role_to_label(role: int) -> String:
	return "EL ENTE" if role == Role.ENTITY else "PISTOLERO"
