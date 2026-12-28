extends Control

## Fortnite-style Live 3D Character Lobby & Main Menu for Stare Duel 3D:
## - Live 3D stage behind transparent glass UI showing up to 3 squad characters on illuminated pedestals
## - Interactive 360-degree drag-to-rotate on the hero + instant Agent/Entity 3D preview toggle
## - Top Navigation Bar: JUGAR (Squad Lobby) | TAQUILLA (Zoomed 3D Locker) | MULTIJUGADOR (Steam & LAN)
## - Clean 'i' mode rules modal + 2-tab Settings Modal (Gráficos y FPS | Controles y Teclas)

const LobbyStage3DScript := preload("res://scripts/ui/lobby_stage_3d.gd")
const LOBBY_MUSIC_PATH: String = "res://assets/audio/Azure_Tide.mp3"


class CrosshairPreviewBox extends Control:
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.08, 0.11, 0.96), true)
		var grid_col := Color(0.16, 0.22, 0.30, 0.35)
		for x in range(16, int(size.x), 16):
			draw_line(Vector2(x, 0), Vector2(x, size.y), grid_col, 1.0)
		for y in range(16, int(size.y), 16):
			draw_line(Vector2(0, y), Vector2(size.x, y), grid_col, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.24, 0.36, 0.50, 0.8), false, 1.5)
		var c := size * 0.5
		var gap := GameState.crosshair_gap
		var length := GameState.crosshair_size
		var thick := GameState.crosshair_thickness
		var col := GameState.get_crosshair_color()
		for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var p1: Vector2 = c + dir * gap
			var p2: Vector2 = c + dir * (gap + length)
			draw_line(p1, p2, Color(0, 0, 0, 0.85), thick + 2.0)
			draw_line(p1, p2, col, thick)
		if GameState.crosshair_dot:
			draw_circle(c, maxf(1.5, thick * 0.75) + 0.9, Color(0, 0, 0, 0.85))
			draw_circle(c, maxf(1.5, thick * 0.75), col)

var _stage_3d: SubViewportContainer
var _low_spec_bg: TextureRect
var _low_spec_pill: PanelContainer
var _lobby_music_player: AudioStreamPlayer
var _active_page: int = 0 # 0 = JUGAR, 1 = TAQUILLA, 2 = MULTIJUGADOR
var _preview_as_entity: bool = false
var _active_net_tab: int = 1 # 0 = LAN, 1 = STEAM

# Top Navigation
var _nav_play_btn: Button
var _nav_locker_btn: Button
var _nav_multi_btn: Button
var _live_fps_lbl: Label

# Pages
var _page_play: Control
var _page_locker: Control
var _page_multi: Control

# Play Page Controls
var _name_edit: LineEdit
var _players_header_lbl: Label
var _players_list_vbox: VBoxContainer
var _preview_toggle_btn: Button
var _quick_invite_btn: Button
var _quick_multi_btn: Button
var _disconnect_btn: Button
var _game_mode_opt: OptionButton
var _mode_info_dialog: AcceptDialog
var _map_opt: OptionButton
var _map_random_note: Label
var _rounds_spin: SpinBox
var _round_dur_spin: SpinBox
var _gaze_mode_opt: OptionButton
var _entity_mode_opt: OptionButton
var _entity_player_opt: OptionButton
var _entity_player_row: HBoxContainer
var _advanced_rules_btn: Button
var _rules_overlay: ColorRect
var _weapon_choice_opt: OptionButton
var _entity_count_opt: OptionButton
var _bot_fill_spin: SpinBox
var _mut_grav_chk: CheckButton
var _mut_speed_chk: CheckButton
var _mut_ab_chk: CheckButton
var _mut_heads_chk: CheckButton
var _hero_play_btn: Button
var _debug_btn: Button
var _solo_secondary_btn: Button

# Locker Page Controls
var _shooter_skin_opt: OptionButton
var _glove_skin_opt: OptionButton
var _entity_skin_opt: OptionButton
var _weapon_skin_opt: OptionButton
var _knife_skin_opt: OptionButton
var _shooter_ability_lbl: Label
var _entity_ability_lbl: Label
var _locker_view_agent_btn: Button
var _locker_view_entity_btn: Button

# Multiplayer Page Controls
var _tab_lan_btn: Button
var _tab_steam_btn: Button
var _lan_box: VBoxContainer
var _steam_box: VBoxContainer
var _ip_edit: LineEdit
var _port_spin: SpinBox
var _enet_host_btn: Button
var _enet_join_btn: Button
var _steam_status_lbl: Label
var _steam_host_btn: Button
var _steam_invite_btn: Button
var _steam_copy_btn: Button
var _steam_lobby_id_edit: LineEdit
var _steam_join_btn: Button

# Status & Modals
var _status_lbl: Label
var _settings_overlay: ColorRect
var _sens_slider: HSlider
var _sens_val_lbl: Label
var _vfov_slider: HSlider
var _vfov_val_lbl: Label
var _pad_status_lbl: Label
var _pad_sens_slider: HSlider
var _pad_sens_lbl: Label
var _pad_dz_slider: HSlider
var _pad_dz_lbl: Label
var _pad_inv_chk: CheckButton
var _pad_vib_chk: CheckButton
var _xhair_preview: CrosshairPreviewBox
var _xhair_color_opt: OptionButton
var _xhair_size_slider: HSlider
var _xhair_thick_slider: HSlider
var _xhair_gap_slider: HSlider
var _xhair_dot_chk: CheckButton
var _xhair_dyn_chk: CheckButton
var _voice_mode_opt: OptionButton
var _voice_prox_chk: CheckButton
var _voice_vol_slider: HSlider
var _voice_vol_lbl: Label
var _video_sync_cb: Callable
var _audio_sync_cb: Callable
var _controls_sync_cb: Callable
var _steam_invite_overlay: ColorRect
var _steam_invite_lobby_lbl: Label
var _steam_overlay_status_lbl: Label
var _steam_overlay_open_btn: Button
var _steam_friends_search: LineEdit
var _steam_friends_list_vbox: VBoxContainer
var _steam_friends_count_lbl: Label
var _steam_friends_cache: Array[Dictionary] = []
var _steam_invited_ids: Dictionary = {}
var _steam_invite_accept_dialog: ConfirmationDialog
var _pending_invite_lobby_id: int = 0

var _updating_ui: bool = false
var _refresh_queued: bool = false
var _preview_knife_in_locker: bool = false
var _fps_accum: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

	NetworkManager.players_updated.connect(_queue_refresh_lobby_ui)
	NetworkManager.settings_updated.connect(_queue_refresh_lobby_ui)
	NetworkManager.status_message.connect(_on_status_message)
	NetworkManager.connection_failed.connect(_on_status_message)
	NetworkManager.steam_lobby_ready.connect(_on_steam_lobby_ready)
	NetworkManager.steam_invite_received.connect(_on_steam_invite_received)
	GameState.video_settings_changed.connect(_on_video_settings_changed)
	GameState.audio_settings_changed.connect(_on_audio_settings_changed)
	GameState.controls_changed.connect(_on_controls_changed)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)

	_setup_lobby_music()
	_set_net_tab(1 if NetworkManager.is_steam_ready() else 0)
	_set_page(0)
	_refresh_lobby_ui()


func _exit_tree() -> void:
	if NetworkManager.players_updated.is_connected(_queue_refresh_lobby_ui):
		NetworkManager.players_updated.disconnect(_queue_refresh_lobby_ui)
	if NetworkManager.settings_updated.is_connected(_queue_refresh_lobby_ui):
		NetworkManager.settings_updated.disconnect(_queue_refresh_lobby_ui)
	if NetworkManager.status_message.is_connected(_on_status_message):
		NetworkManager.status_message.disconnect(_on_status_message)
	if NetworkManager.connection_failed.is_connected(_on_status_message):
		NetworkManager.connection_failed.disconnect(_on_status_message)
	if NetworkManager.steam_lobby_ready.is_connected(_on_steam_lobby_ready):
		NetworkManager.steam_lobby_ready.disconnect(_on_steam_lobby_ready)
	if NetworkManager.steam_invite_received.is_connected(_on_steam_invite_received):
		NetworkManager.steam_invite_received.disconnect(_on_steam_invite_received)
	if GameState.video_settings_changed.is_connected(_on_video_settings_changed):
		GameState.video_settings_changed.disconnect(_on_video_settings_changed)
	if GameState.audio_settings_changed.is_connected(_on_audio_settings_changed):
		GameState.audio_settings_changed.disconnect(_on_audio_settings_changed)
	if GameState.controls_changed.is_connected(_on_controls_changed):
		GameState.controls_changed.disconnect(_on_controls_changed)
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)


func _setup_lobby_music() -> void:
	_lobby_music_player = AudioStreamPlayer.new()
	_lobby_music_player.name = "LobbyMusicPlayer"
	_lobby_music_player.bus = &"Music"
	add_child(_lobby_music_player)
	if ResourceLoader.exists(LOBBY_MUSIC_PATH):
		var st := load(LOBBY_MUSIC_PATH) as AudioStream
		if st != null:
			if st is AudioStreamMP3:
				(st as AudioStreamMP3).loop = true
			_lobby_music_player.stream = st
			if visible:
				_lobby_music_player.play()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if _stage_3d != null:
			_stage_3d.set_stage_active(visible)
		if _lobby_music_player != null and _lobby_music_player.stream != null:
			if visible:
				if not _lobby_music_player.playing:
					_lobby_music_player.play()
			else:
				_lobby_music_player.stop()
		if visible:
			_queue_refresh_lobby_ui()
		else:
			# Close any floating Window popups & modal overlays so they never trap input over live 3D gameplay!
			if _mode_info_dialog != null:
				_mode_info_dialog.hide()
			if _steam_invite_accept_dialog != null:
				_steam_invite_accept_dialog.hide()
			if _settings_overlay != null:
				_settings_overlay.visible = false
			if _rules_overlay != null:
				_rules_overlay.visible = false
			if _steam_invite_overlay != null:
				_steam_invite_overlay.visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_fps_accum += delta
	if _fps_accum >= 0.25:
		_fps_accum = 0.0
		if _live_fps_lbl != null:
			var fps := Engine.get_frames_per_second()
			var cap_txt := "∞" if GameState.fps_limit == 0 else str(GameState.fps_limit)
			_live_fps_lbl.text = "%d FPS · CAP %s" % [fps, cap_txt]
			_live_fps_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.62) if fps >= 90 else (UiTheme.COL_AMBER if fps >= 50 else UiTheme.COL_CRIMSON))


func _on_video_settings_changed() -> void:
	if _video_sync_cb.is_valid():
		_video_sync_cb.call()
	_sync_low_spec_lobby_backdrop()


func _sync_low_spec_lobby_backdrop() -> void:
	var use_3d := GameState.lobby_3d_enabled
	if _low_spec_bg != null:
		_low_spec_bg.visible = not use_3d
	if _low_spec_pill != null:
		_low_spec_pill.visible = (not use_3d) and (_active_page != 2)
	if use_3d and visible:
		_update_3d_squad()


func _on_audio_settings_changed() -> void:
	if _audio_sync_cb.is_valid():
		_audio_sync_cb.call()


func _on_controls_changed() -> void:
	if _controls_sync_cb.is_valid():
		_controls_sync_cb.call()
	_refresh_gamepad_settings_ui()
	_update_ability_previews()


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	_refresh_gamepad_settings_ui()


func _refresh_gamepad_settings_ui() -> void:
	if _pad_status_lbl == null:
		return
	var pad_name := GameState.get_connected_gamepad_name()
	if pad_name.is_empty():
		_pad_status_lbl.text = "● Sin mando detectado · Conecta cualquier mando Xbox / PlayStation / USB o Bluetooth para usarlo al instante."
		_pad_status_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	else:
		_pad_status_lbl.text = "● 🎮 Mando conectado: %s" % pad_name
		_pad_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.62))
	_pad_sens_slider.set_value_no_signal(GameState.gamepad_sensitivity)
	_pad_sens_lbl.text = "%.1f" % GameState.gamepad_sensitivity
	_pad_dz_slider.set_value_no_signal(GameState.gamepad_deadzone)
	_pad_dz_lbl.text = "%d%%" % int(round(GameState.gamepad_deadzone * 100.0))
	_pad_vib_chk.set_pressed_no_signal(GameState.gamepad_vibration)
	_pad_inv_chk.set_pressed_no_signal(GameState.gamepad_invert_y)
	if _sens_slider != null:
		_sens_slider.set_value_no_signal(GameState.mouse_sensitivity)
		if _sens_val_lbl != null:
			_sens_val_lbl.text = "%.4f" % GameState.mouse_sensitivity
	if _vfov_slider != null:
		_vfov_slider.set_value_no_signal(GameState.viewmodel_fov)
		if _vfov_val_lbl != null:
			_vfov_val_lbl.text = "%d°" % int(GameState.viewmodel_fov)


func _build_ui() -> void:
	# 0. Zero-GPU-cost dark tactical gradient backdrop (active when Lobby 3D is OFF in Ultra-Bajo mode!)
	_low_spec_bg = TextureRect.new()
	_low_spec_bg.name = "LowSpecBackdrop"
	_low_spec_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_low_spec_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low_spec_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var g_bg := GradientTexture2D.new()
	g_bg.width = 4
	g_bg.height = 128
	g_bg.fill_from = Vector2(0.0, 0.0)
	g_bg.fill_to = Vector2(0.0, 1.0)
	var bg_grad := Gradient.new()
	bg_grad.colors = PackedColorArray([Color(0.025, 0.036, 0.068, 1.0), Color(0.012, 0.016, 0.030, 1.0)])
	g_bg.gradient = bg_grad
	_low_spec_bg.texture = g_bg
	_low_spec_bg.visible = not GameState.lobby_3d_enabled
	add_child(_low_spec_bg)

	# 1. Live Fortnite-Style 3D Squad Stage Background
	_stage_3d = LobbyStage3DScript.new()
	_stage_3d.name = "LobbyStage3D"
	add_child(_stage_3d)

	# Compact optional pill in center when Lobby 3D is OFF so player knows why & can toggle in 1 click
	_low_spec_pill = UiTheme.make_glass_card(Color(0.24, 0.88, 1.0, 0.45), 2, 16, 10)
	_low_spec_pill.anchor_left = 0.5
	_low_spec_pill.anchor_right = 0.5
	_low_spec_pill.anchor_top = 0.5
	_low_spec_pill.anchor_bottom = 0.5
	_low_spec_pill.offset_left = -190
	_low_spec_pill.offset_right = 190
	_low_spec_pill.offset_top = -36
	_low_spec_pill.offset_bottom = 36
	var pill_v := VBoxContainer.new()
	pill_v.alignment = BoxContainer.ALIGNMENT_CENTER
	pill_v.add_theme_constant_override("separation", 6)
	_low_spec_pill.add_child(pill_v)
	var pill_lbl := Label.new()
	pill_lbl.text = "MODO RENDIMIENTO · FONDO 3D DESACTIVADO"
	pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill_lbl.add_theme_font_size_override("font_size", 11)
	pill_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	pill_v.add_child(pill_lbl)
	var pill_btn := Button.new()
	pill_btn.text = "Activar vista 3D en Lobby"
	pill_btn.custom_minimum_size = Vector2(180, 24)
	pill_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(pill_btn, "subtle", 11)
	pill_btn.pressed.connect(func() -> void: GameState.set_lobby_3d_enabled(true))
	pill_v.add_child(pill_btn)
	_low_spec_pill.visible = not GameState.lobby_3d_enabled
	add_child(_low_spec_pill)

	# Subtle top & bottom gradient scrims for crisp readability (MOUSE_FILTER_IGNORE so 360 drag works!)
	var top_scrim := TextureRect.new()
	top_scrim.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_scrim.custom_minimum_size = Vector2(0, 110)
	top_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g_top := GradientTexture2D.new()
	g_top.width = 4
	g_top.height = 64
	g_top.fill_from = Vector2(0.0, 0.0)
	g_top.fill_to = Vector2(0.0, 1.0)
	var gt := Gradient.new()
	gt.colors = PackedColorArray([Color(0.015, 0.018, 0.032, 0.88), Color(0.015, 0.018, 0.032, 0.0)])
	g_top.gradient = gt
	top_scrim.texture = g_top
	top_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(top_scrim)

	var bot_scrim := TextureRect.new()
	bot_scrim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_scrim.offset_top = -120
	bot_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g_bot := GradientTexture2D.new()
	g_bot.width = 4
	g_bot.height = 64
	g_bot.fill_from = Vector2(0.0, 1.0)
	g_bot.fill_to = Vector2(0.0, 0.0)
	var gb := Gradient.new()
	gb.colors = PackedColorArray([Color(0.012, 0.015, 0.026, 0.85), Color(0.012, 0.015, 0.026, 0.0)])
	g_bot.gradient = gb
	bot_scrim.texture = g_bot
	bot_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(bot_scrim)

	# 2. Main Transparent UI Shell (passes center mouse clicks through to 3D stage!)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_theme_constant_override("separation", 10)
	margin.add_child(root_vbox)

	# ==========================================================================
	# TOP NAVIGATION BAR (FORTNITE-STYLE)
	# ==========================================================================
	var nav_bar := PanelContainer.new()
	nav_bar.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.032, 0.038, 0.060, 0.82), Color(0.22, 0.28, 0.40, 0.72), 12, 18, 9, 2))
	root_vbox.add_child(nav_bar)

	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 14)
	nav_bar.add_child(nav_row)

	# Brand Left
	var brand_box := HBoxContainer.new()
	brand_box.add_theme_constant_override("separation", 10)
	nav_row.add_child(brand_box)

	var brand_bar := ColorRect.new()
	brand_bar.color = UiTheme.COL_CRIMSON
	brand_bar.custom_minimum_size = Vector2(4, 30)
	brand_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand_box.add_child(brand_bar)

	var brand_lbl := Label.new()
	brand_lbl.text = "STARE DUEL 3D"
	brand_lbl.add_theme_font_size_override("font_size", 22)
	brand_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_MAIN)
	brand_box.add_child(brand_lbl)

	# Center Navigation Tabs (JUGAR | TAQUILLA | MULTIJUGADOR)
	var nav_spacer_l := Control.new()
	nav_spacer_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_row.add_child(nav_spacer_l)

	var nav_tabs := HBoxContainer.new()
	nav_tabs.add_theme_constant_override("separation", 8)
	nav_row.add_child(nav_tabs)

	_nav_play_btn = Button.new()
	_nav_play_btn.text = "JUGAR"
	_nav_play_btn.custom_minimum_size = Vector2(128, 36)
	_nav_play_btn.pressed.connect(func() -> void: _set_page(0))
	nav_tabs.add_child(_nav_play_btn)

	_nav_locker_btn = Button.new()
	_nav_locker_btn.text = "TAQUILLA"
	_nav_locker_btn.custom_minimum_size = Vector2(138, 36)
	_nav_locker_btn.pressed.connect(func() -> void: _set_page(1))
	nav_tabs.add_child(_nav_locker_btn)

	_nav_multi_btn = Button.new()
	_nav_multi_btn.text = "MULTIJUGADOR"
	_nav_multi_btn.custom_minimum_size = Vector2(162, 36)
	_nav_multi_btn.pressed.connect(func() -> void: _set_page(2))
	nav_tabs.add_child(_nav_multi_btn)

	var nav_spacer_r := Control.new()
	nav_spacer_r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_row.add_child(nav_spacer_r)

	# Right Utility Pills (FPS + Settings + Quit)
	var fps_pill := PanelContainer.new()
	fps_pill.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.05, 0.065, 0.095, 0.90), Color(0.20, 0.30, 0.42, 0.7), 6, 10, 5, 1))
	nav_row.add_child(fps_pill)

	_live_fps_lbl = Label.new()
	_live_fps_lbl.text = "--- FPS"
	_live_fps_lbl.add_theme_font_size_override("font_size", 11)
	_live_fps_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.62))
	fps_pill.add_child(_live_fps_lbl)

	var settings_btn := Button.new()
	settings_btn.text = "⚙ AJUSTES"
	settings_btn.custom_minimum_size = Vector2(114, 36)
	UiTheme.style_button(settings_btn, "accent", 12)
	settings_btn.pressed.connect(func() -> void:
		_on_video_settings_changed()
		_on_controls_changed()
		_settings_overlay.visible = true
	)
	nav_row.add_child(settings_btn)

	var quit_btn := Button.new()
	quit_btn.text = "✕"
	quit_btn.tooltip_text = "Salir del juego"
	quit_btn.custom_minimum_size = Vector2(38, 36)
	UiTheme.style_button(quit_btn, "danger", 14)
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	nav_row.add_child(quit_btn)

	# ==========================================================================
	# CENTER STAGE CONTENT AREA (TRANSPARENT STACK OF 3 PAGES)
	# ==========================================================================
	var content_stack := Control.new()
	content_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(content_stack)

	_build_play_page(content_stack)
	_build_locker_page(content_stack)
	_build_multi_page(content_stack)

	# ==========================================================================
	# COMPACT BOTTOM STATUS STRIP
	# ==========================================================================
	var footer_panel := PanelContainer.new()
	footer_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.025, 0.030, 0.048, 0.78), Color(0.18, 0.22, 0.32, 0.65), 8, 14, 6, 1))
	root_vbox.add_child(footer_panel)

	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 12)
	footer_panel.add_child(foot_row)

	_status_lbl = Label.new()
	_status_lbl.text = "Listo. Personaliza tu escuadrón en Taquilla, invita por Steam o entra directo a jugar."
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	foot_row.add_child(_status_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = "Arrastra en el centro para girar el personaje 360°"
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN.lightened(0.1))
	foot_row.add_child(hint_lbl)

	# Mode Info Dialog
	_mode_info_dialog = AcceptDialog.new()
	_mode_info_dialog.title = "Reglas del modo de juego"
	add_child(_mode_info_dialog)

	# Settings Modal
	_build_settings_modal()

	# Advanced Match Rules, Weapons, Bots & Mutators Modal
	_build_rules_modal()

	# In-Game Steam Friends Invite Modal & Incoming Invite Accept Dialog
	_build_steam_invite_modal()


# ==============================================================================
# PAGE 0: JUGAR — FORTNITE-STYLE OPEN 3D SQUAD LOBBY
# ==============================================================================
func _build_play_page(parent: Control) -> void:
	_page_play = Control.new()
	_page_play.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_page_play)

	# --- BOTTOM-LEFT: COMPACT SQUAD & PROFILE GLASS CARD ---
	var left_card := UiTheme.make_glass_card(Color(0.22, 0.34, 0.48, 0.85), 2, 16, 14)
	left_card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	left_card.offset_left = 0
	left_card.offset_right = 315
	left_card.offset_top = -318
	left_card.offset_bottom = 0
	_page_play.add_child(left_card)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 9)
	left_card.add_child(lv)

	var roster_hdr := UiTheme.make_section_header("ESCUADRÓN · 1 / 6", UiTheme.COL_AMBER)
	_players_header_lbl = roster_hdr.get_child(1) as Label
	lv.add_child(roster_hdr)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 8)
	lv.add_child(name_row)
	var n_lbl := Label.new()
	n_lbl.text = "Nick:"
	n_lbl.add_theme_font_size_override("font_size", 12)
	n_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	name_row.add_child(n_lbl)
	_name_edit = LineEdit.new()
	_name_edit.text = NetworkManager.local_player_name
	_name_edit.max_length = 18
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.custom_minimum_size = Vector2(0, 30)
	UiTheme.style_input(_name_edit)
	_name_edit.text_changed.connect(func(new_t: String) -> void:
		NetworkManager.local_player_name = new_t.strip_edges() if not new_t.strip_edges().is_empty() else "Jugador"
		_update_3d_squad()
	)
	name_row.add_child(_name_edit)

	var sq_scroll := ScrollContainer.new()
	sq_scroll.custom_minimum_size = Vector2(0, 146)
	sq_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(sq_scroll)

	_players_list_vbox = VBoxContainer.new()
	_players_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_players_list_vbox.add_theme_constant_override("separation", 4)
	sq_scroll.add_child(_players_list_vbox)

	var squad_btns := HBoxContainer.new()
	squad_btns.add_theme_constant_override("separation", 6)
	lv.add_child(squad_btns)

	_quick_multi_btn = Button.new()
	_quick_multi_btn.text = "🌐 SALA STEAM / LAN"
	_quick_multi_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quick_multi_btn.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_button(_quick_multi_btn, "accent", 12)
	_quick_multi_btn.pressed.connect(func() -> void: _set_page(2))
	squad_btns.add_child(_quick_multi_btn)

	_quick_invite_btn = Button.new()
	_quick_invite_btn.text = "Invitar"
	_quick_invite_btn.custom_minimum_size = Vector2(78, 34)
	UiTheme.style_button(_quick_invite_btn, "subtle", 12)
	_quick_invite_btn.pressed.connect(_open_steam_invite_modal)
	_quick_invite_btn.visible = false
	squad_btns.add_child(_quick_invite_btn)

	_disconnect_btn = Button.new()
	_disconnect_btn.text = "Salir"
	_disconnect_btn.custom_minimum_size = Vector2(68, 34)
	UiTheme.style_button(_disconnect_btn, "danger", 12)
	_disconnect_btn.pressed.connect(func() -> void: NetworkManager.disconnect_session())
	_disconnect_btn.visible = false
	squad_btns.add_child(_disconnect_btn)

	# --- BOTTOM-CENTER: FLOATING STAGE PREVIEW TOGGLE ---
	var center_pill := PanelContainer.new()
	center_pill.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	center_pill.offset_left = -132
	center_pill.offset_right = 132
	center_pill.offset_top = -46
	center_pill.offset_bottom = -4
	center_pill.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.032, 0.038, 0.060, 0.80), Color(0.24, 0.34, 0.48, 0.72), 20, 10, 5, 1))
	_page_play.add_child(center_pill)

	var cp_row := HBoxContainer.new()
	cp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cp_row.add_theme_constant_override("separation", 8)
	center_pill.add_child(cp_row)

	_preview_toggle_btn = Button.new()
	_preview_toggle_btn.text = "👁 VER MI ENTE EN 3D"
	_preview_toggle_btn.custom_minimum_size = Vector2(190, 28)
	UiTheme.style_button(_preview_toggle_btn, "subtle", 11)
	_preview_toggle_btn.pressed.connect(func() -> void:
		_preview_as_entity = not _preview_as_entity
		_stage_3d.reset_hero_rotation()
		_update_preview_buttons()
		_update_3d_squad()
	)
	cp_row.add_child(_preview_toggle_btn)

	var recenter_btn := Button.new()
	recenter_btn.text = "↺"
	recenter_btn.tooltip_text = "Centrar personaje"
	recenter_btn.custom_minimum_size = Vector2(32, 28)
	UiTheme.style_button(recenter_btn, "subtle", 12)
	recenter_btn.pressed.connect(func() -> void: _stage_3d.reset_hero_rotation())
	cp_row.add_child(recenter_btn)

	# --- BOTTOM-RIGHT: ICONIC FORTNITE MODE & PLAY STACK ---
	var right_stack := VBoxContainer.new()
	right_stack.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_stack.offset_left = -362
	right_stack.offset_right = 0
	right_stack.offset_top = -470
	right_stack.offset_bottom = 0
	right_stack.alignment = BoxContainer.ALIGNMENT_END
	right_stack.add_theme_constant_override("separation", 10)
	_page_play.add_child(right_stack)

	var rules_card := UiTheme.make_glass_card(UiTheme.COL_CRIMSON, 3, 16, 14)
	right_stack.add_child(rules_card)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 9)
	rules_card.add_child(rv)

	rv.add_child(UiTheme.make_section_header("MODO Y MAPA", UiTheme.COL_CRIMSON))

	# Mode selector + 'i' info button
	var gmode_row := HBoxContainer.new()
	gmode_row.add_theme_constant_override("separation", 6)
	rv.add_child(gmode_row)
	var gmode_lbl := Label.new()
	gmode_lbl.text = "Modo:"
	gmode_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gmode_lbl.add_theme_font_size_override("font_size", 12)
	gmode_row.add_child(gmode_lbl)
	_game_mode_opt = OptionButton.new()
	_game_mode_opt.custom_minimum_size = Vector2(180, 32)
	UiTheme.style_input(_game_mode_opt)
	for mid in range(GameState.MODE_NAMES.size()):
		_game_mode_opt.add_item(GameState.MODE_NAMES[mid], mid)
	_game_mode_opt.selected = _game_mode_opt.get_item_index(GameState.game_mode)
	_game_mode_opt.item_selected.connect(_on_game_mode_changed)
	gmode_row.add_child(_game_mode_opt)

	var mode_info_btn := Button.new()
	mode_info_btn.text = "i"
	mode_info_btn.tooltip_text = "Cómo funciona este modo de juego"
	mode_info_btn.custom_minimum_size = Vector2(32, 32)
	UiTheme.style_button(mode_info_btn, "accent", 13)
	mode_info_btn.pressed.connect(_on_show_mode_info)
	gmode_row.add_child(mode_info_btn)

	# Map selector
	var map_row := HBoxContainer.new()
	map_row.add_theme_constant_override("separation", 8)
	rv.add_child(map_row)
	var map_lbl := Label.new()
	map_lbl.text = "Mapa:"
	map_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_lbl.add_theme_font_size_override("font_size", 12)
	map_row.add_child(map_lbl)
	_map_opt = OptionButton.new()
	_map_opt.custom_minimum_size = Vector2(218, 32)
	UiTheme.style_input(_map_opt)
	for m in ArenaBuilder.MAPS:
		_map_opt.add_item(str(m["name"]), int(m["id"]))
	_map_opt.selected = GameState.selected_map_id
	_map_opt.item_selected.connect(_on_map_changed)
	map_row.add_child(_map_opt)

	_map_random_note = Label.new()
	_map_random_note.text = "Este modo elige un mapa de parkour aleatorio distinto cada ronda online."
	_map_random_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	_map_random_note.add_theme_font_size_override("font_size", 11)
	_map_random_note.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	_map_random_note.visible = GameState.is_chase_speed_mode()
	rv.add_child(_map_random_note)

	# Rounds
	var rounds_row := HBoxContainer.new()
	rounds_row.add_theme_constant_override("separation", 8)
	rv.add_child(rounds_row)
	var rounds_lbl := Label.new()
	rounds_lbl.text = "Rondas para ganar:"
	rounds_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rounds_lbl.add_theme_font_size_override("font_size", 12)
	rounds_row.add_child(rounds_lbl)
	_rounds_spin = SpinBox.new()
	_rounds_spin.min_value = 1
	_rounds_spin.max_value = 30
	_rounds_spin.value = GameState.rounds_to_win
	_rounds_spin.custom_minimum_size = Vector2(92, 30)
	_rounds_spin.value_changed.connect(_on_rounds_changed)
	rounds_row.add_child(_rounds_spin)

	# Round duration (seconds)
	var dur_row := HBoxContainer.new()
	dur_row.add_theme_constant_override("separation", 8)
	rv.add_child(dur_row)
	var dur_lbl := Label.new()
	dur_lbl.text = "Duración de ronda:"
	dur_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dur_lbl.add_theme_font_size_override("font_size", 12)
	dur_row.add_child(dur_lbl)
	_round_dur_spin = SpinBox.new()
	_round_dur_spin.min_value = 15
	_round_dur_spin.max_value = 300
	_round_dur_spin.step = 5
	_round_dur_spin.suffix = " s"
	_round_dur_spin.value = GameState.round_duration_seconds
	_round_dur_spin.custom_minimum_size = Vector2(92, 30)
	_round_dur_spin.value_changed.connect(_on_round_duration_changed)
	dur_row.add_child(_round_dur_spin)

	# Entity Gaze Difficulty Mode (Fácil -100 u/s vs Difícil 2s freeze vs Clásico)
	var gaze_row := HBoxContainer.new()
	gaze_row.add_theme_constant_override("separation", 8)
	rv.add_child(gaze_row)
	var gaze_lbl := Label.new()
	gaze_lbl.text = "Mirada al Ente:"
	gaze_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gaze_lbl.add_theme_font_size_override("font_size", 12)
	gaze_row.add_child(gaze_lbl)
	_gaze_mode_opt = OptionButton.new()
	_gaze_mode_opt.add_item("Fácil (-100 u/s)", GameState.EntityGazeMode.EASY_SLOW_100)
	_gaze_mode_opt.add_item("Difícil (Congela 2s)", GameState.EntityGazeMode.HARD_FREEZE_2S)
	_gaze_mode_opt.add_item("Clásico (Al mirar)", GameState.EntityGazeMode.CLASSIC_STARE)
	_gaze_mode_opt.add_item("Sin efecto (Imparable)", GameState.EntityGazeMode.NONE_UNSTOPPABLE)
	_gaze_mode_opt.selected = _gaze_mode_opt.get_item_index(GameState.entity_gaze_mode)
	_gaze_mode_opt.custom_minimum_size = Vector2(180, 30)
	UiTheme.style_input(_gaze_mode_opt)
	_gaze_mode_opt.item_selected.connect(_on_gaze_mode_changed)
	gaze_row.add_child(_gaze_mode_opt)

	# Entity mode
	var emode_row := HBoxContainer.new()
	emode_row.add_theme_constant_override("separation", 8)
	rv.add_child(emode_row)
	var emode_lbl := Label.new()
	emode_lbl.text = "Ente:"
	emode_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	emode_lbl.add_theme_font_size_override("font_size", 12)
	emode_row.add_child(emode_lbl)
	_entity_mode_opt = OptionButton.new()
	_entity_mode_opt.add_item("Al azar cada ronda", GameState.EntitySelectMode.RANDOM_EACH_ROUND)
	_entity_mode_opt.add_item("Elegido por el Host", GameState.EntitySelectMode.HOST_CHOSEN)
	_entity_mode_opt.custom_minimum_size = Vector2(180, 30)
	UiTheme.style_input(_entity_mode_opt)
	_entity_mode_opt.item_selected.connect(_on_host_setting_changed)
	emode_row.add_child(_entity_mode_opt)

	# Specific Entity picker
	_entity_player_row = HBoxContainer.new()
	_entity_player_row.add_theme_constant_override("separation", 8)
	rv.add_child(_entity_player_row)
	var ep_lbl := Label.new()
	ep_lbl.text = "Jugador Ente:"
	ep_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ep_lbl.add_theme_font_size_override("font_size", 12)
	_entity_player_row.add_child(ep_lbl)
	_entity_player_opt = OptionButton.new()
	_entity_player_opt.custom_minimum_size = Vector2(180, 30)
	UiTheme.style_input(_entity_player_opt)
	_entity_player_opt.item_selected.connect(_on_host_setting_changed)
	_entity_player_row.add_child(_entity_player_opt)

	# Weapons, 1-2 Entities, AI Bots & Mutators Modal Button
	_advanced_rules_btn = Button.new()
	_advanced_rules_btn.text = "⚙ ARMAS, BOTS Y MUTADORES"
	_advanced_rules_btn.custom_minimum_size = Vector2(0, 32)
	UiTheme.style_button(_advanced_rules_btn, "accent", 11)
	_advanced_rules_btn.pressed.connect(func() -> void:
		_sync_rules_modal_ui()
		_rules_overlay.visible = true
	)
	rv.add_child(_advanced_rules_btn)

	# Secondary quick buttons (Debug Lab | Práctica Rápida)
	var quick_row := HBoxContainer.new()
	quick_row.add_theme_constant_override("separation", 8)
	right_stack.add_child(quick_row)

	_debug_btn = Button.new()
	_debug_btn.text = "DEBUG LAB"
	_debug_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_debug_btn.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_button(_debug_btn, "subtle", 12)
	_debug_btn.pressed.connect(func() -> void: NetworkManager.start_solo_practice(_name_edit.text, 3))
	quick_row.add_child(_debug_btn)

	_solo_secondary_btn = Button.new()
	_solo_secondary_btn.text = "CAMBIAR SKIN"
	_solo_secondary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_solo_secondary_btn.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_button(_solo_secondary_btn, "accent", 12)
	_solo_secondary_btn.pressed.connect(func() -> void: _set_page(1))
	quick_row.add_child(_solo_secondary_btn)

	# GIANT FORTNITE-STYLE GOLD PLAY BUTTON!
	_hero_play_btn = Button.new()
	_hero_play_btn.text = "▶  JUGAR AHORA"
	_hero_play_btn.custom_minimum_size = Vector2(0, 56)
	UiTheme.style_button(_hero_play_btn, "play_gold", 18)
	_hero_play_btn.pressed.connect(_on_hero_play_pressed)
	right_stack.add_child(_hero_play_btn)


# ==============================================================================
# PAGE 1: TAQUILLA — FORTNITE-STYLE ZOOMED 3D CHARACTER LOCKER
# ==============================================================================
func _build_locker_page(parent: Control) -> void:
	_page_locker = Control.new()
	_page_locker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_locker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page_locker.visible = false
	parent.add_child(_page_locker)

	var locker_card := UiTheme.make_glass_card(UiTheme.COL_CYAN, 3, 20, 18)
	locker_card.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	locker_card.offset_left = 0
	locker_card.offset_right = 435
	locker_card.offset_top = 8
	locker_card.offset_bottom = -8
	_page_locker.add_child(locker_card)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 9)
	locker_card.add_child(lv)

	lv.add_child(UiTheme.make_section_header("TAQUILLA DE PERSONAJES", UiTheme.COL_CYAN))

	# Preview Role Switcher
	var pv_row := HBoxContainer.new()
	pv_row.add_theme_constant_override("separation", 8)
	lv.add_child(pv_row)

	_locker_view_agent_btn = Button.new()
	_locker_view_agent_btn.text = "🔫 VER AGENTE"
	_locker_view_agent_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_locker_view_agent_btn.custom_minimum_size = Vector2(0, 32)
	_locker_view_agent_btn.pressed.connect(func() -> void:
		_preview_as_entity = false
		_update_preview_buttons()
		_update_3d_squad()
	)
	pv_row.add_child(_locker_view_agent_btn)

	_locker_view_entity_btn = Button.new()
	_locker_view_entity_btn.text = "👁 VER EL ENTE"
	_locker_view_entity_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_locker_view_entity_btn.custom_minimum_size = Vector2(0, 32)
	_locker_view_entity_btn.pressed.connect(func() -> void:
		_preview_as_entity = true
		_update_preview_buttons()
		_update_3d_squad()
	)
	pv_row.add_child(_locker_view_entity_btn)

	lv.add_child(UiTheme.make_divider())

	var locker_scroll := ScrollContainer.new()
	locker_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	locker_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(locker_scroll)

	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sv.add_theme_constant_override("separation", 8)
	locker_scroll.add_child(sv)

	# Shooter Agent selector + ability pill
	_shooter_skin_opt = _add_loadout_selector(sv, "AGENTE", UiTheme.COL_CYAN)
	for s in CharacterCatalog.SHOOTER_SKINS:
		_shooter_skin_opt.add_item(str(s["name"]), int(s["id"]))
	_shooter_skin_opt.selected = NetworkManager.local_shooter_skin
	_shooter_skin_opt.item_selected.connect(func(idx: int) -> void:
		_preview_as_entity = false
		_update_preview_buttons()
		_on_character_skin_changed(idx)
	)

	var s_ab_card := PanelContainer.new()
	s_ab_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.05, 0.08, 0.12, 0.90), UiTheme.COL_CYAN_DARK, 8, 10, 6, 1))
	sv.add_child(s_ab_card)
	_shooter_ability_lbl = Label.new()
	_shooter_ability_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_shooter_ability_lbl.add_theme_font_size_override("font_size", 11)
	_shooter_ability_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN.lightened(0.25))
	s_ab_card.add_child(_shooter_ability_lbl)

	# Gloves selector
	_glove_skin_opt = _add_loadout_selector(sv, "GUANTES", Color(1.0, 0.38, 0.72))
	for g in CharacterCatalog.GLOVE_SKINS:
		_glove_skin_opt.add_item(str(g["name"]), int(g["id"]))
	_glove_skin_opt.selected = NetworkManager.local_glove_skin
	_glove_skin_opt.item_selected.connect(_on_character_skin_changed)

	# Entity selector + ability pill
	_entity_skin_opt = _add_loadout_selector(sv, "EL ENTE", UiTheme.COL_CRIMSON)
	for e in CharacterCatalog.ENTITY_SKINS:
		_entity_skin_opt.add_item(str(e["name"]), int(e["id"]))
	_entity_skin_opt.selected = NetworkManager.local_entity_skin
	_entity_skin_opt.item_selected.connect(func(idx: int) -> void:
		_preview_as_entity = true
		_update_preview_buttons()
		_on_character_skin_changed(idx)
	)

	var e_ab_card := PanelContainer.new()
	e_ab_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.11, 0.04, 0.06, 0.90), UiTheme.COL_CRIMSON_DIM, 8, 10, 6, 1))
	sv.add_child(e_ab_card)
	_entity_ability_lbl = Label.new()
	_entity_ability_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_entity_ability_lbl.add_theme_font_size_override("font_size", 11)
	_entity_ability_lbl.add_theme_color_override("font_color", UiTheme.COL_CRIMSON.lightened(0.32))
	e_ab_card.add_child(_entity_ability_lbl)

	# Weapon skin selector
	_weapon_skin_opt = _add_loadout_selector(sv, "ACABADO USP-S", UiTheme.COL_AMBER)
	_weapon_skin_opt.add_item("USP-S Clásica", 0)
	_weapon_skin_opt.add_item("USP-S Printstream", 1)
	_weapon_skin_opt.selected = 1 if GameState.weapon_printstream_skin else 0
	_weapon_skin_opt.item_selected.connect(func(idx: int) -> void:
		_preview_knife_in_locker = false
		GameState.weapon_printstream_skin = (idx == 1)
		GameState.save_user_settings()
		_update_3d_squad()
	)

	# M9 Bayonet knife skin selector (6 real 3D skins!)
	_knife_skin_opt = _add_loadout_selector(sv, "CUCHILLO M9 BAYONET", Color(0.52, 0.92, 1.0))
	for ks in GameState.KNIFE_SKINS:
		_knife_skin_opt.add_item(str(ks["name"]), int(ks["id"]))
	_knife_skin_opt.selected = clampi(GameState.knife_skin_id, 0, GameState.KNIFE_SKINS.size() - 1)
	_knife_skin_opt.item_selected.connect(func(idx: int) -> void:
		_preview_knife_in_locker = true
		NetworkManager.set_local_knife_skin(_knife_skin_opt.get_item_id(idx))
		_update_3d_squad()
	)

	var back_play_btn := Button.new()
	back_play_btn.text = "✓ GUARDAR Y VOLVER A JUGAR"
	back_play_btn.custom_minimum_size = Vector2(0, 40)
	UiTheme.style_button(back_play_btn, "play_gold", 14)
	back_play_btn.pressed.connect(func() -> void: _set_page(0))
	lv.add_child(back_play_btn)

	_update_ability_previews()
	_update_preview_buttons()


# ==============================================================================
# PAGE 2: MULTIJUGADOR — STEAM & LAN CONNECTION HUB
# ==============================================================================
func _build_multi_page(parent: Control) -> void:
	_page_multi = Control.new()
	_page_multi.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_page_multi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page_multi.visible = false
	parent.add_child(_page_multi)

	var multi_card := UiTheme.make_glass_card(UiTheme.COL_CRIMSON, 3, 20, 18)
	multi_card.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	multi_card.offset_left = 0
	multi_card.offset_right = 435
	multi_card.offset_top = 8
	multi_card.offset_bottom = -8
	_page_multi.add_child(multi_card)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 12)
	multi_card.add_child(mv)

	mv.add_child(UiTheme.make_section_header("MULTIJUGADOR ONLINE", UiTheme.COL_CRIMSON))

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	mv.add_child(tab_row)

	_tab_steam_btn = Button.new()
	_tab_steam_btn.text = "STEAM"
	_tab_steam_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_steam_btn.custom_minimum_size = Vector2(0, 36)
	_tab_steam_btn.pressed.connect(func() -> void: _set_net_tab(1))
	tab_row.add_child(_tab_steam_btn)

	_tab_lan_btn = Button.new()
	_tab_lan_btn.text = "LAN / IP"
	_tab_lan_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_lan_btn.custom_minimum_size = Vector2(0, 36)
	_tab_lan_btn.pressed.connect(func() -> void: _set_net_tab(0))
	tab_row.add_child(_tab_lan_btn)

	mv.add_child(UiTheme.make_divider())

	# STEAM TAB
	_steam_box = VBoxContainer.new()
	_steam_box.add_theme_constant_override("separation", 10)
	mv.add_child(_steam_box)

	var st_pill := PanelContainer.new()
	st_pill.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.05, 0.065, 0.10, 0.90), Color(0.20, 0.28, 0.40, 0.7), 8, 12, 8, 1))
	_steam_box.add_child(st_pill)

	_steam_status_lbl = Label.new()
	_steam_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_steam_status_lbl.add_theme_font_size_override("font_size", 12)
	st_pill.add_child(_steam_status_lbl)

	_steam_host_btn = Button.new()
	_steam_host_btn.text = "CREAR SALA EN STEAM"
	_steam_host_btn.custom_minimum_size = Vector2(0, 42)
	UiTheme.style_button(_steam_host_btn, "primary", 14)
	_steam_host_btn.pressed.connect(func() -> void: NetworkManager.host_steam(_name_edit.text))
	_steam_box.add_child(_steam_host_btn)

	var st_actions := HBoxContainer.new()
	st_actions.add_theme_constant_override("separation", 8)
	_steam_box.add_child(st_actions)

	_steam_invite_btn = Button.new()
	_steam_invite_btn.text = "Invitar Amigos"
	_steam_invite_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steam_invite_btn.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_button(_steam_invite_btn, "accent", 12)
	_steam_invite_btn.pressed.connect(_open_steam_invite_modal)
	st_actions.add_child(_steam_invite_btn)

	_steam_copy_btn = Button.new()
	_steam_copy_btn.text = "Copiar ID"
	_steam_copy_btn.custom_minimum_size = Vector2(105, 36)
	UiTheme.style_button(_steam_copy_btn, "subtle", 12)
	_steam_copy_btn.pressed.connect(_on_copy_steam_id)
	st_actions.add_child(_steam_copy_btn)

	_steam_box.add_child(UiTheme.make_divider())

	var join_st_lbl := Label.new()
	join_st_lbl.text = "Unirse a la sala de un amigo por ID:"
	join_st_lbl.add_theme_font_size_override("font_size", 12)
	join_st_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	_steam_box.add_child(join_st_lbl)

	var st_join_row := HBoxContainer.new()
	st_join_row.add_theme_constant_override("separation", 8)
	_steam_box.add_child(st_join_row)

	_steam_lobby_id_edit = LineEdit.new()
	_steam_lobby_id_edit.placeholder_text = "Pega aquí el ID de Lobby Steam..."
	_steam_lobby_id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steam_lobby_id_edit.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_input(_steam_lobby_id_edit)
	st_join_row.add_child(_steam_lobby_id_edit)

	_steam_join_btn = Button.new()
	_steam_join_btn.text = "UNIRSE"
	_steam_join_btn.custom_minimum_size = Vector2(92, 36)
	UiTheme.style_button(_steam_join_btn, "accent", 12)
	_steam_join_btn.pressed.connect(_on_steam_join_pressed)
	st_join_row.add_child(_steam_join_btn)

	# LAN / IP TAB
	_lan_box = VBoxContainer.new()
	_lan_box.add_theme_constant_override("separation", 10)
	mv.add_child(_lan_box)

	var ip_lbl := Label.new()
	ip_lbl.text = "Dirección IP del Host y Puerto:"
	ip_lbl.add_theme_font_size_override("font_size", 12)
	ip_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	_lan_box.add_child(ip_lbl)

	var ip_row := HBoxContainer.new()
	ip_row.add_theme_constant_override("separation", 8)
	_lan_box.add_child(ip_row)

	_ip_edit = LineEdit.new()
	_ip_edit.text = "127.0.0.1"
	_ip_edit.placeholder_text = "IP del Host"
	_ip_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip_edit.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_input(_ip_edit)
	ip_row.add_child(_ip_edit)

	_port_spin = SpinBox.new()
	_port_spin.min_value = 1024
	_port_spin.max_value = 65535
	_port_spin.value = NetworkManager.DEFAULT_PORT
	_port_spin.custom_minimum_size = Vector2(96, 36)
	ip_row.add_child(_port_spin)

	_enet_host_btn = Button.new()
	_enet_host_btn.text = "CREAR SALA LAN"
	_enet_host_btn.custom_minimum_size = Vector2(0, 42)
	UiTheme.style_button(_enet_host_btn, "primary", 14)
	_enet_host_btn.pressed.connect(func() -> void: NetworkManager.host_enet(_name_edit.text, int(_port_spin.value)))
	_lan_box.add_child(_enet_host_btn)

	_enet_join_btn = Button.new()
	_enet_join_btn.text = "UNIRSE POR IP"
	_enet_join_btn.custom_minimum_size = Vector2(0, 38)
	UiTheme.style_button(_enet_join_btn, "accent", 13)
	_enet_join_btn.pressed.connect(func() -> void: NetworkManager.join_enet(_name_edit.text, _ip_edit.text, int(_port_spin.value)))
	_lan_box.add_child(_enet_join_btn)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.add_child(sp)

	var back_btn := Button.new()
	back_btn.text = "← VOLVER AL ESCUADRÓN"
	back_btn.custom_minimum_size = Vector2(0, 40)
	UiTheme.style_button(back_btn, "subtle", 13)
	back_btn.pressed.connect(func() -> void: _set_page(0))
	mv.add_child(back_btn)


func _add_loadout_selector(parent: VBoxContainer, label_text: String, accent: Color) -> OptionButton:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	parent.add_child(box)

	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", accent)
	box.add_child(lbl)

	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_input(opt)
	box.add_child(opt)
	return opt


# ==============================================================================
# MODAL SETTINGS OVERLAY (GRÁFICOS Y FPS | CONTROLES Y TECLAS)
# ==============================================================================
func _build_settings_modal() -> void:
	_settings_overlay = ColorRect.new()
	_settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.color = Color(0.01, 0.012, 0.02, 0.80)
	_settings_overlay.visible = false
	_settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_settings_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(center)

	var modal_card := UiTheme.make_glass_card(UiTheme.COL_CYAN, 3, 24, 18)
	modal_card.custom_minimum_size = Vector2(700, 610)
	center.add_child(modal_card)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 12)
	modal_card.add_child(mv)

	var top_r := HBoxContainer.new()
	mv.add_child(top_r)

	var m_title := Label.new()
	m_title.text = "AJUSTES"
	m_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_title.add_theme_font_size_override("font_size", 19)
	m_title.add_theme_color_override("font_color", UiTheme.COL_TEXT_MAIN)
	top_r.add_child(m_title)

	var close_x := Button.new()
	close_x.text = "✕"
	close_x.custom_minimum_size = Vector2(36, 32)
	UiTheme.style_button(close_x, "danger", 14)
	close_x.pressed.connect(func() -> void: _settings_overlay.visible = false)
	top_r.add_child(close_x)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	mv.add_child(tabs)
	var tab_gfx_btn := Button.new()
	tab_gfx_btn.text = "GRÁFICOS Y AUDIO"
	tab_gfx_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_gfx_btn.custom_minimum_size = Vector2(0, 34)
	tabs.add_child(tab_gfx_btn)
	var tab_ctrl_btn := Button.new()
	tab_ctrl_btn.text = "TECLADO Y RATÓN"
	tab_ctrl_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_ctrl_btn.custom_minimum_size = Vector2(0, 34)
	tabs.add_child(tab_ctrl_btn)
	var tab_pad_btn := Button.new()
	tab_pad_btn.text = "🎮 MANDO"
	tab_pad_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_pad_btn.custom_minimum_size = Vector2(0, 34)
	tabs.add_child(tab_pad_btn)
	var tab_xv_btn := Button.new()
	tab_xv_btn.text = "🎯 MIRILLA Y VOZ"
	tab_xv_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_xv_btn.custom_minimum_size = Vector2(0, 34)
	tabs.add_child(tab_xv_btn)

	mv.add_child(UiTheme.make_divider())

	var gfx_box := VBoxContainer.new()
	gfx_box.add_theme_constant_override("separation", 9)
	gfx_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.add_child(gfx_box)
	var video_res := UiTheme.build_video_settings_section(gfx_box)
	_video_sync_cb = video_res["sync"]
	gfx_box.add_child(UiTheme.make_divider())
	var audio_res := UiTheme.build_audio_settings_section(gfx_box)
	_audio_sync_cb = audio_res["sync"]

	var ctrl_box := VBoxContainer.new()
	ctrl_box.add_theme_constant_override("separation", 9)
	ctrl_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ctrl_box.visible = false
	mv.add_child(ctrl_box)

	ctrl_box.add_child(UiTheme.make_section_header("RATÓN Y CÁMARA", UiTheme.COL_AMBER))

	var s_row := HBoxContainer.new()
	ctrl_box.add_child(s_row)
	var s_lbl := Label.new()
	s_lbl.text = "Sensibilidad del ratón:"
	s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_lbl.add_theme_font_size_override("font_size", 12)
	s_row.add_child(s_lbl)
	_sens_val_lbl = Label.new()
	_sens_val_lbl.text = "%.4f" % GameState.mouse_sensitivity
	_sens_val_lbl.add_theme_font_size_override("font_size", 12)
	_sens_val_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
	s_row.add_child(_sens_val_lbl)

	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.0005
	_sens_slider.max_value = 0.006
	_sens_slider.step = 0.0001
	_sens_slider.value = GameState.mouse_sensitivity
	_sens_slider.value_changed.connect(func(v: float) -> void:
		GameState.mouse_sensitivity = v
		_sens_val_lbl.text = "%.4f" % v
		GameState.save_user_settings()
	)
	ctrl_box.add_child(_sens_slider)

	var f_row := HBoxContainer.new()
	ctrl_box.add_child(f_row)
	var f_lbl := Label.new()
	f_lbl.text = "Viewmodel FOV:"
	f_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_lbl.add_theme_font_size_override("font_size", 12)
	f_row.add_child(f_lbl)
	_vfov_val_lbl = Label.new()
	_vfov_val_lbl.text = "%d°" % int(GameState.viewmodel_fov)
	_vfov_val_lbl.add_theme_font_size_override("font_size", 12)
	_vfov_val_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	f_row.add_child(_vfov_val_lbl)

	_vfov_slider = HSlider.new()
	_vfov_slider.min_value = 54.0
	_vfov_slider.max_value = 78.0
	_vfov_slider.step = 1.0
	_vfov_slider.value = GameState.viewmodel_fov
	_vfov_slider.value_changed.connect(func(v: float) -> void:
		GameState.viewmodel_fov = v
		_vfov_val_lbl.text = "%d°" % int(v)
		GameState.save_user_settings()
	)
	ctrl_box.add_child(_vfov_slider)

	ctrl_box.add_child(UiTheme.make_divider())
	var ctrl_res := UiTheme.build_controls_remapper_section(ctrl_box)
	_controls_sync_cb = ctrl_res["sync"]

	# TAB 3: GAMEPAD / MANDO
	var pad_box := VBoxContainer.new()
	pad_box.add_theme_constant_override("separation", 10)
	pad_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad_box.visible = false
	mv.add_child(pad_box)

	var pad_pill := PanelContainer.new()
	pad_pill.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.05, 0.068, 0.105, 0.92), Color(0.22, 0.34, 0.48, 0.78), 8, 12, 8, 1))
	pad_box.add_child(pad_pill)
	_pad_status_lbl = Label.new()
	_pad_status_lbl.add_theme_font_size_override("font_size", 12)
	pad_pill.add_child(_pad_status_lbl)

	pad_box.add_child(UiTheme.make_section_header("AJUSTES DEL MANDO", UiTheme.COL_CYAN))

	var ps_row := HBoxContainer.new()
	pad_box.add_child(ps_row)
	var ps_lbl := Label.new()
	ps_lbl.text = "Sensibilidad del stick derecho:"
	ps_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ps_lbl.add_theme_font_size_override("font_size", 12)
	ps_row.add_child(ps_lbl)
	_pad_sens_lbl = Label.new()
	_pad_sens_lbl.text = "%.1f" % GameState.gamepad_sensitivity
	_pad_sens_lbl.add_theme_font_size_override("font_size", 12)
	_pad_sens_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	ps_row.add_child(_pad_sens_lbl)

	_pad_sens_slider = HSlider.new()
	_pad_sens_slider.min_value = 0.8
	_pad_sens_slider.max_value = 6.5
	_pad_sens_slider.step = 0.1
	_pad_sens_slider.value = GameState.gamepad_sensitivity
	_pad_sens_slider.value_changed.connect(func(v: float) -> void:
		GameState.gamepad_sensitivity = v
		_pad_sens_lbl.text = "%.1f" % v
		GameState.save_user_settings()
	)
	pad_box.add_child(_pad_sens_slider)

	var dz_row := HBoxContainer.new()
	pad_box.add_child(dz_row)
	var dz_lbl := Label.new()
	dz_lbl.text = "Zona muerta (Deadzone):"
	dz_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dz_lbl.add_theme_font_size_override("font_size", 12)
	dz_row.add_child(dz_lbl)
	_pad_dz_lbl = Label.new()
	_pad_dz_lbl.text = "%d%%" % int(round(GameState.gamepad_deadzone * 100.0))
	_pad_dz_lbl.add_theme_font_size_override("font_size", 12)
	_pad_dz_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
	dz_row.add_child(_pad_dz_lbl)

	_pad_dz_slider = HSlider.new()
	_pad_dz_slider.min_value = 0.05
	_pad_dz_slider.max_value = 0.35
	_pad_dz_slider.step = 0.01
	_pad_dz_slider.value = GameState.gamepad_deadzone
	_pad_dz_slider.value_changed.connect(func(v: float) -> void:
		GameState.gamepad_deadzone = v
		_pad_dz_lbl.text = "%d%%" % int(round(v * 100.0))
		GameState.save_user_settings()
	)
	pad_box.add_child(_pad_dz_slider)

	var pad_toggles := HBoxContainer.new()
	pad_toggles.add_theme_constant_override("separation", 16)
	pad_box.add_child(pad_toggles)
	_pad_vib_chk = CheckButton.new()
	_pad_vib_chk.text = "Vibración (Rumble)"
	_pad_vib_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pad_vib_chk.button_pressed = GameState.gamepad_vibration
	_pad_vib_chk.add_theme_font_size_override("font_size", 12)
	_pad_vib_chk.toggled.connect(func(on: bool) -> void:
		GameState.gamepad_vibration = on
		GameState.save_user_settings()
		if on:
			GameState.rumble_gamepad(0.4, 0.3, 0.12)
	)
	pad_toggles.add_child(_pad_vib_chk)

	_pad_inv_chk = CheckButton.new()
	_pad_inv_chk.text = "Invertir eje Y"
	_pad_inv_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pad_inv_chk.button_pressed = GameState.gamepad_invert_y
	_pad_inv_chk.add_theme_font_size_override("font_size", 12)
	_pad_inv_chk.toggled.connect(func(on: bool) -> void:
		GameState.gamepad_invert_y = on
		GameState.save_user_settings()
	)
	pad_toggles.add_child(_pad_inv_chk)

	pad_box.add_child(UiTheme.make_divider())
	pad_box.add_child(UiTheme.make_section_header("DISTRIBUCIÓN DE BOTONES (XBOX / PLAYSTATION)", UiTheme.COL_AMBER))

	var pad_grid := GridContainer.new()
	pad_grid.columns = 2
	pad_grid.add_theme_constant_override("h_separation", 18)
	pad_grid.add_theme_constant_override("v_separation", 5)
	pad_box.add_child(pad_grid)
	var pad_map: Array[Array] = [
		["Stick Izquierdo", "Moverse / Strafe"],
		["Stick Derecho", "Apuntar / Cámara"],
		["RT / R2", "Disparar / Pillar"],
		["A / ✕  o  LB / L1", "Saltar / Bhop / Walljump"],
		["RB / R1  o  Y / △", "Habilidad de personaje"],
		["X / □", "Recargar USP-S"],
		["B / ○  o  L3", "Agacharse"],
		["LT / L2  o  ↑", "Linterna / Visión Nocturna"],
		["Back / Share", "Marcador"],
		["Start / Options", "Menú de Pausa"],
	]
	for pair in pad_map:
		var r_box := HBoxContainer.new()
		r_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pad_grid.add_child(r_box)
		var k_l := Label.new()
		k_l.text = str(pair[0])
		k_l.custom_minimum_size = Vector2(138, 0)
		k_l.add_theme_font_size_override("font_size", 11)
		k_l.add_theme_color_override("font_color", UiTheme.COL_CYAN)
		r_box.add_child(k_l)
		var v_l := Label.new()
		v_l.text = str(pair[1])
		v_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v_l.add_theme_font_size_override("font_size", 11)
		v_l.add_theme_color_override("font_color", UiTheme.COL_TEXT_MAIN)
		r_box.add_child(v_l)

	# TAB 4: CROSSHAIR EDITOR & 3D VOICE CHAT
	var xv_box := VBoxContainer.new()
	xv_box.add_theme_constant_override("separation", 9)
	xv_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	xv_box.visible = false
	mv.add_child(xv_box)

	xv_box.add_child(UiTheme.make_section_header("EDITOR DE MIRILLA (ESTILO CS2)", UiTheme.COL_CYAN))

	var xh_top := HBoxContainer.new()
	xh_top.add_theme_constant_override("separation", 14)
	xv_box.add_child(xh_top)

	_xhair_preview = CrosshairPreviewBox.new()
	_xhair_preview.custom_minimum_size = Vector2(150, 128)
	xh_top.add_child(_xhair_preview)

	var xh_ctrls := VBoxContainer.new()
	xh_ctrls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xh_ctrls.add_theme_constant_override("separation", 6)
	xh_top.add_child(xh_ctrls)

	var xc_row := HBoxContainer.new()
	xh_ctrls.add_child(xc_row)
	var xc_l := Label.new()
	xc_l.text = "Color:"
	xc_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xc_l.add_theme_font_size_override("font_size", 12)
	xc_row.add_child(xc_l)
	_xhair_color_opt = OptionButton.new()
	_xhair_color_opt.custom_minimum_size = Vector2(180, 28)
	UiTheme.style_input(_xhair_color_opt)
	for ci in range(GameState.CROSSHAIR_COLORS.size()):
		_xhair_color_opt.add_item(str(GameState.CROSSHAIR_COLORS[ci]["name"]), ci)
	_xhair_color_opt.selected = clampi(GameState.crosshair_color_idx, 0, GameState.CROSSHAIR_COLORS.size() - 1)
	_xhair_color_opt.item_selected.connect(func(idx: int) -> void:
		GameState.crosshair_color_idx = idx
		GameState.crosshair_settings_changed.emit()
		GameState.save_user_settings()
		_xhair_preview.queue_redraw()
	)
	xc_row.add_child(_xhair_color_opt)

	var xs_row := HBoxContainer.new()
	xh_ctrls.add_child(xs_row)
	var xs_l := Label.new()
	xs_l.text = "Tamaño:"
	xs_l.custom_minimum_size = Vector2(72, 0)
	xs_l.add_theme_font_size_override("font_size", 12)
	xs_row.add_child(xs_l)
	_xhair_size_slider = HSlider.new()
	_xhair_size_slider.min_value = 3.0
	_xhair_size_slider.max_value = 16.0
	_xhair_size_slider.step = 1.0
	_xhair_size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xhair_size_slider.value = GameState.crosshair_size
	_xhair_size_slider.value_changed.connect(func(v: float) -> void:
		GameState.crosshair_size = v
		GameState.crosshair_settings_changed.emit()
		GameState.save_user_settings()
		_xhair_preview.queue_redraw()
	)
	xs_row.add_child(_xhair_size_slider)

	var xt_row := HBoxContainer.new()
	xh_ctrls.add_child(xt_row)
	var xt_l := Label.new()
	xt_l.text = "Grosor:"
	xt_l.custom_minimum_size = Vector2(72, 0)
	xt_l.add_theme_font_size_override("font_size", 12)
	xt_row.add_child(xt_l)
	_xhair_thick_slider = HSlider.new()
	_xhair_thick_slider.min_value = 1.0
	_xhair_thick_slider.max_value = 5.0
	_xhair_thick_slider.step = 0.2
	_xhair_thick_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xhair_thick_slider.value = GameState.crosshair_thickness
	_xhair_thick_slider.value_changed.connect(func(v: float) -> void:
		GameState.crosshair_thickness = v
		GameState.crosshair_settings_changed.emit()
		GameState.save_user_settings()
		_xhair_preview.queue_redraw()
	)
	xt_row.add_child(_xhair_thick_slider)

	var xg_row := HBoxContainer.new()
	xh_ctrls.add_child(xg_row)
	var xg_l := Label.new()
	xg_l.text = "Hueco:"
	xg_l.custom_minimum_size = Vector2(72, 0)
	xg_l.add_theme_font_size_override("font_size", 12)
	xg_row.add_child(xg_l)
	_xhair_gap_slider = HSlider.new()
	_xhair_gap_slider.min_value = 0.0
	_xhair_gap_slider.max_value = 14.0
	_xhair_gap_slider.step = 0.5
	_xhair_gap_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xhair_gap_slider.value = GameState.crosshair_gap
	_xhair_gap_slider.value_changed.connect(func(v: float) -> void:
		GameState.crosshair_gap = v
		GameState.crosshair_settings_changed.emit()
		GameState.save_user_settings()
		_xhair_preview.queue_redraw()
	)
	xg_row.add_child(_xhair_gap_slider)

	var x_togs := HBoxContainer.new()
	x_togs.add_theme_constant_override("separation", 14)
	xv_box.add_child(x_togs)
	_xhair_dot_chk = CheckButton.new()
	_xhair_dot_chk.text = "Punto central"
	_xhair_dot_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xhair_dot_chk.button_pressed = GameState.crosshair_dot
	_xhair_dot_chk.add_theme_font_size_override("font_size", 12)
	_xhair_dot_chk.toggled.connect(func(on: bool) -> void:
		GameState.crosshair_dot = on
		GameState.crosshair_settings_changed.emit()
		GameState.save_user_settings()
		_xhair_preview.queue_redraw()
	)
	x_togs.add_child(_xhair_dot_chk)

	_xhair_dyn_chk = CheckButton.new()
	_xhair_dyn_chk.text = "Mirilla dinámica (expande al disparar)"
	_xhair_dyn_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xhair_dyn_chk.button_pressed = GameState.crosshair_dynamic
	_xhair_dyn_chk.add_theme_font_size_override("font_size", 12)
	_xhair_dyn_chk.toggled.connect(func(on: bool) -> void:
		GameState.crosshair_dynamic = on
		GameState.crosshair_settings_changed.emit()
		GameState.save_user_settings()
	)
	x_togs.add_child(_xhair_dyn_chk)

	xv_box.add_child(UiTheme.make_divider())
	xv_box.add_child(UiTheme.make_section_header("CHAT DE VOZ 3D", UiTheme.COL_AMBER))

	var vm_row := HBoxContainer.new()
	xv_box.add_child(vm_row)
	var vm_l := Label.new()
	vm_l.text = "Modo de micrófono:"
	vm_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vm_l.add_theme_font_size_override("font_size", 12)
	vm_row.add_child(vm_l)
	_voice_mode_opt = OptionButton.new()
	_voice_mode_opt.add_item("Pulsar [V] para hablar (PTT)", 0)
	_voice_mode_opt.add_item("Voz abierta (automático)", 1)
	_voice_mode_opt.add_item("Silenciado (Mic OFF)", 2)
	_voice_mode_opt.selected = clampi(GameState.voice_mode, 0, 2)
	_voice_mode_opt.custom_minimum_size = Vector2(240, 30)
	UiTheme.style_input(_voice_mode_opt)
	_voice_mode_opt.item_selected.connect(func(idx: int) -> void:
		GameState.voice_mode = idx
		GameState.voice_settings_changed.emit()
		GameState.save_user_settings()
	)
	vm_row.add_child(_voice_mode_opt)

	_voice_prox_chk = CheckButton.new()
	_voice_prox_chk.text = "Audio 3D por proximidad (escuchas según dirección y distancia)"
	_voice_prox_chk.button_pressed = GameState.voice_proximity
	_voice_prox_chk.add_theme_font_size_override("font_size", 12)
	_voice_prox_chk.toggled.connect(func(on: bool) -> void:
		GameState.voice_proximity = on
		GameState.voice_settings_changed.emit()
		GameState.save_user_settings()
	)
	xv_box.add_child(_voice_prox_chk)

	var vv_row := HBoxContainer.new()
	xv_box.add_child(vv_row)
	var vv_l := Label.new()
	vv_l.text = "Volumen del chat de voz:"
	vv_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vv_l.add_theme_font_size_override("font_size", 12)
	vv_row.add_child(vv_l)
	_voice_vol_lbl = Label.new()
	_voice_vol_lbl.text = "%d%%" % int(round(GameState.voice_volume * 100.0))
	_voice_vol_lbl.add_theme_font_size_override("font_size", 12)
	_voice_vol_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
	vv_row.add_child(_voice_vol_lbl)

	_voice_vol_slider = HSlider.new()
	_voice_vol_slider.min_value = 0.0
	_voice_vol_slider.max_value = 1.0
	_voice_vol_slider.step = 0.05
	_voice_vol_slider.value = GameState.voice_volume
	_voice_vol_slider.value_changed.connect(func(v: float) -> void:
		GameState.voice_volume = v
		_voice_vol_lbl.text = "%d%%" % int(round(v * 100.0))
		GameState.apply_audio_settings()
		GameState.save_user_settings()
	)
	xv_box.add_child(_voice_vol_slider)

	var switch_tab := func(idx: int) -> void:
		gfx_box.visible = (idx == 0)
		ctrl_box.visible = (idx == 1)
		pad_box.visible = (idx == 2)
		xv_box.visible = (idx == 3)
		UiTheme.style_button(tab_gfx_btn, "tab_active" if idx == 0 else "subtle", 11)
		UiTheme.style_button(tab_ctrl_btn, "tab_active" if idx == 1 else "subtle", 11)
		UiTheme.style_button(tab_pad_btn, "tab_active" if idx == 2 else "subtle", 11)
		UiTheme.style_button(tab_xv_btn, "tab_active" if idx == 3 else "subtle", 11)
		if idx == 2:
			_refresh_gamepad_settings_ui()
		elif idx == 3:
			_refresh_crosshair_voice_ui()
	tab_gfx_btn.pressed.connect(func() -> void: switch_tab.call(0))
	tab_ctrl_btn.pressed.connect(func() -> void: switch_tab.call(1))
	tab_pad_btn.pressed.connect(func() -> void: switch_tab.call(2))
	tab_xv_btn.pressed.connect(func() -> void: switch_tab.call(3))
	switch_tab.call(0)

	var done_btn := Button.new()
	done_btn.text = "GUARDAR Y CERRAR"
	done_btn.custom_minimum_size = Vector2(0, 38)
	UiTheme.style_button(done_btn, "primary", 14)
	done_btn.pressed.connect(func() -> void: _settings_overlay.visible = false)
	mv.add_child(done_btn)


func _refresh_crosshair_voice_ui() -> void:
	if _xhair_color_opt == null:
		return
	_xhair_color_opt.selected = clampi(GameState.crosshair_color_idx, 0, GameState.CROSSHAIR_COLORS.size() - 1)
	_xhair_size_slider.set_value_no_signal(GameState.crosshair_size)
	_xhair_thick_slider.set_value_no_signal(GameState.crosshair_thickness)
	_xhair_gap_slider.set_value_no_signal(GameState.crosshair_gap)
	_xhair_dot_chk.set_pressed_no_signal(GameState.crosshair_dot)
	_xhair_dyn_chk.set_pressed_no_signal(GameState.crosshair_dynamic)
	if _xhair_preview != null:
		_xhair_preview.queue_redraw()
	_voice_mode_opt.selected = clampi(GameState.voice_mode, 0, 2)
	_voice_prox_chk.set_pressed_no_signal(GameState.voice_proximity)
	_voice_vol_slider.set_value_no_signal(GameState.voice_volume)
	_voice_vol_lbl.text = "%d%%" % int(round(GameState.voice_volume * 100.0))


# ==============================================================================
# ADVANCED RULES, WEAPONS, AI BOTS & MUTATORS MODAL
# ==============================================================================
func _build_rules_modal() -> void:
	_rules_overlay = ColorRect.new()
	_rules_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rules_overlay.color = Color(0.01, 0.014, 0.024, 0.82)
	_rules_overlay.visible = false
	_rules_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_rules_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rules_overlay.add_child(center)

	var card := UiTheme.make_glass_card(UiTheme.COL_AMBER, 3, 24, 18)
	card.custom_minimum_size = Vector2(560, 490)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 11)
	card.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var title := Label.new()
	title.text = "ARMAS, ENTES, BOTS Y MUTADORES"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UiTheme.COL_AMBER)
	hdr.add_child(title)
	var close_x := Button.new()
	close_x.text = "✕"
	close_x.custom_minimum_size = Vector2(34, 30)
	UiTheme.style_button(close_x, "danger", 13)
	close_x.pressed.connect(func() -> void: _rules_overlay.visible = false)
	hdr.add_child(close_x)

	v.add_child(UiTheme.make_divider())

	# Weapon Selector
	var w_row := HBoxContainer.new()
	v.add_child(w_row)
	var w_lbl := Label.new()
	w_lbl.text = "Arma de Pistoleros:"
	w_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w_lbl.add_theme_font_size_override("font_size", 13)
	w_row.add_child(w_lbl)
	_weapon_choice_opt = OptionButton.new()
	_weapon_choice_opt.add_item("USP-S (20 cuerpo / 50 cabeza)", GameState.WeaponType.USPS)
	_weapon_choice_opt.add_item("Desert Eagle (45 / 100 1-Tap)", GameState.WeaponType.DEAGLE)
	_weapon_choice_opt.add_item("Escopeta Pump (7×12)", GameState.WeaponType.SHOTGUN)
	_weapon_choice_opt.custom_minimum_size = Vector2(265, 32)
	UiTheme.style_input(_weapon_choice_opt)
	_weapon_choice_opt.item_selected.connect(func(_i: int) -> void:
		if _updating_ui:
			return
		_preview_knife_in_locker = false
		GameState.selected_weapon = _weapon_choice_opt.get_selected_id()
		_sync_rules_summary_btn()
		_update_3d_squad()
		_on_host_setting_changed()
	)
	w_row.add_child(_weapon_choice_opt)

	# Entity Count (1 or 2)
	var ec_row := HBoxContainer.new()
	v.add_child(ec_row)
	var ec_lbl := Label.new()
	ec_lbl.text = "Cantidad de Entes por ronda:"
	ec_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ec_lbl.add_theme_font_size_override("font_size", 13)
	ec_row.add_child(ec_lbl)
	_entity_count_opt = OptionButton.new()
	_entity_count_opt.add_item("1 Ente (Estándar)", 1)
	_entity_count_opt.add_item("2 Entes (Caos · Salas 3-6J)", 2)
	_entity_count_opt.custom_minimum_size = Vector2(265, 32)
	UiTheme.style_input(_entity_count_opt)
	_entity_count_opt.item_selected.connect(func(_i: int) -> void:
		if _updating_ui:
			return
		GameState.entity_count = _entity_count_opt.get_selected_id()
		_sync_rules_summary_btn()
		_on_host_setting_changed()
	)
	ec_row.add_child(_entity_count_opt)

	# AI Bots
	var b_row := HBoxContainer.new()
	v.add_child(b_row)
	var b_lbl := Label.new()
	b_lbl.text = "Bots IA activos (juegan y persiguen):"
	b_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b_lbl.add_theme_font_size_override("font_size", 13)
	b_row.add_child(b_lbl)
	_bot_fill_spin = SpinBox.new()
	_bot_fill_spin.min_value = 0
	_bot_fill_spin.max_value = 5
	_bot_fill_spin.value = GameState.bot_fill_count
	_bot_fill_spin.custom_minimum_size = Vector2(110, 32)
	_bot_fill_spin.value_changed.connect(func(val: float) -> void:
		if _updating_ui:
			return
		GameState.bot_fill_count = clampi(int(round(val)), 0, 5)
		_refresh_lobby_ui()
		_on_host_setting_changed()
	)
	b_row.add_child(_bot_fill_spin)

	v.add_child(UiTheme.make_divider())
	v.add_child(UiTheme.make_section_header("MUTADORES DE PARTIDA", UiTheme.COL_CRIMSON))

	_mut_grav_chk = CheckButton.new()
	_mut_grav_chk.text = "🌙 Gravedad Lunar (saltos ×1.8 más altos y flotantes)"
	_mut_grav_chk.add_theme_font_size_override("font_size", 12)
	_mut_grav_chk.toggled.connect(func(on: bool) -> void:
		if _updating_ui:
			return
		GameState.mut_low_gravity = on
		_sync_rules_summary_btn()
		_on_host_setting_changed()
	)
	v.add_child(_mut_grav_chk)

	_mut_speed_chk = CheckButton.new()
	_mut_speed_chk.text = "⚡ Velocidad Extrema (todos corren y bhoppean ×1.35)"
	_mut_speed_chk.add_theme_font_size_override("font_size", 12)
	_mut_speed_chk.toggled.connect(func(on: bool) -> void:
		if _updating_ui:
			return
		GameState.mut_hyper_speed = on
		_sync_rules_summary_btn()
		_on_host_setting_changed()
	)
	v.add_child(_mut_speed_chk)

	_mut_ab_chk = CheckButton.new()
	_mut_ab_chk.text = "🌀 Habilidades Rápidas (cooldown reducido al 50%)"
	_mut_ab_chk.add_theme_font_size_override("font_size", 12)
	_mut_ab_chk.toggled.connect(func(on: bool) -> void:
		if _updating_ui:
			return
		GameState.mut_fast_abilities = on
		_sync_rules_summary_btn()
		_on_host_setting_changed()
	)
	v.add_child(_mut_ab_chk)

	_mut_heads_chk = CheckButton.new()
	_mut_heads_chk.text = "🎈 Cabezas Grandes (hitbox de headshot ×2.0)"
	_mut_heads_chk.add_theme_font_size_override("font_size", 12)
	_mut_heads_chk.toggled.connect(func(on: bool) -> void:
		if _updating_ui:
			return
		GameState.mut_big_heads = on
		_sync_rules_summary_btn()
		_on_host_setting_changed()
	)
	v.add_child(_mut_heads_chk)

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)

	var ok_btn := Button.new()
	ok_btn.text = "APLICAR Y CERRAR"
	ok_btn.custom_minimum_size = Vector2(0, 38)
	UiTheme.style_button(ok_btn, "play_gold", 14)
	ok_btn.pressed.connect(func() -> void: _rules_overlay.visible = false)
	v.add_child(ok_btn)


func _sync_rules_modal_ui() -> void:
	if _weapon_choice_opt == null:
		return
	var prev_u := _updating_ui
	_updating_ui = true
	var connected := NetworkManager.transport_mode != GameState.TransportMode.NONE
	var can_edit := (not connected) or NetworkManager.is_host()
	_weapon_choice_opt.selected = _weapon_choice_opt.get_item_index(GameState.selected_weapon)
	_weapon_choice_opt.disabled = not can_edit
	_entity_count_opt.selected = _entity_count_opt.get_item_index(GameState.entity_count)
	_entity_count_opt.disabled = not can_edit
	_bot_fill_spin.value = GameState.bot_fill_count
	_bot_fill_spin.editable = can_edit
	_mut_grav_chk.button_pressed = GameState.mut_low_gravity
	_mut_grav_chk.disabled = not can_edit
	_mut_speed_chk.button_pressed = GameState.mut_hyper_speed
	_mut_speed_chk.disabled = not can_edit
	_mut_ab_chk.button_pressed = GameState.mut_fast_abilities
	_mut_ab_chk.disabled = not can_edit
	_mut_heads_chk.button_pressed = GameState.mut_big_heads
	_mut_heads_chk.disabled = not can_edit
	_updating_ui = prev_u


func _sync_rules_summary_btn() -> void:
	if _advanced_rules_btn == null:
		return
	var w_short := str(GameState.get_weapon_def()["name"])
	var mut_n := (1 if GameState.mut_low_gravity else 0) + (1 if GameState.mut_hyper_speed else 0) + (1 if GameState.mut_fast_abilities else 0) + (1 if GameState.mut_big_heads else 0)
	var extra := (" · %d Mut." % mut_n) if mut_n > 0 else ""
	_advanced_rules_btn.text = "⚙ %s · %dE · %d Bots%s" % [w_short, GameState.entity_count, GameState.bot_fill_count, extra]


# ==============================================================================
# IN-GAME STEAM FRIENDS INVITE MODAL (WORKS EVEN WITHOUT STEAM OVERLAY!)
# ==============================================================================
func _build_steam_invite_modal() -> void:
	_steam_invite_overlay = ColorRect.new()
	_steam_invite_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_steam_invite_overlay.color = Color(0.01, 0.014, 0.024, 0.82)
	_steam_invite_overlay.visible = false
	_steam_invite_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_steam_invite_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_steam_invite_overlay.add_child(center)

	var card := UiTheme.make_glass_card(UiTheme.COL_CYAN, 3, 22, 18)
	card.custom_minimum_size = Vector2(640, 560)
	center.add_child(card)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	card.add_child(mv)

	# Header Row
	var top_r := HBoxContainer.new()
	mv.add_child(top_r)

	var title_lbl := Label.new()
	title_lbl.text = "INVITAR AMIGOS DE STEAM"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 19)
	title_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_MAIN)
	top_r.add_child(title_lbl)

	var close_x := Button.new()
	close_x.text = "✕"
	close_x.custom_minimum_size = Vector2(36, 32)
	UiTheme.style_button(close_x, "danger", 14)
	close_x.pressed.connect(func() -> void: _steam_invite_overlay.visible = false)
	top_r.add_child(close_x)

	# Lobby ID + Quick Actions Pill
	var lobby_pill := PanelContainer.new()
	lobby_pill.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.05, 0.068, 0.105, 0.92), Color(0.22, 0.34, 0.48, 0.78), 8, 12, 8, 1))
	mv.add_child(lobby_pill)

	var lp_row := HBoxContainer.new()
	lp_row.add_theme_constant_override("separation", 8)
	lobby_pill.add_child(lp_row)

	_steam_invite_lobby_lbl = Label.new()
	_steam_invite_lobby_lbl.text = "Lobby ID: ---"
	_steam_invite_lobby_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steam_invite_lobby_lbl.add_theme_font_size_override("font_size", 12)
	_steam_invite_lobby_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN.lightened(0.15))
	lp_row.add_child(_steam_invite_lobby_lbl)

	var copy_btn := Button.new()
	copy_btn.text = "Copiar ID"
	copy_btn.custom_minimum_size = Vector2(88, 30)
	UiTheme.style_button(copy_btn, "subtle", 11)
	copy_btn.pressed.connect(_on_copy_steam_id)
	lp_row.add_child(copy_btn)

	var refresh_btn := Button.new()
	refresh_btn.text = "↻ Actualizar"
	refresh_btn.custom_minimum_size = Vector2(96, 30)
	UiTheme.style_button(refresh_btn, "subtle", 11)
	refresh_btn.pressed.connect(_refresh_steam_friends_modal)
	lp_row.add_child(refresh_btn)

	_steam_overlay_open_btn = Button.new()
	_steam_overlay_open_btn.text = "Overlay Steam"
	_steam_overlay_open_btn.custom_minimum_size = Vector2(114, 30)
	UiTheme.style_button(_steam_overlay_open_btn, "accent", 11)
	_steam_overlay_open_btn.pressed.connect(func() -> void: NetworkManager.open_steam_invite_overlay())
	lp_row.add_child(_steam_overlay_open_btn)

	_steam_overlay_status_lbl = Label.new()
	_steam_overlay_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	_steam_overlay_status_lbl.add_theme_font_size_override("font_size", 11)
	_steam_overlay_status_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	mv.add_child(_steam_overlay_status_lbl)

	# Search Row
	var search_row := HBoxContainer.new()
	search_row.add_theme_constant_override("separation", 10)
	mv.add_child(search_row)

	_steam_friends_search = LineEdit.new()
	_steam_friends_search.placeholder_text = "Buscar amigo por nombre..."
	_steam_friends_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steam_friends_search.custom_minimum_size = Vector2(0, 34)
	UiTheme.style_input(_steam_friends_search)
	_steam_friends_search.text_changed.connect(func(_t: String) -> void: _render_steam_friends_rows())
	search_row.add_child(_steam_friends_search)

	_steam_friends_count_lbl = Label.new()
	_steam_friends_count_lbl.text = "0 en línea"
	_steam_friends_count_lbl.add_theme_font_size_override("font_size", 11)
	_steam_friends_count_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.62))
	search_row.add_child(_steam_friends_count_lbl)

	# Friends Scrollable List
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mv.add_child(scroll)

	_steam_friends_list_vbox = VBoxContainer.new()
	_steam_friends_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steam_friends_list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(_steam_friends_list_vbox)

	var close_btn := Button.new()
	close_btn.text = "CERRAR"
	close_btn.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_button(close_btn, "subtle", 13)
	close_btn.pressed.connect(func() -> void: _steam_invite_overlay.visible = false)
	mv.add_child(close_btn)

	# Incoming Steam Invite Accept Dialog (works without Steam Overlay!)
	_steam_invite_accept_dialog = ConfirmationDialog.new()
	_steam_invite_accept_dialog.title = "Invitación de Steam"
	_steam_invite_accept_dialog.ok_button_text = "Unirse ahora"
	_steam_invite_accept_dialog.cancel_button_text = "Ignorar"
	_steam_invite_accept_dialog.confirmed.connect(func() -> void:
		if _pending_invite_lobby_id != 0:
			var target_id := _pending_invite_lobby_id
			_pending_invite_lobby_id = 0
			NetworkManager.join_steam(_name_edit.text, target_id)
	)
	add_child(_steam_invite_accept_dialog)


func _open_steam_invite_modal() -> void:
	if not NetworkManager.is_steam_ready() or NetworkManager.steam_lobby_id == 0:
		_on_status_message("Crea primero una sala de Steam para invitar amigos.")
		return
	_steam_friends_search.text = ""
	_refresh_steam_friends_modal()
	_steam_invite_overlay.visible = true


func _refresh_steam_friends_modal() -> void:
	_steam_invite_lobby_lbl.text = "Lobby ID: %d" % NetworkManager.steam_lobby_id
	var overlay_ok := NetworkManager.is_steam_overlay_enabled()
	_steam_overlay_open_btn.disabled = not overlay_ok
	if overlay_ok:
		_steam_overlay_status_lbl.text = "● Overlay de Steam activo · Puedes invitar aquí con 1 clic o abrir el Overlay."
		_steam_overlay_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.62))
	else:
		_steam_overlay_status_lbl.text = "● Overlay de Steam inactivo (juego abierto fuera de Steam) · Invita directamente desde esta lista; a tu amigo le llegará la invitación por chat de Steam y dentro del juego."
		_steam_overlay_status_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)

	_steam_friends_cache = NetworkManager.get_steam_friends_list()
	_render_steam_friends_rows()


func _render_steam_friends_rows() -> void:
	if _steam_friends_list_vbox == null:
		return
	for child in _steam_friends_list_vbox.get_children():
		_steam_friends_list_vbox.remove_child(child)
		child.queue_free()

	var query := _steam_friends_search.text.strip_edges().to_lower() if _steam_friends_search != null else ""
	var online_total: int = 0
	for f in _steam_friends_cache:
		if bool(f.get("online", false)):
			online_total += 1
	_steam_friends_count_lbl.text = "%d en línea · %d amigos" % [online_total, _steam_friends_cache.size()]

	var shown: int = 0
	for f in _steam_friends_cache:
		var fname: String = str(f.get("name", ""))
		if not query.is_empty() and not fname.to_lower().contains(query):
			continue
		shown += 1
		var fid: int = int(f.get("id", 0))
		var state: int = int(f.get("state", 0))
		var playing_same: bool = bool(f.get("playing_same", false))
		var playing_other: bool = bool(f.get("playing_other", false))
		var already_invited: bool = _steam_invited_ids.has(fid)

		var dot_col: Color = UiTheme.COL_TEXT_MUTED
		var state_txt: String = "Desconectado"
		if playing_same:
			dot_col = UiTheme.COL_CYAN
			state_txt = "En Stare Duel 3D"
		elif state == 1 or state == 6:
			dot_col = Color(0.42, 0.95, 0.58)
			state_txt = "Jugando" if playing_other else "En línea"
		elif state == 2:
			dot_col = UiTheme.COL_CRIMSON.lightened(0.2)
			state_txt = "Ocupado"
		elif state == 3 or state == 4:
			dot_col = UiTheme.COL_AMBER
			state_txt = "Ausente"
		elif state > 0:
			dot_col = Color(0.42, 0.95, 0.58)
			state_txt = "Conectado"

		var card := PanelContainer.new()
		var bg_c := Color(0.055, 0.072, 0.112, 0.92) if state > 0 else Color(0.032, 0.038, 0.058, 0.72)
		var border_c := Color(0.22, 0.42, 0.56, 0.85) if playing_same else (Color(0.20, 0.28, 0.40, 0.72) if state > 0 else Color(0.14, 0.17, 0.24, 0.55))
		card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(bg_c, border_c, 7, 12, 7, 1))
		_steam_friends_list_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var dot := Label.new()
		dot.text = "●"
		dot.add_theme_font_size_override("font_size", 13)
		dot.add_theme_color_override("font_color", dot_col)
		row.add_child(dot)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 1)
		row.add_child(info_v)

		var name_lbl := Label.new()
		name_lbl.text = fname
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_MAIN if state > 0 else UiTheme.COL_TEXT_SUB)
		info_v.add_child(name_lbl)

		var st_lbl := Label.new()
		st_lbl.text = state_txt
		st_lbl.add_theme_font_size_override("font_size", 10)
		st_lbl.add_theme_color_override("font_color", dot_col)
		info_v.add_child(st_lbl)

		var inv_btn := Button.new()
		inv_btn.text = "✓ INVITADO" if already_invited else "INVITAR"
		inv_btn.custom_minimum_size = Vector2(104, 30)
		UiTheme.style_button(inv_btn, "preset_active" if already_invited else ("accent" if state > 0 else "subtle"), 11)
		inv_btn.pressed.connect(func() -> void:
			if NetworkManager.invite_steam_friend(fid, fname):
				_steam_invited_ids[fid] = true
				inv_btn.text = "✓ INVITADO"
				UiTheme.style_button(inv_btn, "preset_active", 11)
		)
		row.add_child(inv_btn)

	if shown == 0:
		var empty := Label.new()
		empty.text = "No se encontraron amigos con ese nombre." if not query.is_empty() else "No hay amigos de Steam disponibles."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_font_size_override("font_size", 12)
		empty.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
		_steam_friends_list_vbox.add_child(empty)


func _on_steam_invite_received(inviter_name: String, lobby_id: int) -> void:
	if not visible or _steam_invite_accept_dialog == null:
		return
	_pending_invite_lobby_id = lobby_id
	_steam_invite_accept_dialog.title = "Invitación de %s" % inviter_name
	_steam_invite_accept_dialog.dialog_text = "¡%s te ha invitado a su sala de Stare Duel 3D!\n\nLobby ID: %d\n¿Quieres unirte ahora?" % [inviter_name, lobby_id]
	_steam_invite_accept_dialog.popup_centered(Vector2i(460, 170))


# ==============================================================================
# NAVIGATION & STAGE LOGIC
# ==============================================================================
func _set_page(idx: int) -> void:
	_active_page = clampi(idx, 0, 2)
	_page_play.visible = (_active_page == 0)
	_page_locker.visible = (_active_page == 1)
	_page_multi.visible = (_active_page == 2)
	UiTheme.style_button(_nav_play_btn, "nav_active" if _active_page == 0 else "nav_idle", 13)
	UiTheme.style_button(_nav_locker_btn, "nav_active" if _active_page == 1 else "nav_idle", 13)
	UiTheme.style_button(_nav_multi_btn, "nav_active" if _active_page == 2 else "nav_idle", 13)
	if _stage_3d != null:
		_stage_3d.set_camera_mode(1 if _active_page == 1 else 0)
		_update_3d_squad()
	_sync_low_spec_lobby_backdrop()


func _update_preview_buttons() -> void:
	if _preview_toggle_btn != null:
		_preview_toggle_btn.text = "🔫 VER MI AGENTE EN 3D" if _preview_as_entity else "👁 VER MI ENTE EN 3D"
		UiTheme.style_button(_preview_toggle_btn, "danger" if _preview_as_entity else "accent", 11)
	if _locker_view_agent_btn != null and _locker_view_entity_btn != null:
		UiTheme.style_button(_locker_view_agent_btn, "preset_active" if not _preview_as_entity else "subtle", 12)
		UiTheme.style_button(_locker_view_entity_btn, "primary" if _preview_as_entity else "subtle", 12)


func _on_hero_play_pressed() -> void:
	var connected := NetworkManager.transport_mode != GameState.TransportMode.NONE
	if connected:
		if NetworkManager.is_host():
			NetworkManager.host_start_match()
	else:
		NetworkManager.start_solo_practice(_name_edit.text, GameState.selected_map_id)


func _on_show_mode_info() -> void:
	match GameState.game_mode:
		GameState.GameMode.TAG_PILLA:
			_mode_info_dialog.title = "Cómo funciona: Pilla-Pilla"
			_mode_info_dialog.dialog_text = "PILLA-PILLA\n\n• Todos tienen exactamente la misma velocidad (330 u/s base, 640 u/s bhop y walljump).\n• Cada ronda online elige un mapa de parkour aleatorio distinto.\n• Los corredores no se disparan entre sí: usa parkour, escaleras, walljump y tu habilidad.\n• Mirar al Ente lo congela 2s exactos y luego tiene 2s de inmunidad.\n• El Ente gana si pilla a todos; si se acaba el tiempo (75s), los corredores vivos suman 1 punto."
		GameState.GameMode.HOT_POTATO:
			_mode_info_dialog.title = "Cómo funciona: Patata Caliente"
			_mode_info_dialog.dialog_text = "PATATA CALIENTE (CAMBIO DE ENTE)\n\n• Todos tienen la misma velocidad de parkour (330/640 u/s) y mapa aleatorio cada ronda.\n• El Ente lleva la bomba con una cuenta atrás de 40s.\n• Cuando el Ente pilla a un corredor, NADIE muere: ¡se intercambian los roles al instante! El nuevo Ente queda frenado 1.8s para dejar escapar al anterior.\n• Quien sea el Ente cuando el cronómetro llegue a 0 explota y los otros 2 ganan 1 punto."
		GameState.GameMode.COOP_BEACONS:
			_mode_info_dialog.title = "Cómo funciona: Cooperativo Balizas"
			_mode_info_dialog.dialog_text = "COOPERATIVO: 5 BALIZAS (2 vs 1)\n\n• Los 2 corredores son EQUIPO (sin fuego amigo) contra el Ente.\n• Hay 5 balizas luminosas repartidas por el mapa: entra en su aro 3 segundos para activar cada una.\n• Estrategia: uno mantiene la mirada fija en el Ente para congelarlo mientras el otro activa la baliza.\n• Si el Ente atrapa a un corredor, queda DERRIBADO y su compañero puede revivirlo acercándose 2s.\n• Activar las 5 balizas da 1 punto a ambos; si caen los dos a la vez (o se acaban los 120s), gana el Ente."
		GameState.GameMode.BLACKOUT:
			_mode_info_dialog.title = "Cómo funciona: Apagón"
			_mode_info_dialog.dialog_text = "APAGÓN (TERROR CON LINTERNA)\n\n• Oscuridad casi total en el mapa.\n• Pulsa Click Derecho (o L) para encender/apagar tu linterna táctica.\n• ¡IMPORTANTE!: Solo congelas al Ente si tu linterna está ENCENDIDA iluminándolo, pero llevarla encendida delata tu posición al otro pistolero.\n• El Ente ve los rayos X a pulsos (1.4s cada 4s).\n• Mismas reglas de puntuación que Duelo Clásico (el Ente gana la partida con 5 puntos)."
		GameState.GameMode.ONE_BULLET:
			_mode_info_dialog.title = "Cómo funciona: Una Bala"
			_mode_info_dialog.dialog_text = "UNA BALA (GOLDEN GUN)\n\n• La USP-S mata de 1 SOLO DISPARO (100 daño a cuerpo o cabeza).\n• Solo tienes 1 bala en el cargador y tarda 2.8s en recargar.\n• Si fallas, usa bhop, walljump y tu habilidad para esquivar al rival y al Ente mientras recargas.\n• Tras eliminar al otro pistolero debes sobrevivir al Ente para llevarte el punto."
		GameState.GameMode.CURSED_HILL:
			_mode_info_dialog.title = "Cómo funciona: Zona Maldita"
			_mode_info_dialog.dialog_text = "ZONA MALDITA (REY DE LA COLINA)\n\n• Aparece una gran zona dorada en el mapa que rota de posición cada 20s.\n• El primer pistolero en acumular 25s dentro de la zona gana la ronda al instante.\n• Si entran los dos pistoleros a la vez, la zona entra en disputa hasta que uno eche o elimine al otro.\n• Si el Ente elimina a ambos pistoleros, se lleva el punto."
		GameState.GameMode.BLACKOUT_TAG:
			_mode_info_dialog.title = "Cómo funciona: Apagón: Pilla-Pilla"
			_mode_info_dialog.dialog_text = "APAGÓN: PILLA-PILLA (OSCURIDAD TOTAL)\n\n• Todas las luces del mapa están APAGADAS y la niebla es completamente negra.\n• Reglas completas de Pilla-Pilla: todos tienen la misma velocidad de parkour (330/640 u/s), mapa aleatorio cada ronda, sin disparos y con habilidades.\n• Pulsa Click Derecho para encender/apagar tu linterna táctica.\n• ¡OJO!: Solo congelas/frenas al Ente si tu linterna está ENCENDIDA iluminándolo (según el modo Fácil -100 u/s o Difícil 2s elegido por el Host).\n• El Ente recibe pulsos de rayos X (1.4s cada 4s) y gana si pilla a todos; si se acaba el tiempo, ganan los corredores vivos."
		_:
			_mode_info_dialog.title = "Cómo funciona: Duelo Clásico"
			_mode_info_dialog.dialog_text = "DUELO CLÁSICO\n\n• 2 Pistoleros PvP con USP-S (20 cuerpo / 50 cabeza) contra 1 Ente inmortal que ve a través de las paredes.\n• Si un pistolero elimina al otro, NO gana el punto todavía: debe escapar y sobrevivir al Ente hasta que termine el tiempo (25s) para llevarse la ronda.\n• Mirar al Ente dentro del cono central lo congela en seco; en cuanto apartas la vista acelera rápido para cazarte cuerpo a cuerpo.\n• El Ente gana la partida al llegar a 5 puntos; los pistoleros ganan al alcanzar las rondas elegidas por el Host."
	_mode_info_dialog.popup_centered(Vector2i(600, 340))


func _set_net_tab(idx: int) -> void:
	_active_net_tab = idx
	_lan_box.visible = (idx == 0)
	_steam_box.visible = (idx == 1)
	UiTheme.style_button(_tab_lan_btn, "tab_active" if idx == 0 else "subtle", 12)
	UiTheme.style_button(_tab_steam_btn, "tab_active" if idx == 1 else "subtle", 12)


func _on_copy_steam_id() -> void:
	if NetworkManager.steam_lobby_id != 0:
		DisplayServer.clipboard_set(str(NetworkManager.steam_lobby_id))
		_on_status_message("ID de Lobby Steam %d copiado al portapapeles." % NetworkManager.steam_lobby_id)


func _on_steam_join_pressed() -> void:
	var raw := _steam_lobby_id_edit.text.strip_edges()
	if not raw.is_valid_int():
		_on_status_message("Introduce un ID numérico de lobby de Steam válido.")
		return
	NetworkManager.join_steam(_name_edit.text, int(raw))


func _on_steam_lobby_ready(lobby_id: int) -> void:
	_steam_invited_ids.clear()
	_steam_lobby_id_edit.text = str(lobby_id)
	_set_net_tab(1)
	_set_page(0)
	_refresh_lobby_ui()


func _update_ability_previews() -> void:
	var ab_key := GameState.get_action_key_label(&"use_ability").to_upper()
	if _shooter_ability_lbl != null:
		var s := CharacterCatalog.get_shooter_skin(_shooter_skin_opt.get_selected_id())
		_shooter_ability_lbl.text = "⚡ [%s] %s · %.1fs\n%s" % [ab_key, str(s.get("ability_name", "")), float(s.get("ability_cd", 7.0)), str(s.get("ability_desc", ""))]
	if _entity_ability_lbl != null:
		var e := CharacterCatalog.get_entity_skin(_entity_skin_opt.get_selected_id())
		_entity_ability_lbl.text = "👁 [%s] %s · %.1fs\n%s" % [ab_key, str(e.get("ability_name", "")), float(e.get("ability_cd", 7.0)), str(e.get("ability_desc", ""))]


func _on_character_skin_changed(_idx: int) -> void:
	if _updating_ui:
		return
	var s_skin := _shooter_skin_opt.get_selected_id()
	var g_skin := _glove_skin_opt.get_selected_id()
	var e_skin := _entity_skin_opt.get_selected_id()
	_update_ability_previews()
	NetworkManager.set_local_character_skins(s_skin, e_skin, g_skin)
	_update_3d_squad()


func _on_game_mode_changed(_idx: int) -> void:
	if _updating_ui:
		return
	var mode_id := _game_mode_opt.get_selected_id()
	GameState.game_mode = mode_id
	GameState.round_duration_seconds = GameState.get_default_round_duration(mode_id)
	GameState.entity_gaze_mode = GameState.get_default_entity_gaze_mode(mode_id)
	if _round_dur_spin != null:
		_updating_ui = true
		_round_dur_spin.value = GameState.round_duration_seconds
		if _gaze_mode_opt != null:
			_gaze_mode_opt.selected = _gaze_mode_opt.get_item_index(GameState.entity_gaze_mode)
		_updating_ui = false
	if _map_random_note != null:
		_map_random_note.visible = GameState.is_chase_speed_mode(mode_id)
	if GameState.is_chase_speed_mode(mode_id) and GameState.selected_map_id < 4:
		GameState.selected_map_id = 4
		_updating_ui = true
		_map_opt.selected = _map_opt.get_item_index(4)
		_updating_ui = false
	if NetworkManager.transport_mode != GameState.TransportMode.NONE and NetworkManager.is_host():
		_on_host_setting_changed()
	_update_3d_squad()


func _on_rounds_changed(val: float) -> void:
	if _updating_ui:
		return
	GameState.rounds_to_win = clampi(int(round(val)), 1, 30)
	if NetworkManager.transport_mode != GameState.TransportMode.NONE and NetworkManager.is_host():
		_on_host_setting_changed()


func _on_round_duration_changed(val: float) -> void:
	if _updating_ui:
		return
	GameState.round_duration_seconds = clampi(int(round(val)), 15, 300)
	if NetworkManager.transport_mode != GameState.TransportMode.NONE and NetworkManager.is_host():
		_on_host_setting_changed()


func _on_gaze_mode_changed(_idx: int) -> void:
	if _updating_ui:
		return
	GameState.entity_gaze_mode = _gaze_mode_opt.get_selected_id()
	if NetworkManager.is_host():
		_on_host_setting_changed()


func _on_map_changed(_idx: int) -> void:
	if _updating_ui:
		return
	var map_id := _map_opt.get_selected_id()
	GameState.selected_map_id = map_id
	if NetworkManager.is_host():
		_on_host_setting_changed()


func _on_host_setting_changed(_val: Variant = null) -> void:
	if _updating_ui or NetworkManager.transport_mode == GameState.TransportMode.NONE or not NetworkManager.is_host():
		return
	var rounds := int(_rounds_spin.value)
	var round_dur := int(_round_dur_spin.value) if _round_dur_spin != null else GameState.round_duration_seconds
	var gaze_m := _gaze_mode_opt.get_selected_id() if _gaze_mode_opt != null else GameState.entity_gaze_mode
	var mode := _entity_mode_opt.get_selected_id()
	var map_id := _map_opt.get_selected_id()
	var gmode := _game_mode_opt.get_selected_id()
	var chosen_id := 0
	if _entity_player_opt.selected >= 0:
		chosen_id = int(_entity_player_opt.get_item_metadata(_entity_player_opt.selected))
	NetworkManager.host_update_settings(rounds, mode, chosen_id, map_id, gmode, round_dur, gaze_m, GameState.get_match_options_dict())


func _on_status_message(text: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = text


func _update_3d_squad() -> void:
	if _stage_3d == null or not GameState.lobby_3d_enabled:
		return
	var slots: Array[Dictionary] = []
	var connected := NetworkManager.transport_mode != GameState.TransportMode.NONE
	var local_id := multiplayer.get_unique_id() if (connected and multiplayer.has_multiplayer_peer()) else -1

	if not connected or NetworkManager.players.is_empty():
		# Solo/Offline Lobby: show local player hero on Center Pedestal!
		var role := GameState.Role.ENTITY if _preview_as_entity else GameState.Role.SHOOTER
		var skin_name: String = str(CharacterCatalog.get_entity_skin(NetworkManager.local_entity_skin)["name"]) if _preview_as_entity else str(CharacterCatalog.get_shooter_skin(NetworkManager.local_shooter_skin)["name"])
		var p_name := _name_edit.text.strip_edges() if _name_edit != null else NetworkManager.local_player_name
		if p_name.is_empty():
			p_name = NetworkManager.local_player_name
		slots.append({
			"occupied": true,
			"name": p_name,
			"sub": skin_name,
			"role": role,
			"shooter_skin": NetworkManager.local_shooter_skin,
			"entity_skin": NetworkManager.local_entity_skin,
			"glove_skin": NetworkManager.local_glove_skin,
			"knife_skin": NetworkManager.local_knife_skin,
			"preview_knife": (_active_page == 1 and _preview_knife_in_locker),
			"accent": UiTheme.COL_CRIMSON if _preview_as_entity else UiTheme.COL_CYAN,
		})
		for bi in range(GameState.MAX_PLAYERS - 1):
			if bi < GameState.bot_fill_count:
				var is_e_bot := (bi == 0 and not _preview_as_entity) or (bi == 1 and GameState.entity_count >= 2)
				var bs := (bi + 1) % CharacterCatalog.SHOOTER_SKINS.size()
				var be := (bi + 2) % CharacterCatalog.ENTITY_SKINS.size()
				var bg := (bi + 1) % CharacterCatalog.GLOVE_SKINS.size()
				var bsk := str(CharacterCatalog.get_entity_skin(be)["name"]) if is_e_bot else str(CharacterCatalog.get_shooter_skin(bs)["name"])
				slots.append({
					"occupied": true,
					"name": "Bot %d [IA]" % (bi + 1),
					"sub": bsk,
					"role": GameState.Role.ENTITY if is_e_bot else GameState.Role.SHOOTER,
					"shooter_skin": bs,
					"entity_skin": be,
					"glove_skin": bg,
					"accent": UiTheme.COL_CRIMSON if is_e_bot else UiTheme.COL_AMBER,
				})
			else:
				slots.append({"occupied": false})
	else:
		# Put local player ALWAYS on Center Hero Pedestal (slot 0), teammates on slots 1..5!
		var peer_ids: Array = NetworkManager.players.keys()
		peer_ids.sort()
		var ordered_ids: Array[int] = []
		if peer_ids.has(local_id):
			ordered_ids.append(local_id)
		for pid_v in peer_ids:
			var pid: int = int(pid_v)
			if pid != local_id:
				ordered_ids.append(pid)

		for s_idx in range(GameState.MAX_PLAYERS):
			if s_idx >= ordered_ids.size():
				slots.append({"occupied": false})
				continue
			var pid: int = ordered_ids[s_idx]
			var info: Dictionary = NetworkManager.players[pid]
			var is_chosen_ent := (GameState.entity_select_mode == GameState.EntitySelectMode.HOST_CHOSEN and pid == GameState.chosen_entity_peer_id)
			var show_ent := _preview_as_entity if (s_idx == 0) else is_chosen_ent
			if s_idx == 0 and is_chosen_ent and _active_page == 0:
				show_ent = true
			var s_id := int(info.get("shooter_skin", 0))
			var e_id := int(info.get("entity_skin", 0))
			var g_id := int(info.get("glove_skin", 0))
			var host_tag := " ★" if pid == 1 else ""
			var sk_label := str(CharacterCatalog.get_entity_skin(e_id)["name"]) if show_ent else str(CharacterCatalog.get_shooter_skin(s_id)["name"])
			slots.append({
				"occupied": true,
				"name": "%s%s" % [str(info.get("name", "Jugador")), host_tag],
				"sub": sk_label,
				"role": GameState.Role.ENTITY if show_ent else GameState.Role.SHOOTER,
				"shooter_skin": s_id,
				"entity_skin": e_id,
				"glove_skin": g_id,
				"knife_skin": int(info.get("knife_skin", 0)),
				"preview_knife": (s_idx == 0 and _active_page == 1 and _preview_knife_in_locker),
				"accent": UiTheme.COL_CRIMSON if show_ent else UiTheme.COL_CYAN,
			})

	_stage_3d.update_squad_slots(slots)


func _queue_refresh_lobby_ui() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	call_deferred("_flush_refresh_lobby_ui")


func _flush_refresh_lobby_ui() -> void:
	_refresh_queued = false
	_refresh_lobby_ui()


func _refresh_lobby_ui() -> void:
	if _players_list_vbox == null:
		return
	_updating_ui = true

	var connected := NetworkManager.transport_mode != GameState.TransportMode.NONE
	var is_host := NetworkManager.is_host()
	var steam_ready := NetworkManager.is_steam_ready()

	_steam_status_lbl.text = ("● " + NetworkManager.get_steam_status_text()) if steam_ready else NetworkManager.get_steam_status_text()
	_steam_status_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.62) if steam_ready else UiTheme.COL_AMBER)
	_steam_host_btn.disabled = (not steam_ready) or connected
	_steam_join_btn.disabled = (not steam_ready) or connected
	_steam_invite_btn.disabled = not (steam_ready and NetworkManager.steam_lobby_id != 0)
	_steam_copy_btn.disabled = not (steam_ready and NetworkManager.steam_lobby_id != 0)
	_enet_host_btn.disabled = connected
	_enet_join_btn.disabled = connected
	_debug_btn.disabled = connected
	_disconnect_btn.visible = connected
	_quick_invite_btn.visible = (steam_ready and NetworkManager.steam_lobby_id != 0)
	if _steam_invite_overlay != null and _steam_invite_overlay.visible and NetworkManager.steam_lobby_id == 0:
		_steam_invite_overlay.visible = false
	_quick_multi_btn.text = "🌐 SALA ACTIVA" if connected else "🌐 STEAM / LAN"

	# Rebuild 3 compact squad cards
	for child in _players_list_vbox.get_children():
		_players_list_vbox.remove_child(child)
		child.queue_free()

	var peer_ids: Array = NetworkManager.players.keys()
	peer_ids.sort()
	var display_count := peer_ids.size() if connected else 1
	var active_bots := mini(GameState.bot_fill_count, maxi(0, GameState.MAX_PLAYERS - display_count))
	if active_bots > 0:
		_players_header_lbl.text = "ESCUADRÓN · %d+%d IA / %d" % [display_count, active_bots, GameState.MAX_PLAYERS]
	else:
		_players_header_lbl.text = "ESCUADRÓN · %d / %d" % [display_count, GameState.MAX_PLAYERS]

	for slot_idx in range(GameState.MAX_PLAYERS):
		var slot_card := PanelContainer.new()
		if connected and slot_idx < peer_ids.size():
			var pid: int = int(peer_ids[slot_idx])
			var info: Dictionary = NetworkManager.players[pid]
			var is_chosen_ent := (GameState.entity_select_mode == GameState.EntitySelectMode.HOST_CHOSEN and pid == GameState.chosen_entity_peer_id)
			var border_c := UiTheme.COL_CRIMSON if is_chosen_ent else Color(0.24, 0.36, 0.50, 0.85)
			slot_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.065, 0.080, 0.120, 0.92), border_c, 7, 10, 5, 1))
			var row := HBoxContainer.new()
			slot_card.add_child(row)
			var p_lbl := Label.new()
			var host_tag := " ★" if pid == 1 else ""
			var ent_tag := " · 👁" if is_chosen_ent else ""
			p_lbl.text = "%s%s%s" % [str(info.get("name", "Jugador")), host_tag, ent_tag]
			p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			p_lbl.add_theme_font_size_override("font_size", 12)
			p_lbl.add_theme_color_override("font_color", UiTheme.COL_CRIMSON.lightened(0.25) if is_chosen_ent else UiTheme.COL_TEXT_MAIN)
			row.add_child(p_lbl)
			var sk := CharacterCatalog.get_entity_skin(int(info.get("entity_skin", 0))) if is_chosen_ent else CharacterCatalog.get_shooter_skin(int(info.get("shooter_skin", 0)))
			var s_lbl := Label.new()
			s_lbl.text = str(sk["name"])
			s_lbl.add_theme_font_size_override("font_size", 10)
			s_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
			row.add_child(s_lbl)
		elif not connected and slot_idx == 0:
			slot_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.065, 0.085, 0.125, 0.92), UiTheme.COL_CYAN, 7, 10, 5, 1))
			var row := HBoxContainer.new()
			slot_card.add_child(row)
			var p_lbl := Label.new()
			p_lbl.text = "%s · TÚ" % (_name_edit.text.strip_edges() if not _name_edit.text.strip_edges().is_empty() else NetworkManager.local_player_name)
			p_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			p_lbl.add_theme_font_size_override("font_size", 12)
			p_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_MAIN)
			row.add_child(p_lbl)
			var sk := CharacterCatalog.get_shooter_skin(NetworkManager.local_shooter_skin)
			var s_lbl := Label.new()
			s_lbl.text = str(sk["name"])
			s_lbl.add_theme_font_size_override("font_size", 10)
			s_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN.lightened(0.15))
			row.add_child(s_lbl)
		elif slot_idx < display_count + active_bots:
			slot_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.08, 0.065, 0.04, 0.78), UiTheme.COL_AMBER.darkened(0.2), 7, 10, 5, 1))
			var bot_lbl := Label.new()
			bot_lbl.text = "🤖 Bot IA #%d · Listo" % (slot_idx - display_count + 1)
			bot_lbl.add_theme_font_size_override("font_size", 11)
			bot_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
			slot_card.add_child(bot_lbl)
		else:
			slot_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.028, 0.034, 0.052, 0.58), Color(0.15, 0.18, 0.25, 0.50), 7, 10, 5, 1))
			var empty_lbl := Label.new()
			empty_lbl.text = "+ Ranura %d vacía" % (slot_idx + 1)
			empty_lbl.add_theme_font_size_override("font_size", 11)
			empty_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_MUTED)
			slot_card.add_child(empty_lbl)
		_players_list_vbox.add_child(slot_card)

	# Sync host settings
	_game_mode_opt.selected = _game_mode_opt.get_item_index(GameState.game_mode)
	_game_mode_opt.disabled = connected and (not is_host)
	if _map_random_note != null:
		_map_random_note.visible = GameState.is_chase_speed_mode()
	_map_opt.selected = _map_opt.get_item_index(GameState.selected_map_id)
	_map_opt.disabled = connected and (not is_host)
	_rounds_spin.value = GameState.rounds_to_win
	_rounds_spin.editable = (not connected) or is_host
	if _round_dur_spin != null:
		_round_dur_spin.value = GameState.round_duration_seconds
		_round_dur_spin.editable = (not connected) or is_host
	if _gaze_mode_opt != null:
		_gaze_mode_opt.selected = _gaze_mode_opt.get_item_index(GameState.entity_gaze_mode)
		_gaze_mode_opt.disabled = connected and (not is_host)
	_entity_mode_opt.selected = _entity_mode_opt.get_item_index(GameState.entity_select_mode)
	_entity_mode_opt.disabled = not is_host

	# Rebuild chosen entity dropdown
	_entity_player_opt.clear()
	var selected_idx := 0
	for i in range(peer_ids.size()):
		var pid: int = int(peer_ids[i])
		var p_name: String = str(NetworkManager.players[pid].get("name", "Jugador"))
		_entity_player_opt.add_item(p_name)
		_entity_player_opt.set_item_metadata(i, pid)
		if pid == GameState.chosen_entity_peer_id:
			selected_idx = i
	if _entity_player_opt.item_count > 0:
		_entity_player_opt.selected = selected_idx
	_entity_player_opt.disabled = not is_host
	_entity_player_row.visible = (GameState.entity_select_mode == GameState.EntitySelectMode.HOST_CHOSEN) and (peer_ids.size() > 0)

	# Sync advanced rules button & modal
	_sync_rules_modal_ui()
	_sync_rules_summary_btn()

	# Giant Fortnite Play Button dynamic state (supports up to 6 players + AI Bots!)
	var total_online_count := peer_ids.size() + GameState.bot_fill_count
	if not connected:
		_hero_play_btn.disabled = false
		if GameState.bot_fill_count > 0:
			_hero_play_btn.text = "▶  JUGAR VS %d %s" % [GameState.bot_fill_count, "BOT" if GameState.bot_fill_count == 1 else "BOTS"]
		else:
			_hero_play_btn.text = "▶  JUGAR PRÁCTICA"
		UiTheme.style_button(_hero_play_btn, "play_gold", 17)
	elif is_host and total_online_count < 2:
		_hero_play_btn.disabled = true
		_hero_play_btn.text = "ESPERANDO JUGADORES · %d/%d" % [peer_ids.size(), GameState.MAX_PLAYERS]
		UiTheme.style_button(_hero_play_btn, "subtle", 14)
	elif is_host:
		_hero_play_btn.disabled = false
		_hero_play_btn.text = "▶  INICIAR PARTIDA"
		UiTheme.style_button(_hero_play_btn, "play_gold", 18)
	else:
		_hero_play_btn.disabled = true
		_hero_play_btn.text = "ESPERANDO AL HOST..."
		UiTheme.style_button(_hero_play_btn, "subtle", 14)

	_updating_ui = false
	_update_3d_squad()
