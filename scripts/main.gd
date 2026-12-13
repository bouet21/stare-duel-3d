extends Node

const ARENA_SCENE: PackedScene = preload("res://scenes/arena_map.tscn")

var _match_controller: MatchController = null
var _connected_local_player: PlayerController = null

@onready var world_slot: Node3D = $WorldSlot
@onready var viewmodel_container: SubViewportContainer = $ViewmodelLayer/ViewmodelContainer
@onready var viewmodel_viewport: SubViewport = $ViewmodelLayer/ViewmodelContainer/ViewmodelViewport
@onready var viewmodel_camera: Camera3D = $ViewmodelLayer/ViewmodelContainer/ViewmodelViewport/ViewmodelCamera
@onready var lobby_ui: Control = $CanvasLayer/LobbyUI
@onready var hud: HudUI = $CanvasLayer/HUD


func _ready() -> void:
	SfxSynth.prewarm_all()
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


func _unhandled_input(event: InputEvent) -> void:
	if _match_controller == null:
		return
	if event.is_action_pressed(&"pause_menu"):
		var show_pause: bool = not hud.is_pause_visible()
		hud.set_pause_visible(show_pause)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if show_pause else Input.MOUSE_MODE_CAPTURED


func _on_match_start_requested() -> void:
	_clear_world()
	lobby_ui.visible = false
	hud.visible = true
	hud.reset_hud_overlays()
	viewmodel_container.visible = true
	viewmodel_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	hud.set_pause_visible(false)

	_match_controller = ARENA_SCENE.instantiate() as MatchController
	world_slot.add_child(_match_controller)

	_match_controller.hud_message.connect(hud.show_banner)
	_match_controller.killfeed_event.connect(hud.push_killfeed)
	_match_controller.hit_feedback.connect(hud.show_hit_feedback)
	_match_controller.match_state_changed.connect(_bind_local_player_hud)

	_match_controller.start_match()
	_bind_local_player_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _bind_local_player_hud() -> void:
	if _match_controller == null:
		return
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
	if viewmodel_viewport != null:
		var msaa_enum := Viewport.MSAA_DISABLED
		if GameState.msaa_mode == 1:
			msaa_enum = Viewport.MSAA_2X
		elif GameState.msaa_mode >= 2:
			msaa_enum = Viewport.MSAA_4X
		viewmodel_viewport.msaa_3d = msaa_enum


func _clear_world() -> void:
	_connected_local_player = null
	if _match_controller != null and is_instance_valid(_match_controller):
		if _match_controller.get_parent() != null:
			_match_controller.get_parent().remove_child(_match_controller)
		_match_controller.queue_free()
	_match_controller = null
