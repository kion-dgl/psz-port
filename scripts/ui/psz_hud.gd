class_name PSZHUD
extends Node
## Authentic Nintendo DS Phantasy Star Zero HUD (Top Status + Area Ribbon + Radar + A/B/Y Palette + Charge/Chain/Lock-On).

signal palette_action_pressed(action_id: String)
signal interact_button_pressed()
signal menu_button_pressed()
signal radar_clicked()

const ICON_ATTACK := "res://assets/textures/ui/palette/attack.png"
const ICON_HEAVY := "res://assets/textures/ui/palette/heavy.png"
const ICON_DODGE := "res://assets/textures/ui/palette/dodge.png"
const ICON_INTERACT := "res://assets/textures/ui/palette/interact.png"
const ICON_TECH := "res://assets/textures/ui/palette/tech_foie.png"
const ICON_HEAL := "res://assets/textures/ui/palette/tech_resta.png"
const ICON_ITEM := "res://assets/textures/ui/palette/itm_monomate.png"
const ICON_PB := "res://assets/textures/ui/palette/photon_blast.png"
const TRIAD_BG_FRONT := "res://assets/textures/ui/palette/palette_bg.png"
const TRIAD_BG_BACK := "res://assets/textures/ui/palette/palette_bg_r.png"

var radar: PSZRadar
var bottom_main_panel: Control

var _pb_icon: TextureRect
var _pb_pct_lbl: Label
var _name_lbl: Label
var _hp_bar: ProgressBar
var _pp_bar: ProgressBar
var _hp_val: Label
var _pp_val: Label
var _area_lbl: Label
var _quest_lbl: Label
var _keys_lbl: Label
var _msg_lbl: Label
var _prompt_lbl: Label
var _msg_timer: float = 0.0

# Hold-to-Charge Gauge, Chain Counter, Status Badges & Lock-On Target HUD
var _charge_panel: PanelContainer
var _charge_bar: ProgressBar
var _charge_lbl: Label
var _chain_lbl: Label
var _status_badge_row: HBoxContainer
var _ailment_pill: Label
var _shifta_pill: Label
var _deband_pill: Label
var _target_panel: PanelContainer
var _target_lbl: Label
var _target_hp_bar: ProgressBar

# Optional [TAB]-toggleable Progress Card
var progress_expanded: bool = false
var _prog_panel: PanelContainer
var _prog_pct_lbl: Label
var _prog_bar: ProgressBar
var _prog_next_lbl: Label
var _prog_det_lbl: Label
var _prog_collapsed_panel: PanelContainer
var _prog_collapsed_lbl: Label

# Bottom-Right Iconic DS Staggered 3-Hexagon Action Palette ([A], [B], [Y] + [R] Flip)
var palette_panel: PanelContainer
var _triad_bg_rect: TextureRect
var _r_badge_lbl: Label
var _slot_btns: Array[TextureButton] = []
var _slot_backdrops: Array[TextureRect] = []
var _slot_key_lbls: Array[Label] = []
var _slot_name_lbls: Array[Label] = []
var _slot_actions: Array[String] = ["attack", "dodge", "heavy"]
var _slot_enabled: Array[bool] = [true, true, true]
var _r_held: bool = false
var _interact_active: bool = false
var _last_player: PSZPlayer = null
var _icon_cache: Dictionary = {}


func _get_icon(path: String) -> Texture2D:
	if _icon_cache.has(path):
		return _icon_cache[path] as Texture2D
	var t: Texture2D = PSZAssetLoader.load_texture(path)
	_icon_cache[path] = t
	return t


func _make_status_pill(tint: Color) -> Label:
	var lbl := Label.new()
	lbl.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(tint.r * 0.28, tint.g * 0.28, tint.b * 0.28, 0.90)
	sb.border_color = tint
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	lbl.add_theme_stylebox_override("normal", sb)
	PSZTheme.style_outlined_title(lbl, 11)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.98, 1.0))
	return lbl


func mount(shell: PSZDualScreen) -> void:
	PSZTheme.apply(shell)

	# --- TOP-LEFT: Authentic Silver-Ice Chamfered Status Plate ---
	var tl := PanelContainer.new()
	tl.position = Vector2(14, 12)
	tl.custom_minimum_size = Vector2(338, 76)
	tl.add_theme_stylebox_override("panel", PSZTheme.make_hud_style())
	shell.top_overlay.add_child(tl)

	var tl_hb := HBoxContainer.new()
	tl_hb.add_theme_constant_override("separation", 10)
	tl.add_child(tl_hb)

	var pb_col := VBoxContainer.new()
	pb_col.alignment = BoxContainer.ALIGNMENT_CENTER
	pb_col.add_theme_constant_override("separation", 0)
	tl_hb.add_child(pb_col)

	_pb_icon = TextureRect.new()
	_pb_icon.custom_minimum_size = Vector2(46, 46)
	_pb_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pb_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pb_icon.texture = _get_icon(ICON_PB)
	_pb_icon.modulate = Color(0.55, 0.62, 0.72, 0.85)
	pb_col.add_child(_pb_icon)

	_pb_pct_lbl = Label.new()
	_pb_pct_lbl.text = "PB 0%"
	_pb_pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pb_pct_lbl.add_theme_color_override("font_color", Color(0.14, 0.24, 0.40))
	_pb_pct_lbl.add_theme_font_size_override("font_size", 10)
	pb_col.add_child(_pb_pct_lbl)

	var tl_vb := VBoxContainer.new()
	tl_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	tl_vb.add_theme_constant_override("separation", 3)
	tl_hb.add_child(tl_vb)

	_name_lbl = Label.new()
	PSZTheme.style_outlined_title(_name_lbl, 13)
	tl_vb.add_child(_name_lbl)

	var hp_r := HBoxContainer.new()
	hp_r.add_theme_constant_override("separation", 6)
	tl_vb.add_child(hp_r)
	var hl := Label.new()
	hl.text = "HP"
	hl.custom_minimum_size = Vector2(22, 0)
	hl.add_theme_color_override("font_color", Color(0.10, 0.52, 0.18))
	hl.add_theme_font_size_override("font_size", 12)
	hp_r.add_child(hl)
	_hp_bar = ProgressBar.new()
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.custom_minimum_size = Vector2(0, 13)
	_hp_bar.show_percentage = false
	_hp_bar.modulate = Color(0.24, 0.92, 0.36)
	hp_r.add_child(_hp_bar)
	_hp_val = Label.new()
	_hp_val.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	_hp_val.add_theme_font_size_override("font_size", 12)
	_hp_val.custom_minimum_size = Vector2(60, 0)
	_hp_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_r.add_child(_hp_val)

	var pp_r := HBoxContainer.new()
	pp_r.add_theme_constant_override("separation", 6)
	tl_vb.add_child(pp_r)
	var pl := Label.new()
	pl.text = "PP"
	pl.custom_minimum_size = Vector2(22, 0)
	pl.add_theme_color_override("font_color", Color(0.10, 0.42, 0.78))
	pl.add_theme_font_size_override("font_size", 12)
	pp_r.add_child(pl)
	_pp_bar = ProgressBar.new()
	_pp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pp_bar.custom_minimum_size = Vector2(0, 13)
	_pp_bar.show_percentage = false
	_pp_bar.modulate = Color(0.22, 0.74, 1.0)
	pp_r.add_child(_pp_bar)
	_pp_val = Label.new()
	_pp_val.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	_pp_val.add_theme_font_size_override("font_size", 12)
	_pp_val.custom_minimum_size = Vector2(60, 0)
	_pp_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pp_r.add_child(_pp_val)

	# --- Lock-On Target HUD Plate (top-center, shown when L-locking or engaged) ---
	_target_panel = PanelContainer.new()
	_target_panel.anchor_left = 0.5
	_target_panel.anchor_right = 0.5
	_target_panel.offset_left = -125
	_target_panel.offset_right = 125
	_target_panel.offset_top = 12
	_target_panel.offset_bottom = 52
	_target_panel.visible = false
	_target_panel.add_theme_stylebox_override("panel", PSZTheme.make_hud_style())
	shell.top_overlay.add_child(_target_panel)
	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 2)
	_target_panel.add_child(tvb)
	_target_lbl = Label.new()
	_target_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PSZTheme.style_outlined_title(_target_lbl, 11)
	tvb.add_child(_target_lbl)
	_target_hp_bar = ProgressBar.new()
	_target_hp_bar.custom_minimum_size = Vector2(0, 8)
	_target_hp_bar.show_percentage = false
	_target_hp_bar.modulate = Color(1.0, 0.34, 0.24)
	tvb.add_child(_target_hp_bar)

	# --- Status Ailment & Buff Pills (below top-left status plate) ---
	_status_badge_row = HBoxContainer.new()
	_status_badge_row.position = Vector2(14, 92)
	_status_badge_row.add_theme_constant_override("separation", 6)
	shell.top_overlay.add_child(_status_badge_row)
	_ailment_pill = _make_status_pill(Color(0.95, 0.42, 0.55))
	_shifta_pill = _make_status_pill(Color(1.0, 0.55, 0.25))
	_deband_pill = _make_status_pill(Color(0.35, 0.78, 1.0))
	_status_badge_row.add_child(_ailment_pill)
	_status_badge_row.add_child(_shifta_pill)
	_status_badge_row.add_child(_deband_pill)

	# --- Chain Counter (below status badges when chain >= 2) ---
	_chain_lbl = Label.new()
	_chain_lbl.position = Vector2(16, 120)
	_chain_lbl.visible = false
	PSZTheme.style_outlined_title(_chain_lbl, 16)
	_chain_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.25))
	shell.top_overlay.add_child(_chain_lbl)

	# --- Hold-to-Charge Gauge (center-bottom above prompt) ---
	_charge_panel = PanelContainer.new()
	_charge_panel.anchor_left = 0.5
	_charge_panel.anchor_right = 0.5
	_charge_panel.anchor_top = 1.0
	_charge_panel.anchor_bottom = 1.0
	_charge_panel.offset_left = -110
	_charge_panel.offset_right = 110
	_charge_panel.offset_top = -108
	_charge_panel.offset_bottom = -82
	_charge_panel.visible = false
	_charge_panel.add_theme_stylebox_override("panel", PSZTheme.make_hud_style())
	shell.top_overlay.add_child(_charge_panel)
	var ch_hb := HBoxContainer.new()
	ch_hb.add_theme_constant_override("separation", 6)
	_charge_panel.add_child(ch_hb)
	_charge_lbl = Label.new()
	_charge_lbl.text = "CHARGE"
	PSZTheme.style_outlined_title(_charge_lbl, 10)
	ch_hb.add_child(_charge_lbl)
	_charge_bar = ProgressBar.new()
	_charge_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_charge_bar.custom_minimum_size = Vector2(0, 10)
	_charge_bar.max_value = 100.0
	_charge_bar.show_percentage = false
	_charge_bar.modulate = Color(0.25, 0.86, 1.0)
	ch_hb.add_child(_charge_bar)

	# --- OPTIONAL [TAB] PROGRESSION OVERLAY ---
	_prog_panel = PanelContainer.new()
	_prog_panel.position = Vector2(14, 144)
	_prog_panel.custom_minimum_size = Vector2(368, 0)
	_prog_panel.visible = false
	_prog_panel.add_theme_stylebox_override("panel", PSZTheme.make_window_style(0.92))
	shell.top_overlay.add_child(_prog_panel)

	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 3)
	_prog_panel.add_child(pvb)
	_prog_pct_lbl = Label.new()
	_prog_pct_lbl.add_theme_color_override("font_color", PSZTheme.COL_COBALT)
	_prog_pct_lbl.add_theme_font_size_override("font_size", 11)
	pvb.add_child(_prog_pct_lbl)
	_prog_bar = ProgressBar.new()
	_prog_bar.custom_minimum_size = Vector2(0, 8)
	_prog_bar.min_value = 0.0
	_prog_bar.max_value = 100.0
	_prog_bar.show_percentage = false
	_prog_bar.modulate = Color(0.28, 0.85, 1.0)
	pvb.add_child(_prog_bar)
	_prog_next_lbl = Label.new()
	_prog_next_lbl.add_theme_color_override("font_color", Color(0.68, 0.34, 0.02))
	_prog_next_lbl.add_theme_font_size_override("font_size", 12)
	_prog_next_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pvb.add_child(_prog_next_lbl)
	_prog_det_lbl = Label.new()
	_prog_det_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	_prog_det_lbl.add_theme_font_size_override("font_size", 10)
	_prog_det_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pvb.add_child(_prog_det_lbl)

	_prog_collapsed_panel = PanelContainer.new()
	_prog_collapsed_panel.visible = false
	shell.top_overlay.add_child(_prog_collapsed_panel)
	_prog_collapsed_lbl = Label.new()
	_prog_collapsed_panel.add_child(_prog_collapsed_lbl)

	# --- TOP-RIGHT: Authentic Cobalt-Blue Chamfered Area Ribbon ---
	var area_box := PanelContainer.new()
	area_box.anchor_left = 1.0
	area_box.anchor_right = 1.0
	area_box.offset_left = -506
	area_box.offset_right = -208
	area_box.offset_top = 12
	area_box.offset_bottom = 64
	area_box.clip_contents = true
	area_box.add_theme_stylebox_override("panel", PSZTheme.make_chamfer_ribbon())
	shell.top_overlay.add_child(area_box)

	var tr_vb := VBoxContainer.new()
	tr_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	tr_vb.add_theme_constant_override("separation", 1)
	area_box.add_child(tr_vb)

	_area_lbl = Label.new()
	PSZTheme.style_outlined_title(_area_lbl, 14)
	_area_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_area_lbl.clip_text = true
	_area_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tr_vb.add_child(_area_lbl)

	_quest_lbl = Label.new()
	_quest_lbl.add_theme_color_override("font_color", Color(0.86, 0.96, 1.0))
	_quest_lbl.add_theme_font_size_override("font_size", 11)
	_quest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_quest_lbl.clip_text = true
	_quest_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tr_vb.add_child(_quest_lbl)

	# --- INTERACTIVE OVERLAY LAYER (Top-Right Radar + Bottom-Right A/B/Y Palette Triad) ---
	bottom_main_panel = Control.new()
	bottom_main_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	bottom_main_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.bottom_root.add_child(bottom_main_panel)

	var radar_col := VBoxContainer.new()
	radar_col.anchor_left = 1.0
	radar_col.anchor_right = 1.0
	radar_col.offset_left = -196
	radar_col.offset_right = -12
	radar_col.offset_top = 12
	radar_col.offset_bottom = 248
	radar_col.add_theme_constant_override("separation", 5)
	bottom_main_panel.add_child(radar_col)

	var radar_frame := PanelContainer.new()
	radar_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	radar_frame.add_theme_stylebox_override("panel", PSZTheme.make_hud_style())
	radar_col.add_child(radar_frame)

	radar = PSZRadar.new()
	radar.custom_minimum_size = Vector2(164, 164)
	radar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	radar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	radar.mouse_filter = Control.MOUSE_FILTER_STOP
	radar.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	radar.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			radar_clicked.emit()
	)
	radar_frame.add_child(radar)

	var key_bar := HBoxContainer.new()
	key_bar.add_theme_constant_override("separation", 6)
	radar_col.add_child(key_bar)

	_keys_lbl = Label.new()
	_keys_lbl.text = "KEY x0"
	_keys_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.36))
	_keys_lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.14, 0.96))
	_keys_lbl.add_theme_constant_override("outline_size", 4)
	_keys_lbl.add_theme_font_size_override("font_size", 12)
	key_bar.add_child(_keys_lbl)

	var menu_btn := Button.new()
	menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_btn.custom_minimum_size = Vector2(0, 28)
	menu_btn.add_theme_font_size_override("font_size", 11)
	menu_btn.text = "START Menu"
	menu_btn.pressed.connect(func(): menu_button_pressed.emit())
	key_bar.add_child(menu_btn)

	# Floating Status Toast & Context Prompt
	_msg_lbl = Label.new()
	_msg_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_msg_lbl.offset_top = -78
	_msg_lbl.offset_bottom = -50
	_msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg_lbl.add_theme_color_override("font_color", Color(0.45, 0.98, 0.84))
	_msg_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.07, 0.13, 0.96))
	_msg_lbl.add_theme_constant_override("outline_size", 4)
	_msg_lbl.add_theme_font_size_override("font_size", 16)
	shell.top_overlay.add_child(_msg_lbl)

	_prompt_lbl = Label.new()
	_prompt_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt_lbl.offset_top = -46
	_prompt_lbl.offset_bottom = -18
	_prompt_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.07, 0.13, 0.96))
	_prompt_lbl.add_theme_constant_override("outline_size", 4)
	_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.45))
	_prompt_lbl.add_theme_font_size_override("font_size", 15)
	shell.top_overlay.add_child(_prompt_lbl)

	# --- BOTTOM-RIGHT: Authentic DS Staggered 3-Hexagon Action Palette Triad ([A], [B], [Y] + [R] Flip) ---
	palette_panel = PanelContainer.new()
	palette_panel.anchor_left = 1.0
	palette_panel.anchor_right = 1.0
	palette_panel.anchor_top = 1.0
	palette_panel.anchor_bottom = 1.0
	palette_panel.offset_left = -270
	palette_panel.offset_right = -10
	palette_panel.offset_top = -148
	palette_panel.offset_bottom = -8
	palette_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	bottom_main_panel.add_child(palette_panel)

	var pal_root := Control.new()
	pal_root.custom_minimum_size = Vector2(256, 134)
	palette_panel.add_child(pal_root)

	_triad_bg_rect = TextureRect.new()
	_triad_bg_rect.position = Vector2.ZERO
	_triad_bg_rect.size = Vector2(256, 134)
	_triad_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_triad_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_triad_bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_triad_bg_rect.texture = _get_icon(TRIAD_BG_FRONT)
	_triad_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pal_root.add_child(_triad_bg_rect)

	# Centered on the 3 octagon wells in palette_bg (53, 55), (117, 83), (181, 55)
	var hex_positions := [Vector2(29, 31), Vector2(93, 59), Vector2(157, 31)]
	var key_tags := ["A", "B", "Y"]
	_slot_btns.clear()
	_slot_backdrops.clear()
	_slot_key_lbls.clear()
	_slot_name_lbls.clear()
	var empty_tex := _get_icon(PSZPaletteRules.get_slot_frame_path(false, false))
	for i in range(3):
		var slot_box := Control.new()
		slot_box.position = hex_positions[i]
		slot_box.size = Vector2(48, 56)
		pal_root.add_child(slot_box)

		var bd := TextureRect.new()
		bd.position = Vector2(0, 0)
		bd.size = Vector2(48, 48)
		bd.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bd.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		bd.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		bd.texture = empty_tex
		bd.visible = (_triad_bg_rect.texture == null)
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_box.add_child(bd)
		_slot_backdrops.append(bd)

		var tb := TextureButton.new()
		tb.position = Vector2(4, 4)
		tb.size = Vector2(40, 40)
		tb.ignore_texture_size = true
		tb.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		tb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var idx := i
		tb.pressed.connect(func(): _on_palette_slot_clicked(idx))
		slot_box.add_child(tb)
		_slot_btns.append(tb)

		var kl := Label.new()
		kl.text = key_tags[i]
		kl.position = Vector2(-4, -4)
		PSZTheme.style_outlined_title(kl, 11)
		slot_box.add_child(kl)
		_slot_key_lbls.append(kl)

		var nl := Label.new()
		nl.position = Vector2(-12, 43)
		nl.size = Vector2(72, 16)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		PSZTheme.style_outlined_title(nl, 10)
		slot_box.add_child(nl)
		_slot_name_lbls.append(nl)

	_r_badge_lbl = Label.new()
	_r_badge_lbl.text = "R"
	_r_badge_lbl.visible = (_triad_bg_rect.texture == null)
	pal_root.add_child(_r_badge_lbl)

	_refresh_palette_slots()
	refresh_progress()


func _on_palette_slot_clicked(idx: int) -> void:
	if idx == 0 and not _r_held and _interact_active:
		interact_button_pressed.emit()
		return
	if idx >= 0 and idx < _slot_actions.size():
		palette_action_pressed.emit(_slot_actions[idx])


func _physics_process(delta: float) -> void:
	if _msg_timer > 0.0:
		_msg_timer = maxf(0.0, _msg_timer - delta)
		if _msg_timer <= 0.0 and _msg_lbl != null:
			_msg_lbl.text = ""
	var r_now := Input.is_action_pressed("ds_r")
	if r_now != _r_held:
		_r_held = r_now
		_refresh_palette_slots()
	if _last_player != null and is_instance_valid(_last_player):
		_sync_live_combat_indicators(_last_player)


func _sync_live_combat_indicators(player: PSZPlayer) -> void:
	if _charge_panel != null:
		var cp := player.get_charge_progress() if player.has_method("get_charge_progress") else 0.0
		if cp > 0.05:
			_charge_panel.visible = true
			_charge_bar.value = cp * 100.0
			var ready := cp >= 1.0
			_charge_lbl.text = "READY!" if ready else "CHARGE"
			_charge_bar.modulate = Color(1.0, 0.85, 0.22) if ready else Color(0.25, 0.86, 1.0)
		else:
			_charge_panel.visible = false
	if _chain_lbl != null:
		var ch_cnt := int(player.chain_count) if player.get("chain_count") != null else 0
		_chain_lbl.visible = ch_cnt >= 2
		if _chain_lbl.visible:
			_chain_lbl.text = "CHAIN  x%d" % ch_cnt
	if _ailment_pill != null:
		var se_name := str(player.status_effect) if player.get("status_effect") != null else ""
		if not se_name.is_empty():
			var rem_t := float(player.get_status_time_remaining()) if player.has_method("get_status_time_remaining") else 0.0
			var short_code: String = se_name.substr(0, 3).to_upper()
			var pill_col := Color(0.95, 0.45, 0.55)
			match se_name:
				"Burn":
					short_code = "BRN"
					pill_col = Color(1.0, 0.42, 0.22)
				"Poison":
					short_code = "PSN"
					pill_col = Color(0.82, 0.36, 0.96)
				"Freeze":
					short_code = "FRZ"
					pill_col = Color(0.38, 0.90, 1.0)
				"Paralyze":
					short_code = "PAR"
					pill_col = Color(1.0, 0.86, 0.25)
				"Stun":
					short_code = "STN"
					pill_col = Color(1.0, 0.78, 0.28)
				"Confuse":
					short_code = "CNF"
					pill_col = Color(1.0, 0.52, 0.82)
				"Slow":
					short_code = "SLW"
					pill_col = Color(0.66, 0.72, 0.86)
			_ailment_pill.text = "%s %ds" % [short_code, maxi(1, int(ceil(rem_t)))] if rem_t > 0.0 else short_code
			var sb := _ailment_pill.get_theme_stylebox("normal") as StyleBoxFlat
			if sb != null:
				sb.bg_color = Color(pill_col.r * 0.28, pill_col.g * 0.28, pill_col.b * 0.28, 0.92)
				sb.border_color = pill_col
			_ailment_pill.visible = true
		else:
			_ailment_pill.visible = false
	var buff_map: Dictionary = player.get_buff_timers() if player.has_method("get_buff_timers") else {}
	if _shifta_pill != null:
		var sh_t := float(buff_map.get("shifta", 0.0))
		_shifta_pill.visible = sh_t > 0.0
		if _shifta_pill.visible:
			_shifta_pill.text = "SHIFTA %ds" % maxi(1, int(ceil(sh_t)))
	if _deband_pill != null:
		var db_t := float(buff_map.get("deband", 0.0))
		_deband_pill.visible = db_t > 0.0
		if _deband_pill.visible:
			_deband_pill.text = "DEBAND %ds" % maxi(1, int(ceil(db_t)))
	if _target_panel != null:
		var lt: Node = player.get_locked_target() if player.has_method("get_locked_target") else null
		if lt != null and is_instance_valid(lt) and lt.get("hp") != null and int(lt.get("hp")) > 0:
			_target_panel.visible = true
			var dname := str(lt.get("display_name") if lt.get("display_name") != null else "Target")
			_target_lbl.text = "%s  (%d/%d)" % [dname, int(lt.get("hp")), int(lt.get("max_hp"))]
			_target_hp_bar.max_value = maxf(1.0, float(int(lt.get("max_hp"))))
			_target_hp_bar.value = float(int(lt.get("hp")))
		else:
			_target_panel.visible = false


func toggle_progress_panel() -> void:
	progress_expanded = not progress_expanded
	if _prog_panel != null:
		_prog_panel.visible = progress_expanded
	PSZAudioFX.play_ui_cursor(self)


func toggle_radar() -> void:
	if radar != null:
		radar.visible = not radar.visible
		PSZAudioFX.play_ui_cursor(self)


func refresh_progress() -> void:
	if _prog_pct_lbl == null:
		return
	var ch := GameState.get_active_character()
	var st := QuestManager.get_story_tracker(ch)
	var ev_snap := QuestManager.get_event_state_snapshot(ch)
	var pct := float(st.get("pct", 0.0))
	_prog_pct_lbl.text = "MAIN STORY  CH.%d  (%d/%d Chapters)" % [int(st.get("chapter", 1)), int(st.get("chapters_done", 0)), int(st.get("chapters_total", 7))]
	_prog_bar.value = pct
	_prog_next_lbl.text = "NEXT:  %s" % str(st.get("next_objective", ""))
	_prog_det_lbl.text = "%s\nState: %s\n[START -> Story -> Event State]  |  [Achievements]" % [
		str(st.get("next_detail", "")),
		str(ev_snap.get("summary_bar", "")),
	]


func _icon_for_action(aid: String, is_charged: bool = false) -> Texture2D:
	if aid.is_empty():
		return null
	var p := PSZPaletteRules.get_icon_path(aid, is_charged)
	var t := _get_icon(p)
	if t != null:
		return t
	match aid:
		"attack": return _get_icon(ICON_ATTACK)
		"heavy", "photon_art": return _get_icon(ICON_HEAVY)
		"dodge": return _get_icon(ICON_DODGE)
		"interact": return _get_icon(ICON_INTERACT)
		"photon_blast": return _get_icon(ICON_PB)
		"tech_resta", "tech_anti", "tech_reverser": return _get_icon(ICON_HEAL)
	if aid.begins_with("tech_"):
		return _get_icon(ICON_TECH)
	if aid.begins_with("itm_"):
		return _get_icon(ICON_ITEM)
	return _get_icon(ICON_ATTACK)


func _short_label_for_action(aid: String, ch: PSZCharacterRecord) -> String:
	if aid.is_empty():
		return "---"
	match aid:
		"attack": return "ATK"
		"heavy": return "HEAVY"
		"dodge": return "EVADE"
		"interact": return "TALK"
		"photon_art": return "PA"
		"photon_blast": return "BLAST"
	if aid.begins_with("tech_"):
		return aid.substr(5).to_upper().substr(0, 6)
	if aid.begins_with("itm_"):
		var qty := ch.get_item_qty(aid) if ch != null else 0
		return "x%d" % qty
	return aid.to_upper().substr(0, 6)


func get_slot_enabled(idx: int) -> bool:
	if idx >= 0 and idx < _slot_enabled.size():
		return _slot_enabled[idx]
	return false


func _refresh_palette_slots() -> void:
	if _slot_btns.size() < 3:
		return
	var ch := _last_player.character if _last_player != null else GameState.get_active_character()
	var defaults := ["attack", "dodge", "heavy", "tech_foie", "tech_resta", "itm_monomate"]
	var base_idx := 3 if _r_held else 0
	var base_tags := ["A", "B", "Y"]
	var in_city := _last_player != null and _last_player.stage_ref is DaironCityStage
	var in_boss: bool = _last_player != null and _last_player.stage_ref != null and (_last_player.stage_ref.get("in_boss_room") == true)
	var chg_ready := _last_player != null and _last_player.has_method("get_charge_progress") and _last_player.get_charge_progress() >= 1.0
	var chg_aid := str(_last_player.get("_held_charge_action")) if _last_player != null and _last_player.get("_held_charge_action") != null else ""
	_r_badge_lbl.text = "R\nON" if _r_held else "R"
	if _triad_bg_rect != null:
		var bg_tex := _get_icon(TRIAD_BG_BACK if _r_held else TRIAD_BG_FRONT)
		if bg_tex != null:
			_triad_bg_rect.texture = bg_tex
	_slot_actions = []
	_slot_enabled = [true, true, true]
	var bd_active := _get_icon(PSZPaletteRules.get_slot_frame_path(true, false))
	var bd_empty := _get_icon(PSZPaletteRules.get_slot_frame_path(false, false))
	for i in range(3):
		var slot_idx := base_idx + i
		var aid: String = defaults[slot_idx]
		if ch != null and slot_idx < ch.action_palette.size():
			aid = str(ch.action_palette[slot_idx])
		if i == 0 and not _r_held and _interact_active:
			aid = "interact"
		_slot_actions.append(aid)
		var st := PSZPaletteRules.get_live_action_state(aid, _last_player, in_city, in_boss)
		var enabled := bool(st.get("enabled", true))
		_slot_enabled[i] = enabled
		var is_chg := chg_ready and chg_aid == aid
		_slot_btns[i].texture_normal = _icon_for_action(aid, is_chg)
		_slot_btns[i].modulate = Color(1.0, 1.0, 1.0, 1.0) if enabled else Color(0.36, 0.36, 0.42, 0.65)
		if i < _slot_backdrops.size():
			_slot_backdrops[i].texture = bd_empty if aid.is_empty() else bd_active
			_slot_backdrops[i].modulate = Color(1.0, 1.0, 1.0, 1.0) if enabled else Color(0.55, 0.55, 0.62, 0.72)
		_slot_key_lbls[i].text = ("R+" + base_tags[i]) if _r_held else base_tags[i]
		_slot_name_lbls[i].text = _short_label_for_action(aid, ch)
		_slot_name_lbls[i].add_theme_color_override("font_color", Color(0.95, 0.98, 1.0) if enabled else Color(1.0, 0.42, 0.44))


func update_player(player: PSZPlayer) -> void:
	if player == null or player.character == null:
		return
	_last_player = player
	var ch := player.character
	var cls := GameState.db.get_class_info(ch.class_id)
	var pb_pct := int(ch.photon_gauge)
	_name_lbl.text = "Lv.%d  %s (%s)  %dM" % [ch.level, ch.char_name, str(cls.get("name", "")), ch.meseta]
	_pb_pct_lbl.text = "PB %d%%" % pb_pct
	if _pb_icon != null:
		_pb_icon.modulate = Color(1.0, 1.0, 1.0, 1.0) if pb_pct >= 100 else Color(0.55 + 0.45 * (pb_pct / 100.0), 0.65 + 0.35 * (pb_pct / 100.0), 0.80, 0.90)
	_hp_bar.max_value = maxf(1.0, float(player.max_hp))
	_hp_bar.value = float(player.hp)
	_hp_val.text = "%d/%d" % [player.hp, player.max_hp]
	_pp_bar.max_value = maxf(1.0, float(player.max_pp))
	_pp_bar.value = float(player.pp)
	_pp_val.text = "%d/%d" % [player.pp, player.max_pp]
	_sync_live_combat_indicators(player)
	_refresh_palette_slots()
	refresh_progress()


func set_area_header(area_text: String, quest_text: String = "") -> void:
	if _area_lbl != null:
		_area_lbl.text = area_text
	if _quest_lbl != null:
		if not quest_text.is_empty():
			_quest_lbl.text = quest_text
		elif QuestManager.has_completed_quest():
			_quest_lbl.text = "COMPLETE - Report at Guild Counter!"
		elif QuestManager.has_active_quest():
			var aq := QuestManager.active_quest
			var zname := str(GameState.db.get_area(str(aq.get("zone_code", "01"))).get("name", "Field"))
			_quest_lbl.text = "%s (%s)" % [str(aq.get("title", "Quest")), zname]
		else:
			if not GameState.is_multi_play():
				var city_obj := QuestManager.get_city_story_objective(GameState.get_active_character())
				if not city_obj.is_empty():
					_quest_lbl.text = "Story: %s" % city_obj
					return
			_quest_lbl.text = "%s  |  %s" % ["Multi-Play" if GameState.is_multi_play() else "Single Play", GameState.selected_difficulty]


func set_keys(count: int) -> void:
	var n := maxi(0, count)
	if _keys_lbl != null:
		_keys_lbl.text = "KEY x%d" % n
		_keys_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.35) if n > 0 else Color(0.86, 0.80, 0.56))


func set_key_count(count: int) -> void:
	set_keys(count)


func set_interact_prompt(text: String) -> void:
	if _prompt_lbl != null:
		_prompt_lbl.text = text
	var active := not text.is_empty()
	if active != _interact_active:
		_interact_active = active
		_refresh_palette_slots()


func show_message(text: String, duration: float = 2.6) -> void:
	if _msg_lbl != null:
		_msg_lbl.text = text
		_msg_timer = duration
