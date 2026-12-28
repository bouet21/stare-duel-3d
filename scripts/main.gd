extends Node

const ARENA_SCENE: PackedScene = preload("res://scenes/arena_map.tscn")
const VoiceChatManagerScript := preload("res://scripts/audio/voice_chat_manager.gd")

var _match_controller: MatchController = null
var _connected_local_player: PlayerController = null
var _voice_manager: VoiceChatManagerScript = null
var _loading_overlay: ColorRect = null
var _loading_title_lbl: Label = null
var _loading_sub_lbl: Label = null

@onready var world_slot: Node3D = $WorldSlot
@onready var viewmodel_container: SubViewportContainer = $ViewmodelLayer/ViewmodelContainer
@onready var viewmodel_viewport: SubViewport = $ViewmodelLayer/ViewmodelContainer/ViewmodelViewport
@onready var viewmodel_camera: Camera3D = $ViewmodelLayer/ViewmodelContainer/ViewmodelViewport/ViewmodelCamera
@onready var lobby_ui: Control = $CanvasLayer/LobbyUI
@onready var hud: HudUI = $CanvasLayer/HUD


func _ready() -> void:
	SfxSynth.prewarm_all()
	_voice_manager = VoiceChatManagerScript.new()
	_voice_manager.name = "VoiceChatManager"
	add_child(_voice_manager)
	hud.voice_manager = _voice_manager
	_build_loading_overlay()

	hud.visible = false
	viewmodel_container.visible = false
	viewmodel_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	lobby_ui.visible = true
	viewmodel_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	NetworkManager.match_start_requested.connect(_on_match_start_requested)
	NetworkManager.return_to_lobby_requested.connect(_on_return_to_lobby)
	GameState.video_settings_changed.connect(_apply_viewmodel_graphics)
	_apply_viewmodel_graphics()

	hud.resume_requested.connect(_on_resume_game)
	hud.rematch_requested.connect(_on_rematch_requested)
	hud.return_to_lobby_requested.connect(func() -> void: NetworkManager.host_return_to_lobby())
	hud.disconnect_requested.connect(_on_disconnect_requested)


func _build_loading_overlay() -> void:
	var canvas := get_node_or_null("CanvasLayer")
	if canvas == null:
		return
	_loading_overlay = ColorRect.new()
	_loading_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.color = Color(0.015, 0.02, 0.032, 0.96)
	_loading_overlay.visible = false
	_loading_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_loading_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_overlay.add_child(center)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	center.add_child(v)

	_loading_title_lbl = Label.new()
	_loading_title_lbl.text = "CARGANDO ARENA..."
	_loading_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_title_lbl.add_theme_font_size_override("font_size", 28)
	_loading_title_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
	v.add_child(_loading_title_lbl)

	_loading_sub_lbl = Label.new()
	_loading_sub_lbl.text = "Preparando partida..."
	_loading_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_sub_lbl.add_theme_font_size_override("font_size", 14)
	_loading_sub_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	v.add_child(_loading_sub_lbl)


func _flash_loading_transition(title_txt: String, sub_txt: String) -> void:
	if _loading_overlay == null:
		return
	_loading_title_lbl.text = title_txt
	_loading_sub_lbl.text = sub_txt
	_loading_overlay.modulate.a = 1.0
	_loading_overlay.visible = true
	var tw := _loading_overlay.create_tween()
	tw.tween_interval(0.28)
	tw.tween_property(_loading_overlay, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void: _loading_overlay.visible = false)


func _unhandled_input(event: InputEvent) -> void:
	if _match_controller == null:
		return
	if event.is_action_pressed(&"pause_menu"):
		if hud.is_chat_open():
			hud.close_chat(true)
			get_viewport().set_input_as_handled()
			return
		if GameState.current_phase == GameState.MatchPhase.MATCH_END:
			return
		var show_pause: bool = not hud.is_pause_visible()
		hud.set_pause_visible(show_pause)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if show_pause else Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"chat_open") and not hud.is_pause_visible() and not hud.is_chat_open():
		if GameState.current_phase != GameState.MatchPhase.MATCH_END:
			hud.open_chat()
			get_viewport().set_input_as_handled()


func _on_match_start_requested() -> void:
	_clear_world()
	lobby_ui.visible = false
	hud.visible = true
	hud.reset_hud_overlays()
	viewmodel_container.visible = true
	viewmodel_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	hud.set_pause_visible(false)

	var map_idx := clampi(GameState.selected_map_id, 0, ArenaBuilder.MAPS.size() - 1)
	var m_name := str(ArenaBuilder.MAPS[map_idx]["name"]).to_upper()
	_flash_loading_transition("CARGANDO %s" % m_name, "%s · %s" % [GameState.get_mode_name().to_upper(), str(GameState.get_weapon_def()["name"]).to_upper()])

	_match_controller = ARENA_SCENE.instantiate() as MatchController
	world_slot.add_child(_match_controller)
	if _voice_manager != null:
		_voice_manager.match_controller = _match_controller

	_match_controller.hud_message.connect(hud.show_banner)
	_match_controller.killfeed_event.connect(hud.push_killfeed)
	_match_controller.structured_killfeed_event.connect(hud.push_structured_killfeed)
	_match_controller.hit_feedback.connect(hud.show_hit_feedback)
	_match_controller.local_player_damaged.connect(hud.show_damage_taken)
	_match_controller.local_player_killed.connect(hud.show_death_notice)
	_match_controller.match_ended_stats.connect(hud.show_match_end_summary)
	_match_controller.match_state_changed.connect(_bind_local_player_hud)

	_match_controller.start_match()
	_bind_local_player_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _bind_local_player_hud() -> void:
	if _match_controller == null:
		return
	# Clear Match-End MVP overlay & pause menu on ALL clients when Host starts a Rematch (Round 1)!
	if GameState.current_phase != GameState.MatchPhase.MATCH_END and hud._mvp_backdrop != null and hud._mvp_backdrop.visible:
		hud.reset_hud_overlays()
		hud.set_pause_visible(false)
	if GameState.current_phase == GameState.MatchPhase.FREEZE_TIME and not hud.is_pause_visible():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var local_p := _match_controller.get_local_player()
	if local_p != null:
		local_p.viewmodel_camera = viewmodel_camera
	if local_p != null and local_p != _connected_local_player:
		if _connected_local_player != null and is_instance_valid(_connected_local_player):
			if _connected_local_player.local_hud_updated.is_connected(hud.update_player_state):
				_connected_local_player.local_hud_updated.disconnect(hud.update_player_state)
		_connected_local_player = local_p
		_connected_local_player.local_hud_updated.connect(hud.update_player_state)


func _on_resume_game() -> void:
	hud.set_pause_visible(false)
	if GameState.current_phase != GameState.MatchPhase.MATCH_END:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_rematch_requested() -> void:
	if NetworkManager.is_host() and _match_controller != null:
		hud.reset_hud_overlays()
		hud.set_pause_visible(false)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		_match_controller.host_restart_match()


func _on_return_to_lobby() -> void:
	_clear_world()
	hud.reset_hud_overlays()
	hud.visible = false
	viewmodel_container.visible = false
	viewmodel_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hud.set_pause_visible(false)
	lobby_ui.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_disconnect_requested() -> void:
	NetworkManager.disconnect_session()
	_on_return_to_lobby()


func _apply_viewmodel_graphics() -> void:
	if viewmodel_container != null:
		# stretch_shrink = 2 cuts Viewmodel SubViewport pixel count by 4x on both Vulkan AND OpenGL 3!
		viewmodel_container.stretch_shrink = 2 if (GameState.potato_shading or GameState.render_scale <= 0.60) else 1
	if viewmodel_viewport != null:
		var msaa_enum := Viewport.MSAA_DISABLED
		if GameState.msaa_mode == 1:
			msaa_enum = Viewport.MSAA_2X
		elif GameState.msaa_mode >= 2:
			msaa_enum = Viewport.MSAA_4X
		viewmodel_viewport.msaa_3d = msaa_enum
		viewmodel_viewport.scaling_3d_scale = clampf(GameState.render_scale, 0.50, 1.0)
		viewmodel_viewport.mesh_lod_threshold = 4.0 if GameState.potato_shading else 1.0


func _clear_world() -> void:
	_connected_local_player = null
	if _voice_manager != null:
		_voice_manager.match_controller = null
	if _match_controller != null and is_instance_valid(_match_controller):
		if _match_controller.get_parent() != null:
			_match_controller.get_parent().remove_child(_match_controller)
		_match_controller.queue_free()
	_match_controller = null
	for pid_var in NetworkManager.players.keys():
		var pid: int = int(pid_var)
		if pid >= 8000 and pid < 9000:
			NetworkManager.players.erase(pid)
