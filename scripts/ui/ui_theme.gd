class_name UiTheme
extends RefCounted

## Shared Dark Horror-Tactical UI styling & reusable Video/Performance settings widget
## for Stare Duel 3D (Main Menu Lobby + In-Game Pause Menu + HUD).

const COL_BG_DEEP := Color(0.024, 0.027, 0.040, 1.0)
const COL_CARD_BG := Color(0.055, 0.062, 0.088, 0.94)
const COL_CARD_HUD := Color(0.042, 0.048, 0.070, 0.82)
const COL_CARD_BORDER := Color(0.18, 0.21, 0.30, 0.90)
const COL_CRIMSON := Color(0.86, 0.14, 0.24, 1.0)
const COL_CRIMSON_HOVER := Color(0.98, 0.22, 0.32, 1.0)
const COL_CRIMSON_DIM := Color(0.45, 0.08, 0.14, 0.90)
const COL_CYAN := Color(0.16, 0.72, 0.92, 1.0)
const COL_CYAN_DARK := Color(0.08, 0.32, 0.44, 1.0)
const COL_TEXT_MAIN := Color(0.95, 0.96, 0.99, 1.0)
const COL_TEXT_SUB := Color(0.62, 0.68, 0.78, 1.0)
const COL_TEXT_MUTED := Color(0.42, 0.48, 0.58, 1.0)
const COL_AMBER := Color(1.0, 0.78, 0.28, 1.0)


static func make_panel_style(
	bg: Color = COL_CARD_BG,
	border: Color = COL_CARD_BORDER,
	radius: int = 8,
	pad_x: int = 18,
	pad_y: int = 16,
	top_accent_width: int = 1
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_width_top = top_accent_width
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	return sb


static func make_card(accent_color: Color = COL_CARD_BORDER, top_bar: int = 2, pad_x: int = 18, pad_y: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", make_panel_style(COL_CARD_BG, accent_color, 10, pad_x, pad_y, top_bar))
	return p


static func make_glass_card(accent_color: Color = Color(0.24, 0.34, 0.48, 0.72), top_bar: int = 2, pad_x: int = 16, pad_y: int = 14) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := make_panel_style(Color(0.036, 0.044, 0.068, 0.80), accent_color, 12, pad_x, pad_y, top_bar)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	sb.shadow_size = 16
	sb.shadow_offset = Vector2(0, 6)
	p.add_theme_stylebox_override("panel", sb)
	return p


static func make_hud_box(accent_color: Color = COL_CARD_BORDER, top_bar: int = 2) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := make_panel_style(COL_CARD_HUD, accent_color, 6, 14, 9, top_bar)
	sb.shadow_size = 6
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static var _cached_btn_styles: Dictionary = {}


static func style_button(btn: Button, variant: String = "subtle", font_sz: int = 14) -> void:
	var st: Dictionary
	if _cached_btn_styles.has(variant):
		st = _cached_btn_styles[variant]
	else:
		var normal_bg := Color(0.10, 0.12, 0.17, 1.0)
		var hover_bg := Color(0.15, 0.18, 0.25, 1.0)
		var pressed_bg := Color(0.07, 0.08, 0.12, 1.0)
		var border_col := Color(0.24, 0.28, 0.38, 1.0)
		var text_col := COL_TEXT_MAIN

		match variant:
			"primary":
				normal_bg = Color(0.74, 0.11, 0.20, 1.0)
				hover_bg = Color(0.88, 0.17, 0.27, 1.0)
				pressed_bg = Color(0.56, 0.08, 0.15, 1.0)
				border_col = Color(1.0, 0.34, 0.42, 0.85)
			"accent":
				normal_bg = Color(0.09, 0.36, 0.48, 1.0)
				hover_bg = Color(0.13, 0.48, 0.62, 1.0)
				pressed_bg = Color(0.06, 0.26, 0.36, 1.0)
				border_col = Color(0.32, 0.82, 0.98, 0.75)
			"danger":
				normal_bg = Color(0.20, 0.07, 0.10, 1.0)
				hover_bg = Color(0.34, 0.10, 0.15, 1.0)
				pressed_bg = Color(0.14, 0.04, 0.07, 1.0)
				border_col = Color(0.72, 0.20, 0.28, 0.85)
				text_col = Color(1.0, 0.78, 0.80, 1.0)
			"tab_active":
				normal_bg = Color(0.18, 0.09, 0.13, 1.0)
				hover_bg = Color(0.24, 0.11, 0.16, 1.0)
				pressed_bg = Color(0.15, 0.07, 0.10, 1.0)
				border_col = COL_CRIMSON
			"preset_active":
				normal_bg = Color(0.12, 0.38, 0.50, 1.0)
				hover_bg = Color(0.16, 0.46, 0.60, 1.0)
				pressed_bg = Color(0.08, 0.28, 0.38, 1.0)
				border_col = COL_CYAN
			"play_gold":
				normal_bg = Color(0.95, 0.72, 0.10, 1.0)
				hover_bg = Color(1.0, 0.82, 0.22, 1.0)
				pressed_bg = Color(0.78, 0.56, 0.06, 1.0)
				border_col = Color(1.0, 0.92, 0.55, 0.95)
				text_col = Color(0.06, 0.07, 0.10, 1.0)
			"nav_active":
				normal_bg = Color(0.10, 0.16, 0.24, 0.92)
				hover_bg = Color(0.14, 0.22, 0.32, 0.95)
				pressed_bg = Color(0.08, 0.13, 0.20, 0.92)
				border_col = COL_CYAN
				text_col = Color.WHITE
			"nav_idle":
				normal_bg = Color(0.04, 0.05, 0.08, 0.42)
				hover_bg = Color(0.09, 0.12, 0.18, 0.72)
				pressed_bg = Color(0.06, 0.08, 0.12, 0.72)
				border_col = Color(0.18, 0.22, 0.32, 0.45)
				text_col = COL_TEXT_SUB

		st = {
			"text_col": text_col,
			"hover_col": Color(0.04, 0.05, 0.08) if variant == "play_gold" else Color.WHITE,
			"pressed_col": Color(0.04, 0.05, 0.08) if variant == "play_gold" else Color(0.92, 0.94, 0.98),
			"normal": _btn_sb(normal_bg, border_col),
			"hover": _btn_sb(hover_bg, border_col.lightened(0.18)),
			"pressed": _btn_sb(pressed_bg, border_col),
			"focus": _btn_sb(hover_bg, COL_CYAN),
			"disabled": _btn_sb(Color(0.07, 0.08, 0.11, 0.7), Color(0.14, 0.16, 0.22, 0.5)),
		}
		_cached_btn_styles[variant] = st

	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", st["text_col"])
	btn.add_theme_color_override("font_hover_color", st["hover_col"])
	btn.add_theme_color_override("font_pressed_color", st["pressed_col"])
	btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.46, 0.54, 0.75))

	btn.add_theme_stylebox_override("normal", st["normal"])
	btn.add_theme_stylebox_override("hover", st["hover"])
	btn.add_theme_stylebox_override("pressed", st["pressed"])
	btn.add_theme_stylebox_override("focus", st["focus"])
	btn.add_theme_stylebox_override("disabled", st["disabled"])


static func _btn_sb(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


static func style_input(ctrl: Control) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.042, 0.062, 1.0)
	sb.border_color = Color(0.22, 0.26, 0.36, 1.0)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5

	var sb_focus := sb.duplicate() as StyleBoxFlat
	sb_focus.border_color = COL_CYAN

	ctrl.add_theme_stylebox_override("normal", sb)
	ctrl.add_theme_stylebox_override("focus", sb_focus)
	if ctrl is OptionButton:
		var sb_hover := sb.duplicate() as StyleBoxFlat
		sb_hover.bg_color = Color(0.07, 0.085, 0.125, 1.0)
		sb_hover.border_color = Color(0.32, 0.38, 0.52, 1.0)
		ctrl.add_theme_stylebox_override("hover", sb_hover)
		ctrl.add_theme_stylebox_override("pressed", sb_focus)


static func make_section_header(title: String, accent: Color = COL_CRIMSON) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var bar := ColorRect.new()
	bar.color = accent
	bar.custom_minimum_size = Vector2(3, 16)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)

	var lbl := Label.new()
	lbl.text = title
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", accent.lightened(0.15))
	row.add_child(lbl)
	return row


static func make_divider() -> ColorRect:
	var sep := ColorRect.new()
	sep.color = Color(0.18, 0.22, 0.30, 0.65)
	sep.custom_minimum_size = Vector2(0, 1)
	sep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return sep


## Builds the complete reusable Video & Graphics section (Quality Presets Ultra-Bajo/Bajo/Medio/Alto,
## MSAA, 3D Render Scale, Shadows, Bloom, Dynamic Lights, Potato Shading, Lobby 3D, VSync, Internal FPS Limiter).
static func build_video_settings_section(parent: VBoxContainer) -> Dictionary:
	parent.add_child(make_section_header("GRÁFICOS Y RENDIMIENTO", COL_CYAN))

	# Detected GPU + active graphics API summary (super helpful on laptops with Intel HD / dual GPU!)
	var gpu_lbl := Label.new()
	gpu_lbl.text = "GPU: %s" % GameState.get_renderer_summary()
	gpu_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gpu_lbl.add_theme_font_size_override("font_size", 11)
	gpu_lbl.add_theme_color_override("font_color", COL_AMBER if GameState.is_low_end_gpu_detected() else COL_TEXT_SUB)
	parent.add_child(gpu_lbl)

	# Quality Preset row: Ultra-Bajo (iGPU) / Bajo / Medio / Alto
	var qual_lbl := Label.new()
	qual_lbl.text = "Perfil gráfico:"
	qual_lbl.add_theme_font_size_override("font_size", 12)
	qual_lbl.add_theme_color_override("font_color", COL_TEXT_SUB)
	parent.add_child(qual_lbl)

	var qual_row := HBoxContainer.new()
	qual_row.add_theme_constant_override("separation", 5)
	parent.add_child(qual_row)
	var qual_btns: Array[Button] = []
	var qual_names := ["Ultra-Bajo", "Bajo", "Medio", "Alto"]
	for qi in range(4):
		var qb := Button.new()
		qb.text = qual_names[qi]
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		qb.custom_minimum_size = Vector2(0, 28)
		style_button(qb, "subtle", 11)
		qual_row.add_child(qb)
		qual_btns.append(qb)

	# MSAA + Render Scale row (compact 2-column)
	var msaa_row := HBoxContainer.new()
	msaa_row.add_theme_constant_override("separation", 8)
	parent.add_child(msaa_row)
	var msaa_lbl := Label.new()
	msaa_lbl.text = "Antialiasing MSAA:"
	msaa_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msaa_lbl.add_theme_font_size_override("font_size", 12)
	msaa_row.add_child(msaa_lbl)
	var msaa_opt := OptionButton.new()
	msaa_opt.custom_minimum_size = Vector2(130, 28)
	style_input(msaa_opt)
	msaa_opt.add_item("Desactivado", 0)
	msaa_opt.add_item("MSAA 2x", 1)
	msaa_opt.add_item("MSAA 4x", 2)
	msaa_row.add_child(msaa_opt)

	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 8)
	parent.add_child(scale_row)
	var scale_lbl := Label.new()
	scale_lbl.text = "Resolución 3D:"
	scale_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_lbl.add_theme_font_size_override("font_size", 12)
	scale_row.add_child(scale_lbl)
	var scale_opt := OptionButton.new()
	scale_opt.custom_minimum_size = Vector2(130, 28)
	style_input(scale_opt)
	var scale_vals: Array[float] = [0.50, 0.55, 0.65, 0.70, 0.85, 1.0]
	scale_opt.add_item("50% Patata", 0)
	scale_opt.add_item("55% Ultra-Bajo", 1)
	scale_opt.add_item("65% Rápido", 2)
	scale_opt.add_item("70% Bajo", 3)
	scale_opt.add_item("85% Medio", 4)
	scale_opt.add_item("100% Nativo", 5)
	scale_row.add_child(scale_opt)

	# Shadows & Bloom toggles in one compact row
	var fx_row := HBoxContainer.new()
	fx_row.add_theme_constant_override("separation", 12)
	parent.add_child(fx_row)
	var shd_chk := CheckButton.new()
	shd_chk.text = "Sombras"
	shd_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shd_chk.add_theme_font_size_override("font_size", 12)
	fx_row.add_child(shd_chk)
	var glow_chk := CheckButton.new()
	glow_chk.text = "Bloom / Brillo"
	glow_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	glow_chk.add_theme_font_size_override("font_size", 12)
	fx_row.add_child(glow_chk)

	# Low-spec optional performance toggles (Dynamic Lights + Potato Flat Shading)
	var perf_row := HBoxContainer.new()
	perf_row.add_theme_constant_override("separation", 12)
	parent.add_child(perf_row)
	var dyn_chk := CheckButton.new()
	dyn_chk.text = "Luces dinámicas"
	dyn_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dyn_chk.add_theme_font_size_override("font_size", 12)
	perf_row.add_child(dyn_chk)
	var potato_chk := CheckButton.new()
	potato_chk.text = "Modo Patata (Flat)"
	potato_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	potato_chk.add_theme_font_size_override("font_size", 12)
	perf_row.add_child(potato_chk)

	var lobby3d_chk := CheckButton.new()
	lobby3d_chk.text = "Fondo 3D en Lobby (desactívalo para PCs antiguos)"
	lobby3d_chk.add_theme_font_size_override("font_size", 12)
	parent.add_child(lobby3d_chk)

	parent.add_child(make_divider())

	# VSync + Unlimited FPS compact row
	var vsync_row := HBoxContainer.new()
	vsync_row.add_theme_constant_override("separation", 12)
	parent.add_child(vsync_row)
	var vsync_chk := CheckButton.new()
	vsync_chk.text = "VSync"
	vsync_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vsync_chk.add_theme_font_size_override("font_size", 12)
	vsync_row.add_child(vsync_chk)
	var uncap_chk := CheckButton.new()
	uncap_chk.text = "FPS sin límite"
	uncap_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uncap_chk.add_theme_font_size_override("font_size", 12)
	vsync_row.add_child(uncap_chk)

	# Adjustable internal FPS Limiter slider
	var fps_val_row := HBoxContainer.new()
	parent.add_child(fps_val_row)

	var fps_lbl := Label.new()
	fps_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fps_lbl.add_theme_font_size_override("font_size", 12)
	fps_lbl.add_theme_color_override("font_color", COL_TEXT_SUB)
	fps_val_row.add_child(fps_lbl)

	var fps_badge := Label.new()
	fps_badge.add_theme_font_size_override("font_size", 12)
	fps_badge.add_theme_color_override("font_color", COL_AMBER)
	fps_val_row.add_child(fps_badge)

	var fps_slider := HSlider.new()
	fps_slider.min_value = 30
	fps_slider.max_value = 500
	fps_slider.step = 5
	fps_slider.value = 240 if GameState.fps_limit == 0 else GameState.fps_limit
	fps_slider.editable = (GameState.fps_limit > 0)
	parent.add_child(fps_slider)

	# Quick FPS preset buttons
	var presets_row := HBoxContainer.new()
	presets_row.add_theme_constant_override("separation", 5)
	parent.add_child(presets_row)

	var preset_values: Array[int] = [0, 60, 120, 144, 240, 360]
	var preset_btns: Dictionary = {}
	for pv in preset_values:
		var pb := Button.new()
		pb.text = "∞" if pv == 0 else str(pv)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 26)
		style_button(pb, "subtle", 11)
		presets_row.add_child(pb)
		preset_btns[pv] = pb

	# Show FPS counter + Fullscreen compact row
	var disp_row := HBoxContainer.new()
	disp_row.add_theme_constant_override("separation", 12)
	parent.add_child(disp_row)
	var show_fps_chk := CheckButton.new()
	show_fps_chk.text = "Contador FPS"
	show_fps_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show_fps_chk.add_theme_font_size_override("font_size", 12)
	disp_row.add_child(show_fps_chk)
	var fs_chk := CheckButton.new()
	fs_chk.text = "Pantalla completa"
	fs_chk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fs_chk.add_theme_font_size_override("font_size", 12)
	disp_row.add_child(fs_chk)

	var state := {"syncing": false}

	var sync_ui := func() -> void:
		state["syncing"] = true
		for qi in range(4):
			style_button(qual_btns[qi], "preset_active" if GameState.graphics_preset == qi else "subtle", 11)
		msaa_opt.selected = msaa_opt.get_item_index(GameState.msaa_mode)
		var best_s_idx := scale_vals.size() - 1
		var best_diff := 99.0
		for si in range(scale_vals.size()):
			var d := absf(GameState.render_scale - scale_vals[si])
			if d < best_diff:
				best_diff = d
				best_s_idx = si
		scale_opt.selected = best_s_idx
		shd_chk.button_pressed = GameState.shadows_enabled
		glow_chk.button_pressed = GameState.glow_enabled
		dyn_chk.button_pressed = GameState.dynamic_lights_enabled
		potato_chk.button_pressed = GameState.potato_shading
		lobby3d_chk.button_pressed = GameState.lobby_3d_enabled
		vsync_chk.button_pressed = GameState.vsync_enabled
		uncap_chk.button_pressed = (GameState.fps_limit == 0)
		show_fps_chk.button_pressed = GameState.show_fps_counter
		fs_chk.button_pressed = GameState.fullscreen_enabled
		fps_slider.editable = (GameState.fps_limit > 0)
		fps_lbl.text = "Límite interno de FPS:"
		if GameState.fps_limit > 0:
			fps_slider.value = GameState.fps_limit
			fps_badge.text = "%d FPS" % GameState.fps_limit
			fps_badge.add_theme_color_override("font_color", COL_CYAN)
		else:
			fps_badge.text = "SIN LÍMITE"
			fps_badge.add_theme_color_override("font_color", COL_AMBER)
		for pv in preset_values:
			var pb: Button = preset_btns[pv]
			style_button(pb, "preset_active" if GameState.fps_limit == pv else "subtle", 11)
		state["syncing"] = false

	for qi in range(4):
		var preset_i := qi
		qual_btns[qi].pressed.connect(func() -> void:
			GameState.set_graphics_preset(preset_i)
		)
	msaa_opt.item_selected.connect(func(idx: int) -> void:
		if not state["syncing"]:
			GameState.set_msaa_mode(msaa_opt.get_item_id(idx))
	)
	scale_opt.item_selected.connect(func(idx: int) -> void:
		if not state["syncing"] and idx >= 0 and idx < scale_vals.size():
			GameState.set_render_scale(scale_vals[idx])
	)
	shd_chk.toggled.connect(func(on: bool) -> void:
		if not state["syncing"]:
			GameState.set_shadows_enabled(on)
	)
	glow_chk.toggled.connect(func(on: bool) -> void:
		if not state["syncing"]:
			GameState.set_glow_enabled(on)
	)
	dyn_chk.toggled.connect(func(on: bool) -> void:
		if not state["syncing"]:
			GameState.set_dynamic_lights_enabled(on)
	)
	potato_chk.toggled.connect(func(on: bool) -> void:
		if not state["syncing"]:
			GameState.set_potato_shading(on)
	)
	lobby3d_chk.toggled.connect(func(on: bool) -> void:
		if not state["syncing"]:
			GameState.set_lobby_3d_enabled(on)
	)
	vsync_chk.toggled.connect(func(on: bool) -> void:
		if not state["syncing"]:
			GameState.set_vsync_enabled(on)
	)
	uncap_chk.toggled.connect(func(on: bool) -> void:
		if not state["syncing"]:
			GameState.set_fps_limit(0 if on else int(fps_slider.value))
	)
	fps_slider.value_changed.connect(func(v: float) -> void:
		if not state["syncing"] and not uncap_chk.button_pressed:
			GameState.set_fps_limit(int(v))
	)
	for pv in preset_values:
		var target_fps: int = pv
		(preset_btns[pv] as Button).pressed.connect(func() -> void:
			GameState.set_fps_limit(target_fps)
		)
	show_fps_chk.toggled.connect(func(on: bool) -> void:
		if not state["syncing"]:
			GameState.set_show_fps_counter(on)
	)
	fs_chk.toggled.connect(func(on: bool) -> void:
		if not state["syncing"]:
			GameState.set_fullscreen_enabled(on)
	)

	sync_ui.call()
	return {"sync": sync_ui}


class KeybindCatcher extends Control:
	var listening_action: StringName = &""
	var on_finished: Callable

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED and listening_action != &"":
			var par := get_parent() as CanvasItem
			if par == null or not par.is_visible_in_tree():
				listening_action = &""
				if on_finished.is_valid():
					on_finished.call()

	func _input(event: InputEvent) -> void:
		if listening_action == &"":
			return
		var par := get_parent() as CanvasItem
		if par == null or not par.is_visible_in_tree():
			listening_action = &""
			if on_finished.is_valid():
				on_finished.call()
			return
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kev := event as InputEventKey
			var kc := kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
			if kc == KEY_ESCAPE:
				listening_action = &""
				get_viewport().set_input_as_handled()
				if on_finished.is_valid():
					on_finished.call()
				return
			GameState.rebind_action_event(listening_action, kev)
			listening_action = &""
			get_viewport().set_input_as_handled()
			if on_finished.is_valid():
				on_finished.call()
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			var mb := event as InputEventMouseButton
			# Ignore scroll wheel & allow clicking other UI buttons (close/tabs/reset) cleanly if outside keybind button!
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_LEFT or mb.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
				return
			GameState.rebind_action_event(listening_action, event)
			listening_action = &""
			get_viewport().set_input_as_handled()
			if on_finished.is_valid():
				on_finished.call()
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
			if (event as InputEventJoypadButton).button_index == JOY_BUTTON_START:
				listening_action = &""
				if on_finished.is_valid():
					on_finished.call()


## Builds a reusable interactive Controls & Keybind Remapper section.
static func build_controls_remapper_section(parent: VBoxContainer) -> Dictionary:
	parent.add_child(make_section_header("TECLAS Y CONTROLES", COL_AMBER))

	var hint := Label.new()
	hint.text = "Haz click en cualquier botón y pulsa la tecla o botón de ratón que prefieras (Esc cancela)."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", COL_TEXT_SUB)
	parent.add_child(hint)

	var catcher := KeybindCatcher.new()
	catcher.visible = false
	parent.add_child(catcher)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)

	var bind_btns: Dictionary = {}
	for spec in GameState.REBINDABLE_ACTIONS:
		var act: StringName = spec["action"]
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 8)
		grid.add_child(row)

		var lbl := Label.new()
		lbl.text = str(spec["label"])
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(106, 28)
		style_button(btn, "subtle", 11)
		row.add_child(btn)
		bind_btns[act] = btn

	var reset_btn := Button.new()
	reset_btn.text = "Restaurar controles por defecto"
	reset_btn.custom_minimum_size = Vector2(0, 32)
	style_button(reset_btn, "danger", 12)
	parent.add_child(reset_btn)

	var sync_binds := func() -> void:
		for act in bind_btns.keys():
			var b: Button = bind_btns[act]
			if catcher.listening_action == act:
				b.text = "Pulsa tecla..."
				style_button(b, "primary", 11)
			else:
				b.text = GameState.get_action_key_label(act)
				style_button(b, "subtle", 11)

	catcher.on_finished = sync_binds

	for act in bind_btns.keys():
		var target_act: StringName = act
		(bind_btns[act] as Button).pressed.connect(func() -> void:
			catcher.listening_action = target_act
			sync_binds.call()
		)

	reset_btn.pressed.connect(func() -> void:
		catcher.listening_action = &""
		GameState.reset_default_keybinds()
		sync_binds.call()
	)

	sync_binds.call()
	return {"sync": sync_binds, "catcher": catcher}


## Builds a reusable compact Audio Settings section (SFX Volume + Lobby Music Volume).
static func build_audio_settings_section(parent: VBoxContainer) -> Dictionary:
	parent.add_child(make_section_header("SONIDO Y MÚSICA", COL_CYAN))

	# SFX Volume slider
	var sfx_row := HBoxContainer.new()
	parent.add_child(sfx_row)
	var sfx_lbl := Label.new()
	sfx_lbl.text = "Volumen SFX:"
	sfx_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_lbl.add_theme_font_size_override("font_size", 12)
	sfx_row.add_child(sfx_lbl)
	var sfx_val := Label.new()
	sfx_val.add_theme_font_size_override("font_size", 12)
	sfx_val.add_theme_color_override("font_color", COL_CYAN)
	sfx_row.add_child(sfx_val)

	var sfx_slider := HSlider.new()
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 1.0
	sfx_slider.step = 0.01
	parent.add_child(sfx_slider)

	# Lobby Music Volume slider
	var mus_row := HBoxContainer.new()
	parent.add_child(mus_row)
	var mus_lbl := Label.new()
	mus_lbl.text = "Música de Lobby:"
	mus_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mus_lbl.add_theme_font_size_override("font_size", 12)
	mus_row.add_child(mus_lbl)
	var mus_val := Label.new()
	mus_val.add_theme_font_size_override("font_size", 12)
	mus_val.add_theme_color_override("font_color", COL_AMBER)
	mus_row.add_child(mus_val)

	var mus_slider := HSlider.new()
	mus_slider.min_value = 0.0
	mus_slider.max_value = 1.0
	mus_slider.step = 0.01
	parent.add_child(mus_slider)

	var state := {"syncing": false}
	var sync_audio := func() -> void:
		state["syncing"] = true
		sfx_slider.value = GameState.sfx_volume
		var sp := int(round(GameState.sfx_volume * 100.0))
		sfx_val.text = "SILENCIADO" if sp <= 0 else "%d%%" % sp
		sfx_val.add_theme_color_override("font_color", COL_CRIMSON.lightened(0.2) if sp <= 0 else COL_CYAN)

		mus_slider.value = GameState.music_volume
		var mp := int(round(GameState.music_volume * 100.0))
		mus_val.text = "SILENCIADO" if mp <= 0 else "%d%%" % mp
		mus_val.add_theme_color_override("font_color", COL_CRIMSON.lightened(0.2) if mp <= 0 else COL_AMBER)
		state["syncing"] = false

	sfx_slider.value_changed.connect(func(v: float) -> void:
		if not state["syncing"]:
			GameState.set_sfx_volume(v)
	)
	mus_slider.value_changed.connect(func(v: float) -> void:
		if not state["syncing"]:
			GameState.set_music_volume(v)
	)

	sync_audio.call()
	return {"sync": sync_audio}
