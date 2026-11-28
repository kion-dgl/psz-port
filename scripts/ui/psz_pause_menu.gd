class_name PSZPauseMenu
extends Control
## Authentic 1:1 Phantasy Star Zero Start Menu modeled directly after retail DS retail DS hardware captures:
##   - Map:     Authentic DS 7x10 Field Grid Map + DSIF room preview & Key x N counter.
##   - Items:   ALL items held in pack with category filter tabs (All/Usable/Weapon/Armor/Special) + "Item Pack N / 40" bar.
##   - Equip:   ONLY current equipment slots (Weapon, Armor, dynamic Unit 1..N, Mag); press A on a slot to pick replacement!
##   - Palette: 6-slot Action Palette Editor with iconic hexagonal icons + Action List picker.
##   - Mags:    Multi-step Select Mag -> Action (Feed/Remove) -> Feed Items + live Stats & Gauge Bars.
##   - Story:   Story Objectives, Active Quest, and 100% Milestone Checklist.
##   - Status:  Full Character Parameters (Lv, Type, EXP, HP/PP, ATP/DFP/ATA/EVP/MST, Meseta, Tower Best, Play Time).
##   - System:  Save, Return to Dairon City, Quit to Mode Select (and Opt-In Mod Packs if present).

signal closed()

const SECTIONS := ["Map", "Items", "Equip", "Palette", "Mags", "Story", "Achievements", "Status", "System"]
const ITEM_CATS := ["All", "Usable", "Weapon", "Armor", "Special"]
const STORY_CATS := ["Campaign", "Event State", "Flags"]
const ACH_CATS := ["All", "Side Quests", "Free Fields", "City & Gear", "Mastery"]
const MAG_FEED_CATS := ["Usable", "Weapon", "Armor", "Special"]
const MAG_COL_POW := Color(0.922, 0.255, 0.255, 1.0)
const MAG_COL_GRD := Color(0.510, 0.573, 0.984, 1.0)
const MAG_COL_HIT := Color(0.945, 0.765, 0.200, 1.0)
const MAG_COL_MND := Color(0.349, 0.890, 0.635, 1.0)
const SLOT_LABELS := [
	"Front [A]",
	"Front [B]",
	"Front [Y]",
	"Back [R+A]",
	"Back [R+B]",
	"Back [R+Y]",
]
const MAX_PACK_CAPACITY := 40

var _player: PSZPlayer
var _section_idx: int = 0
var _in_detail: bool = false
var _detail_idx: int = 0
var _item_cat_idx: int = 0
var _story_cat_idx: int = 0
var _ach_cat_idx: int = 0
var _editing_equip_slot: String = ""  # "", "weapon", "armor", "unit_0".."unit_3"
var _editing_palette_slot: int = -1   # 0..5 when picking action for a palette slot
var _mag_view: String = "select"      # "select" | "action" | "feed"
var _mag_feed_cat_idx: int = 0
var _mag_feed_row_ids: Array[String] = []
var _nav_stick_cd: float = 0.0

var _hdr_title_lbl: Label
var _hdr_right_lbl: Label
var _nav_btns: Array[Button] = []
var _detail_title_lbl: Label
var _detail_sub_lbl: Label
var _cat_row: HBoxContainer
var _scroll: ScrollContainer
var _list_box: VBoxContainer
var _mag_stats_panel: PanelContainer
var _mag_stats_box: VBoxContainer
var _field_map_view: PSZFieldMapView
var _pack_bar_panel: PanelContainer
var _pack_bar_lbl: Label
var _row_panels: Array[PanelContainer] = []
var _row_actions: Array[Callable] = []
var _row_hints: Array[String] = []
var _status_lbl: Label
var _hint_lbl: Label
var _pct_lbl: Label
var _icon_cache: Dictionary = {}


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _get_hex_icon(aid: String) -> Texture2D:
	var path := PSZPaletteRules.get_icon_path(aid)
	if _icon_cache.has(path):
		return _icon_cache[path] as Texture2D
	var t: Texture2D = PSZAssetLoader.load_texture(path)
	_icon_cache[path] = t
	return t


func _ready() -> void:
	PSZTheme.apply(self)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.06, 0.12, 0.52)
	add_child(dim)

	var frame := PanelContainer.new()
	frame.anchor_left = 0.5
	frame.anchor_right = 0.5
	frame.anchor_top = 0.5
	frame.anchor_bottom = 0.5
	frame.offset_left = -460
	frame.offset_right = 460
	frame.offset_top = -305
	frame.offset_bottom = 305
	frame.add_theme_stylebox_override("panel", PSZTheme.make_window_style(0.95))
	add_child(frame)
	PSZTheme.attach_scanlines(frame)

	var outer_vb := VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 0)
	frame.add_child(outer_vb)

	# ── Authentic DS Cobalt-Blue Header Ribbon ("Main Menu" / "Items" / "Equip" / "Palette" / "Mags" / "System") ──
	var hdr_p := PanelContainer.new()
	hdr_p.add_theme_stylebox_override("panel", PSZTheme.make_chamfer_ribbon())
	outer_vb.add_child(hdr_p)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 10)
	hdr_p.add_child(hdr_row)

	_hdr_title_lbl = Label.new()
	_hdr_title_lbl.text = "Main Menu"
	_hdr_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	PSZTheme.style_outlined_title(_hdr_title_lbl, 20)
	hdr_row.add_child(_hdr_title_lbl)

	_hdr_right_lbl = Label.new()
	_hdr_right_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	PSZTheme.style_outlined_title(_hdr_right_lbl, 14)
	hdr_row.add_child(_hdr_right_lbl)

	_pct_lbl = Label.new()
	_pct_lbl.text = "STORY CH.1 (0/7)  |  STAMPS 0/0"
	_pct_lbl.add_theme_color_override("font_color", Color(0.86, 0.96, 1.0))
	_pct_lbl.add_theme_font_size_override("font_size", 11)
	hdr_row.add_child(_pct_lbl)

	var close_btn := Button.new()
	close_btn.text = "START Close"
	close_btn.custom_minimum_size = Vector2(96, 26)
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.pressed.connect(close_menu)
	hdr_row.add_child(close_btn)

	# ── Main 2-Column Body ──
	var body_m := MarginContainer.new()
	body_m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_m.add_theme_constant_override("margin_left", 12)
	body_m.add_theme_constant_override("margin_right", 12)
	body_m.add_theme_constant_override("margin_top", 10)
	body_m.add_theme_constant_override("margin_bottom", 8)
	outer_vb.add_child(body_m)

	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	body_m.add_child(cols)

	# Left Rail
	var nav_panel := PanelContainer.new()
	nav_panel.custom_minimum_size = Vector2(188, 0)
	nav_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav_panel.add_theme_stylebox_override("panel", PSZTheme.make_inner_style())
	cols.add_child(nav_panel)

	var nav_vb := VBoxContainer.new()
	nav_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_vb.add_theme_constant_override("separation", 4)
	nav_panel.add_child(nav_vb)

	_nav_btns.clear()
	for i in range(SECTIONS.size()):
		var b := Button.new()
		b.text = SECTIONS[i]
		b.custom_minimum_size = Vector2(0, 35)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 14)
		var idx := i
		b.pressed.connect(func(): _on_nav_clicked(idx))
		nav_vb.add_child(b)
		_nav_btns.append(b)

	# Right Content Column
	var right_card := PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_card.add_theme_stylebox_override("panel", PSZTheme.make_inner_style())
	cols.add_child(right_card)

	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_theme_constant_override("separation", 6)
	right_card.add_child(right_vb)

	var dhdr := HBoxContainer.new()
	dhdr.add_theme_constant_override("separation", 8)
	right_vb.add_child(dhdr)

	_detail_title_lbl = Label.new()
	_detail_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_title_lbl.add_theme_color_override("font_color", PSZTheme.COL_COBALT)
	_detail_title_lbl.add_theme_font_size_override("font_size", 15)
	dhdr.add_child(_detail_title_lbl)

	_detail_sub_lbl = Label.new()
	_detail_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_detail_sub_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_LIGHT)
	_detail_sub_lbl.add_theme_font_size_override("font_size", 12)
	dhdr.add_child(_detail_sub_lbl)

	# Optional Items Category Filter Bar (All | Usable | Weapon | Armor | Special)
	_cat_row = HBoxContainer.new()
	_cat_row.add_theme_constant_override("separation", 4)
	_cat_row.visible = false
	right_vb.add_child(_cat_row)

	var sep := ColorRect.new()
	sep.color = Color(0.384, 0.525, 0.659, 0.40)
	sep.custom_minimum_size = Vector2(0, 1)
	right_vb.add_child(sep)

	var content_hb := HBoxContainer.new()
	content_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_hb.add_theme_constant_override("separation", 8)
	right_vb.add_child(content_hb)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content_hb.add_child(_scroll)

	var sm := MarginContainer.new()
	sm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sm.add_theme_constant_override("margin_right", 6)
	_scroll.add_child(sm)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 5)
	sm.add_child(_list_box)

	# Persistent right-hand Mag Stats & Growth Gauges card (1:1 Retail DS Mags screen)
	_mag_stats_panel = PanelContainer.new()
	_mag_stats_panel.custom_minimum_size = Vector2(252, 0)
	_mag_stats_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_mag_stats_panel.add_theme_stylebox_override("panel", PSZTheme.make_inset_style())
	_mag_stats_panel.visible = false
	content_hb.add_child(_mag_stats_panel)

	_mag_stats_box = VBoxContainer.new()
	_mag_stats_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mag_stats_box.add_theme_constant_override("separation", 5)
	_mag_stats_panel.add_child(_mag_stats_box)

	_field_map_view = PSZFieldMapView.new()
	_field_map_view.visible = false
	_field_map_view.cell_selected.connect(func(_pos: Vector2i):
		_in_detail = true
		_update_nav_styles()
		_update_hint()
	)
	content_hb.add_child(_field_map_view)

	# Authentic DS "Item Pack   N / 40" bottom counter bar (shown in Items)
	_pack_bar_panel = PanelContainer.new()
	_pack_bar_panel.add_theme_stylebox_override("panel", PSZTheme.make_inset_style())
	_pack_bar_panel.visible = false
	right_vb.add_child(_pack_bar_panel)
	_pack_bar_lbl = Label.new()
	_pack_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pack_bar_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	_pack_bar_lbl.add_theme_font_size_override("font_size", 13)
	_pack_bar_panel.add_child(_pack_bar_lbl)

	# ── Footer Hint & Status Bar ──
	var foot_p := PanelContainer.new()
	foot_p.add_theme_stylebox_override("panel", PSZTheme.make_footer_style())
	outer_vb.add_child(foot_p)

	var foot_hb := HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 10)
	foot_p.add_child(foot_hb)

	_hint_lbl = Label.new()
	_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_lbl.add_theme_color_override("font_color", Color(0.78, 0.88, 0.98))
	_hint_lbl.add_theme_font_size_override("font_size", 12)
	foot_hb.add_child(_hint_lbl)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_GOLD)
	_status_lbl.add_theme_font_size_override("font_size", 12)
	foot_hb.add_child(_status_lbl)


func _reset_substates() -> void:
	_editing_equip_slot = ""
	_editing_palette_slot = -1
	_mag_view = "select"
	_mag_feed_cat_idx = 0


func _is_in_field() -> bool:
	return _player != null and is_instance_valid(_player) and (_player.stage_ref is PSZAreaStage)


func open_menu(player: PSZPlayer, initial_section: String = "") -> void:
	_player = player
	_in_detail = false
	_detail_idx = 0
	_reset_substates()
	if not initial_section.is_empty() and SECTIONS.has(initial_section):
		_section_idx = SECTIONS.find(initial_section)
		_in_detail = (initial_section == "Map")
	elif _is_in_field():
		_section_idx = SECTIONS.find("Map")
	else:
		_section_idx = SECTIONS.find("Items")
	visible = true
	PSZAudioFX.play_ui_confirm(self)
	_status_lbl.text = ""
	_refresh()


func close_menu() -> void:
	if visible:
		PSZAudioFX.play_ui_cancel(self)
	_reset_substates()
	visible = false
	closed.emit()


func _on_nav_clicked(idx: int) -> void:
	_section_idx = clampi(idx, 0, SECTIONS.size() - 1)
	_reset_substates()
	PSZAudioFX.play_ui_cursor(self)
	_in_detail = true
	_detail_idx = 0
	_scroll.scroll_vertical = 0
	_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	if _nav_stick_cd > 0.0:
		_nav_stick_cd -= delta
		return
	for jid in Input.get_connected_joypads():
		var ly := Input.get_joy_axis(jid, JOY_AXIS_LEFT_Y)
		if ly < -0.55:
			_move_vertical(-1)
			_nav_stick_cd = 0.16
			return
		elif ly > 0.55:
			_move_vertical(1)
			_nav_stick_cd = 0.16
			return
		var lx := Input.get_joy_axis(jid, JOY_AXIS_LEFT_X)
		if lx > 0.65:
			_handle_horizontal(1)
			_nav_stick_cd = 0.22
			return
		elif lx < -0.65:
			_handle_horizontal(-1)
			_nav_stick_cd = 0.22
			return


func _handle_horizontal(dir: int) -> void:
	var sec: String = str(SECTIONS[_section_idx])
	if _in_detail and sec == "Map":
		if _field_map_view != null and _field_map_view.move_cursor(Vector2i(dir, 0)):
			PSZAudioFX.play_ui_cursor(self)
		return
	if _in_detail and sec == "Items":
		_item_cat_idx = (_item_cat_idx + dir + ITEM_CATS.size()) % ITEM_CATS.size()
		_detail_idx = 0
		_scroll.scroll_vertical = 0
		PSZAudioFX.play_ui_cursor(self)
		_refresh()
		return
	if _in_detail and sec == "Story":
		_story_cat_idx = (_story_cat_idx + dir + STORY_CATS.size()) % STORY_CATS.size()
		_detail_idx = 0
		_scroll.scroll_vertical = 0
		PSZAudioFX.play_ui_cursor(self)
		_refresh()
		return
	if _in_detail and sec == "Achievements":
		_ach_cat_idx = (_ach_cat_idx + dir + ACH_CATS.size()) % ACH_CATS.size()
		_detail_idx = 0
		_scroll.scroll_vertical = 0
		PSZAudioFX.play_ui_cursor(self)
		_refresh()
		return
	if _in_detail and sec == "Mags" and _mag_view == "feed":
		_mag_feed_cat_idx = (_mag_feed_cat_idx + dir + MAG_FEED_CATS.size()) % MAG_FEED_CATS.size()
		_detail_idx = 0
		_scroll.scroll_vertical = 0
		PSZAudioFX.play_ui_cursor(self)
		_refresh()
		return
	if dir > 0 and not _in_detail:
		_enter_detail()
	elif dir < 0 and _in_detail:
		_step_back()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or event.is_echo():
		return
	if event.is_action_pressed("ds_start"):
		close_menu()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		_step_back()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ds_l"):
		_section_idx = (_section_idx + SECTIONS.size() - 1) % SECTIONS.size()
		_in_detail = false
		_detail_idx = 0
		_reset_substates()
		PSZAudioFX.play_ui_cursor(self)
		_refresh()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ds_r"):
		_section_idx = (_section_idx + 1) % SECTIONS.size()
		_in_detail = false
		_detail_idx = 0
		_reset_substates()
		PSZAudioFX.play_ui_cursor(self)
		_refresh()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_up"):
		_move_vertical(-1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_down"):
		_move_vertical(1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_right"):
		_handle_horizontal(1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_left"):
		_handle_horizontal(-1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ds_a"):
		if not _in_detail:
			_enter_detail()
		else:
			_activate_detail_row()
		get_viewport().set_input_as_handled()
		return


func _step_back() -> void:
	var sec: String = str(SECTIONS[_section_idx])
	if sec == "Mags" and _in_detail:
		if _mag_view == "feed":
			_mag_view = "action"
			_detail_idx = 0
			_scroll.scroll_vertical = 0
			PSZAudioFX.play_ui_cancel(self)
			_refresh()
			return
		elif _mag_view == "action":
			_mag_view = "select"
			_detail_idx = 0
			_scroll.scroll_vertical = 0
			PSZAudioFX.play_ui_cancel(self)
			_refresh()
			return
	if not _editing_equip_slot.is_empty():
		_editing_equip_slot = ""
		_detail_idx = 0
		PSZAudioFX.play_ui_cancel(self)
		_refresh()
	elif _editing_palette_slot >= 0:
		var prev_slot := _editing_palette_slot
		_editing_palette_slot = -1
		_detail_idx = prev_slot
		PSZAudioFX.play_ui_cancel(self)
		_refresh()
	elif _in_detail:
		_in_detail = false
		PSZAudioFX.play_ui_cancel(self)
		_update_nav_styles()
		_update_row_highlight()
		_update_hint()
	else:
		close_menu()


func _move_vertical(delta: int) -> void:
	var sec: String = str(SECTIONS[_section_idx])
	if not _in_detail:
		_section_idx = (_section_idx + delta + SECTIONS.size()) % SECTIONS.size()
		_detail_idx = 0
		_reset_substates()
		_scroll.scroll_vertical = 0
		PSZAudioFX.play_ui_cursor(self)
		_refresh()
	elif sec == "Map":
		if _field_map_view != null and _field_map_view.move_cursor(Vector2i(0, delta)):
			PSZAudioFX.play_ui_cursor(self)
	elif not _row_panels.is_empty():
		_detail_idx = (_detail_idx + delta + _row_panels.size()) % _row_panels.size()
		PSZAudioFX.play_ui_cursor(self)
		_update_row_highlight()
	elif _scroll != null:
		_scroll.scroll_vertical = maxi(0, _scroll.scroll_vertical + delta * 56)


func _enter_detail() -> void:
	_in_detail = true
	_detail_idx = clampi(_detail_idx, 0, maxi(0, _row_panels.size() - 1))
	PSZAudioFX.play_ui_cursor(self)
	_update_nav_styles()
	_update_row_highlight()
	_update_hint()


func _activate_detail_row() -> void:
	if str(SECTIONS[_section_idx]) == "Map":
		if _field_map_view != null:
			_field_map_view.select_current_room()
			PSZAudioFX.play_ui_confirm(self)
		return
	if _detail_idx < 0 or _detail_idx >= _row_actions.size():
		return
	var cb: Callable = _row_actions[_detail_idx]
	if cb.is_valid():
		PSZAudioFX.play_ui_confirm(self)
		cb.call()


func _update_nav_styles() -> void:
	for i in range(_nav_btns.size()):
		var is_sel := (i == _section_idx)
		if is_sel and not _in_detail:
			PSZTheme.style_primary_button(_nav_btns[i])
		else:
			PSZTheme.style_row_button(_nav_btns[i], is_sel)


func _update_row_highlight() -> void:
	for i in range(_row_panels.size()):
		var sel := _in_detail and (i == _detail_idx)
		_row_panels[i].add_theme_stylebox_override("panel", PSZTheme.make_pill_style(sel))
	if _in_detail and _detail_idx >= 0 and _detail_idx < _row_panels.size():
		_scroll_row_into_view.call_deferred(_row_panels[_detail_idx])
	var sec: String = str(SECTIONS[_section_idx])
	if sec in ["Story", "Achievements"] and _pack_bar_panel != null and _pack_bar_lbl != null:
		var hint_idx := clampi(_detail_idx, 0, maxi(0, _row_hints.size() - 1))
		if hint_idx >= 0 and hint_idx < _row_hints.size() and not _row_hints[hint_idx].is_empty():
			_pack_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_pack_bar_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_pack_bar_lbl.add_theme_font_size_override("font_size", 12)
			_pack_bar_lbl.text = "Hint: %s" % _row_hints[hint_idx]
			_pack_bar_panel.visible = true
	elif sec == "Mags" and _mag_stats_panel != null and _mag_stats_panel.visible:
		var ch := _player.character if (_player != null and is_instance_valid(_player) and _player.character != null) else GameState.get_active_character()
		if ch != null:
			var preview_id := ""
			if _in_detail and _mag_view == "feed" and _detail_idx >= 0 and _detail_idx < _mag_feed_row_ids.size():
				preview_id = _mag_feed_row_ids[_detail_idx]
			_rebuild_mag_stats_panel(ch, preview_id)


func _scroll_row_into_view(row: Control) -> void:
	if not is_instance_valid(_scroll) or not is_instance_valid(row):
		return
	var view_h := _scroll.size.y
	var row_top := row.position.y
	var row_h := row.size.y
	var v := float(_scroll.scroll_vertical)
	if v > row_top - 8.0:
		v = row_top - 8.0
	elif v < row_top + row_h + 8.0 - view_h:
		v = row_top + row_h + 8.0 - view_h
	_scroll.scroll_vertical = int(maxf(0.0, v))


func _update_hint() -> void:
	var sec: String = str(SECTIONS[_section_idx])
	if not _editing_equip_slot.is_empty():
		_hint_lbl.text = "D-Pad: Pick Gear   A: Equip   B: Back to Slots"
	elif _editing_palette_slot >= 0:
		_hint_lbl.text = "D-Pad: Pick Action   A: Assign to %s   B: Cancel" % SLOT_LABELS[_editing_palette_slot]
	elif _in_detail and sec == "Map":
		_hint_lbl.text = "D-Pad: Inspect Room   A: Center on You   B: Menu Rail   Start: Close"
	elif not _in_detail and sec == "Map":
		_hint_lbl.text = "D-Pad: Section   A/Right: Inspect Grid   LB/RB: Quick Switch   B/Start: Close"
	elif _in_detail and sec == "Items":
		_hint_lbl.text = "Up/Down: Select   Left/Right: Category   A: Use/Equip   B: Back"
	elif _in_detail and sec == "Mags" and _mag_view == "feed":
		_hint_lbl.text = "Up/Down: Item   Left/Right: Category   A: Feed Mag   B: Back"
	elif _in_detail and sec == "Mags" and _mag_view == "action":
		_hint_lbl.text = "Up/Down: Action   A: Confirm   B: Back to Select Mag"
	elif _in_detail and sec == "Mags":
		_hint_lbl.text = "A: Open Mag Options   B/Left: Main Menu   Start: Close"
	elif _in_detail and sec == "Achievements":
		_hint_lbl.text = "Up/Down: Stamp   Left/Right: Category   A: Show Hint   B: Back"
	elif _in_detail and sec == "Story":
		_hint_lbl.text = "Up/Down: Item   Left/Right: Campaign / Event State / Flags   A: Inspect   B: Back"
	elif _in_detail:
		_hint_lbl.text = "D-Pad: Select   A/Enter: Confirm   B/Left: Back   Start: Close"
	else:
		_hint_lbl.text = "D-Pad: Section   A/Right: Open   LB/RB: Quick Switch   B/Start: Close"


func _add_pill_row(tag: String, left_txt: String, right_txt: String, action: Callable, icon_tex: Texture2D = null, muted: bool = false, hint_txt: String = "") -> void:
	var idx := _row_panels.size()
	var pill := PanelContainer.new()
	pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pill.add_theme_stylebox_override("panel", PSZTheme.make_pill_style(false))
	pill.mouse_filter = Control.MOUSE_FILTER_STOP
	pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(hb)

	if icon_tex != null:
		var ic_well := PanelContainer.new()
		ic_well.custom_minimum_size = Vector2(34, 34)
		ic_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic_sb := StyleBoxFlat.new()
		ic_sb.bg_color = Color(0.043, 0.059, 0.094, 0.96)
		ic_sb.border_color = Color(0.24, 0.34, 0.50, 0.85)
		ic_sb.set_border_width_all(1)
		ic_sb.set_corner_radius_all(5)
		ic_sb.content_margin_left = 2.0
		ic_sb.content_margin_right = 2.0
		ic_sb.content_margin_top = 2.0
		ic_sb.content_margin_bottom = 2.0
		ic_well.add_theme_stylebox_override("panel", ic_sb)
		hb.add_child(ic_well)

		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(28, 28)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		ic.modulate = Color(0.45, 0.45, 0.52, 0.72) if muted else Color.WHITE
		ic.texture = icon_tex
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic_well.add_child(ic)

	if not tag.is_empty():
		var tl := Label.new()
		tl.text = tag
		tl.custom_minimum_size = Vector2(76, 0)
		tl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_MUTED if muted else PSZTheme.COL_COBALT)
		tl.add_theme_font_size_override("font_size", 11)
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(tl)

	var ll := Label.new()
	ll.text = left_txt
	ll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ll.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ll.add_theme_color_override("font_color", PSZTheme.COL_TEXT_MUTED if muted else PSZTheme.COL_TEXT_DARK)
	ll.add_theme_font_size_override("font_size", 13)
	ll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(ll)

	if not right_txt.is_empty():
		var rl := Label.new()
		rl.text = right_txt
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_MUTED if muted else PSZTheme.COL_TEXT_LIGHT)
		rl.add_theme_font_size_override("font_size", 12)
		rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(rl)

	pill.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_in_detail = true
			_detail_idx = idx
			_update_nav_styles()
			_update_row_highlight()
			_update_hint()
			if action.is_valid():
				PSZAudioFX.play_ui_confirm(self)
				action.call()
	)

	_list_box.add_child(pill)
	_row_panels.append(pill)
	_row_actions.append(action)
	_row_hints.append(hint_txt)


func _add_stat_row(k: String, v: String, accent: Color = PSZTheme.COL_TEXT_DARK) -> void:
	var box := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1.0, 1.0, 1.0, 0.84)
	s.border_color = Color(0.510, 0.643, 0.769, 0.42)
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 8.0
	s.content_margin_right = 8.0
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	box.add_theme_stylebox_override("panel", s)
	var hb := HBoxContainer.new()
	var kl := Label.new()
	kl.text = k
	kl.add_theme_color_override("font_color", Color(0.27, 0.35, 0.44))
	kl.add_theme_font_size_override("font_size", 12)
	var vl := Label.new()
	vl.text = v
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vl.add_theme_color_override("font_color", accent)
	vl.add_theme_font_size_override("font_size", 12)
	hb.add_child(kl)
	hb.add_child(vl)
	box.add_child(hb)
	_list_box.add_child(box)


static func _palette_action_label(aid: String) -> String:
	if aid.is_empty():
		return "--- (Empty)"
	match aid:
		"attack": return "Normal Attack"
		"heavy": return "Heavy Attack"
		"dodge": return "Evasion"
		"photon_art": return "Photon Art"
		"photon_blast": return "Photon Blast"
		"remove": return "Remove"
		"remove_all": return "Remove All"
	if aid.begins_with("tech_"):
		var t := GameState.db.get_technique(aid)
		return str(t.get("name", aid.substr(5).capitalize()))
	if aid.begins_with("itm_"):
		var it := GameState.db.get_consumable(aid)
		return str(it.get("name", aid.substr(4).capitalize()))
	return aid


static func _ensure_palette_size(ch: PSZCharacterRecord) -> void:
	var defaults := ["attack", "dodge", "heavy", "tech_foie", "tech_resta", "itm_monomate"]
	while ch.action_palette.size() < 6:
		ch.action_palette.append(defaults[ch.action_palette.size()])


func _refresh() -> void:
	for c in _list_box.get_children():
		_list_box.remove_child(c)
		c.queue_free()
	_row_panels.clear()
	_row_actions.clear()
	_row_hints.clear()
	_mag_feed_row_ids.clear()
	_cat_row.visible = false
	_pack_bar_panel.visible = false
	_scroll.visible = true
	if _mag_stats_panel != null:
		_mag_stats_panel.visible = false
	if _field_map_view != null:
		_field_map_view.visible = false

	var ch := _player.character if (_player != null and is_instance_valid(_player) and _player.character != null) else GameState.get_active_character()
	if ch == null:
		return

	_ensure_palette_size(ch)
	var st := ch.get_derived_stats(GameState.db)
	var max_slots := int(st.get("max_slots", 1))
	var sec: String = str(SECTIONS[_section_idx])
	if _in_detail and sec == "Mags" and _mag_view == "feed":
		_hdr_title_lbl.text = "Mags  >  Feed Items"
	else:
		_hdr_title_lbl.text = sec if _in_detail else "Main Menu"
	_hdr_right_lbl.text = "%s  Lv.%d  |  %d M" % [ch.char_name, ch.level, ch.meseta]
	if _pct_lbl != null:
		var st_hdr := QuestManager.get_story_tracker(ch)
		var log_hdr := QuestManager.get_activity_log(ch)
		_pct_lbl.text = "STORY CH.%d (%d/%d)  |  STAMPS %d/%d" % [
			int(st_hdr.get("chapter", 1)),
			int(st_hdr.get("chapters_done", 0)),
			int(st_hdr.get("chapters_total", 7)),
			int(log_hdr.get("done_count", 0)),
			int(log_hdr.get("total_count", 0)),
		]

	match sec:
		"Map":
			_build_map_tab()
		"Items":
			_build_items_tab(ch, st)
		"Equip":
			_build_equip_tab(ch, st, max_slots)
		"Palette":
			_build_palette_tab(ch)
		"Mags":
			_build_mags_tab(ch)
		"Story":
			_build_story_tab(ch)
		"Achievements":
			_build_achievements_tab(ch)
		"Status":
			_build_status_tab(ch, st)
		"System":
			_build_system_tab()

	if _row_panels.is_empty():
		_detail_idx = 0
	else:
		_detail_idx = clampi(_detail_idx, 0, _row_panels.size() - 1)
	_update_nav_styles()
	_update_row_highlight()
	_update_hint()


# ==============================================================================
# 0. MAP — AUTHENTIC DS 7x10 GRID MAP + ROOM POLYGON PREVIEW & KEY x N
# ==============================================================================
func _build_map_tab() -> void:
	_scroll.visible = false
	if _field_map_view == null:
		return
	_field_map_view.visible = true
	_field_map_view.refresh_from_stage(_player)
	var sum := _field_map_view.get_selected_summary()
	var mode := str(sum.get("mode", "field"))
	var aname := str(sum.get("area_name", "Field")).to_upper()
	if mode == "tower":
		_detail_title_lbl.text = "TOWER MAP  —  %s" % aname
	elif mode == "city":
		_detail_title_lbl.text = "CITY MAP  —  %s" % aname
	else:
		_detail_title_lbl.text = "FIELD MAP  —  %s" % aname
	_detail_sub_lbl.text = "Visited %d/%d  |  Discovered %d/%d  |  Key x%d" % [
		int(sum.get("visited_count", 0)),
		int(sum.get("total_rooms", 1)),
		int(sum.get("discovered_count", 0)),
		int(sum.get("total_rooms", 1)),
		int(sum.get("keys_held", 0)),
	]


# ==============================================================================
# 1. ITEMS — ALL HELD ITEMS + CATEGORY TABS + "Item Pack N / 40" (1:1 Retail DS)
# ==============================================================================
func _build_items_tab(ch: PSZCharacterRecord, st: Dictionary) -> void:
	_detail_title_lbl.text = "ITEMS"
	_detail_sub_lbl.text = "HP %d/%d  |  PP %d/%d" % [ch.current_hp, int(st["max_hp"]), ch.current_pp, int(st["max_pp"])]

	# Category filter pills (All | Usable | Weapon | Armor | Special)
	_cat_row.visible = true
	for c in _cat_row.get_children():
		c.queue_free()
	for ci in range(ITEM_CATS.size()):
		var b := Button.new()
		b.text = ITEM_CATS[ci]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 26)
		PSZTheme.style_tab_button(b, ci == _item_cat_idx)
		var cat_i := ci
		b.pressed.connect(func():
			_item_cat_idx = cat_i
			_detail_idx = 0
			_in_detail = true
			PSZAudioFX.play_ui_cursor(self)
			_refresh()
		)
		_cat_row.add_child(b)

	var active_cat: String = str(ITEM_CATS[_item_cat_idx])
	var shown := 0
	for inv_idx in range(ch.inventory.size()):
		var entry: Dictionary = ch.inventory[inv_idx]
		var iid := str(entry.get("id", ""))
		var itype := str(entry.get("type", "consumable"))
		var qty := int(entry.get("qty", 1))
		var is_special := iid == "itm_photon_drop" or iid.begins_with("part_") or iid.ends_with("_material") or iid.ends_with("_soul") or iid.ends_with("grinder")
		var entry_cat := "Usable"
		if itype == "weapon":
			entry_cat = "Weapon"
		elif itype == "armor" or itype == "unit":
			entry_cat = "Armor"
		elif is_special:
			entry_cat = "Special"

		if active_cat != "All" and entry_cat != active_cat:
			continue
		shown += 1

		if itype == "weapon":
			var w := GameState.db.get_weapon(iid)
			var inst_uid := str(entry.get("uid", ""))
			var is_eq := (not inst_uid.is_empty() and inst_uid == ch.equipped_weapon_uid) or (ch.equipped_weapon_uid.is_empty() and ch.equipped_weapon_id == iid)
			var chk_w := ch.can_equip_weapon(iid, GameState.db)
			var can_eq := bool(chk_w.get("ok", true))
			var g := int(entry.get("grind", 0))
			var el := str(entry.get("element", "None"))
			var elv := int(entry.get("element_lv", 0))
			var nm := "%s%s" % [str(w.get("name", iid)), (" +%d" % g) if g > 0 else ""]
			var el_tag := ("%s Lv%d | " % [el, elv]) if (el != "None" and not el.is_empty() and elv > 0) else ""
			var rhs := "%s | %sATP %d" % [str(w.get("category", "")), el_tag, int(w.get("atp", 0)) + g * 2]
			if not is_eq and not can_eq:
				rhs += " | " + str(chk_w.get("reason", "Locked"))
			var tag_w := "[E] WPN" if is_eq else ("WPN" if can_eq else "[X] WPN")
			var inst_ref: Dictionary = entry
			_add_pill_row(tag_w, nm, rhs, func():
				var eres := ch.equip_weapon_instance(inst_ref, GameState.db)
				if not bool(eres.get("ok", false)):
					PSZAudioFX.play_ui_error(self)
					_status_lbl.text = "Cannot equip %s: %s" % [nm, str(eres.get("msg", "Locked"))]
					return
				GameState.save_characters()
				if _player != null: _player.sync_stats_from_record(true)
				_status_lbl.text = "Equipped %s" % nm
				_refresh()
			)
		elif itype == "armor":
			var a := GameState.db.get_armor(iid)
			var inst_uid := str(entry.get("uid", ""))
			var is_eq := (not inst_uid.is_empty() and inst_uid == ch.equipped_armor_uid) or (ch.equipped_armor_uid.is_empty() and ch.equipped_armor_id == iid)
			var chk_a := ch.can_equip_armor(iid, GameState.db)
			var can_eq_a := bool(chk_a.get("ok", true))
			var nm := str(a.get("name", iid))
			var slots_n := int(entry.get("slots", a.get("slots", 1)))
			var rhs := "DFP %d | %d Slots" % [int(a.get("dfp", 0)), slots_n]
			if not is_eq and not can_eq_a:
				rhs += " | " + str(chk_a.get("reason", "Locked"))
			var tag_a := "[E] ARM" if is_eq else ("ARM" if can_eq_a else "[X] ARM")
			var arm_ref: Dictionary = entry
			_add_pill_row(tag_a, nm, rhs, func():
				var ares := ch.equip_armor_instance(arm_ref, GameState.db)
				if not bool(ares.get("ok", false)):
					PSZAudioFX.play_ui_error(self)
					_status_lbl.text = "Cannot equip %s: %s" % [nm, str(ares.get("msg", "Locked"))]
					return
				while ch.equipped_units.size() > slots_n:
					ch.equipped_units.pop_back()
				GameState.save_characters()
				if _player != null: _player.sync_stats_from_record(true)
				_status_lbl.text = "Equipped %s" % nm
				_refresh()
			)
		elif itype == "unit":
			var u := GameState.db.get_unit(iid)
			var is_eq := ch.equipped_units.has(iid)
			var nm := str(u.get("name", iid))
			var rhs := GameState.db.format_unit_effect_short(u)
			_add_pill_row("[E] UNI" if is_eq else "UNI", nm, rhs, func():
				var ms := int(st.get("max_slots", 1))
				if ch.equipped_units.has(iid):
					ch.equipped_units.erase(iid)
					_status_lbl.text = "Unequipped %s" % nm
				elif ch.equipped_units.size() < ms:
					ch.equipped_units.append(iid)
					_status_lbl.text = "Equipped %s" % nm
				else:
					_status_lbl.text = "Armor slots full (%d/%d)" % [ch.equipped_units.size(), ms]
				GameState.save_characters()
				if _player != null: _player.sync_stats_from_record(true)
				_refresh()
			)
		elif itype == "disk" or iid.begins_with("disk_"):
			var dinfo := PSZCharacterRecord.resolve_tech_disk_info(str(entry.get("tech_id", iid)), GameState.db)
			var d_tid := str(dinfo["tech_id"])
			var d_name := str(dinfo["name"])
			var d_lv := clampi(int(entry.get("level", entry.get("lv", 1))), 1, 15)
			var cur_dlv := ch.get_tech_level(d_tid, GameState.db)
			var cap_dlv := GameState.db.get_class_max_tech_lv(ch.class_id, d_tid)
			var d_rhs := ("Learn (New -> Lv.%d)" % d_lv) if cur_dlv <= 0 else ("Learn (Lv.%d -> Lv.%d)" % [cur_dlv, d_lv])
			if cap_dlv <= 0:
				d_rhs = "[Cannot use]"
			elif d_lv > cap_dlv:
				d_rhs = "[Exceeds Lv.%d cap]" % cap_dlv
			elif d_lv <= cur_dlv:
				d_rhs = "[Already Lv.%d]" % cur_dlv
			var disk_slot := inv_idx
			_add_pill_row("DISK", "%s Lv.%d" % [d_name, d_lv], d_rhs, func():
				var dres := ch.consume_disk_at(disk_slot, GameState.db)
				_status_lbl.text = str(dres.get("msg", ""))
				if bool(dres.get("ok", false)):
					PSZAudioFX.play_ui_confirm(self)
					GameState.save_characters()
					if _player != null:
						_player.sync_stats_from_record(true)
					_refresh()
				else:
					PSZAudioFX.play_ui_error(self)
			, _get_hex_icon(d_tid))
		else:
			var it := GameState.db.get_consumable(iid)
			var nm := str(it.get("name", iid))
			var eff := str(it.get("effect", "Item"))
			var tag_s := "MAT x%d" % qty if is_special else "x%d" % qty
			_add_pill_row(tag_s, nm, eff, func():
				if eff == "material":
					var mres := ch.use_material(iid, GameState.db)
					_status_lbl.text = str(mres.get("msg", ""))
					if bool(mres.get("ok", false)):
						GameState.save_characters()
						if _player != null: _player.sync_stats_from_record(true)
					_refresh()
				elif is_special:
					_status_lbl.text = "%s (%s)" % [nm, eff]
				elif _player != null:
					_player.use_consumable(iid)
					_status_lbl.text = "Used %s" % nm
					_refresh()
			)

	if shown == 0:
		_add_stat_row(active_cat, "No items in this category.")

	# Authentic DS "Item Pack   N / 40" space usage counter
	_pack_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pack_bar_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_pack_bar_lbl.add_theme_font_size_override("font_size", 13)
	_pack_bar_panel.visible = true
	_pack_bar_lbl.text = "Item Pack      %d / %d" % [ch.inventory.size(), MAX_PACK_CAPACITY]


# ==============================================================================
# 2. EQUIP — CURRENT EQUIPMENT SLOTS ONLY (Weapon, Armor, Unit 1..N, Mag)
# ==============================================================================
func _build_equip_tab(ch: PSZCharacterRecord, st: Dictionary, max_slots: int) -> void:
	if _editing_equip_slot.is_empty():
		_detail_title_lbl.text = "CURRENT EQUIPMENT"
		_detail_sub_lbl.text = "ATP %d  DFP %d  ATA %d  MST %d" % [int(st["atp"]), int(st["dfp"]), int(st["ata"]), int(st["mst"])]

		# 1. Weapon Slot
		var w := GameState.db.get_weapon(ch.equipped_weapon_id)
		var wname := str(w.get("name", ch.equipped_weapon_id))
		var wi: Dictionary = ch.equipped_weapon_instance
		var wel := str(wi.get("element", ch.weapon_element))
		var welv := int(wi.get("element_lv", ch.weapon_element_lv))
		var wel_str := (" | %s Lv%d" % [wel, welv]) if (wel != "None" and welv > 0) else ""
		var wrhs := "%s  ATP %d%s%s" % [str(w.get("category", "")), int(w.get("atp", 0)), (" +%d" % ch.weapon_grind) if ch.weapon_grind > 0 else "", wel_str]
		_add_pill_row("[E] Weapon", wname, wrhs, func():
			_editing_equip_slot = "weapon"
			_detail_idx = 0
			_refresh()
		)

		# 2. Armor / Frame Slot
		var a := GameState.db.get_armor(ch.equipped_armor_id)
		var aname := str(a.get("name", ch.equipped_armor_id))
		var arhs := "DFP %d  EVP %d  (%d Slots)" % [int(a.get("dfp", 0)), int(a.get("evp", 0)), max_slots]
		_add_pill_row("[E] Armor", aname, arhs, func():
			_editing_equip_slot = "armor"
			_detail_idx = 0
			_refresh()
		)
		if int(st.get("active_set_id", 0)) > 0:
			var sb: Dictionary = st.get("set_bonus", {})
			_add_stat_row("Set Bonus #%d" % int(st["active_set_id"]), "ATP+%d DFP+%d ATA+%d EVP+%d MST+%d" % [int(sb.get("atp", 0)), int(sb.get("dfp", 0)), int(sb.get("ata", 0)), int(sb.get("evp", 0)), int(sb.get("mst", 0))], PSZTheme.COL_TEXT_UP)

		# 3. Dynamic Armor Unit Slots (Unit 1 .. Unit N based on equipped Armor's slots!)
		for u_idx in range(max_slots):
			var slot_key := "unit_%d" % u_idx
			if u_idx < ch.equipped_units.size():
				var uid := str(ch.equipped_units[u_idx])
				var u := GameState.db.get_unit(uid)
				var uname := str(u.get("name", uid))
				var urhs := GameState.db.format_unit_effect_short(u)
				_add_pill_row("[E] Unit %d" % (u_idx + 1), uname, urhs, func():
					_editing_equip_slot = slot_key
					_detail_idx = 0
					_refresh()
				)
			else:
				_add_pill_row("Unit %d" % (u_idx + 1), "[ Empty Slot ]", "Select Unit ->", func():
					_editing_equip_slot = slot_key
					_detail_idx = 0
					_refresh()
				)

		# 4. Mag Slot
		var mag_tag := "[E] Mag" if ch.mag_equipped else "Mag"
		var mag_label := ("%s  (Lv.%d)" % [ch.mag_name, ch.mag_level]) if ch.mag_equipped else ("%s  (Unequipped)" % ch.mag_name)
		_add_pill_row(mag_tag, mag_label, "PB: %s  (Manage in Mags)" % ch.photon_blast, func():
			_section_idx = SECTIONS.find("Mags")
			_mag_view = "select"
			_detail_idx = 0
			_refresh()
		)
	else:
		# Slot Replacement Picker (filtered strictly to items matching the chosen slot!)
		if _editing_equip_slot == "weapon":
			_detail_title_lbl.text = "EQUIP WEAPON"
			var cur_w := GameState.db.get_weapon(ch.equipped_weapon_id)
			var cur_atp := int(cur_w.get("atp", 0))
			_detail_sub_lbl.text = "Current: %s (ATP %d)" % [str(cur_w.get("name", "")), cur_atp]
			var found := false
			for entry in ch.inventory:
				if str(entry.get("type", "")) != "weapon":
					continue
				found = true
				var wid := str(entry.get("id", ""))
				var w := GameState.db.get_weapon(wid)
				var inst_uid := str(entry.get("uid", ""))
				var is_eq := (not inst_uid.is_empty() and inst_uid == ch.equipped_weapon_uid) or (ch.equipped_weapon_uid.is_empty() and wid == ch.equipped_weapon_id)
				var chk_w := ch.can_equip_weapon(wid, GameState.db)
				var can_eq := bool(chk_w.get("ok", true))
				var nm := str(w.get("name", wid))
				var atp := int(w.get("atp", 0))
				var diff := atp - cur_atp
				var dstr := ("+%d" % diff) if diff > 0 else ("%d" % diff)
				var rhs := "ATP %d (%s)" % [atp, dstr]
				if not is_eq and not can_eq:
					rhs += " | " + str(chk_w.get("reason", "Locked"))
				var w_tag: String = "[E]" if is_eq else (str(w.get("category", "WPN")).substr(0, 7) if can_eq else "[X]")
				var w_entry: Dictionary = entry
				_add_pill_row(w_tag, nm, rhs, func():
					var eres := ch.equip_weapon_instance(w_entry, GameState.db)
					if not bool(eres.get("ok", false)):
						PSZAudioFX.play_ui_error(self)
						_status_lbl.text = "Cannot equip %s: %s" % [nm, str(eres.get("msg", "Locked"))]
						return
					GameState.save_characters()
					if _player != null: _player.sync_stats_from_record(true)
					_status_lbl.text = "Equipped %s" % nm
					_editing_equip_slot = ""
					_detail_idx = 0
					_refresh()
				)
			if not found:
				_add_stat_row("Weapons", "No other weapons in Item Pack.")

		elif _editing_equip_slot == "armor":
			_detail_title_lbl.text = "EQUIP ARMOR"
			var cur_a := GameState.db.get_armor(ch.equipped_armor_id)
			var cur_dfp := int(cur_a.get("dfp", 0))
			_detail_sub_lbl.text = "Current: %s (DFP %d)" % [str(cur_a.get("name", "")), cur_dfp]
			var found := false
			for entry in ch.inventory:
				if str(entry.get("type", "")) != "armor":
					continue
				found = true
				var aid := str(entry.get("id", ""))
				var a := GameState.db.get_armor(aid)
				var inst_uid := str(entry.get("uid", ""))
				var is_eq := (not inst_uid.is_empty() and inst_uid == ch.equipped_armor_uid) or (ch.equipped_armor_uid.is_empty() and aid == ch.equipped_armor_id)
				var chk_a := ch.can_equip_armor(aid, GameState.db)
				var can_eq_a := bool(chk_a.get("ok", true))
				var nm := str(a.get("name", aid))
				var dfp := int(a.get("dfp", 0))
				var diff := dfp - cur_dfp
				var dstr := ("+%d" % diff) if diff > 0 else ("%d" % diff)
				var new_max := int(entry.get("slots", a.get("slots", 1)))
				var rhs := "DFP %d (%s) | %d Slots" % [dfp, dstr, new_max]
				if not is_eq and not can_eq_a:
					rhs += " | " + str(chk_a.get("reason", "Locked"))
				var a_tag := "[E]" if is_eq else ("ARM" if can_eq_a else "[X]")
				var a_entry: Dictionary = entry
				_add_pill_row(a_tag, nm, rhs, func():
					var ares := ch.equip_armor_instance(a_entry, GameState.db)
					if not bool(ares.get("ok", false)):
						PSZAudioFX.play_ui_error(self)
						_status_lbl.text = "Cannot equip %s: %s" % [nm, str(ares.get("msg", "Locked"))]
						return
					while ch.equipped_units.size() > new_max:
						ch.equipped_units.pop_back()
					GameState.save_characters()
					if _player != null: _player.sync_stats_from_record(true)
					_status_lbl.text = "Equipped %s" % nm
					_editing_equip_slot = ""
					_detail_idx = 1
					_refresh()
				)
			if not found:
				_add_stat_row("Armor", "No other armor in Item Pack.")

		elif _editing_equip_slot.begins_with("unit_"):
			var u_idx := int(_editing_equip_slot.substr(5))
			_detail_title_lbl.text = "EQUIP UNIT %d" % (u_idx + 1)
			_detail_sub_lbl.text = "Choose unit for Armor Slot %d" % (u_idx + 1)
			if u_idx < ch.equipped_units.size():
				_add_pill_row("REMOVE", "[ Unequip Slot %d ]" % (u_idx + 1), "Clear slot", func():
					ch.equipped_units.remove_at(u_idx)
					GameState.save_characters()
					if _player != null: _player.sync_stats_from_record(true)
					_status_lbl.text = "Unequipped Unit %d" % (u_idx + 1)
					_editing_equip_slot = ""
					_detail_idx = 2 + u_idx
					_refresh()
				)
			var found := false
			for entry in ch.inventory:
				if str(entry.get("type", "")) != "unit":
					continue
				found = true
				var uid := str(entry.get("id", ""))
				var u := GameState.db.get_unit(uid)
				var nm := str(u.get("name", uid))
				var rhs := GameState.db.format_unit_effect_short(u)
				_add_pill_row("UNIT", nm, rhs, func():
					if u_idx < ch.equipped_units.size():
						ch.equipped_units[u_idx] = uid
					else:
						ch.equipped_units.append(uid)
					GameState.save_characters()
					if _player != null: _player.sync_stats_from_record(true)
					_status_lbl.text = "Equipped %s in Slot %d" % [nm, u_idx + 1]
					_editing_equip_slot = ""
					_detail_idx = 2 + u_idx
					_refresh()
				)
			if not found:
				_add_stat_row("Units", "No armor units in Item Pack (buy at Weapon Shop).")


# ==============================================================================
# 3. PALETTE — 6-SLOT HEXAGONAL ACTION PALETTE EDITOR (1:1 Retail DS)
# ==============================================================================
func _build_palette_tab(ch: PSZCharacterRecord) -> void:
	if _editing_palette_slot < 0:
		_detail_title_lbl.text = "SET ACTIONS"
		_detail_sub_lbl.text = "Front (A/B/Y) & Back (Hold R + A/B/Y)"
		for i in range(6):
			var slot_i := i
			var cur_aid := str(ch.action_palette[i])
			_add_pill_row(SLOT_LABELS[i], _palette_action_label(cur_aid), "Edit ->" if not cur_aid.is_empty() else "Empty ->", func():
				_editing_palette_slot = slot_i
				_detail_idx = 0
				_scroll.scroll_vertical = 0
				_refresh()
			, _get_hex_icon(cur_aid), cur_aid.is_empty())
	else:
		var slot_i := _editing_palette_slot
		_detail_title_lbl.text = "ACTION LIST  ->  %s" % SLOT_LABELS[slot_i].to_upper()
		_detail_sub_lbl.text = "Current: %s" % _palette_action_label(str(ch.action_palette[slot_i]))
		var choices: Array = []
		for aid in PSZPaletteRules.RETAIL_ACTION_ORDER:
			var chk := PSZPaletteRules.can_assign_action(aid, ch, GameState.db)
			var allowed := bool(chk.get("ok", false))
			var tag := "ACT"
			var rhs := ""
			if aid == "attack":
				rhs = "3-hit weapon combo (Hold: PA)"
			elif aid == "heavy":
				rhs = "Heavy strike (Hold: PA / Guard)"
			elif aid == "dodge":
				rhs = "10-frame evasive roll"
			elif aid.begins_with("tech_"):
				tag = "TECH"
				var t := GameState.db.get_technique(aid)
				var cap := GameState.db.get_class_max_tech_lv(ch.class_id, aid)
				var cur_lv := ch.get_tech_level(aid, GameState.db)
				if cap <= 0:
					rhs = "[Cannot use]"
				elif cur_lv <= 0:
					rhs = "Lv.0/%d | [Unlearned]" % cap
				else:
					rhs = "Lv.%d/%d | %d PP - %s" % [cur_lv, cap, int(t.get("pp_cost", 10)), str(t.get("element", "Tech"))]
			elif aid.ends_with("_trap"):
				tag = "TRAP"
				rhs = ("Held: x%d" % ch.get_item_qty(aid)) if allowed else "[CAST only]"
			else:
				tag = "ITEM"
				rhs = "Held: x%d" % ch.get_item_qty(aid)
			choices.append([tag, aid, rhs, allowed, str(chk.get("reason", ""))])

		# Retail editor commands (entries 29..30 of game_menu_text.bin sec 1)
		choices.append(["EDIT", "remove", "Clear this palette slot", true, ""])
		choices.append(["EDIT", "remove_all", "Clear all 6 palette slots", true, ""])

		for ch_row in choices:
			var aid: String = str(ch_row[1])
			var allowed: bool = bool(ch_row[3])
			var reason_txt: String = str(ch_row[4])
			var is_cur := (not aid in ["remove", "remove_all"]) and (str(ch.action_palette[slot_i]) == aid)
			var assign_cb := func():
				if not allowed:
					PSZAudioFX.play_ui_error(self)
					_status_lbl.text = "%s: %s" % [_palette_action_label(aid), reason_txt if not reason_txt.is_empty() else "Not available."]
					return
				if aid == "remove":
					ch.action_palette[slot_i] = ""
					_status_lbl.text = "%s cleared." % SLOT_LABELS[slot_i]
				elif aid == "remove_all":
					for si in range(ch.action_palette.size()):
						ch.action_palette[si] = ""
					_status_lbl.text = "All palette slots cleared."
				else:
					ch.action_palette[slot_i] = aid
					_status_lbl.text = "%s -> %s" % [SLOT_LABELS[slot_i], _palette_action_label(aid)]
				GameState.save_characters()
				_editing_palette_slot = -1
				_detail_idx = slot_i
				if _player != null:
					_player.stats_changed.emit()
				_refresh()
			var prefix := "[*] " if is_cur else ("" if allowed else "[X] ")
			_add_pill_row(prefix + str(ch_row[0]), _palette_action_label(aid), str(ch_row[2]), assign_cb, _get_hex_icon(aid), not allowed)


# ==============================================================================
# 4. MAGS — RETAIL DS SELECT MAG -> ACTION -> FEED ITEMS + LIVE STATS PANEL
# ==============================================================================
func _make_mag_feed_cb(ch: PSZCharacterRecord, item_id: String, consume_key: String) -> Callable:
	return func():
		var res := PSZMagEngine.feed_mag(ch, item_id, consume_key)
		_status_lbl.text = str(res.get("msg", ""))
		if bool(res.get("ok", false)):
			GameState.save_characters()
			if _player != null:
				_player.sync_stats_from_record(true)
		_refresh()


func _build_mags_tab(ch: PSZCharacterRecord) -> void:
	if _mag_stats_panel != null:
		_mag_stats_panel.visible = true

	if _mag_view == "select":
		_detail_title_lbl.text = "SELECT MAG"
		_detail_sub_lbl.text = "Choose a Mag to feed or equip"
		var eq_tag := "[E] MAG" if ch.mag_equipped else "MAG"
		_add_pill_row(eq_tag, ch.mag_name, "Lv.%d / 100" % ch.mag_level, func():
			_mag_view = "action"
			_detail_idx = 0
			_scroll.scroll_vertical = 0
			_refresh()
		)
		_add_stat_row("Mag Info", "A partner that enhances the abilities of its bearer. It eats items to grow.")

	elif _mag_view == "action":
		_detail_title_lbl.text = "MAG: %s" % ch.mag_name.to_upper()
		_detail_sub_lbl.text = "Lv.%d / 100  |  %s" % [ch.mag_level, "Equipped" if ch.mag_equipped else "Unequipped"]
		_add_pill_row("FEED", "Feed Items", "Raise Mag stats ->", func():
			_mag_view = "feed"
			_detail_idx = 0
			_scroll.scroll_vertical = 0
			_refresh()
		)
		var eq_lbl := "Remove" if ch.mag_equipped else "Equip"
		var eq_rhs := "Unequip from shoulder" if ch.mag_equipped else "Equip to shoulder"
		_add_pill_row("EQUIP", eq_lbl, eq_rhs, func():
			ch.mag_equipped = not ch.mag_equipped
			GameState.save_characters()
			if _player != null:
				_player.sync_stats_from_record(true)
			_status_lbl.text = ("Equipped %s" % ch.mag_name) if ch.mag_equipped else ("Removed %s" % ch.mag_name)
			_refresh()
		)

	else:
		# _mag_view == "feed"
		_detail_title_lbl.text = "FEED ITEMS  ->  %s" % ch.mag_name.to_upper()
		_detail_sub_lbl.text = "Lv.%d / 100" % ch.mag_level

		_cat_row.visible = true
		for c in _cat_row.get_children():
			_cat_row.remove_child(c)
			c.queue_free()
		for ci in range(MAG_FEED_CATS.size()):
			var b := Button.new()
			b.text = MAG_FEED_CATS[ci]
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 26)
			PSZTheme.style_tab_button(b, ci == _mag_feed_cat_idx)
			var cat_i := ci
			b.pressed.connect(func():
				_mag_feed_cat_idx = cat_i
				_detail_idx = 0
				_in_detail = true
				_scroll.scroll_vertical = 0
				PSZAudioFX.play_ui_cursor(self)
				_refresh()
			)
			_cat_row.add_child(b)

		var active_cat: String = str(MAG_FEED_CATS[_mag_feed_cat_idx])
		if active_cat == "Usable":
			var usable_feed := [
				["itm_monomate", "POW"],
				["itm_dimate", "POW+"],
				["itm_trimate", "POW++"],
				["itm_monofluid", "MIND"],
				["itm_difluid", "MIND+"],
				["itm_trifluid", "MIND++"],
				["itm_sol_atomizer", "HIT"],
				["itm_moon_atomizer", "HIT/MND"],
				["itm_star_atomizer", "ALL"],
				["itm_telepipe", "GUARD"],
			]
			for fd in usable_feed:
				var fid: String = str(fd[0])
				var qty := ch.get_item_qty(fid)
				if qty <= 0:
					continue
				var it := GameState.db.get_consumable(fid)
				var nm := str(it.get("name", fid))
				_add_pill_row(str(fd[1]), nm, "x%d" % qty, _make_mag_feed_cb(ch, fid, fid))
				_mag_feed_row_ids.append(fid)

		elif active_cat == "Weapon":
			var skipped_eq_wpn := false
			for entry in ch.inventory:
				if str(entry.get("type", "")) != "weapon":
					continue
				var wid := str(entry.get("id", ""))
				var uid := str(entry.get("uid", ""))
				if not ch.equipped_weapon_uid.is_empty():
					if uid == ch.equipped_weapon_uid:
						continue
				elif not skipped_eq_wpn and wid == ch.equipped_weapon_id:
					skipped_eq_wpn = true
					continue
				var w := GameState.db.get_weapon(wid)
				var g_val := int(entry.get("grind", 0))
				var nm := "%s%s" % [str(w.get("name", wid)), (" +%d" % g_val) if g_val > 0 else ""]
				var tag := str(w.get("category", "WPN")).substr(0, 7)
				var ckey := uid if not uid.is_empty() else wid
				_add_pill_row(tag, nm, "POW/HIT", _make_mag_feed_cb(ch, wid, ckey))
				_mag_feed_row_ids.append(wid)

		elif active_cat == "Armor":
			var skipped_eq_arm := false
			var eq_unit_uids := {}
			var eq_unit_counts := {}
			for u_entry in ch.equipped_units:
				if u_entry is Dictionary:
					var eu_uid := str(u_entry.get("uid", ""))
					var eu_id := str(u_entry.get("id", ""))
					if not eu_uid.is_empty():
						eq_unit_uids[eu_uid] = true
					elif not eu_id.is_empty():
						eq_unit_counts[eu_id] = int(eq_unit_counts.get(eu_id, 0)) + 1
				else:
					var eu_id := str(u_entry)
					if not eu_id.is_empty():
						eq_unit_counts[eu_id] = int(eq_unit_counts.get(eu_id, 0)) + 1

			for entry in ch.inventory:
				var itype := str(entry.get("type", ""))
				var iid := str(entry.get("id", ""))
				var uid := str(entry.get("uid", ""))
				if itype == "armor":
					if not ch.equipped_armor_uid.is_empty():
						if uid == ch.equipped_armor_uid:
							continue
					elif not skipped_eq_arm and iid == ch.equipped_armor_id:
						skipped_eq_arm = true
						continue
					var a := GameState.db.get_armor(iid)
					var g_val := int(entry.get("grind", 0))
					var nm := "%s%s" % [str(a.get("name", iid)), (" +%d" % g_val) if g_val > 0 else ""]
					var ckey := uid if not uid.is_empty() else iid
					_add_pill_row("ARM", nm, "GRD/MND", _make_mag_feed_cb(ch, iid, ckey))
					_mag_feed_row_ids.append(iid)
				elif itype == "unit":
					if not uid.is_empty() and eq_unit_uids.has(uid):
						continue
					if int(eq_unit_counts.get(iid, 0)) > 0:
						eq_unit_counts[iid] = int(eq_unit_counts[iid]) - 1
						continue
					var u := GameState.db.get_unit(iid)
					var nm := str(u.get("name", iid))
					var ckey := uid if not uid.is_empty() else iid
					_add_pill_row("UNIT", nm, "GRD/MND", _make_mag_feed_cb(ch, iid, ckey))
					_mag_feed_row_ids.append(iid)

		else:
			# "Special" — Rare Mag Souls
			var souls_order := [
				"itm_soniti_soul", "itm_rappy_soul", "itm_puyo_soul", "itm_femini_soul",
				"itm_radam_soul", "itm_arkharz_soul", "itm_lassi_soul", "itm_toppi_soul",
			]
			for sid in souls_order:
				var qty := ch.get_item_qty(sid)
				if qty <= 0:
					continue
				var it := GameState.db.get_consumable(sid)
				var nm := str(it.get("name", sid))
				var rname := str(PSZMagEngine.RARE_SOULS.get(sid, "Rare"))
				var rhs := ("-> %s" % rname) if ch.mag_level >= 60 else ("Lv.60+ (%s)" % rname)
				_add_pill_row("SOUL x%d" % qty, nm, rhs, _make_mag_feed_cb(ch, sid, sid), null, ch.mag_level < 60)
				_mag_feed_row_ids.append(sid)

		if _mag_feed_row_ids.is_empty():
			_add_stat_row(active_cat, "No feedable %s items in Item Pack." % active_cat.to_lower())

	var initial_preview := ""
	if _in_detail and _mag_view == "feed" and _detail_idx >= 0 and _detail_idx < _mag_feed_row_ids.size():
		initial_preview = _mag_feed_row_ids[_detail_idx]
	_rebuild_mag_stats_panel(ch, initial_preview)


func _rebuild_mag_stats_panel(ch: PSZCharacterRecord, preview_item_id: String = "") -> void:
	if _mag_stats_box == null or ch == null:
		return
	for c in _mag_stats_box.get_children():
		_mag_stats_box.remove_child(c)
		c.queue_free()

	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", PSZTheme.make_header_style(false))
	var bhb := HBoxContainer.new()
	bhb.add_theme_constant_override("separation", 6)
	banner.add_child(bhb)
	var bname := Label.new()
	bname.text = "%s%s" % ["[E] " if ch.mag_equipped else "", ch.mag_name]
	bname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bname.add_theme_color_override("font_color", PSZTheme.COL_TEXT_WHITE)
	bname.add_theme_font_size_override("font_size", 13)
	bhb.add_child(bname)
	var blv := Label.new()
	blv.text = "Lv.%d" % ch.mag_level
	blv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	blv.add_theme_color_override("font_color", PSZTheme.COL_TEXT_GOLD)
	blv.add_theme_font_size_override("font_size", 13)
	bhb.add_child(blv)
	_mag_stats_box.add_child(banner)

	var sum_hb := HBoxContainer.new()
	sum_hb.add_theme_constant_override("separation", 4)
	var syn_k := Label.new()
	syn_k.text = "PB Gauge"
	syn_k.add_theme_color_override("font_color", PSZTheme.COL_TEXT_LIGHT)
	syn_k.add_theme_font_size_override("font_size", 11)
	sum_hb.add_child(syn_k)
	var syn_v := Label.new()
	syn_v.text = "%d%%   |   Lv.%d / 100" % [int(ch.photon_gauge), ch.mag_level]
	syn_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	syn_v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	syn_v.add_theme_color_override("font_color", PSZTheme.COL_COBALT)
	syn_v.add_theme_font_size_override("font_size", 11)
	sum_hb.add_child(syn_v)
	_mag_stats_box.add_child(sum_hb)

	var g: Dictionary = ch.mag_feed_gauge
	var deltas: Dictionary = PSZMagEngine.get_feed_deltas(ch, preview_item_id) if not preview_item_id.is_empty() else {}
	var stat_defs := [
		["Power", ch.mag_pow, clampi(int(g.get("pow", 0)), 0, 99), int(deltas.get("pow", 0)), MAG_COL_POW],
		["Guard", ch.mag_guard, clampi(int(g.get("guard", 0)), 0, 99), int(deltas.get("guard", 0)), MAG_COL_GRD],
		["Hit", ch.mag_hit, clampi(int(g.get("hit", 0)), 0, 99), int(deltas.get("hit", 0)), MAG_COL_HIT],
		["Mind", ch.mag_mind, clampi(int(g.get("mind", 0)), 0, 99), int(deltas.get("mind", 0)), MAG_COL_MND],
	]

	for sd in stat_defs:
		var sname: String = str(sd[0])
		var sval: int = int(sd[1])
		var cur_g: int = int(sd[2])
		var dval: int = int(sd[3])
		var bcol: Color = sd[4]

		var sblock := VBoxContainer.new()
		sblock.add_theme_constant_override("separation", 2)

		var row_hb := HBoxContainer.new()
		row_hb.add_theme_constant_override("separation", 4)
		var slbl := Label.new()
		slbl.text = sname
		slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
		slbl.add_theme_font_size_override("font_size", 12)
		row_hb.add_child(slbl)

		var glbl := Label.new()
		if dval > 0 and ch.mag_level < 100:
			glbl.text = ("+%d%% LV UP!" % dval) if (cur_g + dval >= 100) else ("+%d%%" % dval)
			glbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_UP)
		else:
			glbl.text = "%d%%" % cur_g
			glbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_MUTED)
		glbl.add_theme_font_size_override("font_size", 10)
		row_hb.add_child(glbl)

		var vlbl := Label.new()
		vlbl.text = str(sval)
		vlbl.custom_minimum_size = Vector2(28, 0)
		vlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vlbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
		vlbl.add_theme_font_size_override("font_size", 13)
		row_hb.add_child(vlbl)
		sblock.add_child(row_hb)

		var bar_wrap := PanelContainer.new()
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.20, 0.24, 0.30, 1.0)
		bs.border_color = Color(0.08, 0.12, 0.18, 1.0)
		bs.set_border_width_all(1)
		bs.set_corner_radius_all(2)
		bs.content_margin_left = 1.0
		bs.content_margin_right = 1.0
		bs.content_margin_top = 1.0
		bs.content_margin_bottom = 1.0
		bar_wrap.add_theme_stylebox_override("panel", bs)
		bar_wrap.custom_minimum_size = Vector2(0, 10)

		var track := Control.new()
		track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		track.size_flags_vertical = Control.SIZE_EXPAND_FILL
		track.clip_contents = true
		bar_wrap.add_child(track)

		var cur_frac := clampf(float(cur_g) / 100.0, 0.0, 1.0)
		if cur_frac > 0.0:
			var fill := ColorRect.new()
			fill.anchor_left = 0.0
			fill.anchor_top = 0.0
			fill.anchor_bottom = 1.0
			fill.anchor_right = cur_frac
			fill.color = bcol
			track.add_child(fill)

		if dval > 0 and ch.mag_level < 100 and cur_frac < 1.0:
			var pfill := ColorRect.new()
			pfill.anchor_left = cur_frac
			pfill.anchor_top = 0.0
			pfill.anchor_bottom = 1.0
			pfill.anchor_right = clampf(float(cur_g + dval) / 100.0, cur_frac, 1.0)
			var light_c := bcol.lightened(0.45)
			light_c.a = 0.72
			pfill.color = light_c
			track.add_child(pfill)

		sblock.add_child(bar_wrap)
		_mag_stats_box.add_child(sblock)

	var div1 := ColorRect.new()
	div1.color = Color(0.384, 0.525, 0.659, 0.40)
	div1.custom_minimum_size = Vector2(0, 1)
	_mag_stats_box.add_child(div1)

	for meta_pair in [["Photon Blast", ch.photon_blast], ["Nature", ch.mag_nature]]:
		var mhb := HBoxContainer.new()
		var mk := Label.new()
		mk.text = str(meta_pair[0])
		mk.add_theme_color_override("font_color", PSZTheme.COL_TEXT_LIGHT)
		mk.add_theme_font_size_override("font_size", 11)
		mhb.add_child(mk)
		var mv := Label.new()
		mv.text = str(meta_pair[1])
		mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		mv.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
		mv.add_theme_font_size_override("font_size", 11)
		mhb.add_child(mv)
		_mag_stats_box.add_child(mhb)

	if bool(deltas.get("is_rare_soul", false)):
		var rlbl := Label.new()
		var can_r := bool(deltas.get("can_evolve_rare", false))
		rlbl.text = ("Evolves -> %s!" % str(deltas.get("rare_name", ""))) if can_r else ("Requires Lv.60+ (%s)" % str(deltas.get("rare_name", "")))
		rlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rlbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_UP if can_r else PSZTheme.COL_TEXT_DOWN)
		rlbl.add_theme_font_size_override("font_size", 11)
		_mag_stats_box.add_child(rlbl)

	var div2 := ColorRect.new()
	div2.color = Color(0.384, 0.525, 0.659, 0.40)
	div2.custom_minimum_size = Vector2(0, 1)
	_mag_stats_box.add_child(div2)

	var btitle := Label.new()
	btitle.text = "Stat Bonuses" if ch.mag_equipped else "Stat Bonuses (Unequipped)"
	btitle.add_theme_color_override("font_color", PSZTheme.COL_COBALT if ch.mag_equipped else PSZTheme.COL_TEXT_MUTED)
	btitle.add_theme_font_size_override("font_size", 11)
	_mag_stats_box.add_child(btitle)

	var bvals := Label.new()
	if ch.mag_equipped:
		bvals.text = "ATP +%d  DFP +%d\nATA +%d  MST +%d" % [ch.mag_pow, ch.mag_guard, ch.mag_hit, ch.mag_mind]
		bvals.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	else:
		bvals.text = "ATP +0  DFP +0\nATA +0  MST +0"
		bvals.add_theme_color_override("font_color", PSZTheme.COL_TEXT_MUTED)
	bvals.add_theme_font_size_override("font_size", 11)
	_mag_stats_box.add_child(bvals)


# ==============================================================================
# 5. STORY — MAIN STORY CAMPAIGN, VISUAL EVENT STATE & FLAG INSPECTOR
# ==============================================================================
func _build_story_tab(ch: PSZCharacterRecord) -> void:
	var st := QuestManager.get_story_tracker(ch)
	var snap := QuestManager.get_event_state_snapshot(ch)
	var race_name := str(snap.get("race_name", "Human"))
	var chap := int(st.get("chapter", 1))
	var ch_done := int(st.get("chapters_done", 0))
	var ch_tot := int(st.get("chapters_total", 7))
	var prog := int(snap.get("effective_progress", 1000))
	_detail_title_lbl.text = "STORY & EVENT TRACKER  (%s)" % race_name.to_upper()
	_detail_sub_lbl.text = "Prog %d (Ch.%d)  |  %d / %d Chapters" % [prog, chap, ch_done, ch_tot]

	_cat_row.visible = true
	for c in _cat_row.get_children():
		c.queue_free()
	for ci in range(STORY_CATS.size()):
		var b := Button.new()
		b.text = STORY_CATS[ci]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 26)
		PSZTheme.style_tab_button(b, ci == _story_cat_idx)
		var cat_i := ci
		b.pressed.connect(func():
			_story_cat_idx = cat_i
			_detail_idx = 0
			_in_detail = true
			_scroll.scroll_vertical = 0
			PSZAudioFX.play_ui_cursor(self)
			_refresh()
		)
		_cat_row.add_child(b)

	var active_tab: String = str(STORY_CATS[_story_cat_idx])
	match active_tab:
		"Campaign":
			_build_story_campaign_view(ch, st)
		"Event State":
			_build_story_event_state_view(ch, st, snap)
		"Flags":
			_build_story_flags_view(ch, snap)


func _build_story_campaign_view(ch: PSZCharacterRecord, st: Dictionary) -> void:
	_add_stat_row("NEXT STORY STEP", str(st.get("next_objective", "")), Color(0.72, 0.36, 0.02))
	var det_str := str(st.get("next_detail", ""))
	if not det_str.is_empty():
		_add_stat_row("Story Hint", det_str)

	if QuestManager.has_active_quest():
		var aq := QuestManager.active_quest
		var zname := str(GameState.db.get_area(str(aq.get("zone_code", "01"))).get("name", "Field"))
		_add_stat_row("Active Quest", "%s (%s)" % [str(aq.get("title", "")), zname], PSZTheme.COL_TEXT_UP)

	var steps: Array = st.get("steps", [])
	for step in steps:
		var done := bool(step.get("done", false))
		var unl := bool(step.get("unlocked", false))
		var is_next := bool(step.get("is_next", false))
		var sdet := str(step.get("detail", ""))
		var tag := "[OK]" if done else ("> NEXT" if is_next else ("[ ]" if unl else "[X]"))
		var rhs := "Cleared" if done else ("Current" if is_next else ("Open" if unl else "Locked"))
		_add_pill_row(tag, str(step.get("label", "")), rhs, func():
			_status_lbl.text = sdet
		, null, not done and not unl, sdet)

	var log_d := QuestManager.get_activity_log(ch)
	_add_pill_row("[STAMPS]", "Side Missions & Achievements Notebook ->", "%d / %d Stamped" % [int(log_d.get("done_count", 0)), int(log_d.get("total_count", 0))], func():
		_section_idx = SECTIONS.find("Achievements")
		_detail_idx = 0
		_scroll.scroll_vertical = 0
		_refresh()
	, null, false, "Browse Side Quests, Free Fields, City Activities, and Mastery Stamps with unlock hints.")

	if not det_str.is_empty():
		_pack_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_pack_bar_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_pack_bar_lbl.add_theme_font_size_override("font_size", 12)
		_pack_bar_lbl.text = "Hint: %s" % det_str
		_pack_bar_panel.visible = true


func _add_story_section_banner(title: String) -> void:
	var sh := PanelContainer.new()
	sh.add_theme_stylebox_override("panel", PSZTheme.make_header_style(false))
	var sh_l := Label.new()
	sh_l.text = title
	sh_l.add_theme_color_override("font_color", PSZTheme.COL_TEXT_WHITE)
	sh_l.add_theme_font_size_override("font_size", 12)
	sh.add_child(sh_l)
	_list_box.add_child(sh)


func _build_story_event_state_view(ch: PSZCharacterRecord, st: Dictionary, snap: Dictionary) -> void:
	var prog := int(snap.get("effective_progress", 1000))
	var raw_prog := int(snap.get("story_progress", prog))
	var chap := int(snap.get("chapter", 1))
	var pending_b: Dictionary = snap.get("pending_briefing", {})
	var trig_txt := "Ready at Guild Counter"
	var trig_col := PSZTheme.COL_TEXT_DARK
	if QuestManager.has_completed_quest():
		trig_txt = "REPORT READY: %s" % str(QuestManager.active_quest.get("title", "Quest"))
		trig_col = PSZTheme.COL_TEXT_UP
	elif QuestManager.has_active_quest():
		trig_txt = "ACTIVE: %s" % QuestManager.get_objective_text()
		trig_col = Color(0.10, 0.48, 0.78)
	elif not pending_b.is_empty():
		trig_txt = "MAYOR BRIEFING PENDING (Ch.%d: %s)" % [int(pending_b.get("chapter", 1)), str(pending_b.get("script", ""))]
		trig_col = Color(0.76, 0.38, 0.02)
	elif prog >= 8000:
		trig_txt = "Story Complete — Post-Game / Eternal Tower"
		trig_col = PSZTheme.COL_TEXT_UP

	_add_stat_row("Progress / Route", "Eff %d (Raw %d)  |  Ch.%d (%s)" % [prog, raw_prog, chap, str(snap.get("race_name", "Human"))])
	_add_stat_row("Next Trigger", trig_txt, trig_col)

	# 1. Visual 8-Step Story Chapter Timeline Strip (Ch.1 .. Ch.7 -> END)
	_add_story_section_banner("CAMPAIGN TIMELINE")
	var tl_frame := PanelContainer.new()
	var tl_style := StyleBoxFlat.new()
	tl_style.bg_color = Color(0.92, 0.95, 0.99, 0.96)
	tl_style.border_color = Color(0.42, 0.56, 0.72, 0.65)
	tl_style.set_border_width_all(1)
	tl_style.set_corner_radius_all(4)
	tl_style.content_margin_left = 6
	tl_style.content_margin_right = 6
	tl_style.content_margin_top = 6
	tl_style.content_margin_bottom = 6
	tl_frame.add_theme_stylebox_override("panel", tl_style)
	_list_box.add_child(tl_frame)

	var tl_row := HBoxContainer.new()
	tl_row.add_theme_constant_override("separation", 3)
	tl_frame.add_child(tl_row)

	var cnodes: Array = snap.get("chapter_nodes", [])
	for ni in range(cnodes.size()):
		var nd: Dictionary = cnodes[ni]
		var nst := str(nd.get("status", "locked"))
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cs := StyleBoxFlat.new()
		cs.set_border_width_all(1)
		cs.set_corner_radius_all(3)
		cs.content_margin_left = 2
		cs.content_margin_right = 2
		cs.content_margin_top = 4
		cs.content_margin_bottom = 4
		var state_tag := "LOCK"
		if nst == "done":
			cs.bg_color = Color(0.16, 0.56, 0.34, 1.0)
			cs.border_color = Color(0.10, 0.38, 0.22, 1.0)
			state_tag = "OK"
		elif nst == "active":
			cs.bg_color = Color(0.84, 0.54, 0.08, 1.0)
			cs.border_color = Color(0.58, 0.34, 0.02, 1.0)
			state_tag = "NOW"
		else:
			cs.bg_color = Color(0.32, 0.38, 0.46, 0.85)
			cs.border_color = Color(0.20, 0.25, 0.32, 0.90)
		chip.add_theme_stylebox_override("panel", cs)

		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 0)
		chip.add_child(cvb)
		var cl1 := Label.new()
		cl1.text = str(nd.get("short_label", ""))
		cl1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl1.add_theme_color_override("font_color", Color.WHITE)
		cl1.add_theme_font_size_override("font_size", 11)
		cvb.add_child(cl1)
		var cl2 := Label.new()
		cl2.text = state_tag
		cl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cl2.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 0.92))
		cl2.add_theme_font_size_override("font_size", 9)
		cvb.add_child(cl2)
		tl_row.add_child(chip)

	# 2. Party, NPC & Town Unlock States (Directly inspects Ogi Head vs Body, Sarisa, Sewer, etc.)
	_add_story_section_banner("WORLD & CHARACTER STATES  (DAIRON / PARTY TRIGGERS)")
	for ps_raw in snap.get("party_states", []):
		var ps: Dictionary = ps_raw
		var kind := str(ps.get("status_kind", "locked"))
		var badge := str(ps.get("badge", ""))
		var nm := str(ps.get("name", ""))
		var det := str(ps.get("detail", ""))
		var rhs := "Active in City" if bool(ps.get("in_city", false)) else ("Away / Partial" if kind in ["partial", "away"] else "Not in City")
		var muted := (kind == "locked")
		_add_pill_row("[%s]" % badge, nm, rhs, func():
			_status_lbl.text = "%s: %s" % [nm, det]
		, null, muted, det)

	# 3. Planetary Area Clear Grid (Flags 43..49 + Eternal Tower)
	_add_story_section_banner("PLANETARY AREA CLEARS  (STORY FLAGS 43-49)")
	var grid_wrap := PanelContainer.new()
	grid_wrap.add_theme_stylebox_override("panel", tl_style)
	_list_box.add_child(grid_wrap)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	grid_wrap.add_child(grid)

	for ac_raw in snap.get("area_clears", []):
		var ac: Dictionary = ac_raw
		var is_clr := bool(ac.get("cleared", false))
		var badge_p := PanelContainer.new()
		badge_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bs := StyleBoxFlat.new()
		bs.set_border_width_all(1)
		bs.set_corner_radius_all(3)
		bs.content_margin_left = 4
		bs.content_margin_right = 4
		bs.content_margin_top = 3
		bs.content_margin_bottom = 3
		if is_clr:
			bs.bg_color = Color(0.16, 0.56, 0.34, 1.0)
			bs.border_color = Color(0.10, 0.38, 0.22, 1.0)
		else:
			bs.bg_color = Color(0.32, 0.38, 0.46, 0.85)
			bs.border_color = Color(0.20, 0.25, 0.32, 0.90)
		badge_p.add_theme_stylebox_override("panel", bs)
		var bl := Label.new()
		bl.text = "%s  %s" % [str(ac.get("name", "")), "OK" if is_clr else "--"]
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.add_theme_color_override("font_color", Color.WHITE if is_clr else Color(0.86, 0.90, 0.95))
		bl.add_theme_font_size_override("font_size", 11)
		badge_p.add_child(bl)
		grid.add_child(badge_p)

	if not _row_hints.is_empty():
		_pack_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_pack_bar_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_pack_bar_lbl.add_theme_font_size_override("font_size", 12)
		_pack_bar_lbl.text = "State Detail: %s" % _row_hints[0]
		_pack_bar_panel.visible = true


func _build_story_flags_view(ch: PSZCharacterRecord, snap: Dictionary) -> void:
	_add_stat_row("story_progress (Raw)", str(int(snap.get("story_progress", 1000))))
	_add_stat_row("Effective Progress", "%d  (Chapter %d)" % [int(snap.get("effective_progress", 1000)), int(snap.get("chapter", 1))])
	var cq: Array = snap.get("cleared_quests", [])
	_add_stat_row("Cleared Quests", "%d cleared" % cq.size(), PSZTheme.COL_TEXT_UP if not cq.is_empty() else PSZTheme.COL_TEXT_DARK)

	_add_story_section_banner("STORY & EVENT FLAGS")
	for sf_raw in snap.get("story_flags", []):
		var sf: Dictionary = sf_raw
		var is_on := bool(sf.get("is_set", false))
		var fkey := str(sf.get("key", ""))
		var flbl := str(sf.get("label", ""))
		var fval := int(sf.get("value", 0))
		var hint_s := "%s (%s) = %d" % [fkey, flbl, fval]
		_add_pill_row("[ON]" if is_on else "[OFF]", flbl, "%s = %d" % [fkey, fval], func():
			_status_lbl.text = hint_s
		, null, not is_on, hint_s)

	if not cq.is_empty():
		_add_story_section_banner("CLEARED QUEST IDS")
		for qid_raw in cq:
			var qid := str(qid_raw)
			var q := GameState.db.get_quest(qid)
			var qt := str(q.get("title", qid))
			_add_pill_row("CLEAR", qt, qid, func():
				_status_lbl.text = "Cleared Quest: %s (%s)" % [qt, qid]
			, null, false, "%s (%s)" % [qt, qid])


# ==============================================================================
# 6. ACHIEVEMENTS — COMPLETION STAMP NOTEBOOK & SIDE MISSION HINTS
# ==============================================================================
func _build_achievements_tab(ch: PSZCharacterRecord) -> void:
	var log_d := QuestManager.get_activity_log(ch)
	var pct := float(log_d.get("pct", 0.0))
	var done_c := int(log_d.get("done_count", 0))
	var tot_c := int(log_d.get("total_count", 0))
	_detail_title_lbl.text = "ACTIVITY LOG  //  STAMPS  (%.1f%%)" % pct
	_detail_sub_lbl.text = "%d / %d Stamps Earned" % [done_c, tot_c]

	_cat_row.visible = true
	for c in _cat_row.get_children():
		c.queue_free()
	for ci in range(ACH_CATS.size()):
		var b := Button.new()
		b.text = ACH_CATS[ci]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 26)
		PSZTheme.style_tab_button(b, ci == _ach_cat_idx)
		var cat_i := ci
		b.pressed.connect(func():
			_ach_cat_idx = cat_i
			_detail_idx = 0
			_in_detail = true
			PSZAudioFX.play_ui_cursor(self)
			_refresh()
		)
		_cat_row.add_child(b)

	var active_cat: String = str(ACH_CATS[_ach_cat_idx])
	var first_hint := str(log_d.get("next_hint", ""))
	for cat in log_d.get("categories", []):
		var ckey := str(cat.get("key", ""))
		if active_cat != "All" and ckey != active_cat:
			continue
		var sh := PanelContainer.new()
		sh.add_theme_stylebox_override("panel", PSZTheme.make_header_style(false))
		var sh_l := Label.new()
		sh_l.text = "%s  (%d / %d)" % [str(cat.get("title", "")), int(cat.get("done", 0)), int(cat.get("total", 0))]
		sh_l.add_theme_color_override("font_color", PSZTheme.COL_TEXT_WHITE)
		sh_l.add_theme_font_size_override("font_size", 12)
		sh.add_child(sh_l)
		_list_box.add_child(sh)

		for stamp in cat.get("items", []):
			var done := bool(stamp.get("done", false))
			var unl := bool(stamp.get("unlocked", false))
			var shint := str(stamp.get("hint", ""))
			var tag := "[OK] DONE" if done else ("[ ] OPEN" if unl else "[X] LOCK")
			var rhs := "Stamped" if done else ("Open" if unl else "Locked")
			_add_pill_row(tag, str(stamp.get("title", "")), rhs, func():
				_status_lbl.text = shint
			, null, not done and not unl, shint)

	if not _row_hints.is_empty():
		var h0 := _row_hints[0] if not _row_hints[0].is_empty() else first_hint
		_pack_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_pack_bar_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_pack_bar_lbl.add_theme_font_size_override("font_size", 12)
		_pack_bar_lbl.text = "Hint: %s" % h0
		_pack_bar_panel.visible = true


# ==============================================================================
# 6. STATUS & 7. SYSTEM
# ==============================================================================
func _build_status_tab(ch: PSZCharacterRecord, st: Dictionary) -> void:
	var cls := GameState.db.get_class_info(ch.class_id)
	var mins := int(ch.play_time_seconds / 60.0)
	var secs := int(ch.play_time_seconds) % 60
	_detail_title_lbl.text = "CHARACTER STATUS"
	_detail_sub_lbl.text = "%s (%s %s)" % [str(cls.get("name", "")), str(cls.get("race", "")), str(cls.get("archetype", ""))]
	_add_stat_row("Name / Level", "%s   Lv.%d" % [ch.char_name, ch.level])
	_add_stat_row("EXP / To Next Lv", "%d / %d" % [ch.exp_points, int(st.get("next_exp", 70))])
	_add_stat_row("Meseta", "%d M" % ch.meseta)
	_add_stat_row("HP / PP", "%d/%d   |   %d/%d" % [ch.current_hp, int(st["max_hp"]), ch.current_pp, int(st["max_pp"])])
	_add_stat_row("ATP / DFP", "%d   |   %d" % [int(st["atp"]), int(st["dfp"])])
	_add_stat_row("ATA / EVP / MST", "%d   |   %d   |   %d" % [int(st["ata"]), int(st["evp"]), int(st["mst"])])
	var res: Dictionary = st.get("resists", {})
	_add_stat_row("Resists (F/I/L/Lt/Dk)", "%d / %d / %d / %d / %d" % [int(res.get("fire", 0)), int(res.get("ice", 0)), int(res.get("lightning", 0)), int(res.get("light", 0)), int(res.get("dark", 0))])
	_add_stat_row("Materials Used", "%d / %d  (HP:%d PP:%d P:%d G:%d H:%d S:%d M:%d)" % [
		ch.get_total_materials_used(), ch.get_material_cap(GameState.db),
		int(ch.materials_used.get("hp", 0)), int(ch.materials_used.get("pp", 0)),
		int(ch.materials_used.get("pow", 0)), int(ch.materials_used.get("guard", 0)),
		int(ch.materials_used.get("hit", 0)), int(ch.materials_used.get("swift", 0)), int(ch.materials_used.get("mind", 0))
	])
	if int(st.get("active_set_id", 0)) > 0:
		_add_stat_row("Active Set Bonus", "Set #%d Active" % int(st["active_set_id"]), PSZTheme.COL_TEXT_UP)
	_add_stat_row("Story / Quests", "Chapter %d   |   %d Quests Cleared" % [clampi(ch.get_effective_progress(GameState.db) / 1000, 1, 8), ch.cleared_quests.size()])
	_add_stat_row("Eternal Tower Best", "Floor %dF   |   Play Time %02d:%02d" % [ch.tower_best_floor, mins, secs])


func _build_system_tab() -> void:
	_detail_title_lbl.text = "SYSTEM"
	_detail_sub_lbl.text = "Save & Quit"
	_add_pill_row("SAVE", "Save", "Save your progress", func():
		GameState.save_characters()
		_status_lbl.text = "Game saved!"
	)
	if PSZModManager.has_any_pack():
		for pack in PSZModManager.get_packs():
			var pid := str(pack.get("id", ""))
			var pname := str(pack.get("name", pid))
			var on := PSZModManager.is_enabled(pid)
			_add_pill_row("[ON]" if on else "MOD", pname, "Enabled" if on else "Disabled", func():
				PSZModManager.set_enabled(pid, not PSZModManager.is_enabled(pid))
				PSZModManager.refresh_scene_3d_overrides(get_tree().root)
				_refresh()
			)
	_add_pill_row("CITY", "Return to Dairon City", "Save & warp to Plaza", func():
		QuestManager.reset_deployed_to_accepted()
		GameState.save_characters()
		close_menu()
		GameState.enter_area("00")
	)
	if not PSZAssetLoader.is_bundled_mode():
		var st: Dictionary = PSZAssetLoader.get_rom_status()
		var sha: String = str(st.get("sha256", ""))
		var sha_tag := "Exact Retail" if bool(st.get("exact_retail", false)) else ("SHA " + sha.substr(0, 8) if sha.length() >= 8 else "Imported")
		var cache_mb := float(int(st.get("cache_bytes", 0))) / 1048576.0
		_add_pill_row("ROM", "ROM: NTR-%s (%s)" % [str(st.get("game_code", "C24E")), sha_tag], "%d files (%.1f MB)" % [int(st.get("cache_files", 0)), cache_mb], func():
			_status_lbl.text = "ROM SHA-256: " + sha
		, null, true, "Inspect imported ROM status and extracted cache usage.")
		_add_pill_row("RESET", "Clear ROM Cache & Re-import", "Reset user://rom*", func():
			GameState.save_characters()
			PSZAssetLoader.clear_rom_and_cache()
			GameState.db.reload()
			close_menu()
			get_tree().change_scene_to_file("res://scenes/frontend/rom_setup.tscn")
		, null, false, "Delete the stored ROM and extracted cache, then open the ROM Setup screen.")
	_add_pill_row("QUIT", "Quit Game", "Save & return to Mode Select", func():
		GameState.save_characters()
		close_menu()
		get_tree().change_scene_to_file("res://scenes/frontend/mode_select.tscn")
	)
