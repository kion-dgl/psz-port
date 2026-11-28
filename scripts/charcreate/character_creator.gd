extends Control
## Authentic Phantasy Star Zero 14-Class Character Creator (ov018).
## Unobstructed left 3D showcase with real NSBCA character-create poses, paired with a
## clean 2-step right customization panel (Step 1: Race/Class, Step 2: Appearance & Name).

const CHARA_BG_TEX := "res://assets/textures/ui/psz_menu_backdrop.png"
const RACE_ORDER: Array[String] = ["Human", "CAST", "Newman"]

const CAM_FULL_POS := Vector3(0.0, 1.14, 4.15)
const CAM_FULL_PITCH := -3.0
const CAM_FULL_FOV := 36.0
const CAM_ZOOM_POS := Vector3(-0.69, 1.66, 1.86)
const CAM_ZOOM_PITCH := -2.0
const CAM_ZOOM_FOV := 30.0

var shell: PSZDualScreen
var preview_pivot: Node3D
var stats_label: RichTextLabel
var stat_bars: Dictionary = {}
var name_input: LineEdit
var variant_label: Label
var color_label: Label
var sub_color_a_label: Label
var sub_color_b_label: Label
var voice_label: Label
var last_voice_sfx_path: String = ""

var _preview_cam: Camera3D
var _preview_avatar: PSZCharacterAvatar
var _rpanel: PanelContainer
var _step_tabs: Array[Button] = []
var _race_btns: Dictionary = {}
var _class_grid: GridContainer
var _class_btns: Dictionary = {}
var _step_class_box: VBoxContainer
var _step_custom_box: VBoxContainer
var _custom_class_label: Label
var _zoom_btn: Button
var _preview_controls_panel: PanelContainer
var _mat_cap_bar: ProgressBar
var _mat_cap_val: Label

var _class_id: int = 0
var _active_race: String = "Human"
var _step_index: int = 0
var _variant_idx: int = 0
var _tex_idx: int = 0
var _color_a: int = 0
var _color_b: int = 0
var _color_c: int = 0
var _voice_idx: int = 0
var _voice_sample_alt: int = 0
var _rot_dir: float = 0.0
var _manual_rot_idle: float = 0.0
var _idle_phase: float = 0.0
var _is_zoomed: bool = false
var _dragging_preview: bool = false


func _ready() -> void:
	PSZTheme.apply(self)
	GameState.db.ensure_loaded()
	shell = PSZDualScreen.new()
	add_child(shell)
	shell.build(true)

	# Authentic bright PSZ studio sky backdrop across the full viewport
	var sky_tex := PSZAssetLoader.load_texture(CHARA_BG_TEX)
	if sky_tex != null:
		var sky := TextureRect.new()
		sky.set_anchors_preset(Control.PRESET_FULL_RECT)
		sky.texture = sky_tex
		sky.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		sky.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		shell.top_root.add_child(sky)
		shell.top_root.move_child(sky, 0)

	shell.top_viewport.transparent_bg = true
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.96, 0.98, 1.0)
	env.ambient_light_energy = 0.88
	we.environment = env
	shell.top_viewport.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30.0, 24.0, 0.0)
	sun.light_energy = 0.95
	shell.top_viewport.add_child(sun)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15.0, -145.0, 0.0)
	rim.light_energy = 0.25
	shell.top_viewport.add_child(rim)

	_preview_cam = Camera3D.new()
	_preview_cam.position = CAM_FULL_POS
	_preview_cam.rotation_degrees = Vector3(CAM_FULL_PITCH, 0.0, 0.0)
	_preview_cam.fov = CAM_FULL_FOV
	shell.top_viewport.add_child(_preview_cam)
	_preview_cam.current = true

	preview_pivot = Node3D.new()
	preview_pivot.position = Vector3(-1.10, 0.0, 0.0)
	shell.top_viewport.add_child(preview_pivot)

	_build_preview_controls()
	_build_right_panel()

	select_class(0)
	set_step(0)
	PSZAudioFX.create_bgm_player(self, PSZAudioFX.BGM_CHARA, GameState.bgm_volume)


func _build_preview_controls() -> void:
	_preview_controls_panel = PanelContainer.new()
	_preview_controls_panel.position = Vector2(166, 646)
	_preview_controls_panel.size = Vector2(360, 38)
	_preview_controls_panel.add_theme_stylebox_override("panel", PSZTheme.make_window_style(0.88))
	shell.bottom_root.add_child(_preview_controls_panel)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	_preview_controls_panel.add_child(hb)

	var rot_l := Button.new()
	rot_l.text = "<"
	rot_l.custom_minimum_size = Vector2(44, 0)
	rot_l.tooltip_text = "Rotate Left (Q)"
	rot_l.button_down.connect(func(): _rot_dir = -1.0; _manual_rot_idle = 3.0)
	rot_l.button_up.connect(func(): _rot_dir = 0.0)
	rot_l.pressed.connect(func(): _nudge_rotation(-0.35))
	hb.add_child(rot_l)

	_zoom_btn = Button.new()
	_zoom_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_zoom_btn.text = "Close-Up"
	_zoom_btn.add_theme_font_size_override("font_size", 13)
	_zoom_btn.pressed.connect(_toggle_zoom)
	hb.add_child(_zoom_btn)

	var rot_r := Button.new()
	rot_r.text = ">"
	rot_r.custom_minimum_size = Vector2(44, 0)
	rot_r.tooltip_text = "Rotate Right (E)"
	rot_r.button_down.connect(func(): _rot_dir = 1.0; _manual_rot_idle = 3.0)
	rot_r.button_up.connect(func(): _rot_dir = 0.0)
	rot_r.pressed.connect(func(): _nudge_rotation(0.35))
	hb.add_child(rot_r)


func _build_right_panel() -> void:
	_rpanel = PanelContainer.new()
	_rpanel.anchor_left = 1.0
	_rpanel.anchor_right = 1.0
	_rpanel.anchor_top = 0.0
	_rpanel.anchor_bottom = 1.0
	_rpanel.offset_left = -588
	_rpanel.offset_right = -32
	_rpanel.offset_top = 42
	_rpanel.offset_bottom = -42
	_rpanel.add_theme_stylebox_override("panel", PSZTheme.make_window_style(0.94))
	shell.bottom_root.add_child(_rpanel)

	var bm := MarginContainer.new()
	bm.set_anchors_preset(Control.PRESET_FULL_RECT)
	bm.add_theme_constant_override("margin_left", 18)
	bm.add_theme_constant_override("margin_right", 18)
	bm.add_theme_constant_override("margin_top", 12)
	bm.add_theme_constant_override("margin_bottom", 14)
	_rpanel.add_child(bm)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	bm.add_child(vb)

	var rhdr_p := PanelContainer.new()
	rhdr_p.add_theme_stylebox_override("panel", PSZTheme.make_chamfer_ribbon())
	vb.add_child(rhdr_p)
	var rhdr := Label.new()
	rhdr.text = "Create Character"
	rhdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PSZTheme.style_outlined_title(rhdr, 20)
	rhdr_p.add_child(rhdr)

	# 2-Step Navigation Tabs
	var step_row := HBoxContainer.new()
	step_row.add_theme_constant_override("separation", 8)
	vb.add_child(step_row)
	for s_idx in range(2):
		var sbtn := Button.new()
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.custom_minimum_size = Vector2(0, 32)
		sbtn.text = "1. Class" if s_idx == 0 else "2. Customize & Name"
		var target_step := s_idx
		sbtn.pressed.connect(func(): set_step(target_step))
		step_row.add_child(sbtn)
		_step_tabs.append(sbtn)

	# ── Step 1: Select Race & Class ──
	_step_class_box = VBoxContainer.new()
	_step_class_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_step_class_box.add_theme_constant_override("separation", 10)
	vb.add_child(_step_class_box)

	var race_row := HBoxContainer.new()
	race_row.add_theme_constant_override("separation", 8)
	_step_class_box.add_child(race_row)
	for rlabel in RACE_ORDER:
		var rb := Button.new()
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.custom_minimum_size = Vector2(0, 34)
		rb.text = rlabel
		rb.pressed.connect(func(): select_race(rlabel))
		race_row.add_child(rb)
		_race_btns[rlabel] = rb

	var grid_panel := PanelContainer.new()
	grid_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_panel.add_theme_stylebox_override("panel", PSZTheme.make_inner_style())
	_step_class_box.add_child(grid_panel)

	_class_grid = GridContainer.new()
	_class_grid.columns = 2
	_class_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_class_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_class_grid.add_theme_constant_override("h_separation", 10)
	_class_grid.add_theme_constant_override("v_separation", 8)
	grid_panel.add_child(_class_grid)

	# Compact Class Summary + 2-Column Stat Bars
	var summary_panel := PanelContainer.new()
	summary_panel.add_theme_stylebox_override("panel", PSZTheme.make_inner_style())
	_step_class_box.add_child(summary_panel)

	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 6)
	summary_panel.add_child(svb)

	stats_label = RichTextLabel.new()
	stats_label.bbcode_enabled = true
	stats_label.fit_content = true
	stats_label.scroll_active = false
	stats_label.custom_minimum_size = Vector2(0, 42)
	stats_label.add_theme_color_override("default_color", PSZTheme.COL_TEXT_DARK)
	stats_label.add_theme_font_size_override("normal_font_size", 13)
	svb.add_child(stats_label)

	var sgrid := GridContainer.new()
	sgrid.columns = 2
	sgrid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sgrid.add_theme_constant_override("h_separation", 16)
	sgrid.add_theme_constant_override("v_separation", 5)
	svb.add_child(sgrid)

	for st_def in [
		["hp", "HP", 110, Color(0.20, 0.82, 0.42)],
		["pp", "PP", 110, Color(0.24, 0.68, 0.96)],
		["atp", "ATP", 80, Color(0.96, 0.42, 0.24)],
		["dfp", "DFP", 30, Color(0.35, 0.58, 0.95)],
		["ata", "ATA", 160, Color(0.95, 0.72, 0.18)],
		["evp", "EVP", 30, Color(0.28, 0.85, 0.75)],
		["mst", "MST", 80, Color(0.76, 0.42, 0.96)],
	]:
		var cell := _make_stat_cell(str(st_def[1]), float(st_def[2]), st_def[3] as Color)
		sgrid.add_child(cell["row"])
		stat_bars[str(st_def[0])] = [cell["bar"], cell["val"]]

	var mat_cell := _make_stat_cell("MAT", 100.0, Color(0.94, 0.62, 0.18))
	sgrid.add_child(mat_cell["row"])
	_mat_cap_bar = mat_cell["bar"] as ProgressBar
	_mat_cap_val = mat_cell["val"] as Label

	var f1 := HBoxContainer.new()
	f1.add_theme_constant_override("separation", 10)
	_step_class_box.add_child(f1)

	var back_btn := Button.new()
	back_btn.custom_minimum_size = Vector2(120, 44)
	back_btn.text = "BACK"
	back_btn.pressed.connect(func():
		PSZAudioFX.play_ui_cancel(self)
		get_tree().change_scene_to_file("res://scenes/frontend/offline_hub.tscn")
	)
	f1.add_child(back_btn)

	var next_btn := Button.new()
	next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_btn.custom_minimum_size = Vector2(0, 44)
	next_btn.add_theme_font_size_override("font_size", 15)
	next_btn.text = "NEXT: CUSTOMIZE  >"
	PSZTheme.style_primary_button(next_btn)
	next_btn.pressed.connect(func():
		PSZAudioFX.play_ui_confirm(self)
		set_step(1)
	)
	f1.add_child(next_btn)

	# ── Step 2: Customize Appearance & Name ──
	_step_custom_box = VBoxContainer.new()
	_step_custom_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_step_custom_box.add_theme_constant_override("separation", 12)
	_step_custom_box.visible = false
	vb.add_child(_step_custom_box)

	var cls_badge := PanelContainer.new()
	cls_badge.add_theme_stylebox_override("panel", PSZTheme.make_inset_style())
	_step_custom_box.add_child(cls_badge)
	_custom_class_label = Label.new()
	_custom_class_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_custom_class_label.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	_custom_class_label.add_theme_font_size_override("font_size", 15)
	cls_badge.add_child(_custom_class_label)

	var name_panel := PanelContainer.new()
	name_panel.add_theme_stylebox_override("panel", PSZTheme.make_inner_style())
	_step_custom_box.add_child(name_panel)
	var nhb := HBoxContainer.new()
	nhb.add_theme_constant_override("separation", 10)
	name_panel.add_child(nhb)

	var nlbl := Label.new()
	nlbl.text = "Name:"
	nlbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	nlbl.add_theme_font_size_override("font_size", 14)
	nhb.add_child(nlbl)

	name_input = LineEdit.new()
	name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_input.custom_minimum_size = Vector2(0, 38)
	name_input.text = ""
	name_input.placeholder_text = "Enter Name (default: HUMAR)"
	name_input.select_all_on_focus = true
	name_input.virtual_keyboard_enabled = true
	name_input.max_length = 12
	name_input.add_theme_font_size_override("font_size", 15)
	name_input.add_theme_color_override("font_placeholder_color", Color(0.36, 0.43, 0.53, 0.92))
	nhb.add_child(name_input)

	var step_panel := PanelContainer.new()
	step_panel.add_theme_stylebox_override("panel", PSZTheme.make_inner_style())
	_step_custom_box.add_child(step_panel)
	var step_vb := VBoxContainer.new()
	step_vb.add_theme_constant_override("separation", 8)
	step_panel.add_child(step_vb)

	var ahdr := Label.new()
	ahdr.text = "Appearance & Voice"
	ahdr.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	ahdr.add_theme_font_size_override("font_size", 14)
	step_vb.add_child(ahdr)

	variant_label = _add_stepper_row(step_vb, "VariantRow", func():
		_variant_idx -= 1
		_color_a = 0
		_color_b = 0
		_color_c = 0
		_tex_idx = 0
		_refresh_preview()
	, func():
		_variant_idx += 1
		_color_a = 0
		_color_b = 0
		_color_c = 0
		_tex_idx = 0
		_refresh_preview()
	)
	color_label = _add_stepper_row(step_vb, "MainColorRow", func():
		_color_b = posmod(_color_b - 1, 5)
		_sync_tex_idx_from_axes()
		_refresh_preview()
	, func():
		_color_b = posmod(_color_b + 1, 5)
		_sync_tex_idx_from_axes()
		_refresh_preview()
	)
	sub_color_a_label = _add_stepper_row(step_vb, "SubColorARow", func():
		_color_a = posmod(_color_a - 1, 3)
		_sync_tex_idx_from_axes()
		_refresh_preview()
	, func():
		_color_a = posmod(_color_a + 1, 3)
		_sync_tex_idx_from_axes()
		_refresh_preview()
	)
	sub_color_b_label = _add_stepper_row(step_vb, "SubColorBRow", func():
		_color_c = posmod(_color_c - 1, 3)
		_sync_tex_idx_from_axes()
		_refresh_preview()
	, func():
		_color_c = posmod(_color_c + 1, 3)
		_sync_tex_idx_from_axes()
		_refresh_preview()
	)
	voice_label = _add_stepper_row(step_vb, "VoiceRow", func():
		_voice_idx = posmod(_voice_idx - 1, 9)
		_voice_sample_alt = 0
		_preview_voice()
	, func():
		_voice_idx = posmod(_voice_idx + 1, 9)
		_voice_sample_alt = 0
		_preview_voice()
	)
	voice_label.text = "Voice Type:  1 / 8"

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_step_custom_box.add_child(spacer)

	var f2 := HBoxContainer.new()
	f2.add_theme_constant_override("separation", 10)
	_step_custom_box.add_child(f2)

	var prev_step_btn := Button.new()
	prev_step_btn.custom_minimum_size = Vector2(130, 46)
	prev_step_btn.text = "<  CLASS"
	prev_step_btn.pressed.connect(func():
		PSZAudioFX.play_ui_cancel(self)
		set_step(0)
	)
	f2.add_child(prev_step_btn)

	var ok_btn := Button.new()
	ok_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok_btn.custom_minimum_size = Vector2(0, 46)
	ok_btn.add_theme_font_size_override("font_size", 16)
	ok_btn.text = "CREATE CHARACTER"
	PSZTheme.style_primary_button(ok_btn)
	ok_btn.pressed.connect(_on_confirm)
	f2.add_child(ok_btn)


func _make_stat_cell(label_text: String, max_v: float, bar_color: Color) -> Dictionary:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)

	var sl := Label.new()
	sl.text = label_text
	sl.custom_minimum_size = Vector2(32, 0)
	sl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	sl.add_theme_font_size_override("font_size", 12)
	row.add_child(sl)

	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0, 12)
	bar.max_value = max_v
	bar.show_percentage = false
	bar.modulate = bar_color
	row.add_child(bar)

	var vl := Label.new()
	vl.custom_minimum_size = Vector2(32, 0)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	vl.add_theme_font_size_override("font_size", 12)
	row.add_child(vl)

	return {"row": row, "bar": bar, "val": vl}


func _add_stepper_row(parent: VBoxContainer, row_name: String, on_prev: Callable, on_next: Callable) -> Label:
	var row := HBoxContainer.new()
	row.name = row_name
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var pb := Button.new()
	pb.name = "PrevBtn"
	pb.text = "<"
	pb.custom_minimum_size = Vector2(46, 34)
	pb.pressed.connect(on_prev)
	row.add_child(pb)
	var lbl := Label.new()
	lbl.name = "ValueLabel"
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	lbl.add_theme_font_size_override("font_size", 14)
	row.add_child(lbl)
	var nb := Button.new()
	nb.name = "NextBtn"
	nb.text = ">"
	nb.custom_minimum_size = Vector2(46, 34)
	nb.pressed.connect(on_next)
	row.add_child(nb)
	return lbl


func set_step(step_idx: int) -> void:
	_step_index = clampi(step_idx, 0, 1)
	if _step_class_box != null:
		_step_class_box.visible = (_step_index == 0)
	if _step_custom_box != null:
		_step_custom_box.visible = (_step_index == 1)
	for i in range(_step_tabs.size()):
		PSZTheme.style_tab_button(_step_tabs[i], i == _step_index)
	if _step_index == 0 and name_input != null and name_input.has_focus():
		name_input.release_focus()


func select_race(race_name: String) -> void:
	var target_race := race_name if race_name in RACE_ORDER else "Human"
	_active_race = target_race
	_rebuild_class_grid()
	# Pick first class in this race unless current class already belongs to it
	var cur_cls := GameState.db.get_class_info(_class_id)
	if str(cur_cls.get("race", "")) != _active_race:
		for idx in range(GameState.db.classes.size()):
			var cls: Dictionary = GameState.db.classes[idx]
			if str(cls.get("race", "")) == _active_race:
				select_class(idx)
				return
	_update_class_highlights()


func select_class(cid: int) -> void:
	var safe_id := clampi(cid, 0, maxi(0, GameState.db.classes.size() - 1))
	_class_id = safe_id
	_variant_idx = 0
	_color_a = 0
	_color_b = 0
	_color_c = 0
	_tex_idx = 0
	_voice_idx = 0
	_voice_sample_alt = 0
	last_voice_sfx_path = ""
	if voice_label != null:
		voice_label.text = "Voice Type:  1 / 8"
	var cls := GameState.db.get_class_info(_class_id)
	var cls_race := str(cls.get("race", "Human"))
	if cls_race != _active_race or _class_grid.get_child_count() == 0:
		_active_race = cls_race if cls_race in RACE_ORDER else "Human"
		_rebuild_class_grid()
	_update_class_highlights()
	_manual_rot_idle = 0.0
	_idle_phase = 0.0
	if preview_pivot != null:
		preview_pivot.rotation.y = 0.0
	_refresh_preview()


func _rebuild_class_grid() -> void:
	if _class_grid == null:
		return
	for c in _class_grid.get_children():
		_class_grid.remove_child(c)
		c.queue_free()
	_class_btns.clear()

	for r in RACE_ORDER:
		var rb: Button = _race_btns.get(r)
		if rb != null:
			PSZTheme.style_tab_button(rb, r == _active_race)

	for idx in range(GameState.db.classes.size()):
		var cls: Dictionary = GameState.db.classes[idx]
		if str(cls.get("race", "")) != _active_race:
			continue
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 50)
		btn.add_theme_font_size_override("font_size", 13)
		btn.text = "%s\n%s · %s" % [
			str(cls.get("name", "")),
			str(cls.get("archetype", "")),
			str(cls.get("gender", "")),
		]
		var target_cid := idx
		btn.pressed.connect(func(): select_class(target_cid))
		_class_grid.add_child(btn)
		_class_btns[idx] = btn

	_update_class_highlights()


func _update_class_highlights() -> void:
	for r in RACE_ORDER:
		var rb: Button = _race_btns.get(r)
		if rb != null:
			PSZTheme.style_tab_button(rb, r == _active_race)
	for cid_k in _class_btns.keys():
		var btn: Button = _class_btns[cid_k]
		PSZTheme.style_row_button(btn, int(cid_k) == _class_id)


func _toggle_zoom() -> void:
	_is_zoomed = not _is_zoomed
	if _zoom_btn != null:
		_zoom_btn.text = "Full Body" if _is_zoomed else "Close-Up"


func _nudge_rotation(delta_rad: float) -> void:
	if preview_pivot == null:
		return
	_manual_rot_idle = 3.0
	preview_pivot.rotation.y += delta_rad


func _unhandled_input(event: InputEvent) -> void:
	var typing := name_input != null and name_input.has_focus()
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.position.x < 680.0 and mb.position.y < 636.0:
				_dragging_preview = true
				_manual_rot_idle = 3.0
			elif not mb.pressed:
				_dragging_preview = false
	elif event is InputEventMouseMotion and _dragging_preview and preview_pivot != null:
		var mm := event as InputEventMouseMotion
		preview_pivot.rotation.y += mm.relative.x * 0.01
		_manual_rot_idle = 3.0
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		if typing:
			name_input.release_focus()
			get_viewport().set_input_as_handled()
		elif _step_index == 1:
			PSZAudioFX.play_ui_cancel(self)
			set_step(0)
			get_viewport().set_input_as_handled()
		else:
			PSZAudioFX.play_ui_cancel(self)
			get_tree().change_scene_to_file("res://scenes/frontend/offline_hub.tscn")
			get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if _preview_cam != null:
		var target_pos := CAM_ZOOM_POS if _is_zoomed else CAM_FULL_POS
		var target_pitch := CAM_ZOOM_PITCH if _is_zoomed else CAM_FULL_PITCH
		var target_fov := CAM_ZOOM_FOV if _is_zoomed else CAM_FULL_FOV
		var w := minf(1.0, delta * 9.0)
		_preview_cam.position = _preview_cam.position.lerp(target_pos, w)
		_preview_cam.rotation_degrees.x = lerpf(_preview_cam.rotation_degrees.x, target_pitch, w)
		_preview_cam.fov = lerpf(_preview_cam.fov, target_fov, w)

	if preview_pivot == null:
		return

	var manual := _rot_dir
	var typing := name_input != null and name_input.has_focus()
	if not typing:
		if Input.is_key_pressed(KEY_Q):
			manual -= 1.0
		if Input.is_key_pressed(KEY_E):
			manual += 1.0

	if absf(manual) > 0.01:
		preview_pivot.rotation.y += manual * delta * 2.4
		_manual_rot_idle = 3.0
	elif _manual_rot_idle > 0.0:
		_manual_rot_idle = maxf(0.0, _manual_rot_idle - delta)
	elif not _dragging_preview:
		_idle_phase += delta
		preview_pivot.rotation.y = sin(_idle_phase * 0.55) * 0.24


func set_color_axes(a: int, b: int, c: int) -> void:
	_color_a = posmod(a, 3)
	_color_b = posmod(b, 5)
	_color_c = posmod(c, 3)
	_sync_tex_idx_from_axes()
	_refresh_preview()


func _sync_tex_idx_from_axes() -> void:
	_tex_idx = posmod(_color_a, 3) * 15 + posmod(_color_c, 3) * 5 + posmod(_color_b, 5)


func _refresh_preview() -> void:
	var cls := GameState.db.get_class_info(_class_id)
	var variants: Array = cls.get("model_variants", [])
	_variant_idx = posmod(_variant_idx, variants.size()) if not variants.is_empty() else 0
	var mdl_path := str(variants[_variant_idx]) if not variants.is_empty() else str(cls.get("default_model", "res://assets/players/pc_000_000.glb"))
	var parts := mdl_path.get_file().split("_")
	var mcode := parts[1] if parts.size() >= 2 else "000"
	var tlist := GameState.db.get_player_texture_variants(mcode)
	_tex_idx = posmod(_tex_idx, tlist.size()) if not tlist.is_empty() else 0
	_color_a = (_tex_idx / 15) % 3
	_color_c = (_tex_idx / 5) % 3
	_color_b = _tex_idx % 5

	var is_cast := str(cls.get("race", "")) == "CAST"
	var part_noun := "Head Parts" if is_cast else "Head Type"
	var main_noun := "Main Color" if is_cast else "Costume Color"
	var sub_a_noun := "Sub Palette A" if is_cast else "Hair Color"
	var sub_b_noun := "Sub Palette B" if is_cast else "Skin Tone"
	if variant_label != null:
		variant_label.text = "%s:  %d / %d" % [part_noun, _variant_idx + 1, maxi(1, variants.size())]
	if color_label != null:
		color_label.text = "%s:  %d / 5" % [main_noun, _color_b + 1]
	if sub_color_a_label != null:
		sub_color_a_label.text = "%s:  %d / 3" % [sub_a_noun, _color_a + 1]
	if sub_color_b_label != null:
		sub_color_b_label.text = "%s:  %d / 3" % [sub_b_noun, _color_c + 1]

	var cname := str(cls.get("name", "HUmar"))
	var race := str(cls.get("race", "Human"))
	var gender := str(cls.get("gender", "Male"))
	var arch := str(cls.get("archetype", "Hunter"))
	if _custom_class_label != null:
		_custom_class_label.text = "Selected Class:  %s  (%s %s %s)" % [cname, race, gender, arch]
	if name_input != null:
		name_input.placeholder_text = "Enter Name (default: %s)" % cname.to_upper()

	var trait_str := ("Techniques up to Lv.%d" % int(cls.get("max_tech_lv", 10))) if bool(cls.get("can_use_techs", true)) else "Traps & Auto-Heal  •  No Techniques"
	if stats_label != null:
		stats_label.text = "[b]%s[/b]  —  %s %s %s\n[color=#3a4a5a]%s  •  Lv.1 Parameters[/color]" % [
			cname, race, gender, arch, trait_str
		]

	var st := GameState.db.get_class_stats(_class_id, 1)
	for k in stat_bars.keys():
		var val := int(st.get(k, 0))
		var pair: Array = stat_bars[k]
		(pair[0] as ProgressBar).value = float(val)
		(pair[1] as Label).text = str(val)
	if _mat_cap_bar != null and _mat_cap_val != null:
		var mcap := GameState.db.get_material_cap(_class_id)
		_mat_cap_bar.value = float(mcap)
		_mat_cap_val.text = str(mcap)

	if preview_pivot != null:
		for c in preview_pivot.get_children():
			preview_pivot.remove_child(c)
			c.queue_free()
		var temp := PSZCharacterRecord.create_new(0, "PREVIEW", _class_id, _variant_idx, GameState.db)
		temp.texture_index = _tex_idx
		_preview_avatar = PSZCharacterAvatar.new()
		preview_pivot.add_child(_preview_avatar)
		_preview_avatar.build_for_character(temp, GameState.db, true)


func _preview_voice() -> void:
	if voice_label != null:
		voice_label.text = "Voice Type:  None" if _voice_idx >= 8 else ("Voice Type:  %d / 8" % (_voice_idx + 1))
	if _voice_idx >= 8:
		last_voice_sfx_path = ""
		PSZAudioFX.play_ui_cursor(self)
		return
	last_voice_sfx_path = PSZAudioFX.play_player_voice(self, _class_id, _voice_idx, _voice_sample_alt)
	_voice_sample_alt = (_voice_sample_alt + 1) % 2


func _on_confirm() -> void:
	PSZAudioFX.play_ui_confirm(self)
	var nm := name_input.text.strip_edges()
	if nm.is_empty():
		nm = str(GameState.db.get_class_info(_class_id).get("name", "HUNTER")).to_upper()
	var slot := clampi(GameState.creating_slot_index, 0, GameState.MAX_CHARACTER_SLOTS - 1)
	var rec := PSZCharacterRecord.create_new(slot, nm, _class_id, _variant_idx, GameState.db)
	rec.texture_index = _tex_idx
	rec.voice_index = _voice_idx
	GameState.character_slots[slot] = rec
	GameState.active_slot_index = slot
	GameState.save_characters()
	# Proceed to Mode Select (Story / Single Play vs Multi-Play)
	get_tree().change_scene_to_file("res://scenes/frontend/mode_select.tscn")
