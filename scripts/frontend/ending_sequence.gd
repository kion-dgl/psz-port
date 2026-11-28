extends Control
## Dual-Screen Ending & Staff Credits Sequence ported from retail DS C reference ov006.
## Displays the 17 authentic retail ending illustration scenes (ending_bgm_end01..17) behind
## the full 446-line retail staff credits roll accompanied by STRM_ENDING.wav (no spinning 3D model).

const CREDITS_PATH := "res://data/events/ending_credits.json"
const ENDING_TOTAL_S := 228.0
const LOGO_HOLD_S := 8.0
const MID_SCENE_HOLD_S := 12.8
const CROSSFADE_S := 1.2
const FINALE_START_S := 200.0

var shell: PSZDualScreen
var _scene_textures: Array[Texture2D] = []
var _scene_prev: TextureRect
var _scene_curr: TextureRect
var _finale_clip: Control
var _finale_pan_rect: TextureRect
var _credits_clip: Control
var _credits_vbox: VBoxContainer
var _scroll_y: float = 720.0
var _scroll_stop_y: float = -4000.0
var _scroll_speed: float = 34.0
var _elapsed: float = 0.0
var _cur_scene_idx: int = -1
var _fade_alpha: float = 1.0
var _fading: bool = false
var _credits_lines_loaded: int = 0
var _epilogue_overlay: PSZVNOverlay = null
var _epilogue_started: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	PSZTheme.apply(self)

	shell = PSZDualScreen.new()
	add_child(shell)
	shell.build(false)

	_load_ending_scenes()
	_build_scene_backdrop()
	_build_credits_roll()
	_build_controls()

	PSZAudioFX.create_bgm_player(self, PSZAudioFX.BGM_ENDING, GameState.bgm_volume)
	call_deferred("_recalc_scroll_bounds")


func _load_ending_scenes() -> void:
	_scene_textures.clear()
	for i in range(1, 18):
		var path := "res://assets/textures/ui_full/ending_bgm_end%02d.png" % i
		var tex := PSZAssetLoader.load_texture(path)
		if tex != null:
			_scene_textures.append(tex)


func _build_scene_backdrop() -> void:
	_scene_prev = TextureRect.new()
	_scene_prev.name = "EndingScenePrev"
	_scene_prev.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scene_prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_scene_prev.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_scene_prev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scene_prev.visible = false
	shell.top_overlay.add_child(_scene_prev)

	_scene_curr = TextureRect.new()
	_scene_curr.name = "EndingSceneCurr"
	_scene_curr.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scene_curr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_scene_curr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_scene_curr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.top_overlay.add_child(_scene_curr)

	_finale_clip = Control.new()
	_finale_clip.name = "EndingFinaleClip"
	_finale_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_finale_clip.clip_contents = true
	_finale_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finale_clip.visible = false
	shell.top_overlay.add_child(_finale_clip)

	_finale_pan_rect = TextureRect.new()
	_finale_pan_rect.name = "EndingFinalePan"
	_finale_pan_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_finale_pan_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_finale_pan_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _scene_textures.size() >= 17:
		_finale_pan_rect.texture = _scene_textures[16]
	_finale_clip.add_child(_finale_pan_rect)

	var scrim := ColorRect.new()
	scrim.name = "CreditsReadabilityScrim"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.01, 0.02, 0.06, 0.42)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.top_overlay.add_child(scrim)

	if not _scene_textures.is_empty():
		_cur_scene_idx = 0
		_scene_curr.texture = _scene_textures[0]
		_scene_curr.modulate.a = 1.0


func _is_section_header(line: String) -> bool:
	if line.is_empty() or line.begins_with("\""):
		return false
	return line == line.to_upper() and line.length() >= 3


func _make_credit_label(txt: String, font_sz: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.08, 0.96))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	return lbl


func _build_credits_roll() -> void:
	_credits_clip = Control.new()
	_credits_clip.name = "CreditsClip"
	_credits_clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	_credits_clip.clip_contents = true
	_credits_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.bottom_root.add_child(_credits_clip)

	_credits_vbox = VBoxContainer.new()
	_credits_vbox.name = "CreditsVBox"
	_credits_vbox.anchor_left = 0.0
	_credits_vbox.anchor_right = 1.0
	_credits_vbox.offset_left = 24.0
	_credits_vbox.offset_right = -24.0
	_credits_vbox.add_theme_constant_override("separation", 4)
	_credits_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits_clip.add_child(_credits_vbox)

	var raw_lines: Array[String] = ["PHANTASY STAR ZERO", "STAFF CREDITS", ""]
	var parsed: Variant = PSZAssetLoader.load_json(CREDITS_PATH)
	if parsed is Dictionary:
		for ln in (parsed as Dictionary).get("credits", []):
			raw_lines.append(str(ln))
	_credits_lines_loaded = raw_lines.size()
	raw_lines.append_array(["", "", "PHANTASY STAR ZERO  —  FIN", "", "THANK YOU FOR PLAYING!"])

	for line in raw_lines:
		if line.is_empty():
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(0.0, 16.0)
			sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_credits_vbox.add_child(sp)
			continue
		if line == "PHANTASY STAR ZERO" or line == "SEGA" or line.begins_with("PHANTASY STAR ZERO  —") or line == "THANK YOU FOR PLAYING!":
			_credits_vbox.add_child(_make_credit_label(line, 24, Color(1.0, 0.88, 0.42)))
		elif _is_section_header(line):
			_credits_vbox.add_child(_make_credit_label(line, 18, Color(0.55, 0.92, 1.0)))
		else:
			_credits_vbox.add_child(_make_credit_label(line, 16, Color(0.95, 0.97, 1.0)))


func _build_controls() -> void:
	var hint_lbl := Label.new()
	hint_lbl.anchor_left = 0.0
	hint_lbl.anchor_top = 1.0
	hint_lbl.anchor_bottom = 1.0
	hint_lbl.offset_left = 20.0
	hint_lbl.offset_top = -42.0
	hint_lbl.offset_right = 420.0
	hint_lbl.offset_bottom = -14.0
	hint_lbl.text = "[HOLD SPACE / ENTER] Fast-Forward   |   [ESC] Skip"
	hint_lbl.add_theme_font_size_override("font_size", 12)
	hint_lbl.add_theme_color_override("font_color", Color(0.75, 0.86, 0.96, 0.80))
	hint_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.03, 0.08, 0.9))
	hint_lbl.add_theme_constant_override("outline_size", 2)
	shell.bottom_root.add_child(hint_lbl)

	var ret_btn := Button.new()
	ret_btn.name = "ReturnToCityButton"
	ret_btn.anchor_left = 1.0
	ret_btn.anchor_right = 1.0
	ret_btn.anchor_top = 1.0
	ret_btn.anchor_bottom = 1.0
	ret_btn.offset_left = -200.0
	ret_btn.offset_right = -24.0
	ret_btn.offset_top = -64.0
	ret_btn.offset_bottom = -20.0
	ret_btn.text = "RETURN TO CITY"
	ret_btn.pressed.connect(_finish_to_city)
	shell.bottom_root.add_child(ret_btn)


func _recalc_scroll_bounds() -> void:
	if _credits_clip == null or _credits_vbox == null:
		return
	var view_h := maxf(320.0, _credits_clip.size.y)
	var content_h := _credits_vbox.get_combined_minimum_size().y
	_credits_vbox.size.y = content_h
	_scroll_y = view_h + 12.0
	_scroll_stop_y = -(content_h - view_h * 0.56)
	var travel := maxf(view_h, _scroll_y - _scroll_stop_y)
	_scroll_speed = travel / (ENDING_TOTAL_S - 6.0)
	_credits_vbox.position.y = _scroll_y


func _scene_index_for_time(t: float) -> int:
	if _scene_textures.is_empty():
		return -1
	if t < LOGO_HOLD_S:
		return 0
	if t >= FINALE_START_S and _scene_textures.size() >= 17:
		return 16
	var mid_idx := 1 + int(floor((t - LOGO_HOLD_S) / MID_SCENE_HOLD_S))
	return clampi(mid_idx, 0, mini(15, _scene_textures.size() - 1))


func _update_scene_visuals(delta: float) -> void:
	if _scene_textures.is_empty():
		return
	var target_idx := _scene_index_for_time(_elapsed)
	if target_idx != _cur_scene_idx and target_idx >= 0 and target_idx < _scene_textures.size():
		if _cur_scene_idx == 16:
			_finale_clip.visible = false
		if target_idx == 16:
			_scene_prev.texture = _scene_curr.texture
			_scene_prev.visible = true
			_scene_curr.visible = false
			_finale_clip.visible = true
			_finale_pan_rect.modulate.a = 0.0
		else:
			if _cur_scene_idx >= 0 and _cur_scene_idx < _scene_textures.size():
				_scene_prev.texture = _scene_textures[_cur_scene_idx]
				_scene_prev.visible = true
			_scene_curr.texture = _scene_textures[target_idx]
			_scene_curr.visible = true
			_scene_curr.modulate.a = 0.0
			_finale_clip.visible = false
		_cur_scene_idx = target_idx
		_fade_alpha = 0.0
		_fading = true

	if _fading:
		_fade_alpha = minf(1.0, _fade_alpha + delta / CROSSFADE_S)
		if _cur_scene_idx == 16:
			_finale_pan_rect.modulate.a = _fade_alpha
		else:
			_scene_curr.modulate.a = _fade_alpha
		if _fade_alpha >= 1.0:
			_fading = false
			_scene_prev.visible = false

	# Strict vertical pan across ending_bgm_end17 (sky & moon at top -> Dairon cast reunion at bottom)
	if _cur_scene_idx == 16 and _finale_clip != null and _finale_pan_rect != null:
		var cw := maxf(256.0, _finale_clip.size.x)
		var ch := maxf(192.0, _finale_clip.size.y)
		var pan_h := cw * (448.0 / 256.0)
		_finale_pan_rect.size = Vector2(cw, pan_h)
		var max_offset := maxf(0.0, pan_h - ch)
		var pan_t := clampf((_elapsed - FINALE_START_S) / maxf(1.0, ENDING_TOTAL_S - FINALE_START_S - 4.0), 0.0, 1.0)
		var eased := smoothstep(0.0, 1.0, pan_t)
		_finale_pan_rect.position = Vector2(0.0, -max_offset * eased)


func _physics_process(delta: float) -> void:
	var speed_mult := 3.5 if (Input.is_action_pressed("ui_accept") or Input.is_action_pressed("ds_a")) else 1.0
	var dt := delta * speed_mult
	_elapsed += dt
	_update_scene_visuals(dt)
	_scroll_y = maxf(_scroll_stop_y, _scroll_y - _scroll_speed * dt)
	if _credits_vbox != null:
		_credits_vbox.position.y = _scroll_y


func _finish_to_city() -> void:
	if _epilogue_started:
		return
	if bool(GameState.get_meta("pending_ending_epilogue", false)) and PSZVNOverlay.has_script("ending"):
		GameState.set_meta("pending_ending_epilogue", false)
		_epilogue_started = true
		_epilogue_overlay = PSZVNOverlay.new()
		shell.bottom_root.add_child(_epilogue_overlay)
		_epilogue_overlay.finished.connect(func(_sk: String):
			GameState.save_characters()
			GameState.enter_area("00")
		)
		_epilogue_overlay.play_script("ending", "CHAPTER 7  //  EPILOGUE")
		return
	GameState.enter_area("00")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_finish_to_city()
