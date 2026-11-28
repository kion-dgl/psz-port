extends Control
## Authentic Phantasy Star Zero Mode Select (ov002) styled after PSZ's bright sky-blue studio
## with a live animated 3D preview of the active character before entering Dairon City!

const SKY_BG_TEX := "res://assets/textures/ui/titleseq_bgs_csel.png"
const ASSET_CREDIT := {"extracted": 0.15, "converted": 0.85, "ported": 0.85, "verified": 1.0}
const CONTENT_CREDIT := {"in_progress": 0.25, "ported": 0.85, "verified": 1.0}
const CODE_CREDIT := {"in_progress": 0.25, "ported": 0.85, "verified": 1.0}

var shell: PSZDualScreen
var preview_pivot: Node3D
var _preview_avatar: PSZCharacterAvatar
var _idle_phase: float = 0.0
var _launching: bool = false

var summary_label: Label
var playtest_label: Label
var single_button: Button
var multi_button: Button
var tracker_button: Button


func _ready() -> void:
	PSZTheme.apply(self)
	GameState.db.ensure_loaded()
	shell = PSZDualScreen.new()
	add_child(shell)
	shell.build(true)

	# Authentic bright PSZ sky-blue cloud horizon backdrop behind transparent 3D showcase
	var bg_tex := PSZAssetLoader.load_texture(SKY_BG_TEX)
	if bg_tex != null:
		var bg := TextureRect.new()
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.texture = bg_tex
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		shell.top_root.add_child(bg)
		shell.top_root.move_child(bg, 0)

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
	preview_pivot.position = Vector3(-1.35, 0.0, 0.0)
	shell.top_viewport.add_child(preview_pivot)

	var ch := GameState.get_active_character()
	if ch != null:
		_preview_avatar = PSZCharacterAvatar.new()
		preview_pivot.add_child(_preview_avatar)
		_preview_avatar.build_for_character(ch, GameState.db, true)
		_preview_avatar.play_emote("emote_hello")

	# Right-Docked Mode Select Window (keeps the left half open for the 3D character showcase!)
	var card := PanelContainer.new()
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.anchor_top = 0.0
	card.anchor_bottom = 1.0
	card.offset_left = -640
	card.offset_right = -28
	card.offset_top = 36
	card.offset_bottom = -36
	card.add_theme_stylebox_override("panel", PSZTheme.make_window_style())
	shell.bottom_root.add_child(card)
	PSZTheme.attach_scanlines(card)

	var cm := MarginContainer.new()
	cm.set_anchors_preset(Control.PRESET_FULL_RECT)
	cm.add_theme_constant_override("margin_left", 24)
	cm.add_theme_constant_override("margin_right", 24)
	cm.add_theme_constant_override("margin_top", 20)
	cm.add_theme_constant_override("margin_bottom", 20)
	card.add_child(cm)

	var bot_vb := VBoxContainer.new()
	bot_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_vb.add_theme_constant_override("separation", 13)
	cm.add_child(bot_vb)

	var hdr_p := PanelContainer.new()
	hdr_p.add_theme_stylebox_override("panel", PSZTheme.make_header_style(true))
	bot_vb.add_child(hdr_p)
	var hdr := Label.new()
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_theme_color_override("font_color", PSZTheme.COL_TEXT_WHITE)
	hdr.add_theme_font_size_override("font_size", 21)
	hdr.text = "PHANTASY STAR ZERO  —  MODE SELECT"
	hdr_p.add_child(hdr)

	var info_p := PanelContainer.new()
	info_p.add_theme_stylebox_override("panel", PSZTheme.make_inset_style())
	bot_vb.add_child(info_p)
	var ivb := VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 4)
	info_p.add_child(ivb)

	var sub := Label.new()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	sub.add_theme_font_size_override("font_size", 15)
	if ch != null:
		var cls := GameState.db.get_class_info(ch.class_id)
		sub.text = "Active Hunter: %s (%s  Lv.%d)" % [
			ch.char_name, str(cls.get("name", "HUmar")), ch.level
		]
	else:
		sub.text = "Select a play mode  |  Widescreen 1280x720 (F2 for DS Dual-Screen)"
	ivb.add_child(sub)

	summary_label = Label.new()
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_label.add_theme_color_override("font_color", PSZTheme.COL_COBALT)
	summary_label.add_theme_font_size_override("font_size", 13)
	ivb.add_child(summary_label)

	playtest_label = Label.new()
	playtest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	playtest_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	playtest_label.add_theme_color_override("font_color", Color(0.72, 0.36, 0.02))
	playtest_label.add_theme_font_size_override("font_size", 13)
	ivb.add_child(playtest_label)

	single_button = Button.new()
	single_button.custom_minimum_size = Vector2(0, 62)
	single_button.add_theme_font_size_override("font_size", 18)
	single_button.text = "STORY  /  SINGLE PLAY"
	PSZTheme.style_primary_button(single_button)
	single_button.pressed.connect(_on_single_pressed)
	bot_vb.add_child(single_button)

	multi_button = Button.new()
	multi_button.custom_minimum_size = Vector2(0, 58)
	multi_button.add_theme_font_size_override("font_size", 17)
	multi_button.text = "MULTI-PLAY  (PLAY ALONE / FREE FIELD LOBBY)"
	multi_button.disabled = not GameState.can_select_online()
	multi_button.focus_mode = Control.FOCUS_NONE if multi_button.disabled else Control.FOCUS_ALL
	multi_button.pressed.connect(_on_multi_pressed)
	bot_vb.add_child(multi_button)

	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 10)
	bot_vb.add_child(util_row)

	var char_btn := Button.new()
	char_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	char_btn.custom_minimum_size = Vector2(0, 44)
	char_btn.add_theme_font_size_override("font_size", 14)
	char_btn.text = "CHANGE CHARACTER"
	char_btn.pressed.connect(func():
		PSZAudioFX.play_ui_cancel(self)
		get_tree().change_scene_to_file("res://scenes/frontend/offline_hub.tscn")
	)
	util_row.add_child(char_btn)

	tracker_button = Button.new()
	tracker_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tracker_button.custom_minimum_size = Vector2(0, 44)
	tracker_button.add_theme_font_size_override("font_size", 14)
	tracker_button.text = "PORT PROGRESS TRACKER"
	tracker_button.pressed.connect(_on_tracker_pressed)
	util_row.add_child(tracker_button)

	single_button.grab_focus()
	_update_manifest_banner()
	PSZAudioFX.create_bgm_player(self, PSZAudioFX.BGM_MAINMENU, GameState.bgm_volume)


func _physics_process(delta: float) -> void:
	if preview_pivot == null:
		return
	_idle_phase += delta
	preview_pivot.rotation.y = sin(_idle_phase * 0.55) * 0.24


func _update_manifest_banner() -> void:
	var m := GameState.load_port_manifest()
	if m.is_empty():
		summary_label.text = "Port Tracker: run tools/generate_manifest.py"
		return
	var a_tot := 0; var a_cr := 0.0
	for d in m.get("data_files", []):
		if d.get("scope", "offline") == "offline":
			a_tot += 1; a_cr += ASSET_CREDIT.get(d.get("status", "todo"), 0.0)
	var c_tot := 0; var c_cr := 0.0
	for arr in m.get("content", {}).values():
		for item in arr:
			if item.get("scope", "offline") == "offline":
				c_tot += 1; c_cr += CONTENT_CREDIT.get(item.get("status", "todo"), 0.0)
	var l_tot := 0; var l_cr := 0.0
	for u in m.get("units", []):
		if u.get("scope", "offline") == "offline":
			var lines: int = int(u.get("lines", 0))
			l_tot += lines; l_cr += float(lines) * CODE_CREDIT.get(u.get("status", "todo"), 0.0)
	var a_pct := (a_cr / float(a_tot) * 100.0) if a_tot > 0 else 0.0
	var c_pct := (c_cr / float(c_tot) * 100.0) if c_tot > 0 else 0.0
	var u_pct := (l_cr / float(l_tot) * 100.0) if l_tot > 0 else 0.0
	var overall := a_pct * 0.30 + c_pct * 0.25 + u_pct * 0.45
	summary_label.text = "Offline Port: %.2f%%  (Assets %.1f%% | Content %.1f%% | Code %.1f%%)" % [overall, a_pct, c_pct, u_pct]
	_update_playtest_banner()


func _update_playtest_banner() -> void:
	if playtest_label == null:
		return
	var ch := GameState.get_active_character()
	if ch == null:
		for slot_rec in GameState.character_slots:
			if slot_rec is PSZCharacterRecord:
				ch = slot_rec as PSZCharacterRecord
				break
	if ch == null:
		playtest_label.text = "100% Playtest Tracker: 0.0%  |  Next: Create a character in Single Play"
		return
	var st := QuestManager.get_story_tracker(ch)
	var log_d := QuestManager.get_activity_log(ch)
	playtest_label.text = "Story (%s Ch.%d, %d/%d): Next -> %s  |  Stamps: %d/%d" % [
		ch.char_name,
		int(st.get("chapter", 1)),
		int(st.get("chapters_done", 0)),
		int(st.get("chapters_total", 7)),
		str(st.get("next_objective", "")),
		int(log_d.get("done_count", 0)),
		int(log_d.get("total_count", 0)),
	]


func _on_single_pressed() -> void:
	if _launching:
		return
	_launching = true
	PSZAudioFX.play_ui_confirm(self)
	if _preview_avatar != null:
		_preview_avatar.play_emote("emote_yes")
		await get_tree().create_timer(0.35).timeout
	GameState.select_single_play()
	GameState.ensure_default_character()
	GameState.enter_area("00")


func _on_multi_pressed() -> void:
	if _launching:
		return
	_launching = true
	PSZAudioFX.play_ui_confirm(self)
	if _preview_avatar != null:
		_preview_avatar.play_emote("emote_yes")
		await get_tree().create_timer(0.35).timeout
	GameState.select_multi_play()
	GameState.ensure_default_character()
	GameState.enter_area("00")


func _on_tracker_pressed() -> void:
	PSZAudioFX.play_ui_confirm(self)
	get_tree().change_scene_to_file("res://scenes/frontend/port_tracker_view.tscn")
