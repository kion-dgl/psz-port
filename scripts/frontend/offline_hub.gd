extends Control
## Authentic Phantasy Star Zero Character Select Hub (titleseq_bgs_csel bright sky studio!).
## Supports 3 original DS cartridge slots + 5 extra non-canon slots, live animated 3D preview with emotes.

const SKY_BG_TEX := "res://assets/textures/ui/psz_menu_backdrop.png"

var shell: PSZDualScreen
var preview_pivot: Node3D
var _preview_avatar: PSZCharacterAvatar
var detail_label: RichTextLabel
var slot_container: VBoxContainer
var play_button: Button
var create_button: Button
var delete_button: Button

var _selected_slot: int = 0
var _slot_btns: Array[Button] = []
var _idle_phase: float = 0.0
var _confirming: bool = false


func _ready() -> void:
	PSZTheme.apply(self)
	GameState.db.ensure_loaded()
	shell = PSZDualScreen.new()
	add_child(shell)
	shell.build(true)

	# Authentic bright PSZ sky-blue cloud backdrop behind transparent 3D character showcase!
	var sky_tex := PSZAssetLoader.load_texture(SKY_BG_TEX)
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
	env.ambient_light_color = Color(0.95, 0.97, 1.0)
	env.ambient_light_energy = 1.25
	we.environment = env
	shell.top_viewport.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36.0, 26.0, 0.0)
	sun.light_energy = 1.3
	shell.top_viewport.add_child(sun)

	var cam := Camera3D.new()
	cam.position = Vector3(-0.35, 1.22, 3.15)
	cam.rotation_degrees = Vector3(-7.0, 0.0, 0.0)
	cam.fov = 38.0
	shell.top_viewport.add_child(cam)
	cam.current = true

	preview_pivot = Node3D.new()
	preview_pivot.position = Vector3(-1.12, 0.22, 0.0)
	shell.top_viewport.add_child(preview_pivot)

	# Left-Bottom Compact Character Profile Plate (clean retail DS layout, never crowds the 3D character!)
	var card := PanelContainer.new()
	card.position = Vector2(36, 488)
	card.size = Vector2(620, 178)
	card.add_theme_stylebox_override("panel", PSZTheme.make_window_style(0.92))
	shell.top_overlay.add_child(card)
	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 14)
	cm.add_theme_constant_override("margin_right", 14)
	cm.add_theme_constant_override("margin_top", 8)
	cm.add_theme_constant_override("margin_bottom", 8)
	card.add_child(cm)
	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 6)
	cm.add_child(cvb)

	var chdr_p := PanelContainer.new()
	chdr_p.add_theme_stylebox_override("panel", PSZTheme.make_chamfer_ribbon())
	cvb.add_child(chdr_p)
	var chdr := Label.new()
	chdr.text = "Character Data"
	PSZTheme.style_outlined_title(chdr, 15)
	chdr_p.add_child(chdr)

	var cinner := PanelContainer.new()
	cinner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cinner.add_theme_stylebox_override("panel", PSZTheme.make_inner_style())
	cvb.add_child(cinner)

	detail_label = RichTextLabel.new()
	detail_label.bbcode_enabled = true
	detail_label.add_theme_color_override("default_color", PSZTheme.COL_TEXT_DARK)
	detail_label.add_theme_font_size_override("normal_font_size", 13)
	cinner.add_child(detail_label)

	# Right-Docked Authentic PSZ "Select File" Chamfered Window
	var rpanel := PanelContainer.new()
	rpanel.anchor_left = 1.0
	rpanel.anchor_right = 1.0
	rpanel.anchor_top = 0.0
	rpanel.anchor_bottom = 1.0
	rpanel.offset_left = -568
	rpanel.offset_right = -32
	rpanel.offset_top = 56
	rpanel.offset_bottom = -56
	rpanel.add_theme_stylebox_override("panel", PSZTheme.make_window_style(0.94))
	shell.bottom_root.add_child(rpanel)

	var bm := MarginContainer.new()
	bm.set_anchors_preset(Control.PRESET_FULL_RECT)
	bm.add_theme_constant_override("margin_left", 16)
	bm.add_theme_constant_override("margin_right", 16)
	bm.add_theme_constant_override("margin_top", 12)
	bm.add_theme_constant_override("margin_bottom", 12)
	rpanel.add_child(bm)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	bm.add_child(vb)

	var hdr_p := PanelContainer.new()
	hdr_p.add_theme_stylebox_override("panel", PSZTheme.make_chamfer_ribbon())
	vb.add_child(hdr_p)
	var hdr := Label.new()
	hdr.text = "Select File"
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	PSZTheme.style_outlined_title(hdr, 20)
	hdr_p.add_child(hdr)

	var slot_box := PanelContainer.new()
	slot_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slot_box.add_theme_stylebox_override("panel", PSZTheme.make_inner_style())
	vb.add_child(slot_box)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	slot_box.add_child(scroll)

	slot_container = VBoxContainer.new()
	slot_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot_container.add_theme_constant_override("separation", 8)
	scroll.add_child(slot_container)

	# Two clean button rows so buttons never overflow or clip off the right edge!
	var brow1 := HBoxContainer.new()
	brow1.add_theme_constant_override("separation", 8)
	vb.add_child(brow1)

	play_button = Button.new()
	play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_button.custom_minimum_size = Vector2(0, 46)
	play_button.add_theme_font_size_override("font_size", 15)
	play_button.text = "SELECT CHARACTER"
	PSZTheme.style_primary_button(play_button)
	play_button.pressed.connect(_on_play_pressed)
	brow1.add_child(play_button)

	create_button = Button.new()
	create_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	create_button.custom_minimum_size = Vector2(0, 46)
	create_button.add_theme_font_size_override("font_size", 15)
	create_button.text = "CREATE NEW"
	create_button.pressed.connect(_on_create_pressed)
	brow1.add_child(create_button)

	var brow2 := HBoxContainer.new()
	brow2.add_theme_constant_override("separation", 8)
	vb.add_child(brow2)

	delete_button = Button.new()
	delete_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	delete_button.custom_minimum_size = Vector2(0, 38)
	delete_button.add_theme_font_size_override("font_size", 14)
	delete_button.text = "DELETE SLOT"
	delete_button.pressed.connect(_on_delete_pressed)
	brow2.add_child(delete_button)

	var back_btn := Button.new()
	back_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_btn.custom_minimum_size = Vector2(0, 38)
	back_btn.add_theme_font_size_override("font_size", 14)
	back_btn.text = "BACK TO TITLE"
	back_btn.pressed.connect(func():
		PSZAudioFX.play_ui_cancel(self)
		get_tree().change_scene_to_file("res://scenes/frontend/title_screen.tscn")
	)
	brow2.add_child(back_btn)

	_rebuild_slots()
	_select_slot(maxi(0, GameState.active_slot_index))
	PSZAudioFX.create_bgm_player(self, PSZAudioFX.BGM_MAINMENU, GameState.bgm_volume)


func _unhandled_input(event: InputEvent) -> void:
	if _confirming or event.is_echo():
		return
	if event.is_action_pressed("ui_up"):
		PSZAudioFX.play_ui_cursor(self)
		_select_slot((_selected_slot + GameState.MAX_CHARACTER_SLOTS - 1) % GameState.MAX_CHARACTER_SLOTS)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		PSZAudioFX.play_ui_cursor(self)
		_select_slot((_selected_slot + 1) % GameState.MAX_CHARACTER_SLOTS)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("ds_a"):
		if GameState.character_slots[_selected_slot] != null:
			_on_play_pressed()
		else:
			_on_create_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		PSZAudioFX.play_ui_cancel(self)
		get_tree().change_scene_to_file("res://scenes/frontend/title_screen.tscn")
		get_viewport().set_input_as_handled()


func _physics_process(delta: float) -> void:
	if preview_pivot == null:
		return
	# Gentle living studio presentation sway facing the camera (no manual rotate clutter)
	_idle_phase += delta
	preview_pivot.rotation.y = sin(_idle_phase * 0.55) * 0.24


func _rebuild_slots() -> void:
	for c in slot_container.get_children():
		c.queue_free()
	_slot_btns.clear()
	for i in range(GameState.MAX_CHARACTER_SLOTS):
		var rec := GameState.character_slots[i] as PSZCharacterRecord
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 62)
		btn.add_theme_font_size_override("font_size", 14)
		if rec == null:
			btn.text = "SLOT %d  —  [ EMPTY DATA ]" % (i + 1)
		else:
			var cls := GameState.db.get_class_info(rec.class_id)
			btn.text = "SLOT %d  —  %s   (%s  Lv.%d)\nMeseta: %d M  |  Mag: %s Lv.%d" % [
				i + 1, rec.char_name, str(cls.get("name", "HUmar")), rec.level, rec.meseta, rec.mag_name, rec.mag_level
			]
		var idx := i
		btn.pressed.connect(func(): _select_slot(idx))
		slot_container.add_child(btn)
		_slot_btns.append(btn)


func _select_slot(slot: int) -> void:
	_selected_slot = clampi(slot, 0, GameState.MAX_CHARACTER_SLOTS - 1)
	for i in range(_slot_btns.size()):
		PSZTheme.style_row_button(_slot_btns[i], i == _selected_slot)

	var rec := GameState.character_slots[_selected_slot] as PSZCharacterRecord
	for c in preview_pivot.get_children():
		c.queue_free()
	_preview_avatar = null

	if rec == null:
		detail_label.text = "[b]SLOT %d — EMPTY[/b]\n\nClick [b]CREATE NEW[/b] to build a Hunter, Ranger, or Force from all 14 Phantasy Star Zero classes!" % (_selected_slot + 1)
		play_button.disabled = true
		delete_button.disabled = true
		create_button.disabled = false
		PSZTheme.style_primary_button(create_button)
		create_button.grab_focus()
		return

	var cls := GameState.db.get_class_info(rec.class_id)
	var stats := rec.get_derived_stats(GameState.db)
	var wpn := GameState.db.get_weapon(rec.equipped_weapon_id)
	detail_label.text = "[b]%s[/b]\n%s (%s %s)\nLevel [b]%d[/b]   |   [b]%d M[/b]\n\nHP: [b]%d / %d[/b]\nPP: [b]%d / %d[/b]\nATP: [b]%d[/b]   DFP: [b]%d[/b]\nATA: [b]%d[/b]   EVP: [b]%d[/b]\nMST: [b]%d[/b]\n\nWeapon: [b]%s[/b]\nMag: [b]%s[/b] (Lv.%d)" % [
		rec.char_name, str(cls.get("name", "HUmar")), str(cls.get("race", "Human")), str(cls.get("archetype", "Hunter")),
		rec.level, rec.meseta, rec.current_hp, stats["max_hp"], rec.current_pp, stats["max_pp"],
		stats["atp"], stats["dfp"], stats["ata"], stats["evp"], stats["mst"],
		str(wpn.get("name", "Saber")), rec.mag_name, rec.mag_level,
	]

	_preview_avatar = PSZCharacterAvatar.new()
	preview_pivot.add_child(_preview_avatar)
	_preview_avatar.build_for_character(rec, GameState.db, true)
	_preview_avatar.play_emote("emote_hello")

	play_button.disabled = false
	delete_button.disabled = false
	create_button.disabled = true
	PSZTheme.style_primary_button(play_button)
	play_button.grab_focus()


func _on_play_pressed() -> void:
	if _confirming or GameState.character_slots[_selected_slot] == null:
		return
	_confirming = true
	PSZAudioFX.play_ui_confirm(self)
	GameState.active_slot_index = _selected_slot
	if _preview_avatar != null:
		_preview_avatar.play_emote("emote_yes")
		await get_tree().create_timer(0.45).timeout
	# Retail NDS order: Character Select -> Mode Select (Single Play / Multi-Play)
	get_tree().change_scene_to_file("res://scenes/frontend/mode_select.tscn")


func _on_create_pressed() -> void:
	GameState.creating_slot_index = _selected_slot
	get_tree().change_scene_to_file("res://scenes/charcreate/character_creator.tscn")


func _on_delete_pressed() -> void:
	GameState.character_slots[_selected_slot] = null
	GameState.save_characters()
	_rebuild_slots()
	_select_slot(_selected_slot)
