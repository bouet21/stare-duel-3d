class_name HudUI
extends Control

signal resume_requested
signal rematch_requested
signal return_to_lobby_requested
signal disconnect_requested

## Dynamic CS2-style crosshair & hitmarker painter
class CrosshairOverlay extends Control:
	var is_entity: bool = false
	var is_frozen: bool = false
	var spread_rad: float = 0.004
	var hit_timer: float = 0.0
	var hit_max_timer: float = 0.24
	var hit_color: Color = Color.WHITE
	var hit_is_crit: bool = false
	var dmg_arc_timer: float = 0.0
	var dmg_arc_max: float = 0.72
	var dmg_arc_angle: float = 0.0
	var dmg_arc_has_dir: bool = false
	var dmg_arc_crit: bool = false
	var _last_spread: float = -1.0
	var _last_entity: bool = false
	var _last_frozen: bool = false
	var _had_hit: bool = false
	var _had_dmg_arc: bool = false

	func _process(delta: float) -> void:
		var dirty := false
		if hit_timer > 0.0:
			hit_timer = maxf(0.0, hit_timer - delta)
			dirty = true
			_had_hit = true
		elif _had_hit:
			_had_hit = false
			dirty = true

		if dmg_arc_timer > 0.0:
			dmg_arc_timer = maxf(0.0, dmg_arc_timer - delta)
			dirty = true
			_had_dmg_arc = true
		elif _had_dmg_arc:
			_had_dmg_arc = false
			dirty = true

		if absf(spread_rad - _last_spread) > 0.0004 or is_entity != _last_entity or is_frozen != _last_frozen:
			_last_spread = spread_rad
			_last_entity = is_entity
			_last_frozen = is_frozen
			dirty = true

		if dirty:
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		if is_entity:
			var dot_col := Color(0.55, 0.55, 0.6, 0.5) if is_frozen else Color(1.0, 0.18, 0.26, 0.95)
			draw_circle(c, 4.0, dot_col)
			draw_arc(c, 14.0, 0.0, TAU, 24, dot_col, 1.5)
		else:
			var base_gap := GameState.crosshair_gap
			var dyn_extra := (spread_rad * 420.0) if GameState.crosshair_dynamic else 0.0
			var gap := clampf(base_gap + dyn_extra, 0.0, 42.0)
			var length := GameState.crosshair_size
			var thick := GameState.crosshair_thickness
			var col := GameState.get_crosshair_color()
			var dirs: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
			for dir in dirs:
				var p1: Vector2 = c + dir * gap
				var p2: Vector2 = c + dir * (gap + length)
				draw_line(p1, p2, Color(0, 0, 0, 0.80), thick + 2.0)
				draw_line(p1, p2, col, thick)
			if GameState.crosshair_dot:
				draw_circle(c, maxf(1.5, thick * 0.75) + 0.9, Color(0, 0, 0, 0.80))
				draw_circle(c, maxf(1.5, thick * 0.75), col)

		# Snappy Fortnite-style Hitmarker X with initial pop expansion
		if hit_timer > 0.0:
			var frac := clampf(hit_timer / hit_max_timer, 0.0, 1.0)
			var pop := 1.0 + frac * (0.45 if hit_is_crit else 0.25)
			var hc := Color(hit_color.r, hit_color.g, hit_color.b, minf(frac * 1.6, 1.0))
			var d1 := (7.0 if hit_is_crit else 5.5) * pop
			var d2 := (20.0 if hit_is_crit else 15.0) * pop
			var w := 3.4 if hit_is_crit else 2.5
			var bg_col := Color(0.0, 0.0, 0.0, hc.a * 0.65)
			var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
			for corner in corners:
				var p1: Vector2 = c + corner * d1
				var p2: Vector2 = c + corner * d2
				draw_line(p1, p2, bg_col, w + 2.2)
				draw_line(p1, p2, hc, w)

		# Sleek directional crimson hit indicator arc pointing toward shooter!
		if dmg_arc_timer > 0.0 and dmg_arc_has_dir:
			var a_frac := clampf(dmg_arc_timer / maxf(dmg_arc_max, 0.01), 0.0, 1.0)
			var alpha := minf(a_frac * 1.45, 0.94)
			var rad := 66.0 + (1.0 - a_frac) * 8.0
			var half_span := 0.44 if dmg_arc_crit else 0.34
			var a_start := dmg_arc_angle - half_span
			var a_end := dmg_arc_angle + half_span
			draw_arc(c, rad, a_start, a_end, 16, Color(0.0, 0.0, 0.0, alpha * 0.45), 8.5, true)
			var arc_col := Color(1.0, 0.24, 0.16, alpha) if dmg_arc_crit else Color(1.0, 0.16, 0.22, alpha)
			draw_arc(c, rad, a_start, a_end, 16, arc_col, 5.2, true)
			# Crisp directional chevron tip pointing outward toward attacker
			var tip_dir := Vector2(cos(dmg_arc_angle), sin(dmg_arc_angle))
			var perp := Vector2(-tip_dir.y, tip_dir.x)
			var tip := c + tip_dir * (rad + 11.0)
			var base_l := c + tip_dir * (rad + 2.0) - perp * 7.5
			var base_r := c + tip_dir * (rad + 2.0) + perp * 7.5
			draw_colored_polygon(PackedVector2Array([tip, base_l, base_r]), arc_col)


## Floating Fortnite-style arced damage number popup
class FloatingDamagePopup extends Label:
	var vel: Vector2 = Vector2.ZERO
	var life: float = 0.85
	var max_life: float = 0.85
	var base_scale: float = 1.0

	func _process(delta: float) -> void:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		vel.y += 240.0 * delta
		position += vel * delta
		var elapsed := max_life - life
		var pop := 1.0 + maxf(0.0, 1.0 - elapsed / 0.14) * 0.45
		scale = Vector2.ONE * (base_scale * pop)
		modulate.a = clampf(life / 0.28, 0.0, 1.0)


var _crosshair: CrosshairOverlay
var _frozen_overlay: ColorRect
var _frozen_lbl: Label
var _top_panel: PanelContainer
var _top_round_lbl: Label
var _top_timer_lbl: Label
var _top_role_lbl: Label

var _fps_panel: PanelContainer
var _fps_lbl: Label
var _fps_accum: float = 0.0
var _last_timer_sec: int = -1
var _last_round_num: int = -1
var _last_speed_u: int = -1
var _last_walljump_tag: int = -1
var _last_hp_key: String = ""
var _last_ammo_key: String = ""
var _last_role_key: int = -1
var _last_ability_key: String = ""
var _last_freeze_pill_key: String = ""
var _last_spectate_name: String = ""

var _banner_panel: PanelContainer
var _banner_title: Label
var _banner_sub: Label
var _banner_timer: float = 0.0

var _hp_lbl: Label
var _hp_delta_lbl: Label
var _hp_bar: ProgressBar
var _hp_bar_fill: StyleBoxFlat
var _hp_bar_ghost: ProgressBar
var _hp_ghost_val: float = 100.0
var _hp_current_val: int = 100
var _hp_is_low: bool = false
var _hp_delta_timer: float = 0.0
var _bl_flash_timer: float = 0.0
var _bl_normal_sb: StyleBoxFlat
var _bl_hit_sb: StyleBoxFlat
var _damage_vignette: ColorRect
var _damage_vig_mat: ShaderMaterial
var _damage_vig_intensity: float = 0.0
var _damage_pulse_t: float = 0.0
var _bl_panel: PanelContainer
var _ab_panel: PanelContainer
var _br_panel: PanelContainer
var _speed_lbl: Label
var _speed_bar: ProgressBar
var _speed_bar_fill: StyleBoxFlat
var _ammo_lbl: Label
var _ability_lbl: Label
var _ability_bar: ProgressBar
var _ability_bar_fill: StyleBoxFlat
var _freeze_pill: PanelContainer
var _freeze_pill_lbl: Label
var _mode_obj_panel: PanelContainer
var _mode_obj_lbl: Label
var _mode_obj_bar: ProgressBar

# Upgraded Spectator Console & Death Notice Card (v2.0.1)
var _spectate_root: VBoxContainer
var _spectate_roster_row: HBoxContainer
var _spectate_panel: PanelContainer
var _spectate_name_lbl: Label
var _spectate_role_lbl: Label
var _spectate_cam_lbl: Label
var _spectate_hp_lbl: Label
var _spectate_hp_bar: ProgressBar
var _spectate_hp_fill: StyleBoxFlat
var _spectate_meta_lbl: Label
var _spectate_hint_lbl: Label
var _last_spectate_sig: String = ""
var _last_roster_sig: String = ""

var _death_flash_rect: ColorRect
var _death_notice_panel: PanelContainer
var _death_notice_title: Label
var _death_notice_method: Label
var _death_notice_sub: Label
var _death_notice_timer: float = 0.0

var _status_tint_rect: ColorRect
var _hit_text_lbl: Label
var _hit_text_timer: float = 0.0

var _killfeed_vbox: VBoxContainer
var _scoreboard_panel: PanelContainer
var _scoreboard_vbox: VBoxContainer
var _scoreboard_was_visible: bool = false

# Voice, Text Chat, Weapon Tag & MVP Summary (v2.0.0)
const VoiceChatManagerScript := preload("res://scripts/audio/voice_chat_manager.gd")
var voice_manager: VoiceChatManagerScript = null
var _weapon_tag_lbl: Label
var _voice_pill: PanelContainer
var _voice_lbl: Label
var _voice_accum: float = 0.0
var _chat_box: VBoxContainer
var _chat_history: VBoxContainer
var _chat_input_panel: PanelContainer
var _chat_input: LineEdit
var _chat_open: bool = false
var _mvp_backdrop: ColorRect
var _mvp_title_lbl: Label
var _mvp_sub_lbl: Label
var _mvp_badge_lbl: Label
var _mvp_table_vbox: VBoxContainer
var _mvp_rematch_btn: Button
var _mvp_lobby_btn: Button

var _pause_backdrop: ColorRect
var _pause_fps_lbl: Label
var _pause_context_lbl: Label
var _pause_video_sync_cb: Callable
var _pause_audio_sync_cb: Callable
var _pause_controls_sync_cb: Callable
var _pause_sens_slider: HSlider
var _pause_sens_lbl: Label
var _pause_pad_sens_slider: HSlider
var _pause_pad_sens_lbl: Label
var _pause_pad_vib_chk: CheckButton
var _pause_vfov_slider: HSlider
var _pause_vfov_lbl: Label
var _pause_resume_btn: Button
var _rematch_btn: Button
var _lobby_btn: Button
var _cached_ability_key_str: String = "E"
var _last_mode_obj_text: String = ""
var _last_spec_is_entity: int = -1
var _last_spec_speed_str: String = ""


func _ready() -> void:
	_build_hud()
	_cached_ability_key_str = GameState.get_action_key_label(&"use_ability").to_upper()
	NetworkManager.players_updated.connect(_on_players_updated_hud)
	NetworkManager.pings_updated.connect(_on_players_updated_hud)
	NetworkManager.chat_message_received.connect(_on_chat_message_received)
	GameState.video_settings_changed.connect(_on_video_settings_changed)
	GameState.audio_settings_changed.connect(_on_audio_settings_changed)
	GameState.controls_changed.connect(_on_controls_changed_hud)
	GameState.crosshair_settings_changed.connect(_on_crosshair_settings_changed)
	_on_video_settings_changed()
	_on_audio_settings_changed()


func _exit_tree() -> void:
	if NetworkManager.players_updated.is_connected(_on_players_updated_hud):
		NetworkManager.players_updated.disconnect(_on_players_updated_hud)
	if NetworkManager.pings_updated.is_connected(_on_players_updated_hud):
		NetworkManager.pings_updated.disconnect(_on_players_updated_hud)
	if NetworkManager.chat_message_received.is_connected(_on_chat_message_received):
		NetworkManager.chat_message_received.disconnect(_on_chat_message_received)
	if GameState.video_settings_changed.is_connected(_on_video_settings_changed):
		GameState.video_settings_changed.disconnect(_on_video_settings_changed)
	if GameState.audio_settings_changed.is_connected(_on_audio_settings_changed):
		GameState.audio_settings_changed.disconnect(_on_audio_settings_changed)
	if GameState.controls_changed.is_connected(_on_controls_changed_hud):
		GameState.controls_changed.disconnect(_on_controls_changed_hud)
	if GameState.crosshair_settings_changed.is_connected(_on_crosshair_settings_changed):
		GameState.crosshair_settings_changed.disconnect(_on_crosshair_settings_changed)


func _on_controls_changed_hud() -> void:
	_cached_ability_key_str = GameState.get_action_key_label(&"use_ability").to_upper()
	_last_ability_key = ""
	if _pause_controls_sync_cb.is_valid():
		_pause_controls_sync_cb.call()


func _on_crosshair_settings_changed() -> void:
	if _crosshair != null:
		_crosshair.queue_redraw()


func is_chat_open() -> bool:
	return _chat_open


func open_chat() -> void:
	if _pause_backdrop.visible or (_mvp_backdrop != null and _mvp_backdrop.visible):
		return
	_chat_open = true
	_chat_input_panel.visible = true
	_chat_input.text = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_chat_input.grab_focus()


func close_chat(recapture: bool = true) -> void:
	_chat_open = false
	if _chat_input_panel != null:
		_chat_input_panel.visible = false
	if _chat_input != null:
		_chat_input.release_focus()
	if recapture and not _pause_backdrop.visible and (_mvp_backdrop == null or not _mvp_backdrop.visible) and GameState.current_phase != GameState.MatchPhase.MATCH_END:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_chat_submitted(text: String) -> void:
	var msg := text.strip_edges()
	if not msg.is_empty():
		NetworkManager.send_chat_message(msg)
	close_chat(true)


func _on_chat_message_received(sender_name: String, message: String, col: Color) -> void:
	if _chat_history == null:
		return
	var lbl := Label.new()
	lbl.text = "%s: %s" % [sender_name, message]
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(340, 0)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.95))
	lbl.add_theme_constant_override("outline_size", 4)
	_chat_history.add_child(lbl)
	while _chat_history.get_child_count() > 6:
		var old := _chat_history.get_child(0)
		_chat_history.remove_child(old)
		old.queue_free()
	var tw := lbl.create_tween()
	tw.tween_interval(9.5)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.8)
	tw.tween_callback(lbl.queue_free)


func _on_audio_settings_changed() -> void:
	if _pause_audio_sync_cb.is_valid():
		_pause_audio_sync_cb.call()


func _on_players_updated_hud() -> void:
	if _scoreboard_panel != null and _scoreboard_panel.visible:
		_refresh_scoreboard()


func _on_video_settings_changed() -> void:
	if _fps_panel != null:
		_fps_panel.visible = GameState.show_fps_counter
	if _pause_video_sync_cb.is_valid():
		_pause_video_sync_cb.call()
	if _pause_sens_slider != null:
		_pause_sens_slider.set_value_no_signal(GameState.mouse_sensitivity)
		_pause_sens_lbl.text = "%.4f" % GameState.mouse_sensitivity
	if _pause_vfov_slider != null:
		_pause_vfov_slider.set_value_no_signal(GameState.viewmodel_fov)
		_pause_vfov_lbl.text = "%d°" % int(GameState.viewmodel_fov)


func _build_hud() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 0. Subtle full-screen status tint (behind HUD widgets: icy blue slow / violet cloak)
	_status_tint_rect = ColorRect.new()
	_status_tint_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_status_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_tint_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_status_tint_rect.visible = false
	add_child(_status_tint_rect)

	# 0b. Clean radial crimson edge vignette for incoming damage & low-HP pulse (center stays 100% clear!)
	_damage_vignette = ColorRect.new()
	_damage_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vig_shader := Shader.new()
	vig_shader.code = """
shader_type canvas_item;
uniform float hit_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp_intensity : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	float dist = length(uv * vec2(0.90, 1.02));
	float edge = smoothstep(0.56, 1.28, dist);
	float sharp_rim = smoothstep(0.84, 1.34, dist);
	float a_hit = (edge * 0.36 + sharp_rim * 0.24) * hit_intensity;
	float a_low = (edge * 0.20 + sharp_rim * 0.16) * low_hp_intensity;
	float alpha = clamp(a_hit + a_low, 0.0, 0.52);
	vec3 col = mix(vec3(0.72, 0.04, 0.09), vec3(1.0, 0.14, 0.16), clamp(hit_intensity * 1.1, 0.0, 1.0));
	COLOR = vec4(col, alpha);
}
"""
	_damage_vig_mat = ShaderMaterial.new()
	_damage_vig_mat.shader = vig_shader
	_damage_vignette.material = _damage_vig_mat
	_damage_vignette.visible = false
	add_child(_damage_vignette)

	# 1. Entity Frozen full-screen crimson border warning
	_frozen_overlay = ColorRect.new()
	_frozen_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frozen_overlay.color = Color(0.80, 0.05, 0.12, 0.24)
	_frozen_overlay.visible = false
	_frozen_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frozen_overlay)

	_frozen_lbl = Label.new()
	_frozen_lbl.text = "👁 TE ESTÁN MIRANDO — INMOVILIZADO"
	_frozen_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_frozen_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_frozen_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_frozen_lbl.position = Vector2(-280, 112)
	_frozen_lbl.size = Vector2(560, 48)
	_frozen_lbl.add_theme_font_size_override("font_size", 24)
	_frozen_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.88))
	_frozen_lbl.add_theme_color_override("font_outline_color", Color(0.55, 0.0, 0.05))
	_frozen_lbl.add_theme_constant_override("outline_size", 6)
	_frozen_lbl.visible = false
	add_child(_frozen_lbl)

	# 2. Dynamic Crosshair
	_crosshair = CrosshairOverlay.new()
	_crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crosshair)

	# Hit text ("IMMORTAL!" / "HEADSHOT!") right below crosshair
	_hit_text_lbl = Label.new()
	_hit_text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hit_text_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_hit_text_lbl.position = Vector2(-140, 26)
	_hit_text_lbl.size = Vector2(280, 32)
	_hit_text_lbl.add_theme_font_size_override("font_size", 16)
	_hit_text_lbl.add_theme_constant_override("outline_size", 4)
	_hit_text_lbl.visible = false
	add_child(_hit_text_lbl)

	# 3. Top Center Round / Timer / Role Bar
	_top_panel = UiTheme.make_hud_box(Color(0.22, 0.34, 0.46, 0.85), 2)
	_top_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top_panel.position = Vector2(-235, 14)
	_top_panel.custom_minimum_size = Vector2(470, 54)
	add_child(_top_panel)

	var top_hbox := HBoxContainer.new()
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hbox.add_theme_constant_override("separation", 24)
	_top_panel.add_child(top_hbox)

	_top_round_lbl = Label.new()
	_top_round_lbl.text = "RONDA 1 · META 5"
	_top_round_lbl.add_theme_font_size_override("font_size", 13)
	_top_round_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	top_hbox.add_child(_top_round_lbl)

	_top_timer_lbl = Label.new()
	_top_timer_lbl.text = "01:30"
	_top_timer_lbl.add_theme_font_size_override("font_size", 24)
	_top_timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	top_hbox.add_child(_top_timer_lbl)

	_top_role_lbl = Label.new()
	_top_role_lbl.text = "PISTOLERO"
	_top_role_lbl.add_theme_font_size_override("font_size", 14)
	top_hbox.add_child(_top_role_lbl)

	# 4. Top Right Live FPS Counter Pill + Killfeed below it
	_fps_panel = UiTheme.make_hud_box(Color(0.18, 0.24, 0.34, 0.8), 1)
	_fps_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps_panel.position = Vector2(-212, 14)
	_fps_panel.custom_minimum_size = Vector2(196, 30)
	add_child(_fps_panel)

	_fps_lbl = Label.new()
	_fps_lbl.text = "--- FPS · -- ms"
	_fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_lbl.add_theme_font_size_override("font_size", 12)
	_fps_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.62))
	_fps_panel.add_child(_fps_lbl)

	_killfeed_vbox = VBoxContainer.new()
	_killfeed_vbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_killfeed_vbox.position = Vector2(-436, 52)
	_killfeed_vbox.size = Vector2(420, 220)
	_killfeed_vbox.add_theme_constant_override("separation", 5)
	_killfeed_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_killfeed_vbox)

	# 5. Center Announcement Banner
	_banner_panel = UiTheme.make_hud_box(UiTheme.COL_CRIMSON, 2)
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER)
	_banner_panel.position = Vector2(-310, -155)
	_banner_panel.custom_minimum_size = Vector2(620, 88)
	_banner_panel.visible = false
	add_child(_banner_panel)

	var banner_vbox := VBoxContainer.new()
	banner_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_panel.add_child(banner_vbox)

	_banner_title = Label.new()
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_font_size_override("font_size", 24)
	banner_vbox.add_child(_banner_title)

	_banner_sub = Label.new()
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.add_theme_font_size_override("font_size", 14)
	_banner_sub.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	banner_vbox.add_child(_banner_sub)

	# 6. Bottom Left: HP + Health Bar + Damage Delta + CS2 Bhop Speedometer
	_bl_normal_sb = UiTheme.make_panel_style(UiTheme.COL_CARD_HUD, Color(0.20, 0.30, 0.42, 0.85), 6, 14, 9, 2)
	_bl_normal_sb.shadow_size = 6
	_bl_hit_sb = UiTheme.make_panel_style(Color(0.16, 0.04, 0.06, 0.92), UiTheme.COL_CRIMSON, 6, 14, 9, 2)
	_bl_hit_sb.shadow_size = 8
	_bl_panel = PanelContainer.new()
	_bl_panel.add_theme_stylebox_override("panel", _bl_normal_sb)
	_bl_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_bl_panel.position = Vector2(20, -130)
	_bl_panel.custom_minimum_size = Vector2(276, 110)
	add_child(_bl_panel)

	var bl_vbox := VBoxContainer.new()
	bl_vbox.add_theme_constant_override("separation", 5)
	_bl_panel.add_child(bl_vbox)

	var hp_top_row := HBoxContainer.new()
	hp_top_row.add_theme_constant_override("separation", 8)
	bl_vbox.add_child(hp_top_row)

	_hp_lbl = Label.new()
	_hp_lbl.text = "HP  100"
	_hp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_lbl.add_theme_font_size_override("font_size", 24)
	hp_top_row.add_child(_hp_lbl)

	_hp_delta_lbl = Label.new()
	_hp_delta_lbl.text = ""
	_hp_delta_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_delta_lbl.add_theme_font_size_override("font_size", 18)
	_hp_delta_lbl.add_theme_color_override("font_color", Color(1.0, 0.28, 0.32))
	_hp_delta_lbl.visible = false
	hp_top_row.add_child(_hp_delta_lbl)

	# Sleek HP bar with crimson trailing damage-drain ghost bar so HP loss is unmistakable!
	var hp_bar_wrap := Control.new()
	hp_bar_wrap.custom_minimum_size = Vector2(246, 8)
	bl_vbox.add_child(hp_bar_wrap)

	_hp_bar_ghost = ProgressBar.new()
	_hp_bar_ghost.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_bar_ghost.max_value = 100.0
	_hp_bar_ghost.value = 100.0
	_hp_bar_ghost.show_percentage = false
	var hbg_bg := StyleBoxFlat.new()
	hbg_bg.bg_color = Color(0.08, 0.10, 0.14, 0.95)
	hbg_bg.set_corner_radius_all(3)
	var hbg_fill := StyleBoxFlat.new()
	hbg_fill.bg_color = Color(1.0, 0.38, 0.34, 0.85)
	hbg_fill.set_corner_radius_all(3)
	_hp_bar_ghost.add_theme_stylebox_override("background", hbg_bg)
	_hp_bar_ghost.add_theme_stylebox_override("fill", hbg_fill)
	hp_bar_wrap.add_child(_hp_bar_ghost)

	_hp_bar = ProgressBar.new()
	_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_bar.max_value = 100.0
	_hp_bar.value = 100.0
	_hp_bar.show_percentage = false
	var hb_empty := StyleBoxEmpty.new()
	_hp_bar_fill = StyleBoxFlat.new()
	_hp_bar_fill.bg_color = Color(0.40, 0.96, 0.56)
	_hp_bar_fill.set_corner_radius_all(3)
	_hp_bar.add_theme_stylebox_override("background", hb_empty)
	_hp_bar.add_theme_stylebox_override("fill", _hp_bar_fill)
	hp_bar_wrap.add_child(_hp_bar)

	_speed_lbl = Label.new()
	_speed_lbl.text = "BHOP VEL: 0 / 380 u/s"
	_speed_lbl.add_theme_font_size_override("font_size", 13)
	_speed_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	bl_vbox.add_child(_speed_lbl)

	_speed_bar = ProgressBar.new()
	_speed_bar.max_value = 1.0
	_speed_bar.show_percentage = false
	_speed_bar.custom_minimum_size = Vector2(236, 9)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.08, 0.10, 0.14, 0.95)
	bar_bg.set_corner_radius_all(3)
	_speed_bar_fill = StyleBoxFlat.new()
	_speed_bar_fill.bg_color = UiTheme.COL_CYAN
	_speed_bar_fill.set_corner_radius_all(3)
	_speed_bar.add_theme_stylebox_override("background", bar_bg)
	_speed_bar.add_theme_stylebox_override("fill", _speed_bar_fill)
	bl_vbox.add_child(_speed_bar)

	# 7. Bottom Right: Ability Cooldown Pill + Ammo / Role Status
	_ab_panel = UiTheme.make_hud_box(UiTheme.COL_CYAN, 2)
	_ab_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_ab_panel.position = Vector2(-296, -148)
	_ab_panel.custom_minimum_size = Vector2(276, 52)
	add_child(_ab_panel)

	var ab_vbox := VBoxContainer.new()
	ab_vbox.add_theme_constant_override("separation", 5)
	_ab_panel.add_child(ab_vbox)

	_ability_lbl = Label.new()
	_ability_lbl.text = "[E] HABILIDAD — LISTA"
	_ability_lbl.add_theme_font_size_override("font_size", 12)
	_ability_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	ab_vbox.add_child(_ability_lbl)

	_ability_bar = ProgressBar.new()
	_ability_bar.max_value = 1.0
	_ability_bar.value = 1.0
	_ability_bar.show_percentage = false
	_ability_bar.custom_minimum_size = Vector2(236, 7)
	var ab_bg := StyleBoxFlat.new()
	ab_bg.bg_color = Color(0.08, 0.10, 0.14, 0.95)
	ab_bg.set_corner_radius_all(3)
	_ability_bar_fill = StyleBoxFlat.new()
	_ability_bar_fill.bg_color = Color(0.42, 0.96, 0.78)
	_ability_bar_fill.set_corner_radius_all(3)
	_ability_bar.add_theme_stylebox_override("background", ab_bg)
	_ability_bar.add_theme_stylebox_override("fill", _ability_bar_fill)
	ab_vbox.add_child(_ability_bar)

	# Tag Mode 2s Freeze / 2s Immunity Pill (Top Center below round bar)
	_freeze_pill = UiTheme.make_hud_box(UiTheme.COL_AMBER, 2)
	_freeze_pill.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_freeze_pill.position = Vector2(-170, 74)
	_freeze_pill.custom_minimum_size = Vector2(340, 34)
	_freeze_pill.visible = false
	add_child(_freeze_pill)

	_freeze_pill_lbl = Label.new()
	_freeze_pill_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_freeze_pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_freeze_pill_lbl.add_theme_font_size_override("font_size", 13)
	_freeze_pill.add_child(_freeze_pill_lbl)

	# Special Mode Live Objective Pill (Beacons, Hot Potato, Cursed Hill, Blackout)
	_mode_obj_panel = UiTheme.make_hud_box(UiTheme.COL_CYAN, 2)
	_mode_obj_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_mode_obj_panel.position = Vector2(-235, 114)
	_mode_obj_panel.custom_minimum_size = Vector2(470, 44)
	_mode_obj_panel.visible = false
	add_child(_mode_obj_panel)

	var mo_v := VBoxContainer.new()
	mo_v.add_theme_constant_override("separation", 4)
	_mode_obj_panel.add_child(mo_v)

	_mode_obj_lbl = Label.new()
	_mode_obj_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_obj_lbl.add_theme_font_size_override("font_size", 13)
	_mode_obj_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0))
	mo_v.add_child(_mode_obj_lbl)

	_mode_obj_bar = ProgressBar.new()
	_mode_obj_bar.max_value = 1.0
	_mode_obj_bar.value = 0.0
	_mode_obj_bar.show_percentage = false
	_mode_obj_bar.custom_minimum_size = Vector2(430, 6)
	_mode_obj_bar.visible = false
	mo_v.add_child(_mode_obj_bar)

	# Death Impact Soft Crimson Flash & Clear Kill Notice Card
	_death_flash_rect = ColorRect.new()
	_death_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death_flash_rect.color = Color(0.85, 0.06, 0.12, 0.0)
	_death_flash_rect.visible = false
	_death_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_death_flash_rect)

	_death_notice_panel = UiTheme.make_glass_card(UiTheme.COL_CRIMSON, 3, 24, 14)
	_death_notice_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_death_notice_panel.position = Vector2(-290, 140)
	_death_notice_panel.custom_minimum_size = Vector2(580, 108)
	_death_notice_panel.visible = false
	_death_notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_death_notice_panel)

	var dn_v := VBoxContainer.new()
	dn_v.alignment = BoxContainer.ALIGNMENT_CENTER
	dn_v.add_theme_constant_override("separation", 5)
	_death_notice_panel.add_child(dn_v)

	_death_notice_title = Label.new()
	_death_notice_title.text = "☠ TE HA ELIMINADO JUGADOR"
	_death_notice_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_notice_title.add_theme_font_size_override("font_size", 24)
	_death_notice_title.add_theme_color_override("font_color", Color(1.0, 0.30, 0.34))
	dn_v.add_child(_death_notice_title)

	_death_notice_method = Label.new()
	_death_notice_method.text = "🎯 HEADSHOT · USP-S"
	_death_notice_method.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_notice_method.add_theme_font_size_override("font_size", 15)
	_death_notice_method.add_theme_color_override("font_color", UiTheme.COL_AMBER)
	dn_v.add_child(_death_notice_method)

	_death_notice_sub = Label.new()
	_death_notice_sub.text = "Pasando a modo espectador · Pulsa Click para continuar"
	_death_notice_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_death_notice_sub.add_theme_font_size_override("font_size", 12)
	_death_notice_sub.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	dn_v.add_child(_death_notice_sub)

	# Upgraded CS2/Valorant Spectator Console (Bottom Center when dead)
	_spectate_root = VBoxContainer.new()
	_spectate_root.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_spectate_root.position = Vector2(-300, -172)
	_spectate_root.custom_minimum_size = Vector2(600, 154)
	_spectate_root.alignment = BoxContainer.ALIGNMENT_END
	_spectate_root.add_theme_constant_override("separation", 7)
	_spectate_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spectate_root.visible = false
	add_child(_spectate_root)

	_spectate_roster_row = HBoxContainer.new()
	_spectate_roster_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_spectate_roster_row.add_theme_constant_override("separation", 6)
	_spectate_roster_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spectate_root.add_child(_spectate_roster_row)

	_spectate_panel = UiTheme.make_glass_card(UiTheme.COL_CYAN, 2, 18, 12)
	_spectate_panel.custom_minimum_size = Vector2(600, 108)
	_spectate_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spectate_root.add_child(_spectate_panel)

	var sp_v := VBoxContainer.new()
	sp_v.add_theme_constant_override("separation", 7)
	_spectate_panel.add_child(sp_v)

	# Row 1: ESPECTEANDO + Player Name + Role Pill + Camera Mode Pill
	var sp_top := HBoxContainer.new()
	sp_top.add_theme_constant_override("separation", 10)
	sp_v.add_child(sp_top)

	var sp_eye := Label.new()
	sp_eye.text = "👁 ESPECTEANDO"
	sp_eye.add_theme_font_size_override("font_size", 11)
	sp_eye.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	sp_top.add_child(sp_eye)

	_spectate_name_lbl = Label.new()
	_spectate_name_lbl.text = "Jugador"
	_spectate_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spectate_name_lbl.add_theme_font_size_override("font_size", 19)
	_spectate_name_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_MAIN)
	sp_top.add_child(_spectate_name_lbl)

	_spectate_role_lbl = Label.new()
	_spectate_role_lbl.text = "🔫 PISTOLERO"
	_spectate_role_lbl.add_theme_font_size_override("font_size", 12)
	_spectate_role_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	sp_top.add_child(_spectate_role_lbl)

	var cam_pill := PanelContainer.new()
	cam_pill.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.06, 0.08, 0.13, 0.92), UiTheme.COL_AMBER.darkened(0.15), 6, 9, 3, 1))
	sp_top.add_child(cam_pill)

	_spectate_cam_lbl = Label.new()
	_spectate_cam_lbl.text = "🎥 3ª PERSONA"
	_spectate_cam_lbl.add_theme_font_size_override("font_size", 11)
	_spectate_cam_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
	cam_pill.add_child(_spectate_cam_lbl)

	# Row 2: Live HP Bar + Speed + Skin/Status
	var sp_mid := HBoxContainer.new()
	sp_mid.add_theme_constant_override("separation", 12)
	sp_v.add_child(sp_mid)

	_spectate_hp_lbl = Label.new()
	_spectate_hp_lbl.text = "HP 100"
	_spectate_hp_lbl.custom_minimum_size = Vector2(96, 0)
	_spectate_hp_lbl.add_theme_font_size_override("font_size", 13)
	_spectate_hp_lbl.add_theme_color_override("font_color", Color(0.42, 0.98, 0.58))
	sp_mid.add_child(_spectate_hp_lbl)

	_spectate_hp_bar = ProgressBar.new()
	_spectate_hp_bar.max_value = 100.0
	_spectate_hp_bar.value = 100.0
	_spectate_hp_bar.show_percentage = false
	_spectate_hp_bar.custom_minimum_size = Vector2(180, 10)
	_spectate_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var shp_bg := StyleBoxFlat.new()
	shp_bg.bg_color = Color(0.08, 0.10, 0.14, 0.95)
	shp_bg.set_corner_radius_all(4)
	_spectate_hp_fill = StyleBoxFlat.new()
	_spectate_hp_fill.bg_color = Color(0.38, 0.96, 0.56)
	_spectate_hp_fill.set_corner_radius_all(4)
	_spectate_hp_bar.add_theme_stylebox_override("background", shp_bg)
	_spectate_hp_bar.add_theme_stylebox_override("fill", _spectate_hp_fill)
	sp_mid.add_child(_spectate_hp_bar)

	_spectate_meta_lbl = Label.new()
	_spectate_meta_lbl.text = "0 u/s · Darryl"
	_spectate_meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spectate_meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_spectate_meta_lbl.add_theme_font_size_override("font_size", 12)
	_spectate_meta_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	sp_mid.add_child(_spectate_meta_lbl)

	# Row 3: Crisp Control Keybind Bar
	_spectate_hint_lbl = Label.new()
	_spectate_hint_lbl.text = "[Click Izq / Der] Cambiar jugador   ·   [Espacio / R] 1ª / 3ª Persona   ·   [1-6] Elegir   ·   [Ratón] Girar"
	_spectate_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_spectate_hint_lbl.add_theme_font_size_override("font_size", 11)
	_spectate_hint_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN.lightened(0.18))
	sp_v.add_child(_spectate_hint_lbl)

	_br_panel = UiTheme.make_hud_box(Color(0.20, 0.30, 0.42, 0.85), 2)
	_br_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_br_panel.position = Vector2(-296, -88)
	_br_panel.custom_minimum_size = Vector2(276, 68)
	add_child(_br_panel)

	var br_v := VBoxContainer.new()
	br_v.add_theme_constant_override("separation", 1)
	_br_panel.add_child(br_v)

	_weapon_tag_lbl = Label.new()
	_weapon_tag_lbl.text = "USP-S"
	_weapon_tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_tag_lbl.add_theme_font_size_override("font_size", 11)
	_weapon_tag_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	br_v.add_child(_weapon_tag_lbl)

	_ammo_lbl = Label.new()
	_ammo_lbl.text = "12 / ∞"
	_ammo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ammo_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ammo_lbl.add_theme_font_size_override("font_size", 23)
	br_v.add_child(_ammo_lbl)

	# 7b. Voice Chat Speaking Pill (Left Side)
	_voice_pill = UiTheme.make_hud_box(Color(0.22, 0.92, 0.56, 0.9), 2)
	_voice_pill.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_voice_pill.position = Vector2(20, -345)
	_voice_pill.custom_minimum_size = Vector2(250, 30)
	_voice_pill.visible = false
	add_child(_voice_pill)

	_voice_lbl = Label.new()
	_voice_lbl.text = "🎙 TRANSMITIENDO"
	_voice_lbl.add_theme_font_size_override("font_size", 12)
	_voice_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.68))
	_voice_pill.add_child(_voice_lbl)

	# 7c. In-Game Text Chat (Bottom-Left above HP panel)
	_chat_box = VBoxContainer.new()
	_chat_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_chat_box.position = Vector2(20, -308)
	_chat_box.size = Vector2(360, 180)
	_chat_box.alignment = BoxContainer.ALIGNMENT_END
	_chat_box.add_theme_constant_override("separation", 4)
	_chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chat_box)

	_chat_history = VBoxContainer.new()
	_chat_history.add_theme_constant_override("separation", 2)
	_chat_history.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat_box.add_child(_chat_history)

	_chat_input_panel = UiTheme.make_hud_box(UiTheme.COL_CYAN, 2)
	_chat_input_panel.visible = false
	_chat_box.add_child(_chat_input_panel)

	var chat_row := HBoxContainer.new()
	chat_row.add_theme_constant_override("separation", 6)
	_chat_input_panel.add_child(chat_row)

	var chat_tag := Label.new()
	chat_tag.text = "CHAT:"
	chat_tag.add_theme_font_size_override("font_size", 12)
	chat_tag.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	chat_row.add_child(chat_tag)

	_chat_input = LineEdit.new()
	_chat_input.placeholder_text = "Escribe y pulsa Enter (Esc cierra)..."
	_chat_input.max_length = 120
	_chat_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chat_input.text_submitted.connect(_on_chat_submitted)
	chat_row.add_child(_chat_input)

	# 8. Scoreboard (Tab) — upgraded for 6 players + Real Ping (ms)
	_scoreboard_panel = UiTheme.make_hud_box(UiTheme.COL_AMBER, 2)
	_scoreboard_panel.set_anchors_preset(Control.PRESET_CENTER)
	_scoreboard_panel.position = Vector2(-310, -195)
	_scoreboard_panel.custom_minimum_size = Vector2(620, 260)
	_scoreboard_panel.visible = false
	add_child(_scoreboard_panel)

	_scoreboard_vbox = VBoxContainer.new()
	_scoreboard_vbox.add_theme_constant_override("separation", 6)
	_scoreboard_panel.add_child(_scoreboard_vbox)

	# 8b. End-of-Match MVP & Stats Overlay
	_build_mvp_summary_panel()

	# 9. Redesigned Fullscreen Dimmed In-Game Pause Menu (Esc)
	_build_pause_menu()


func _build_mvp_summary_panel() -> void:
	_mvp_backdrop = ColorRect.new()
	_mvp_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mvp_backdrop.color = Color(0.01, 0.014, 0.024, 0.84)
	_mvp_backdrop.visible = false
	_mvp_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_mvp_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mvp_backdrop.add_child(center)

	var card := UiTheme.make_glass_card(UiTheme.COL_AMBER, 3, 28, 22)
	card.custom_minimum_size = Vector2(820, 480)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	_mvp_title_lbl = Label.new()
	_mvp_title_lbl.text = "🏆 FIN DE LA PARTIDA"
	_mvp_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mvp_title_lbl.add_theme_font_size_override("font_size", 28)
	_mvp_title_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
	v.add_child(_mvp_title_lbl)

	_mvp_sub_lbl = Label.new()
	_mvp_sub_lbl.text = ""
	_mvp_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mvp_sub_lbl.add_theme_font_size_override("font_size", 14)
	_mvp_sub_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	v.add_child(_mvp_sub_lbl)

	var mvp_pill := PanelContainer.new()
	mvp_pill.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.14, 0.10, 0.04, 0.92), UiTheme.COL_AMBER, 8, 16, 10, 2))
	v.add_child(mvp_pill)

	_mvp_badge_lbl = Label.new()
	_mvp_badge_lbl.text = "👑 MVP DE LA PARTIDA"
	_mvp_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mvp_badge_lbl.add_theme_font_size_override("font_size", 16)
	_mvp_badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.45))
	mvp_pill.add_child(_mvp_badge_lbl)

	_mvp_table_vbox = VBoxContainer.new()
	_mvp_table_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mvp_table_vbox.add_theme_constant_override("separation", 6)
	v.add_child(_mvp_table_vbox)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	v.add_child(btns)

	_mvp_rematch_btn = Button.new()
	_mvp_rematch_btn.text = "▶  REVANCHA"
	_mvp_rematch_btn.custom_minimum_size = Vector2(200, 44)
	UiTheme.style_button(_mvp_rematch_btn, "play_gold", 15)
	_mvp_rematch_btn.pressed.connect(func() -> void:
		_mvp_backdrop.visible = false
		rematch_requested.emit()
	)
	btns.add_child(_mvp_rematch_btn)

	_mvp_lobby_btn = Button.new()
	_mvp_lobby_btn.text = "VOLVER AL LOBBY"
	_mvp_lobby_btn.custom_minimum_size = Vector2(200, 44)
	UiTheme.style_button(_mvp_lobby_btn, "accent", 14)
	_mvp_lobby_btn.pressed.connect(func() -> void:
		_mvp_backdrop.visible = false
		return_to_lobby_requested.emit()
	)
	btns.add_child(_mvp_lobby_btn)

	var quit_btn := Button.new()
	quit_btn.text = "SALIR AL MENÚ"
	quit_btn.custom_minimum_size = Vector2(180, 44)
	UiTheme.style_button(quit_btn, "danger", 14)
	quit_btn.pressed.connect(func() -> void:
		_mvp_backdrop.visible = false
		disconnect_requested.emit()
	)
	btns.add_child(quit_btn)


func show_match_end_summary(winner_peer_id: int, winner_name: String, scores_dict: Dictionary, stats_dict: Dictionary, target_goal: int) -> void:
	if _mvp_backdrop == null:
		return
	close_chat(false)
	_pause_backdrop.visible = false
	var w_score := int(scores_dict.get(winner_peer_id, 0))
	_mvp_title_lbl.text = "🏆 ¡%s GANA LA PARTIDA!" % winner_name.to_upper()
	_mvp_sub_lbl.text = "%s · Alcanzó %d / %d puntos" % [GameState.get_mode_name().to_upper(), w_score, target_goal]

	for ch in _mvp_table_vbox.get_children():
		_mvp_table_vbox.remove_child(ch)
		ch.queue_free()

	# Header row
	var hdr := HBoxContainer.new()
	_mvp_table_vbox.add_child(hdr)
	var cols: Array = [["JUGADOR", 0], ["PTS", 54], ["BAJAS", 64], ["HS", 54], ["CONGEL.", 76], ["BHOP MÁX", 94], ["SUPERV.", 76]]
	for c_spec in cols:
		var cl := Label.new()
		cl.text = str(c_spec[0])
		cl.add_theme_font_size_override("font_size", 11)
		cl.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
		if int(c_spec[1]) == 0:
			cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			cl.custom_minimum_size = Vector2(int(c_spec[1]), 0)
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hdr.add_child(cl)
	_mvp_table_vbox.add_child(UiTheme.make_divider())

	# Compute MVP & sort rows
	var pids: Array = NetworkManager.players.keys()
	var mvp_pid := winner_peer_id
	var best_mvp_val := -1
	for pid_v in pids:
		var pid: int = int(pid_v)
		var st: Dictionary = stats_dict.get(pid, stats_dict.get(str(pid), {}))
		var sc: int = int(scores_dict.get(pid, NetworkManager.players[pid].get("score", 0)))
		var val: int = sc * 100 + int(st.get("kills", 0)) * 35 + int(st.get("headshots", 0)) * 20 + int(st.get("freezes", 0)) * 12 + int(st.get("max_bhop", 0)) / 20
		if val > best_mvp_val:
			best_mvp_val = val
			mvp_pid = pid

	pids.sort_custom(func(a: int, b: int) -> bool:
		var sa: int = int(scores_dict.get(a, NetworkManager.players[a].get("score", 0)))
		var sb: int = int(scores_dict.get(b, NetworkManager.players[b].get("score", 0)))
		if sa != sb:
			return sa > sb
		var ka: int = int((stats_dict.get(a, stats_dict.get(str(a), {})) as Dictionary).get("kills", 0))
		var kb: int = int((stats_dict.get(b, stats_dict.get(str(b), {})) as Dictionary).get("kills", 0))
		return ka > kb
	)

	var mvp_name := str(NetworkManager.players.get(mvp_pid, {}).get("name", winner_name))
	var mvp_st: Dictionary = stats_dict.get(mvp_pid, stats_dict.get(str(mvp_pid), {}))
	_mvp_badge_lbl.text = "👑 MVP: %s  ·  %d Bajas · %d Headshots · %d Congelaciones · %d u/s Bhop Máx" % [
		mvp_name.to_upper(),
		int(mvp_st.get("kills", 0)),
		int(mvp_st.get("headshots", 0)),
		int(mvp_st.get("freezes", 0)),
		int(mvp_st.get("max_bhop", 0)),
	]

	for pid_v in pids:
		var pid: int = int(pid_v)
		var info: Dictionary = NetworkManager.players[pid]
		var st: Dictionary = stats_dict.get(pid, stats_dict.get(str(pid), {}))
		var is_mvp := (pid == mvp_pid)
		var row_card := PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(
			Color(0.13, 0.11, 0.06, 0.92) if is_mvp else Color(0.06, 0.075, 0.11, 0.9),
			UiTheme.COL_AMBER if is_mvp else Color(0.18, 0.22, 0.30, 0.7),
			5, 10, 6, 1
		))
		_mvp_table_vbox.add_child(row_card)

		var rh := HBoxContainer.new()
		row_card.add_child(rh)

		var n_l := Label.new()
		var bot_tag := " [BOT]" if bool(info.get("is_bot", false)) else ""
		n_l.text = ("%s %s%s" % ["👑" if is_mvp else "▸", str(info.get("name", "Jugador")), bot_tag])
		n_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n_l.add_theme_font_size_override("font_size", 13)
		n_l.add_theme_color_override("font_color", UiTheme.COL_AMBER if is_mvp else UiTheme.COL_TEXT_MAIN)
		rh.add_child(n_l)

		var vals: Array = [
			[str(int(scores_dict.get(pid, info.get("score", 0)))), 54, UiTheme.COL_AMBER],
			[str(int(st.get("kills", 0))), 64, Color(0.95, 0.95, 0.98)],
			[str(int(st.get("headshots", 0))), 54, Color(1.0, 0.78, 0.28)],
			[str(int(st.get("freezes", 0))), 76, UiTheme.COL_CYAN],
			["%d u/s" % int(st.get("max_bhop", 0)), 94, Color(0.45, 1.0, 0.75)],
			["%ds" % int(st.get("survive_sec", 0)), 76, UiTheme.COL_TEXT_SUB],
		]
		for v_spec in vals:
			var vl := Label.new()
			vl.text = str(v_spec[0])
			vl.custom_minimum_size = Vector2(int(v_spec[1]), 0)
			vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			vl.add_theme_font_size_override("font_size", 13)
			vl.add_theme_color_override("font_color", v_spec[2])
			rh.add_child(vl)

	var is_host := NetworkManager.is_host()
	_mvp_rematch_btn.visible = is_host
	_mvp_lobby_btn.visible = is_host
	_mvp_backdrop.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _build_pause_menu() -> void:
	_pause_backdrop = ColorRect.new()
	_pause_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_backdrop.color = Color(0.012, 0.015, 0.024, 0.78)
	_pause_backdrop.visible = false
	_pause_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_pause_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_backdrop.add_child(center)

	var pause_card := UiTheme.make_glass_card(UiTheme.COL_CRIMSON, 3, 26, 20)
	pause_card.custom_minimum_size = Vector2(860, 535)
	center.add_child(pause_card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 12)
	pause_card.add_child(root_v)

	# Header Row
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_v.add_child(hdr)

	var brand_bar := ColorRect.new()
	brand_bar.color = UiTheme.COL_CRIMSON
	brand_bar.custom_minimum_size = Vector2(4, 28)
	brand_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hdr.add_child(brand_bar)

	var p_title := Label.new()
	p_title.text = "MENÚ DE PARTIDA"
	p_title.add_theme_font_size_override("font_size", 20)
	p_title.add_theme_color_override("font_color", UiTheme.COL_TEXT_MAIN)
	hdr.add_child(p_title)

	var ctx_pill := PanelContainer.new()
	ctx_pill.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.06, 0.08, 0.13, 0.90), UiTheme.COL_CYAN_DARK, 6, 10, 4, 1))
	hdr.add_child(ctx_pill)

	_pause_context_lbl = Label.new()
	_pause_context_lbl.text = "MIRAGE YARD · DUELO CLÁSICO"
	_pause_context_lbl.add_theme_font_size_override("font_size", 11)
	_pause_context_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN.lightened(0.18))
	ctx_pill.add_child(_pause_context_lbl)

	var hdr_sp := Control.new()
	hdr_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(hdr_sp)

	var fps_pill := PanelContainer.new()
	fps_pill.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.05, 0.07, 0.10, 0.90), Color(0.20, 0.30, 0.42, 0.7), 6, 10, 4, 1))
	hdr.add_child(fps_pill)

	_pause_fps_lbl = Label.new()
	_pause_fps_lbl.text = "--- FPS"
	_pause_fps_lbl.add_theme_font_size_override("font_size", 12)
	_pause_fps_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.62))
	fps_pill.add_child(_pause_fps_lbl)

	root_v.add_child(UiTheme.make_divider())

	# 2-Column Body: Left = Tabbed (Gráficos/FPS | Controles/Teclas) | Right = Sens/FOV & Match Actions
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 20)
	root_v.add_child(cols)

	# Left Column with Tab Switcher (Gráficos | Teclas)
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.35
	left_col.add_theme_constant_override("separation", 8)
	cols.add_child(left_col)

	var p_tabs := HBoxContainer.new()
	p_tabs.add_theme_constant_override("separation", 6)
	left_col.add_child(p_tabs)
	var p_tab_gfx := Button.new()
	p_tab_gfx.text = "GRÁFICOS Y FPS"
	p_tab_gfx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_tab_gfx.custom_minimum_size = Vector2(0, 30)
	p_tabs.add_child(p_tab_gfx)
	var p_tab_keys := Button.new()
	p_tab_keys.text = "TECLAS"
	p_tab_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_tab_keys.custom_minimum_size = Vector2(0, 30)
	p_tabs.add_child(p_tab_keys)

	var p_gfx_box := VBoxContainer.new()
	p_gfx_box.add_theme_constant_override("separation", 8)
	left_col.add_child(p_gfx_box)
	var vid_res := UiTheme.build_video_settings_section(p_gfx_box)
	_pause_video_sync_cb = vid_res["sync"]

	var p_keys_box := VBoxContainer.new()
	p_keys_box.add_theme_constant_override("separation", 8)
	p_keys_box.visible = false
	left_col.add_child(p_keys_box)
	var keys_res := UiTheme.build_controls_remapper_section(p_keys_box)
	_pause_controls_sync_cb = keys_res["sync"]

	var p_switch := func(idx: int) -> void:
		p_gfx_box.visible = (idx == 0)
		p_keys_box.visible = (idx == 1)
		UiTheme.style_button(p_tab_gfx, "tab_active" if idx == 0 else "subtle", 12)
		UiTheme.style_button(p_tab_keys, "tab_active" if idx == 1 else "subtle", 12)
		if idx == 1 and _pause_controls_sync_cb.is_valid():
			_pause_controls_sync_cb.call()
	p_tab_gfx.pressed.connect(func() -> void: p_switch.call(0))
	p_tab_keys.pressed.connect(func() -> void: p_switch.call(1))
	p_switch.call(0)

	# Vertical Divider
	var vsep := ColorRect.new()
	vsep.color = Color(0.18, 0.22, 0.30, 0.65)
	vsep.custom_minimum_size = Vector2(1, 0)
	vsep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_child(vsep)

	# Right Column: Controls + Action Buttons
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
	cols.add_child(right_col)

	right_col.add_child(UiTheme.make_section_header("CONTROLES Y CÁMARA", UiTheme.COL_AMBER))

	# Mouse Sensitivity
	var s_row := HBoxContainer.new()
	right_col.add_child(s_row)
	var s_lbl := Label.new()
	s_lbl.text = "Sensibilidad del ratón:"
	s_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_lbl.add_theme_font_size_override("font_size", 13)
	s_row.add_child(s_lbl)
	_pause_sens_lbl = Label.new()
	_pause_sens_lbl.text = "%.4f" % GameState.mouse_sensitivity
	_pause_sens_lbl.add_theme_font_size_override("font_size", 13)
	_pause_sens_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
	s_row.add_child(_pause_sens_lbl)

	_pause_sens_slider = HSlider.new()
	_pause_sens_slider.min_value = 0.0005
	_pause_sens_slider.max_value = 0.006
	_pause_sens_slider.step = 0.0001
	_pause_sens_slider.value = GameState.mouse_sensitivity
	_pause_sens_slider.value_changed.connect(func(v: float) -> void:
		GameState.mouse_sensitivity = v
		_pause_sens_lbl.text = "%.4f" % v
		GameState.save_user_settings()
	)
	right_col.add_child(_pause_sens_slider)

	# Gamepad sensitivity + vibration (quick in-match tuning!)
	var gp_row := HBoxContainer.new()
	right_col.add_child(gp_row)
	var gp_lbl := Label.new()
	gp_lbl.text = "Sensibilidad mando:"
	gp_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gp_lbl.add_theme_font_size_override("font_size", 13)
	gp_row.add_child(gp_lbl)
	_pause_pad_sens_lbl = Label.new()
	_pause_pad_sens_lbl.text = "%.1f" % GameState.gamepad_sensitivity
	_pause_pad_sens_lbl.add_theme_font_size_override("font_size", 13)
	_pause_pad_sens_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	gp_row.add_child(_pause_pad_sens_lbl)

	_pause_pad_sens_slider = HSlider.new()
	_pause_pad_sens_slider.min_value = 0.8
	_pause_pad_sens_slider.max_value = 6.5
	_pause_pad_sens_slider.step = 0.1
	_pause_pad_sens_slider.value = GameState.gamepad_sensitivity
	_pause_pad_sens_slider.value_changed.connect(func(v: float) -> void:
		GameState.gamepad_sensitivity = v
		_pause_pad_sens_lbl.text = "%.1f" % v
		GameState.save_user_settings()
	)
	right_col.add_child(_pause_pad_sens_slider)

	_pause_pad_vib_chk = CheckButton.new()
	_pause_pad_vib_chk.text = "Vibración del mando"
	_pause_pad_vib_chk.button_pressed = GameState.gamepad_vibration
	_pause_pad_vib_chk.add_theme_font_size_override("font_size", 12)
	_pause_pad_vib_chk.toggled.connect(func(on: bool) -> void:
		GameState.gamepad_vibration = on
		GameState.save_user_settings()
	)
	right_col.add_child(_pause_pad_vib_chk)

	# Viewmodel FOV
	var f_row := HBoxContainer.new()
	right_col.add_child(f_row)
	var f_lbl := Label.new()
	f_lbl.text = "Viewmodel FOV:"
	f_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f_lbl.add_theme_font_size_override("font_size", 13)
	f_row.add_child(f_lbl)
	_pause_vfov_lbl = Label.new()
	_pause_vfov_lbl.text = "%d°" % int(GameState.viewmodel_fov)
	_pause_vfov_lbl.add_theme_font_size_override("font_size", 13)
	_pause_vfov_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	f_row.add_child(_pause_vfov_lbl)

	_pause_vfov_slider = HSlider.new()
	_pause_vfov_slider.min_value = 54.0
	_pause_vfov_slider.max_value = 78.0
	_pause_vfov_slider.step = 1.0
	_pause_vfov_slider.value = GameState.viewmodel_fov
	_pause_vfov_slider.value_changed.connect(func(v: float) -> void:
		GameState.viewmodel_fov = v
		_pause_vfov_lbl.text = "%d°" % int(v)
		GameState.save_user_settings()
	)
	right_col.add_child(_pause_vfov_slider)

	right_col.add_child(UiTheme.make_divider())
	var aud_res := UiTheme.build_audio_settings_section(right_col)
	_pause_audio_sync_cb = aud_res["sync"]

	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(sp)

	right_col.add_child(UiTheme.make_section_header("ACCIONES DE PARTIDA", UiTheme.COL_CRIMSON))

	_pause_resume_btn = Button.new()
	_pause_resume_btn.text = "▶  CONTINUAR PARTIDA"
	_pause_resume_btn.custom_minimum_size = Vector2(0, 46)
	UiTheme.style_button(_pause_resume_btn, "play_gold", 15)
	_pause_resume_btn.pressed.connect(func() -> void: resume_requested.emit())
	right_col.add_child(_pause_resume_btn)

	_rematch_btn = Button.new()
	_rematch_btn.text = "REVANCHA"
	_rematch_btn.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_button(_rematch_btn, "accent", 13)
	_rematch_btn.pressed.connect(func() -> void: rematch_requested.emit())
	right_col.add_child(_rematch_btn)

	_lobby_btn = Button.new()
	_lobby_btn.text = "VOLVER AL LOBBY"
	_lobby_btn.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_button(_lobby_btn, "subtle", 13)
	_lobby_btn.pressed.connect(func() -> void: return_to_lobby_requested.emit())
	right_col.add_child(_lobby_btn)

	var disc_btn := Button.new()
	disc_btn.text = "SALIR AL MENÚ PRINCIPAL"
	disc_btn.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_button(disc_btn, "danger", 13)
	disc_btn.pressed.connect(func() -> void: disconnect_requested.emit())
	right_col.add_child(disc_btn)


func _process(delta: float) -> void:
	if not visible:
		return
	# Update timer display only when the displayed second or round changes
	var secs := int(ceil(GameState.phase_timer))
	if secs != _last_timer_sec:
		_last_timer_sec = secs
		var mins := secs / 60
		var rem := secs % 60
		_top_timer_lbl.text = "%02d:%02d" % [mins, rem]
		if GameState.is_last_shooter_alert:
			_top_timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.35, 0.2))
		else:
			_top_timer_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	var r_num := maxi(1, GameState.current_round)
	if r_num != _last_round_num:
		_last_round_num = r_num
		_top_round_lbl.text = "RONDA %d · META %d" % [r_num, GameState.rounds_to_win]

	# Update live FPS + frametime readout every 0.2s
	_fps_accum += delta
	if _fps_accum >= 0.20:
		_fps_accum = 0.0
		var fps := Engine.get_frames_per_second()
		var ms := (1000.0 / float(maxi(fps, 1)))
		var fps_col := Color(0.45, 0.96, 0.62) if fps >= 90 else (UiTheme.COL_AMBER if fps >= 50 else UiTheme.COL_CRIMSON)
		if _fps_lbl != null:
			_fps_lbl.text = "%d FPS · %.1f ms" % [fps, ms]
			_fps_lbl.add_theme_color_override("font_color", fps_col)
		if _pause_fps_lbl != null and _pause_backdrop.visible:
			var cap_s := "∞" if GameState.fps_limit == 0 else str(GameState.fps_limit)
			_pause_fps_lbl.text = "%d FPS  |  CAP: %s  |  %s" % [fps, cap_s, "VSync ON" if GameState.vsync_enabled else "VSync OFF"]
			_pause_fps_lbl.add_theme_color_override("font_color", fps_col)

	if _banner_timer > 0.0 and GameState.current_phase != GameState.MatchPhase.MATCH_END:
		_banner_timer -= delta
		if _banner_timer <= 0.0:
			_banner_panel.visible = false

	if _hit_text_timer > 0.0:
		_hit_text_timer -= delta
		if _hit_text_timer <= 0.0:
			_hit_text_lbl.visible = false

	if _death_notice_timer > 0.0:
		_death_notice_timer -= delta
		if _death_notice_timer <= 0.65 and _death_notice_panel != null:
			_death_notice_panel.modulate.a = clampf(_death_notice_timer / 0.65, 0.0, 1.0)
		if _death_notice_timer <= 0.0 and _death_notice_panel != null:
			_death_notice_panel.visible = false
			_death_notice_panel.modulate.a = 1.0

	# Smoothly decay radial damage vignette + low-HP pulse + HP ghost drain bar + HP panel impact flash
	if _damage_vig_intensity > 0.0 or _hp_is_low:
		_damage_vig_intensity = maxf(0.0, _damage_vig_intensity - delta * 2.15)
		var low_i := 0.0
		if _hp_is_low:
			_damage_pulse_t += delta * 4.2
			low_i = 0.48 + sin(_damage_pulse_t) * 0.24
		if _damage_vignette != null and _damage_vig_mat != null:
			_damage_vignette.visible = (_damage_vig_intensity > 0.005 or low_i > 0.005)
			_damage_vig_mat.set_shader_parameter("hit_intensity", _damage_vig_intensity)
			_damage_vig_mat.set_shader_parameter("low_hp_intensity", low_i)
	elif _damage_vignette != null and _damage_vignette.visible:
		_damage_vignette.visible = false

	if _hp_ghost_val > float(_hp_current_val):
		_hp_ghost_val = maxf(float(_hp_current_val), _hp_ghost_val - delta * 46.0)
		if _hp_bar_ghost != null:
			_hp_bar_ghost.value = _hp_ghost_val

	if _hp_delta_timer > 0.0:
		_hp_delta_timer -= delta
		if _hp_delta_lbl != null:
			_hp_delta_lbl.modulate.a = clampf(_hp_delta_timer / 0.45, 0.0, 1.0)
			if _hp_delta_timer <= 0.0:
				_hp_delta_lbl.visible = false

	if _bl_flash_timer > 0.0:
		_bl_flash_timer -= delta
		if _bl_flash_timer <= 0.0 and _bl_panel != null and _bl_normal_sb != null:
			_bl_panel.add_theme_stylebox_override("panel", _bl_normal_sb)

	var show_tab := Input.is_action_pressed(&"scoreboard") and not _pause_backdrop.visible and not _chat_open and (_mvp_backdrop == null or not _mvp_backdrop.visible)
	_scoreboard_panel.visible = show_tab
	if show_tab and not _scoreboard_was_visible:
		_refresh_scoreboard()
	_scoreboard_was_visible = show_tab

	# Update Voice Chat speaking indicator every 0.12s
	_voice_accum += delta
	if _voice_accum >= 0.12:
		_voice_accum = 0.0
		_refresh_voice_indicator()


func _refresh_voice_indicator() -> void:
	if _voice_pill == null or voice_manager == null or not is_instance_valid(voice_manager):
		return
	var parts: Array[String] = []
	if voice_manager.is_local_transmitting:
		parts.append("🎙 TÚ")
	var speakers: Array[String] = voice_manager.get_active_speaker_names()
	for sp in speakers:
		parts.append("🔊 %s" % sp)
	if parts.is_empty():
		_voice_pill.visible = false
	else:
		_voice_pill.visible = true
		_voice_lbl.text = "  ·  ".join(parts)
		_voice_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.68) if voice_manager.is_local_transmitting else UiTheme.COL_CYAN)


func update_player_state(data: Dictionary) -> void:
	var is_entity: bool = int(data.get("role", 0)) == GameState.Role.ENTITY
	var is_frozen: bool = bool(data.get("is_frozen", false))
	var is_alive: bool = bool(data.get("is_alive", true))
	var is_downed: bool = bool(data.get("is_downed", false))
	var flash_on: bool = bool(data.get("flashlight_on", true))

	_crosshair.visible = is_alive and not is_downed and not _pause_backdrop.visible
	_crosshair.is_entity = is_entity
	_crosshair.is_frozen = is_frozen
	_crosshair.spread_rad = float(data.get("spread_rad", 0.004))

	# Hide local player HP/Ammo/Ability boxes while dead so the Spectator Console stays ultra clean!
	if _bl_panel != null:
		_bl_panel.visible = is_alive
	if _ab_panel != null:
		_ab_panel.visible = is_alive
	if _br_panel != null:
		_br_panel.visible = is_alive
	if is_alive and _death_notice_panel != null and _death_notice_panel.visible:
		_death_notice_panel.visible = false
		_death_notice_timer = 0.0

	_frozen_overlay.visible = is_entity and is_frozen and is_alive
	_frozen_lbl.visible = is_entity and is_frozen and is_alive

	var is_tag := GameState.is_chase_speed_mode()
	var m := GameState.game_mode
	var role_key := m * 4 + (1 if is_entity else 0)
	if role_key != _last_role_key:
		_last_role_key = role_key
		if is_entity:
			_top_role_lbl.text = "💣 ENTE · PATATA" if m == GameState.GameMode.HOT_POTATO else "👁 ENTE"
			_top_role_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER if m == GameState.GameMode.HOT_POTATO else UiTheme.COL_CRIMSON.lightened(0.15))
		else:
			_top_role_lbl.text = "🏃 CORREDOR" if (is_tag or m == GameState.GameMode.COOP_BEACONS) else "🔫 PISTOLERO"
			_top_role_lbl.add_theme_color_override("font_color", Color(0.42, 0.96, 0.78) if (is_tag or m == GameState.GameMode.COOP_BEACONS) else UiTheme.COL_CYAN)

	if is_entity:
		_hp_is_low = false
		var hp_k := "ENT"
		if hp_k != _last_hp_key:
			_last_hp_key = hp_k
			_hp_lbl.text = "∞ INMORTAL"
			_hp_lbl.add_theme_color_override("font_color", UiTheme.COL_CRIMSON.lightened(0.2))
			if _hp_bar != null:
				_hp_bar.value = 100.0
				_hp_bar_fill.bg_color = UiTheme.COL_CRIMSON
			if _hp_bar_ghost != null:
				_hp_bar_ghost.value = 100.0
			_hp_current_val = 100
			_hp_ghost_val = 100.0
		var e_fl := ("_F1" if flash_on else "_F0") if GameState.is_blackout_mode(m) else ""
		var ammo_k := ("FRZ" if is_frozen else ("POT" if m == GameState.GameMode.HOT_POTATO else ("TAGM" if is_tag else "MEL"))) + e_fl
		if ammo_k != _last_ammo_key:
			_last_ammo_key = ammo_k
			if _weapon_tag_lbl != null:
				_weapon_tag_lbl.text = "EL ENTE"
				_weapon_tag_lbl.add_theme_color_override("font_color", UiTheme.COL_CRIMSON.lightened(0.22))
			if is_frozen:
				_ammo_lbl.text = "CONGELADO"
				_ammo_lbl.add_theme_color_override("font_color", UiTheme.COL_CRIMSON.lightened(0.15))
			elif m == GameState.GameMode.HOT_POTATO:
				_ammo_lbl.text = "¡PASA LA PATATA!"
				_ammo_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
			elif GameState.is_blackout_mode(m):
				_ammo_lbl.text = "VISIÓN · %s" % ("ON" if flash_on else "OFF")
				_ammo_lbl.add_theme_color_override("font_color", Color(1.0, 0.55, 0.58) if flash_on else UiTheme.COL_TEXT_SUB)
			else:
				_ammo_lbl.text = "¡PILLAR!" if is_tag else "CUERPO A CUERPO"
				_ammo_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.85))
	else:
		var hp: int = int(data.get("health", 100))
		_hp_current_val = hp
		_hp_is_low = is_alive and (not is_tag) and (not is_downed) and (hp > 0 and hp <= 35)
		if float(hp) > _hp_ghost_val:
			_hp_ghost_val = float(hp)
			if _hp_bar_ghost != null:
				_hp_bar_ghost.value = _hp_ghost_val
		var hp_k := "DOWN" if is_downed else (("TAG_OK" if is_alive else "TAG_OUT") if is_tag else (str(hp) if is_alive else "DEAD"))
		if hp_k != _last_hp_key:
			_last_hp_key = hp_k
			if is_downed:
				_hp_lbl.text = "🆘 DERRIBADO · ESPERA REVIVE"
				_hp_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
				if _hp_bar != null:
					_hp_bar.value = 0.0
			elif is_tag:
				_hp_lbl.text = "CORREDOR ACTIVO" if is_alive else "PILLADO"
				_hp_lbl.add_theme_color_override("font_color", Color(0.42, 0.98, 0.68) if is_alive else UiTheme.COL_CRIMSON.lightened(0.1))
				if _hp_bar != null:
					_hp_bar.value = 100.0 if is_alive else 0.0
					_hp_bar_fill.bg_color = Color(0.40, 0.96, 0.68)
			else:
				_hp_lbl.text = ("HP  %d" % hp) if is_alive else "ELIMINADO"
				var hp_col := Color(0.42, 0.98, 0.58) if hp > 60 else (UiTheme.COL_AMBER if hp > 30 else UiTheme.COL_CRIMSON.lightened(0.12))
				_hp_lbl.add_theme_color_override("font_color", hp_col if is_alive else UiTheme.COL_CRIMSON.lightened(0.1))
				if _hp_bar != null:
					_hp_bar.value = float(hp) if is_alive else 0.0
					_hp_bar_fill.bg_color = hp_col
		var is_rel := bool(data.get("is_reloading", false))
		var ammo_val := int(data.get("ammo", 12))
		var hold_knife := bool(data.get("holding_knife", false))
		var w_name := str(data.get("weapon_name", "USP-S"))
		var fl_tag := ("_F1" if flash_on else "_F0") if GameState.is_blackout_mode(m) else ""
		var ammo_k := (("TAG_RUN_%d_%s" % [m, w_name]) + fl_tag) if is_tag else (("KNIFE_%s" % w_name if hold_knife else ("REL_%s" % w_name if is_rel else ("%s_%d" % [w_name, ammo_val]))) + fl_tag)
		if ammo_k != _last_ammo_key:
			_last_ammo_key = ammo_k
			if _weapon_tag_lbl != null:
				_weapon_tag_lbl.text = w_name.to_upper()
				_weapon_tag_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER.lightened(0.18) if hold_knife else UiTheme.COL_TEXT_SUB)
			if m == GameState.GameMode.HOT_POTATO:
				_ammo_lbl.text = "HUYE DE LA PATATA"
				_ammo_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
			elif m == GameState.GameMode.BLACKOUT_TAG:
				_ammo_lbl.text = "LINTERNA · %s" % ("ON" if flash_on else "OFF")
				_ammo_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN if flash_on else UiTheme.COL_TEXT_SUB)
			elif is_tag:
				_ammo_lbl.text = "CORREDOR · +10%"
				_ammo_lbl.add_theme_color_override("font_color", Color(0.42, 0.96, 0.78))
			elif hold_knife:
				_ammo_lbl.text = "CUCHILLO · +10%"
				_ammo_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
			elif is_rel:
				_ammo_lbl.text = "RECARGANDO..."
				_ammo_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
			elif m == GameState.GameMode.BLACKOUT:
				_ammo_lbl.text = "%d / ∞  ·  %s" % [ammo_val, "ON" if flash_on else "OFF"]
				_ammo_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN if flash_on else UiTheme.COL_TEXT_SUB)
			elif m == GameState.GameMode.ONE_BULLET:
				_ammo_lbl.text = "★ %d / ∞" % ammo_val
				_ammo_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
			else:
				_ammo_lbl.text = "%d / ∞" % ammo_val
				_ammo_lbl.add_theme_color_override("font_color", UiTheme.COL_TEXT_MAIN)

	# Special Mode Live Objective Pill (Beacons, Hot Potato, Cursed Hill, Blackout)
	if _mode_obj_panel != null:
		if not GameState.mode_objective_text.is_empty():
			if not _mode_obj_panel.visible:
				_mode_obj_panel.visible = true
			if GameState.mode_objective_text != _last_mode_obj_text:
				_last_mode_obj_text = GameState.mode_objective_text
				_mode_obj_lbl.text = _last_mode_obj_text
			if GameState.mode_objective_progress >= 0.0:
				_mode_obj_bar.visible = true
				_mode_obj_bar.value = clampf(GameState.mode_objective_progress, 0.0, 1.0)
			else:
				_mode_obj_bar.visible = false
		elif _mode_obj_panel.visible:
			_mode_obj_panel.visible = false
			_last_mode_obj_text = ""

	# Active Ability Cooldown Pill (uses cached rebound key — zero per-frame InputMap queries!)
	var ab_key_str := _cached_ability_key_str
	var ab_name: String = str(data.get("ability_name", "Habilidad"))
	var ab_cd: float = float(data.get("ability_cd", 0.0))
	var ab_max: float = maxf(float(data.get("ability_max_cd", 7.0)), 0.1)
	var ab_tenths := int(ceil(ab_cd * 10.0))
	var ab_key := "%s_%s_%d" % [ab_key_str, ab_name, ab_tenths]
	if ab_key != _last_ability_key:
		_last_ability_key = ab_key
		if ab_cd <= 0.01:
			_ability_lbl.text = "[%s] %s — LISTA" % [ab_key_str, ab_name.to_upper()]
			_ability_lbl.add_theme_color_override("font_color", Color(0.42, 0.96, 0.78))
			_ability_bar.value = 1.0
			_ability_bar_fill.bg_color = Color(0.42, 0.96, 0.78)
		else:
			_ability_lbl.text = "[%s] %s — %.1fs" % [ab_key_str, ab_name.to_upper(), ab_cd]
			_ability_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
			_ability_bar.value = clampf(1.0 - (ab_cd / ab_max), 0.0, 1.0)
			_ability_bar_fill.bg_color = UiTheme.COL_AMBER

	# Upgraded Spectator Console (when dead & past brief death cam)
	var spec_name: String = str(data.get("spectating_name", ""))
	var in_death_cam: bool = bool(data.get("spectating_death_cam", false))
	if not is_alive and not in_death_cam and not spec_name.is_empty():
		_spectate_root.visible = true
		var s_role: int = int(data.get("spectating_role", 0))
		var s_hp: int = int(data.get("spectating_hp", 100))
		var s_spd: int = int(data.get("spectating_speed_u", 0))
		var s_skin: String = str(data.get("spectating_skin_name", ""))
		var s_bot: bool = bool(data.get("spectating_is_bot", false))
		var s_frz: bool = bool(data.get("spectating_frozen", false))
		var s_down: bool = bool(data.get("spectating_downed", false))
		var s_fp: bool = bool(data.get("spectating_first_person", false))
		var sig := "%s|%d|%d|%s|%s|%s|%s|%s" % [spec_name, s_role, s_hp, s_skin, str(s_bot), str(s_frz), str(s_down), str(s_fp)]
		if sig != _last_spectate_sig:
			_last_spectate_sig = sig
			_spectate_name_lbl.text = spec_name + ("  [BOT]" if s_bot else "")
			var is_s_ent := (s_role == GameState.Role.ENTITY)
			var ent_flag := 1 if is_s_ent else 0
			if ent_flag != _last_spec_is_entity:
				_last_spec_is_entity = ent_flag
				var accent := UiTheme.COL_CRIMSON if is_s_ent else UiTheme.COL_CYAN
				_spectate_panel.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.036, 0.044, 0.068, 0.90), accent, 10, 18, 11, 2))
			if is_s_ent:
				_spectate_role_lbl.text = "👁 EL ENTE" + (" · ❄ CONGELADO" if s_frz else "")
				_spectate_role_lbl.add_theme_color_override("font_color", UiTheme.COL_CRIMSON.lightened(0.22))
				_spectate_hp_lbl.text = "∞ INMORTAL"
				_spectate_hp_lbl.add_theme_color_override("font_color", UiTheme.COL_CRIMSON.lightened(0.22))
				_spectate_hp_bar.value = 100.0
				_spectate_hp_fill.bg_color = UiTheme.COL_CRIMSON
			else:
				var r_txt := "🏃 CORREDOR" if (is_tag or m == GameState.GameMode.COOP_BEACONS) else "🔫 PISTOLERO"
				_spectate_role_lbl.text = r_txt + (" · 🆘 DERRIBADO" if s_down else "")
				_spectate_role_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER if s_down else UiTheme.COL_CYAN)
				_spectate_hp_lbl.text = "HP %d / 100" % s_hp
				var hp_col := Color(0.42, 0.98, 0.58) if s_hp > 45 else (UiTheme.COL_AMBER if s_hp > 20 else UiTheme.COL_CRIMSON.lightened(0.1))
				_spectate_hp_lbl.add_theme_color_override("font_color", hp_col)
				_spectate_hp_bar.value = float(s_hp)
				_spectate_hp_fill.bg_color = hp_col
			_spectate_cam_lbl.text = "🎥 1ª PERSONA (POV)" if s_fp else "🎥 3ª PERSONA"
			_spectate_hint_lbl.text = "[Click Izq/Der] Cambiar   ·   [Espacio / R] %s   ·   [1-6] Elegir" % ("Cambiar a 3ª Persona" if s_fp else "Cambiar a 1ª Persona   ·   [Ratón] Girar")
		var meta_s := "%d u/s  ·  %s" % [(s_spd / 5) * 5, s_skin]
		if meta_s != _last_spec_speed_str:
			_last_spec_speed_str = meta_s
			_spectate_meta_lbl.text = meta_s

		var roster: Array = data.get("spectate_roster", [])
		var r_sig := ""
		for entry_v in roster:
			var e: Dictionary = entry_v
			r_sig += "%d:%d:%s|" % [int(e.get("id", 0)), int(e.get("hp", 0)) / 10, str(e.get("selected", false))]
		if r_sig != _last_roster_sig:
			_last_roster_sig = r_sig
			for ch in _spectate_roster_row.get_children():
				_spectate_roster_row.remove_child(ch)
				ch.queue_free()
			for idx in range(roster.size()):
				var e: Dictionary = roster[idx]
				var sel := bool(e.get("selected", false))
				var is_e := int(e.get("role", 0)) == GameState.Role.ENTITY
				var pill := PanelContainer.new()
				var b_col := UiTheme.COL_AMBER if sel else (UiTheme.COL_CRIMSON_DIM if is_e else Color(0.20, 0.28, 0.40, 0.8))
				var bg_c := Color(0.11, 0.13, 0.18, 0.94) if sel else Color(0.035, 0.045, 0.070, 0.80)
				pill.add_theme_stylebox_override("panel", UiTheme.make_panel_style(bg_c, b_col, 6, 9, 4, 2 if sel else 1))
				var pl := Label.new()
				var stat_s := "👁" if is_e else ("%d HP" % int(e.get("hp", 100)))
				pl.text = "[%d] %s · %s" % [idx + 1, str(e.get("name", "Jugador")), stat_s]
				pl.add_theme_font_size_override("font_size", 11)
				pl.add_theme_color_override("font_color", UiTheme.COL_AMBER if sel else (UiTheme.COL_CRIMSON.lightened(0.25) if is_e else UiTheme.COL_TEXT_SUB))
				pill.add_child(pl)
				_spectate_roster_row.add_child(pill)
	else:
		if _spectate_root != null:
			_spectate_root.visible = false
		_last_spectate_sig = ""
		_last_roster_sig = ""

	# Gaze Mode Feedback Pill (2s Freeze / 2s Immunity OR Fácil -100 u/s slow)
	var is_gaze_slowed: bool = bool(data.get("is_gaze_slowed", false))
	var tag_frz_rem: float = float(data.get("tag_freeze_rem", 0.0))
	var tag_frz_cd: float = float(data.get("tag_freeze_cd", 0.0))
	var fp_key := "N"
	if GameState.entity_gaze_mode == GameState.EntityGazeMode.EASY_SLOW_100:
		if is_entity and is_gaze_slowed and is_alive:
			fp_key = "SLOW100"
	elif GameState.entity_gaze_mode == GameState.EntityGazeMode.HARD_FREEZE_2S:
		if tag_frz_rem > 0.01:
			fp_key = "F%d" % int(ceil(tag_frz_rem * 10.0))
		elif tag_frz_cd > 0.01:
			fp_key = "C%d" % int(ceil(tag_frz_cd * 10.0))
	if fp_key != _last_freeze_pill_key:
		_last_freeze_pill_key = fp_key
		if fp_key == "SLOW100":
			_freeze_pill.visible = true
			_freeze_pill_lbl.text = "👁 TE ESTÁN MIRANDO · -100 u/s"
			_freeze_pill_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
		elif fp_key.begins_with("F"):
			_freeze_pill.visible = true
			_freeze_pill_lbl.text = "❄ ENTE CONGELADO POR MIRADA: %.1fs" % tag_frz_rem
			_freeze_pill_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN)
		elif fp_key.begins_with("C"):
			_freeze_pill.visible = true
			_freeze_pill_lbl.text = "⚡ ENTE INMUNE A MIRADA: %.1fs" % tag_frz_cd
			_freeze_pill_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
		else:
			_freeze_pill.visible = false

	# Subtle screen tint for Frost Slow / Shadow Cloak
	var is_slowed: bool = bool(data.get("is_slowed", false))
	var is_cloaked: bool = bool(data.get("is_cloaked", false))
	if is_slowed:
		_status_tint_rect.visible = true
		_status_tint_rect.color = Color(0.18, 0.65, 1.0, 0.14)
	elif is_cloaked:
		_status_tint_rect.visible = true
		_status_tint_rect.color = Color(0.55, 0.22, 0.95, 0.14)
	else:
		_status_tint_rect.visible = false

	var speed_u: int = int(data.get("speed_units", 0))
	var wj_tag: int = int(data.get("walljump_tag", 0))
	if speed_u != _last_speed_u or wj_tag != _last_walljump_tag:
		_last_speed_u = speed_u
		_last_walljump_tag = wj_tag
		var cap_u: int = int(data.get("speed_cap_units", 380))
		if wj_tag == 2:
			_speed_lbl.text = "WALLJUMP +BHOP  %d / %d" % [speed_u, cap_u]
		elif wj_tag == 1:
			_speed_lbl.text = "WALLJUMP  %d / %d u/s" % [speed_u, cap_u]
		else:
			_speed_lbl.text = "BHOP VEL: %d / %d u/s" % [speed_u, cap_u]
		_speed_bar.value = float(data.get("speed_ratio", 0.0))
		var bhop_glow_threshold: int = 345 if is_tag else (405 if is_entity else 265)
		if wj_tag == 2:
			_speed_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.80))
			_speed_bar_fill.bg_color = Color(0.45, 1.0, 0.80)
		elif speed_u > bhop_glow_threshold:
			_speed_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
			_speed_bar_fill.bg_color = UiTheme.COL_AMBER
		else:
			_speed_lbl.add_theme_color_override("font_color", UiTheme.COL_CYAN)
			_speed_bar_fill.bg_color = UiTheme.COL_CRIMSON if is_entity else UiTheme.COL_CYAN


func reset_hud_overlays() -> void:
	if _frozen_overlay != null:
		_frozen_overlay.visible = false
	if _frozen_lbl != null:
		_frozen_lbl.visible = false
	if _freeze_pill != null:
		_freeze_pill.visible = false
	if _mode_obj_panel != null:
		_mode_obj_panel.visible = false
	if _spectate_root != null:
		_spectate_root.visible = false
	if _death_notice_panel != null:
		_death_notice_panel.visible = false
		_death_notice_panel.modulate.a = 1.0
	if _death_flash_rect != null:
		_death_flash_rect.visible = false
	if _damage_vignette != null:
		_damage_vignette.visible = false
	_damage_vig_intensity = 0.0
	_hp_is_low = false
	_hp_current_val = 100
	_hp_ghost_val = 100.0
	_hp_delta_timer = 0.0
	_bl_flash_timer = 0.0
	if _hp_delta_lbl != null:
		_hp_delta_lbl.visible = false
	if _bl_panel != null and _bl_normal_sb != null:
		_bl_panel.add_theme_stylebox_override("panel", _bl_normal_sb)
	if _crosshair != null:
		_crosshair.dmg_arc_timer = 0.0
		_crosshair.dmg_arc_has_dir = false
	_death_notice_timer = 0.0
	if _bl_panel != null:
		_bl_panel.visible = true
	if _ab_panel != null:
		_ab_panel.visible = true
	if _br_panel != null:
		_br_panel.visible = true
	if _status_tint_rect != null:
		_status_tint_rect.visible = false
	if _banner_panel != null:
		_banner_panel.visible = false
	if _mvp_backdrop != null:
		_mvp_backdrop.visible = false
	if _voice_pill != null:
		_voice_pill.visible = false
	if _killfeed_vbox != null:
		for kf_ch in _killfeed_vbox.get_children():
			_killfeed_vbox.remove_child(kf_ch)
			kf_ch.queue_free()
	close_chat(false)
	_banner_timer = 0.0
	_last_round_num = -1
	_last_timer_sec = -1
	_last_role_key = -1
	_last_hp_key = ""
	_last_ammo_key = ""
	_last_ability_key = ""
	_last_freeze_pill_key = ""
	_last_spectate_name = ""
	_last_spectate_sig = ""
	_last_roster_sig = ""


func show_damage_taken(dmg: int, new_hp: int, is_headshot: bool = false, attacker_world_pos: Vector3 = Vector3.ZERO) -> void:
	# 1. Crisp radial crimson edge vignette (scaled by damage, center view stays 100% clear!)
	var hit_boost := clampf(0.48 + float(dmg) / 70.0 + (0.20 if is_headshot else 0.0), 0.52, 1.0)
	_damage_vig_intensity = maxf(_damage_vig_intensity, hit_boost)
	_hp_current_val = new_hp
	if _hp_bar != null:
		_hp_bar.value = float(new_hp)
	if _damage_vignette != null and _damage_vig_mat != null:
		_damage_vignette.visible = true
		_damage_vig_mat.set_shader_parameter("hit_intensity", _damage_vig_intensity)

	# 2. Bottom-Left HP Box crimson impact flash + clear "-DMG" badge
	if _bl_panel != null and _bl_hit_sb != null:
		_bl_panel.add_theme_stylebox_override("panel", _bl_hit_sb)
		_bl_flash_timer = 0.36
	if _hp_delta_lbl != null:
		_hp_delta_lbl.text = "-%d%s" % [dmg, " HS" if is_headshot else ""]
		_hp_delta_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.20) if is_headshot else Color(1.0, 0.28, 0.32))
		_hp_delta_lbl.modulate.a = 1.0
		_hp_delta_lbl.visible = true
		_hp_delta_timer = 0.95

	# 3. Directional crimson hit arc around the crosshair pointing toward attacker!
	if _crosshair != null and attacker_world_pos != Vector3.ZERO:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var to_atk := attacker_world_pos - cam.global_position
			to_atk.y = 0.0
			if to_atk.length_squared() > 0.04:
				var fwd := -cam.global_transform.basis.z
				fwd.y = 0.0
				var right := cam.global_transform.basis.x
				right.y = 0.0
				if fwd.length_squared() > 0.001 and right.length_squared() > 0.001:
					fwd = fwd.normalized()
					right = right.normalized()
					var dir_h := to_atk.normalized()
					var local_x := dir_h.dot(right)
					var local_y := -dir_h.dot(fwd)
					_crosshair.dmg_arc_angle = atan2(local_y, local_x)
					_crosshair.dmg_arc_has_dir = true
					_crosshair.dmg_arc_crit = is_headshot
					_crosshair.dmg_arc_max = 0.80 if is_headshot else 0.68
					_crosshair.dmg_arc_timer = _crosshair.dmg_arc_max
					_crosshair.queue_redraw()


func show_death_notice(killer_name: String, killer_role: int, weapon_label: String, is_headshot: bool, is_melee: bool) -> void:
	if _death_notice_panel == null:
		return
	if _banner_panel != null and GameState.current_phase == GameState.MatchPhase.LIVE:
		_banner_panel.visible = false
		_banner_timer = 0.0
	var is_tag := GameState.is_tag_rules_mode()
	var verb := "TE HA PILLADO" if (is_melee and is_tag) else "TE HA ELIMINADO"
	_death_notice_title.text = "☠ %s %s" % [verb, killer_name.to_upper()]
	if is_melee or killer_role == GameState.Role.ENTITY:
		_death_notice_method.text = "👁 EL ENTE  ·  %s" % weapon_label
		_death_notice_method.add_theme_color_override("font_color", UiTheme.COL_CRIMSON.lightened(0.25))
	elif is_headshot:
		_death_notice_method.text = "🎯 HEADSHOT  ·  %s" % weapon_label
		_death_notice_method.add_theme_color_override("font_color", UiTheme.COL_AMBER)
	else:
		_death_notice_method.text = "🔫 DISPARO LETAL  ·  %s" % weapon_label
		_death_notice_method.add_theme_color_override("font_color", UiTheme.COL_CYAN)
	_death_notice_sub.text = "Pasando a modo espectador · Pulsa [Click] o [1-6] para elegir cámara"
	_death_notice_panel.modulate.a = 1.0
	_death_notice_panel.visible = true
	_death_notice_timer = 3.8

	# Smooth non-jumpscare crimson edge flash so death is unmistakable!
	if _death_flash_rect != null:
		_death_flash_rect.color = Color(0.85, 0.06, 0.12, 0.36)
		_death_flash_rect.visible = true
		var tw := _death_flash_rect.create_tween()
		tw.tween_property(_death_flash_rect, "color:a", 0.0, 0.55)
		tw.tween_callback(func() -> void: _death_flash_rect.visible = false)


func show_banner(title: String, subtitle: String, color: Color) -> void:
	_banner_title.text = title
	_banner_title.add_theme_color_override("font_color", color)
	_banner_sub.text = subtitle
	_banner_panel.visible = true
	_banner_timer = 3.5


func _append_killfeed_row(card: Control) -> void:
	var row_wrap := HBoxContainer.new()
	row_wrap.alignment = BoxContainer.ALIGNMENT_END
	row_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row_wrap.add_child(card)
	row_wrap.modulate.a = 0.0
	_killfeed_vbox.add_child(row_wrap)
	# IMPORTANT: remove_child() immediately decrements get_child_count() so this loop NEVER hangs!
	while _killfeed_vbox.get_child_count() > 5:
		var oldest := _killfeed_vbox.get_child(0)
		_killfeed_vbox.remove_child(oldest)
		oldest.queue_free()
	var tw := row_wrap.create_tween()
	tw.tween_property(row_wrap, "modulate:a", 1.0, 0.12)
	tw.tween_interval(5.0)
	tw.tween_property(row_wrap, "modulate:a", 0.0, 0.55)
	tw.tween_callback(row_wrap.queue_free)


func push_structured_killfeed(
	killer_name: String,
	killer_role: int,
	victim_name: String,
	victim_role: int,
	weapon_label: String,
	is_headshot: bool,
	is_melee: bool,
	local_involvement: int = 0
) -> void:
	var border_col := Color(0.22, 0.28, 0.38, 0.72)
	var bg_col := Color(0.036, 0.044, 0.066, 0.84)
	if local_involvement == 1:
		border_col = UiTheme.COL_AMBER
		bg_col = Color(0.08, 0.068, 0.042, 0.88)
	elif local_involvement == 2:
		border_col = UiTheme.COL_CRIMSON
		bg_col = Color(0.095, 0.038, 0.048, 0.88)

	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = 3 if local_involvement != 0 else 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4

	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", sb)

	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hb)

	var k_lbl := Label.new()
	k_lbl.text = killer_name
	k_lbl.add_theme_font_size_override("font_size", 13)
	var k_col := Color(1.0, 0.42, 0.46) if killer_role == GameState.Role.ENTITY else (Color(1.0, 0.90, 0.56) if local_involvement == 1 else Color(0.54, 0.90, 1.0))
	k_lbl.add_theme_color_override("font_color", k_col)
	hb.add_child(k_lbl)

	var w_pill := PanelContainer.new()
	w_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var w_sb := StyleBoxFlat.new()
	w_sb.bg_color = Color(0.18, 0.055, 0.072, 0.92) if is_melee else Color(0.10, 0.13, 0.19, 0.92)
	w_sb.border_color = Color(0.65, 0.18, 0.24, 0.75) if is_melee else Color(0.28, 0.36, 0.48, 0.65)
	w_sb.set_border_width_all(1)
	w_sb.set_corner_radius_all(3)
	w_sb.content_margin_left = 6
	w_sb.content_margin_right = 6
	w_sb.content_margin_top = 1
	w_sb.content_margin_bottom = 1
	w_pill.add_theme_stylebox_override("panel", w_sb)
	var w_lbl := Label.new()
	w_lbl.text = weapon_label.to_upper()
	w_lbl.add_theme_font_size_override("font_size", 10)
	w_lbl.add_theme_color_override("font_color", Color(1.0, 0.72, 0.74) if is_melee else Color(0.84, 0.90, 0.96))
	w_pill.add_child(w_lbl)
	hb.add_child(w_pill)

	if is_headshot:
		var hs_pill := PanelContainer.new()
		hs_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hs_sb := StyleBoxFlat.new()
		hs_sb.bg_color = Color(0.22, 0.15, 0.04, 0.94)
		hs_sb.border_color = UiTheme.COL_AMBER
		hs_sb.set_border_width_all(1)
		hs_sb.set_corner_radius_all(3)
		hs_sb.content_margin_left = 5
		hs_sb.content_margin_right = 5
		hs_sb.content_margin_top = 1
		hs_sb.content_margin_bottom = 1
		hs_pill.add_theme_stylebox_override("panel", hs_sb)
		var hs_lbl := Label.new()
		hs_lbl.text = "⌖ HS"
		hs_lbl.add_theme_font_size_override("font_size", 10)
		hs_lbl.add_theme_color_override("font_color", UiTheme.COL_AMBER)
		hs_pill.add_child(hs_lbl)
		hb.add_child(hs_pill)

	var v_lbl := Label.new()
	v_lbl.text = victim_name
	v_lbl.add_theme_font_size_override("font_size", 13)
	var v_col := Color(1.0, 0.42, 0.46) if victim_role == GameState.Role.ENTITY else (Color(1.0, 0.62, 0.64) if local_involvement == 2 else Color(0.88, 0.92, 0.97))
	v_lbl.add_theme_color_override("font_color", v_col)
	hb.add_child(v_lbl)

	_append_killfeed_row(card)


func push_killfeed(text: String, color: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.036, 0.044, 0.066, 0.80)
	sb.border_color = Color(color.r, color.g, color.b, 0.72)
	sb.border_width_left = 2
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4

	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", color.lightened(0.08))
	card.add_child(lbl)

	_append_killfeed_row(card)


func show_hit_feedback(hit_type: String, damage: int = 0, hit_world_pos: Vector3 = Vector3.ZERO) -> void:
	_crosshair.hit_is_crit = (hit_type == "headshot" or hit_type == "melee")
	_crosshair.hit_max_timer = 0.28 if _crosshair.hit_is_crit else 0.22
	_crosshair.hit_timer = _crosshair.hit_max_timer
	_hit_text_timer = 0.65

	match hit_type:
		"headshot":
			_crosshair.hit_color = Color(1.0, 0.82, 0.14)
			_hit_text_lbl.text = "HEADSHOT! -%d" % damage
			_hit_text_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.18))
			_hit_text_lbl.visible = true
			_spawn_damage_popup(str(damage), Color(1.0, 0.86, 0.12), 40, hit_world_pos, true)
			GameState.rumble_gamepad(0.75, 0.65, 0.15)
		"immortal":
			_crosshair.hit_color = Color(0.88, 0.35, 1.0)
			_hit_text_lbl.text = "INMORTAL"
			_hit_text_lbl.add_theme_color_override("font_color", Color(0.92, 0.48, 1.0))
			_hit_text_lbl.visible = true
			_spawn_damage_popup("0", Color(0.88, 0.42, 1.0), 26, hit_world_pos, false)
			GameState.rumble_gamepad(0.25, 0.15, 0.06)
		"melee":
			_crosshair.hit_color = Color(1.0, 0.15, 0.25)
			_hit_text_lbl.text = "ELIMINADO"
			_hit_text_lbl.add_theme_color_override("font_color", Color(1.0, 0.25, 0.3))
			_hit_text_lbl.visible = true
			_spawn_damage_popup("☠ %d" % damage, Color(1.0, 0.2, 0.25), 38, hit_world_pos, true)
			GameState.rumble_gamepad(0.85, 0.75, 0.18)
		_:
			_crosshair.hit_color = Color(0.96, 0.98, 1.0)
			_hit_text_lbl.text = "-%d" % damage
			_hit_text_lbl.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
			_hit_text_lbl.visible = true
			_spawn_damage_popup(str(damage), Color(0.96, 0.98, 1.0), 28, hit_world_pos, false)
			GameState.rumble_gamepad(0.42, 0.25, 0.08)


func _spawn_damage_popup(text_val: String, color: Color, font_sz: int, world_pos: Vector3, is_crit: bool) -> void:
	var screen_pos := size * 0.5 + Vector2(randf_range(-16.0, 16.0), -26.0)
	var cam := get_viewport().get_camera_3d()
	if cam != null and world_pos != Vector3.ZERO and not cam.is_position_behind(world_pos):
		screen_pos = cam.unproject_position(world_pos)

	var popup := FloatingDamagePopup.new()
	popup.text = text_val
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.add_theme_font_size_override("font_size", font_sz)
	popup.add_theme_color_override("font_color", color)
	popup.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.95))
	popup.add_theme_constant_override("outline_size", 8 if is_crit else 6)
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.position = screen_pos + Vector2(-28.0, -34.0)
	popup.pivot_offset = Vector2(28.0, 18.0)
	popup.vel = Vector2(randf_range(-48.0, 48.0), -135.0 if is_crit else -110.0)
	popup.max_life = 0.95 if is_crit else 0.78
	popup.life = popup.max_life
	popup.base_scale = 1.1 if is_crit else 1.0
	add_child(popup)


func set_pause_visible(show_pause: bool) -> void:
	_pause_backdrop.visible = show_pause
	if show_pause:
		_on_video_settings_changed()
		_on_audio_settings_changed()
		if _pause_controls_sync_cb.is_valid():
			_pause_controls_sync_cb.call()
		if _pause_sens_slider != null:
			_pause_sens_slider.set_value_no_signal(GameState.mouse_sensitivity)
			_pause_sens_lbl.text = "%.4f" % GameState.mouse_sensitivity
		if _pause_pad_sens_slider != null:
			_pause_pad_sens_slider.set_value_no_signal(GameState.gamepad_sensitivity)
			_pause_pad_sens_lbl.text = "%.1f" % GameState.gamepad_sensitivity
		if _pause_pad_vib_chk != null:
			_pause_pad_vib_chk.set_pressed_no_signal(GameState.gamepad_vibration)
		var is_host := NetworkManager.is_host()
		_rematch_btn.visible = is_host
		_lobby_btn.visible = is_host
		if _pause_context_lbl != null:
			var m_idx := clampi(GameState.selected_map_id, 0, ArenaBuilder.MAPS.size() - 1)
			var m_name := str(ArenaBuilder.MAPS[m_idx]["name"]).to_upper()
			var mode_s := GameState.get_mode_name().to_upper()
			_pause_context_lbl.text = "%s  ·  %s" % [m_name, mode_s]
		if _pause_resume_btn != null:
			_pause_resume_btn.grab_focus()


func is_pause_visible() -> bool:
	return _pause_backdrop.visible


func _refresh_scoreboard() -> void:
	for child in _scoreboard_vbox.get_children():
		_scoreboard_vbox.remove_child(child)
		child.queue_free()

	var header := Label.new()
	if GameState.does_entity_win_at_five():
		header.text = "MARCADOR — PISTOLEROS: %d · ENTE: %d" % [GameState.rounds_to_win, GameState.ENTITY_ROUNDS_TO_WIN]
	else:
		header.text = "MARCADOR — META: %d RONDAS" % GameState.rounds_to_win
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_font_size_override("font_size", 15)
	header.add_theme_color_override("font_color", UiTheme.COL_AMBER)
	_scoreboard_vbox.add_child(header)
	_scoreboard_vbox.add_child(UiTheme.make_divider())

	var col_hdr := HBoxContainer.new()
	_scoreboard_vbox.add_child(col_hdr)
	var ch1 := Label.new()
	ch1.text = "JUGADOR"
	ch1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch1.add_theme_font_size_override("font_size", 11)
	ch1.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	col_hdr.add_child(ch1)
	var ch2 := Label.new()
	ch2.text = "ROL"
	ch2.custom_minimum_size = Vector2(115, 0)
	ch2.add_theme_font_size_override("font_size", 11)
	ch2.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	col_hdr.add_child(ch2)
	var ch3 := Label.new()
	ch3.text = "PUNTOS"
	ch3.custom_minimum_size = Vector2(72, 0)
	ch3.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ch3.add_theme_font_size_override("font_size", 11)
	ch3.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	col_hdr.add_child(ch3)
	var ch4 := Label.new()
	ch4.text = "PING"
	ch4.custom_minimum_size = Vector2(68, 0)
	ch4.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ch4.add_theme_font_size_override("font_size", 11)
	ch4.add_theme_color_override("font_color", UiTheme.COL_TEXT_SUB)
	col_hdr.add_child(ch4)

	var peer_ids: Array = NetworkManager.players.keys()
	peer_ids.sort_custom(func(a: int, b: int) -> bool:
		return int(NetworkManager.players[a].get("score", 0)) > int(NetworkManager.players[b].get("score", 0))
	)

	for pid_var in peer_ids:
		var pid: int = int(pid_var)
		var info: Dictionary = NetworkManager.players[pid]
		var is_bot := bool(info.get("is_bot", false))
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UiTheme.make_panel_style(Color(0.075, 0.085, 0.12, 0.9), Color(0.18, 0.22, 0.30, 0.8), 5, 12, 5, 1))
		_scoreboard_vbox.add_child(card)

		var row := HBoxContainer.new()
		card.add_child(row)

		var name_l := Label.new()
		name_l.text = str(info.get("name", "Jugador")) + ("  [BOT]" if is_bot else "")
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_l)

		var role_l := Label.new()
		var r: int = int(info.get("role", 0))
		role_l.text = GameState.role_to_label(r)
		role_l.custom_minimum_size = Vector2(115, 0)
		role_l.add_theme_color_override("font_color", UiTheme.COL_CRIMSON.lightened(0.2) if r == GameState.Role.ENTITY else UiTheme.COL_CYAN)
		row.add_child(role_l)

		var score_l := Label.new()
		var goal := GameState.ENTITY_ROUNDS_TO_WIN if (GameState.does_entity_win_at_five() and r == GameState.Role.ENTITY) else GameState.rounds_to_win
		score_l.text = "%d / %d" % [int(info.get("score", 0)), goal]
		score_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		score_l.custom_minimum_size = Vector2(72, 0)
		row.add_child(score_l)

		var ping_l := Label.new()
		ping_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ping_l.custom_minimum_size = Vector2(68, 0)
		if is_bot:
			ping_l.text = "IA"
			ping_l.add_theme_color_override("font_color", UiTheme.COL_CYAN)
		else:
			var pms := NetworkManager.get_player_ping(pid)
			ping_l.text = "%d ms" % pms
			var pcol := Color(0.42, 0.98, 0.58) if pms < 65 else (UiTheme.COL_AMBER if pms < 135 else UiTheme.COL_CRIMSON.lightened(0.1))
			ping_l.add_theme_color_override("font_color", pcol)
		row.add_child(ping_l)
