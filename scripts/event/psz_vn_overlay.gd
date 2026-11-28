class_name PSZVNOverlay
extends Control
## 1:1 Phantasy Star Zero Visual Novel & City NPC Dialog Interpreter (ov017 + .zbb bytecode).
## Executes authentic decoded ROM scripts from res://data/events/vn_scripts.json:
##   - Authentic full-color ROM backgrounds (bg_b00..bg_b54.png) & HD mod overrides
##   - Uncropped framed Event CGs (ev_e01..ev_e45.png) with pan, fade & screen-shake opcodes
##   - Decoded anime character bust portraits (portraits/c01..c32) in Left / Right / Center slots
##   - Authentic SDAT BGM tracks, speaker names, <p_name> substitution & <p> pagination
##   - Real ZBB control flow: IF/THEN, LABEL, GOTO, GOSUB/RETURN, WHILE/WEND, CHOICE menus,
##     PROGRESS, SAVE_FLAG, SEX, RACE, JOB, and chained CALL_EVENT / OP_43 story cutscenes.

signal finished(script_key: String)

const VN_DATA_PATH := "res://data/events/vn_scripts.json"
const PORTRAIT_DIR := "res://assets/textures/events/portraits"
const BG_DIR := "res://assets/textures/events"

## 1:1 ROM sound_data_bgm.sdat symbol index -> MP3 resource mapping for @PLAY_BGM(id)
const VN_BGM_TRACKS := {
	0: "res://assets/audio/bgm/seq_bgm_main.mp3",
	1: "res://assets/audio/bgm/seq_bgm_light_hero1.mp3",
	2: "res://assets/audio/bgm/seq_bgm_light_hero2.mp3",
	3: "res://assets/audio/bgm/seq_bgm_light_sarisa.mp3",
	4: "res://assets/audio/bgm/seq_bgm_light_lerve.mp3",
	5: "res://assets/audio/bgm/seq_bgm_light_mb.mp3",
	6: "res://assets/audio/bgm/seq_bgm_light_resistance.mp3",
	7: "res://assets/audio/bgm/seq_bgm_light_general.mp3",
	8: "res://assets/audio/bgm/seq_bgm_event_sortie.mp3",
	9: "res://assets/audio/bgm/seq_bgm_event_relief.mp3",
	10: "res://assets/audio/bgm/seq_bgm_event_avoidance.mp3",
	11: "res://assets/audio/bgm/seq_bgm_event_brave.mp3",
	12: "res://assets/audio/bgm/seq_bgm_city.mp3",
	13: "res://assets/audio/bgm/seq_bgm_city_counter.mp3",
	14: "res://assets/audio/bgm/seq_bgm_city_gate.mp3",
	15: "res://assets/audio/bgm/seq_bgm_dragon.mp3",
	16: "res://assets/audio/bgm/seq_bgm_octopus.mp3",
	17: "res://assets/audio/bgm/seq_bgm_robot1.mp3",
	18: "res://assets/audio/bgm/seq_bgm_robot2.mp3",
	19: "res://assets/audio/bgm/seq_bgm_df_a.mp3",
	20: "res://assets/audio/bgm/seq_bgm_df_b.mp3",
	21: "res://assets/audio/bgm/seq_bgm_chara.mp3",
	22: "res://assets/audio/bgm/seq_bgm_shop.mp3",
	23: "res://assets/audio/bgm/seq_bgm_mainmenu.mp3",
	24: "res://assets/audio/bgm/seq_bgm_stageclear.mp3",
	25: "res://assets/audio/bgm/seq_bgm_city_event.mp3",
	26: "res://assets/audio/bgm/seq_bgm_city_gate_event.mp3",
	27: "res://assets/audio/bgm/seq_bgm_boss.mp3",
	28: "res://assets/audio/bgm/seq_bgm_light_hero3.mp3",
	29: "res://assets/audio/bgm/seq_bgm_underground.mp3",
	30: "res://assets/audio/bgm/seq_bgm_title.mp3",
}

const DEFAULT_ZBB_VARS := {
	"NORMAL": 0,
	"LAUGH": 1,
	"SERIOUS": 2,
	"BLUSH": 3,
	"SURPRISE": 4,
	"PERPLEX": 5,
	"ANGRY": 6,
	"SAD": 7,
	"SHOUT": 8,
}

const SNOW_BG_IDS: Array[int] = [20, 21, 22, 24, 25]
const SNOW_CG_IDS: Array[int] = [1, 6, 14, 15, 20, 21, 22]


class _VNWeatherLayer extends Control:
	var mode: String = "none"
	var intensity: float = 0.0
	var _render_mode: String = "snow"
	var _time: float = 0.0
	var _flakes: Array[Dictionary] = []

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		var rng := RandomNumberGenerator.new()
		rng.seed = 20081225
		for i in range(96):
			var depth := 0 if i < 40 else (1 if i < 76 else 2)
			var rad := rng.randf_range(1.4, 2.4) if depth == 0 else (rng.randf_range(2.6, 4.0) if depth == 1 else rng.randf_range(4.4, 6.4))
			var vy := rng.randf_range(0.05, 0.09) if depth == 0 else (rng.randf_range(0.09, 0.14) if depth == 1 else rng.randf_range(0.14, 0.21))
			var vx := rng.randf_range(-0.015, 0.025) if depth == 0 else (rng.randf_range(-0.018, 0.032) if depth == 1 else rng.randf_range(-0.022, 0.040))
			var sway_amp := rng.randf_range(0.008, 0.016) if depth == 0 else (rng.randf_range(0.012, 0.024) if depth == 1 else rng.randf_range(0.018, 0.034))
			var alpha := rng.randf_range(0.32, 0.55) if depth == 0 else (rng.randf_range(0.55, 0.78) if depth == 1 else rng.randf_range(0.68, 0.92))
			_flakes.append({
				"x": rng.randf(),
				"y": rng.randf(),
				"radius": rad,
				"vy": vy,
				"vx": vx,
				"phase": rng.randf_range(0.0, TAU),
				"sway_amp": sway_amp,
				"sway_freq": rng.randf_range(0.9, 2.1),
				"alpha": alpha,
			})

	func set_weather(new_mode: String, immediate: bool = false) -> void:
		mode = new_mode
		if mode != "none":
			_render_mode = mode
		if immediate:
			intensity = 1.0 if mode != "none" else 0.0
			visible = (mode != "none")
		else:
			if mode != "none":
				visible = true
			elif intensity <= 0.01:
				visible = false
		queue_redraw()

	func step_weather(delta: float) -> void:
		var target_int := 1.0 if mode != "none" else 0.0
		intensity = move_toward(intensity, target_int, delta * 2.2)
		if mode == "none" and intensity <= 0.01:
			intensity = 0.0
			visible = false
			return
		visible = true
		_time += delta
		var is_rain := (_render_mode == "rain")
		var y_mult := 6.5 if is_rain else 1.0
		var x_bias := -0.18 if is_rain else 0.018
		for f in _flakes:
			var ny := float(f["y"]) + float(f["vy"]) * y_mult * delta
			var sway := 0.0 if is_rain else sin(_time * float(f["sway_freq"]) + float(f["phase"])) * float(f["sway_amp"]) * delta
			var nx := float(f["x"]) + (float(f["vx"]) + x_bias) * delta + sway
			if ny > 1.04:
				ny -= 1.08
			elif ny < -0.04:
				ny += 1.08
			if nx > 1.04:
				nx -= 1.08
			elif nx < -0.04:
				nx += 1.08
			f["x"] = nx
			f["y"] = ny
		queue_redraw()

	func _draw() -> void:
		if intensity <= 0.01:
			return
		var sz := size
		if sz.x <= 1.0 or sz.y <= 1.0:
			return
		if _render_mode == "rain":
			for f in _flakes:
				var p0 := Vector2(float(f["x"]) * sz.x, float(f["y"]) * sz.y)
				var len_scale := float(f["radius"]) * 6.5
				var p1 := p0 + Vector2(-0.22 * len_scale, len_scale)
				var a := float(f["alpha"]) * 0.55 * intensity
				draw_line(p0, p1, Color(0.75, 0.88, 1.0, a), 1.4, true)
		else:
			for f in _flakes:
				var pos := Vector2(float(f["x"]) * sz.x, float(f["y"]) * sz.y)
				var rad := float(f["radius"])
				var a := float(f["alpha"]) * intensity
				draw_circle(pos, rad * 1.75, Color(0.88, 0.95, 1.0, a * 0.28))
				draw_circle(pos, rad, Color(0.97, 0.99, 1.0, a * 0.88))

static var _vn_cache: Dictionary = {}

# UI Widgets
var _backdrop: ColorRect
var _stage_root: Control
var _bg_prev: TextureRect
var _bg_rect: TextureRect
var _cg_backdrop: TextureRect
var _cg_frame: PanelContainer
var _cg_rect: TextureRect
var _weather_layer: _VNWeatherLayer
var _fade_rect: ColorRect
var _portrait_left: TextureRect
var _portrait_center: TextureRect
var _portrait_right: TextureRect
var _portrait_shadows: Array[TextureRect] = []
var _tag_lbl: Label
var _speaker_panel: PanelContainer
var _speaker_lbl: Label
var _text_lbl: Label
var _page_lbl: Label
var _choice_box: VBoxContainer
var _next_btn: Button
var _skip_btn: Button
var _hd_btn: Button
var _bgm_player: AudioStreamPlayer
var _paused_parent_bgm: AudioStreamPlayer
var _paused_parent_bgms: Array[AudioStreamPlayer] = []

var _cur_bg_id: int = -1
var _cur_cg_id: int = -1
var _slot_expr_ids: Array[int] = [0, 0, 0]
var _weather_mode: String = "none"
var _weather_explicit_off: bool = false

# Animation & Effect State
var _shake_strength: float = 0.0
var _shake_continuous: bool = false
var _typewriter_chars: float = 0.0
var _typewriter_active: bool = false
var _bg_tween: Tween
var _fade_tween: Tween
var _cg_pan_tween: Tween
var _slot_tweens: Array[Tween] = [null, null, null]

# VM State
var _script_key: String = ""
var _code: Array = []
var _labels: Dictionary = {}
var _text_bank: Array = []
var _pc: int = 0
var _vars: Dictionary = {}
var _call_stack: Array[int] = []
var _while_stack: Array = []
var _pages: Array[String] = []
var _page_idx: int = 0
var _waiting_say: bool = false
var _waiting_choice: bool = false
var _choice_buttons: Array[Button] = []
var _choice_sel: int = 0
var _slot_char_ids: Array[int] = [-1, -1, -1]  # [Left, Right, Center]
var _pending_chain_event: String = ""
var _last_speaker_id: int = -1
var _script_regs: Dictionary = {}
var _replay_mode: bool = false
var _replay_flags: Dictionary = {}
var last_script_key: String = ""
var last_script_flags: Dictionary = {}


static func _ensure_vn_data() -> Dictionary:
	if not _vn_cache.is_empty():
		return _vn_cache
	var parsed: Variant = PSZAssetLoader.load_json(VN_DATA_PATH)
	if parsed is Dictionary:
		_vn_cache = parsed as Dictionary
	return _vn_cache


static func has_script(script_key: String) -> bool:
	var db := _ensure_vn_data()
	var scripts: Dictionary = db.get("scripts", {})
	return scripts.has(script_key)


static func get_script_preview(script_key: String) -> Dictionary:
	var db := _ensure_vn_data()
	var scripts: Dictionary = db.get("scripts", {})
	if not scripts.has(script_key):
		return {"say_count": 0, "has_cg": false, "preview": ""}
	var sc: Dictionary = scripts[script_key]
	var code: Array = sc.get("code", [])
	var tfile := str(sc.get("text_file", ""))
	var tbank := str(int(sc.get("text_bank", 0)))
	var file_banks: Dictionary = (db.get("texts", {}) as Dictionary).get(tfile, {})
	var bank = file_banks.get(tbank, [])
	var say_count := 0
	var has_cg := false
	var preview := ""
	for raw_ln in code:
		var ln := str(raw_ln).strip_edges()
		if ln.begins_with("@SET_CG("):
			has_cg = true
		elif ln.begins_with("@SAY(") or ln.begins_with("@SAY_KEEP("):
			say_count += 1
			if preview.is_empty():
				var lp := ln.find("(")
				var rp := ln.rfind(")")
				if lp > 0 and rp > lp:
					var parts := ln.substr(lp + 1, rp - lp - 1).split(",")
					if parts.size() >= 2:
						var tidx := int(parts[1].strip_edges())
						var raw_txt := ""
						if bank is Array and tidx >= 0 and tidx < (bank as Array).size():
							raw_txt = str((bank as Array)[tidx])
						elif bank is Dictionary and (bank as Dictionary).has(str(tidx)):
							raw_txt = str((bank as Dictionary)[str(tidx)])
						raw_txt = raw_txt.replace("<p>", " ").replace("\n", " ").replace("\r", " ").strip_edges()
						if raw_txt.length() > 140:
							raw_txt = raw_txt.substr(0, 137) + "..."
						preview = raw_txt
	return {"say_count": say_count, "has_cg": has_cg, "preview": preview}


static func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	PSZTheme.apply(self)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.03, 0.06, 0.12, 0.80)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	# Shakeable visual stage containing BG, uncropped CG showcase, vignette, and portraits
	_stage_root = Control.new()
	_stage_root.name = "StageRoot"
	_stage_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage_root)

	_bg_prev = TextureRect.new()
	_bg_prev.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_prev.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_prev.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bg_prev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_prev.visible = false
	_stage_root.add_child(_bg_prev)

	_bg_rect = TextureRect.new()
	_bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bg_rect.modulate = Color(1.0, 1.0, 1.0, 0.94)
	_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(_bg_rect)

	# Subtle ambient fill behind centered uncropped CGs so square/4:3 artwork sits organically on 16:9
	_cg_backdrop = TextureRect.new()
	_cg_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cg_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cg_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_cg_backdrop.modulate = Color(0.22, 0.27, 0.38, 0.85)
	_cg_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cg_backdrop.visible = false
	_stage_root.add_child(_cg_backdrop)

	# Dedicated uncropped Event CG Showcase above dialogue box (preserves full 256x256 / 1024x1024 artwork!)
	_cg_frame = PanelContainer.new()
	_cg_frame.name = "CGShowcaseFrame"
	_cg_frame.anchor_left = 0.08
	_cg_frame.anchor_right = 0.92
	_cg_frame.anchor_top = 0.025
	_cg_frame.anchor_bottom = 0.735
	_cg_frame.clip_contents = true
	_cg_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cg_frame.visible = false
	var cg_style := StyleBoxFlat.new()
	cg_style.bg_color = Color(0.03, 0.05, 0.10, 0.75)
	cg_style.border_color = Color(0.68, 0.82, 0.96, 0.75)
	cg_style.set_border_width_all(2)
	cg_style.set_corner_radius_all(8)
	cg_style.set_content_margin_all(4)
	cg_style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	cg_style.shadow_size = 14
	_cg_frame.add_theme_stylebox_override("panel", cg_style)
	_stage_root.add_child(_cg_frame)

	_cg_rect = TextureRect.new()
	_cg_rect.name = "CGRect"
	_cg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cg_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cg_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_cg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_cg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cg_frame.add_child(_cg_rect)

	# Parallax falling snow / rain weather layer behind character portraits & dialogue box
	_weather_layer = _VNWeatherLayer.new()
	_weather_layer.name = "VNWeatherLayer"
	_stage_root.add_child(_weather_layer)

	# Smooth vertical gradient scrim along lower screen for clean portrait-to-dialog contrast
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.02, 0.05, 0.11, 0.0), Color(0.02, 0.05, 0.11, 0.68)])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.0, 0.0)
	gtex.fill_to = Vector2(0.0, 1.0)
	gtex.width = 4
	gtex.height = 64
	var vig := TextureRect.new()
	vig.name = "LowerGradientScrim"
	vig.anchor_left = 0.0
	vig.anchor_right = 1.0
	vig.anchor_top = 0.34
	vig.anchor_bottom = 1.0
	vig.texture = gtex
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_root.add_child(vig)

	# 3 Visual Novel Portrait Slots (Left=0, Right=1, Center=2), each with soft drop-shadow
	_portrait_shadows.resize(3)
	var ls := _make_portrait_pair(0.04, 0.42)
	_portrait_shadows[0] = ls["shadow"]
	_portrait_left = ls["main"]
	var rs := _make_portrait_pair(0.58, 0.96)
	_portrait_shadows[1] = rs["shadow"]
	_portrait_right = rs["main"]
	var cs := _make_portrait_pair(0.30, 0.70)
	_portrait_shadows[2] = cs["shadow"]
	_portrait_center = cs["main"]

	# Full-screen scene fade rect for @OP_29 / @OP_2A / @OP_2B / @OP_2C
	_fade_rect = ColorRect.new()
	_fade_rect.name = "FadeOverlay"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.modulate.a = 0.0
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_rect)

	# Top-left Event Chapter Tag
	var tag_panel := PanelContainer.new()
	tag_panel.position = Vector2(20, 16)
	var ts := PSZTheme.make_header_style(true)
	ts.content_margin_left = 12
	ts.content_margin_right = 12
	ts.content_margin_top = 5
	ts.content_margin_bottom = 5
	tag_panel.add_theme_stylebox_override("panel", ts)
	add_child(tag_panel)
	_tag_lbl = Label.new()
	_tag_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_GOLD)
	_tag_lbl.add_theme_font_size_override("font_size", 13)
	tag_panel.add_child(_tag_lbl)

	# Top-right Skip Button
	_skip_btn = Button.new()
	_skip_btn.anchor_left = 1.0
	_skip_btn.anchor_right = 1.0
	_skip_btn.offset_left = -132
	_skip_btn.offset_right = -20
	_skip_btn.offset_top = 16
	_skip_btn.offset_bottom = 48
	_skip_btn.text = "SKIP [ESC]"
	_skip_btn.pressed.connect(skip_scene)
	add_child(_skip_btn)

	# Center Interactive Choice Menu (PSZ Blue Glass Card)
	var choice_panel := PanelContainer.new()
	choice_panel.name = "ChoicePanel"
	choice_panel.anchor_left = 0.5
	choice_panel.anchor_right = 0.5
	choice_panel.anchor_top = 0.5
	choice_panel.anchor_bottom = 0.5
	choice_panel.offset_left = -260
	choice_panel.offset_right = 260
	choice_panel.offset_top = -150
	choice_panel.offset_bottom = 30
	choice_panel.add_theme_stylebox_override("panel", PSZTheme.make_window_style(0.94))
	PSZTheme.attach_scanlines(choice_panel)
	choice_panel.visible = false
	add_child(choice_panel)

	var cm := MarginContainer.new()
	cm.add_theme_constant_override("margin_left", 12)
	cm.add_theme_constant_override("margin_right", 12)
	cm.add_theme_constant_override("margin_top", 10)
	cm.add_theme_constant_override("margin_bottom", 10)
	choice_panel.add_child(cm)

	_choice_box = VBoxContainer.new()
	_choice_box.add_theme_constant_override("separation", 6)
	cm.add_child(_choice_box)

	# Bottom Authentic PSZ Blue Glass Visual Novel Dialogue Box
	var dbox := PanelContainer.new()
	dbox.anchor_left = 0.5
	dbox.anchor_right = 0.5
	dbox.anchor_top = 1.0
	dbox.anchor_bottom = 1.0
	dbox.offset_left = -520
	dbox.offset_right = 520
	dbox.offset_top = -224
	dbox.offset_bottom = -18
	dbox.add_theme_stylebox_override("panel", PSZTheme.make_window_style(0.93))
	PSZTheme.attach_scanlines(dbox)
	add_child(dbox)

	var droot := VBoxContainer.new()
	droot.add_theme_constant_override("separation", 6)
	dbox.add_child(droot)

	# Flush Dark Slate Speaker Header + Gold Rule
	_speaker_panel = PanelContainer.new()
	_speaker_panel.add_theme_stylebox_override("panel", PSZTheme.make_header_style(true))
	droot.add_child(_speaker_panel)
	var shb := HBoxContainer.new()
	_speaker_panel.add_child(shb)

	_speaker_lbl = Label.new()
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_WHITE)
	_speaker_lbl.add_theme_font_size_override("font_size", 16)
	shb.add_child(_speaker_lbl)

	_page_lbl = Label.new()
	_page_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_GOLD)
	_page_lbl.add_theme_font_size_override("font_size", 12)
	shb.add_child(_page_lbl)

	_hd_btn = Button.new()
	_hd_btn.custom_minimum_size = Vector2(104, 24)
	_hd_btn.add_theme_font_size_override("font_size", 11)
	_hd_btn.pressed.connect(_on_toggle_hd_mod)
	shb.add_child(_hd_btn)
	_refresh_hd_toggle_btn()

	# Ice-white readable dialogue text area
	var tpad := MarginContainer.new()
	tpad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tpad.add_theme_constant_override("margin_left", 10)
	tpad.add_theme_constant_override("margin_right", 10)
	tpad.add_theme_constant_override("margin_bottom", 8)
	droot.add_child(tpad)

	var tinset := PanelContainer.new()
	tinset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tinset.add_theme_stylebox_override("panel", PSZTheme.make_inset_style())
	tpad.add_child(tinset)

	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 12)
	tinset.add_child(thb)

	_text_lbl = Label.new()
	_text_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_text_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	_text_lbl.add_theme_font_size_override("font_size", 17)
	thb.add_child(_text_lbl)

	_next_btn = Button.new()
	_next_btn.custom_minimum_size = Vector2(138, 42)
	_next_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	_next_btn.text = "NEXT [A]"
	PSZTheme.style_primary_button(_next_btn)
	_next_btn.pressed.connect(_on_user_advance_pressed)
	thb.add_child(_next_btn)

	# Dedicated VN Event BGM Player
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "VNBGMPlayer"
	add_child(_bgm_player)
	PSZAudioFX.register_bgm_player(_bgm_player)
	var bgm_loop_cb := func():
		if is_instance_valid(_bgm_player) and visible and _bgm_player.stream != null and _bgm_player.is_inside_tree() and not bool(_bgm_player.get_meta("vn_halted", false)):
			_bgm_player.play()
	_bgm_player.finished.connect(bgm_loop_cb)


func _exit_tree() -> void:
	_halt_vn_bgm_stream()


func _make_portrait_pair(a_left: float, a_right: float) -> Dictionary:
	var sh := TextureRect.new()
	sh.anchor_left = a_left
	sh.anchor_right = a_right
	sh.anchor_top = 0.06
	sh.anchor_bottom = 0.74
	sh.offset_left = 6
	sh.offset_right = 6
	sh.offset_top = 8
	sh.offset_bottom = 8
	sh.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sh.modulate = Color(0.0, 0.02, 0.06, 0.36)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sh.visible = false
	_stage_root.add_child(sh)

	var tr := TextureRect.new()
	tr.anchor_left = a_left
	tr.anchor_right = a_right
	tr.anchor_top = 0.06
	tr.anchor_bottom = 0.74
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.visible = false
	_stage_root.add_child(tr)
	return {"shadow": sh, "main": tr}


func _process(delta: float) -> void:
	if not visible:
		return
	if _stage_root != null:
		if _shake_strength > 0.05:
			var amp := clampf(_shake_strength, 0.0, 16.0)
			_stage_root.position = Vector2(randf_range(-amp, amp), randf_range(-amp * 0.7, amp * 0.7))
			if not _shake_continuous:
				_shake_strength = move_toward(_shake_strength, 0.0, delta * 22.0)
		elif _stage_root.position != Vector2.ZERO:
			_stage_root.position = Vector2.ZERO

	if _typewriter_active and _text_lbl != null:
		_typewriter_chars += delta * 62.0
		var total := _text_lbl.text.length()
		if int(_typewriter_chars) >= total:
			_text_lbl.visible_characters = -1
			_typewriter_active = false
			_update_next_btn_prompt()
		else:
			_text_lbl.visible_characters = maxi(1, int(_typewriter_chars))

	if _weather_layer != null:
		_weather_layer.step_weather(delta)


# ==============================================================================
# PUBLIC API
# ==============================================================================

func play_script(
	script_key: String,
	title_override: String = "",
	replay_mode: bool = false,
	initial_regs: Dictionary = {},
	_is_chain: bool = false,
) -> bool:
	var db := _ensure_vn_data()
	var scripts: Dictionary = db.get("scripts", {})
	if not scripts.has(script_key):
		return false
	var sc: Dictionary = scripts[script_key]
	var tfile := str(sc.get("text_file", ""))
	var tbank := str(int(sc.get("text_bank", 0)))
	var texts_root: Dictionary = db.get("texts", {})
	var file_banks: Dictionary = texts_root.get(tfile, {})
	_text_bank = file_banks.get(tbank, [])

	_script_key = script_key
	_replay_mode = replay_mode
	if not _is_chain:
		_halt_vn_bgm_stream()
		_replay_flags.clear()
		_script_regs.clear()
	for rk in initial_regs.keys():
		_script_regs[int(rk)] = int(initial_regs[rk])
	_code = sc.get("code", [])
	_labels.clear()
	for i in range(_code.size()):
		var ln := str(_code[i]).strip_edges()
		if ln.begins_with("LABEL "):
			var lname := ln.substr(6).strip_edges().trim_suffix(":")
			_labels[lname] = i

	_pc = 0
	_vars = DEFAULT_ZBB_VARS.duplicate()
	last_script_key = script_key
	last_script_flags.clear()
	_call_stack.clear()
	_while_stack.clear()
	_pages.clear()
	_page_idx = 0
	_waiting_say = false
	_waiting_choice = false
	_pending_chain_event = ""
	_last_speaker_id = -1
	_reset_visual_effects()
	_clear_portraits()
	_clear_cg()
	_clear_bg()
	_hide_choices()

	var ch := GameState.get_active_character()
	var prog := ch.get_effective_progress(GameState.db) if ch != null else 1000
	var chap := clampi(prog / 1000, 1, 8)
	_tag_lbl.text = title_override if not title_override.is_empty() else ("CHAPTER %d  //  %s" % [chap, _pretty_script_name(script_key)])
	_refresh_hd_toggle_btn()
	visible = true
	_run_vm()
	return true


func play_simple_dialog(speaker_name: String, lines: Array, bg_id: int = 1, portrait_id: int = -1) -> void:
	_script_key = "simple_" + speaker_name.to_lower()
	_code = []
	_text_bank = []
	_labels.clear()
	_pc = 0
	_vars = DEFAULT_ZBB_VARS.duplicate()
	_waiting_say = true
	_waiting_choice = false
	_pending_chain_event = ""
	_reset_visual_effects()
	_clear_portraits()
	_clear_cg()
	_hide_choices()
	_refresh_hd_toggle_btn()
	_set_bg(bg_id)
	if portrait_id > 0:
		_show_chara(portrait_id, 0, 2)
	_tag_lbl.text = "DAIRON CITY  //  %s" % speaker_name.to_upper()
	_speaker_lbl.text = speaker_name
	_pages.clear()
	for ln in lines:
		_pages.append(str(ln))
	_page_idx = 0
	visible = true
	_show_current_page()


func skip_scene() -> void:
	if not visible:
		return
	# Fast-scan remaining code (and one chained event like st01n_ev00 -> st01n_ev10 or st01h_ev02 -> st01h_ev03)
	# so skipping a story opening still advances story_progress cleanly (skipped during Theater replay!).
	var ch := GameState.get_active_character()
	if ch != null and not _replay_mode:
		_apply_progress_from_code(ch, _code, _pc)
		var db := _ensure_vn_data()
		var ev_map: Dictionary = db.get("event_id_map", {})
		var scripts: Dictionary = db.get("scripts", {})
		for i in range(_pc, _code.size()):
			var ln := str(_code[i]).strip_edges()
			if ln.begins_with("@CALL_EVENT(") and ln.ends_with(")"):
				var ev_id := str(_eval_expr(ln.substr(12, ln.length() - 13)))
				var ckey := str(ev_map.get(ev_id, ""))
				if not ckey.is_empty() and scripts.has(ckey):
					_apply_progress_from_code(ch, (scripts[ckey] as Dictionary).get("code", []), 0)
		GameState.save_characters()
	_close_overlay()


func _apply_progress_from_code(ch: PSZCharacterRecord, code_arr: Array, start_pc: int) -> void:
	for i in range(start_pc, code_arr.size()):
		var ln := str(code_arr[i]).strip_edges()
		if ln.begins_with("@SET_PROGRESS(") and ln.ends_with(")"):
			var val := _eval_expr(ln.substr(14, ln.length() - 15))
			if val > ch.story_progress:
				ch.story_progress = val
				ch.story_chapter = maxi(ch.story_chapter, clampi(val / 1000 - 1, 0, 7))
		elif ln.begins_with("@SET_FLAG(") and ln.ends_with(")"):
			var inner := ln.substr(10, ln.length() - 11)
			var parts := inner.split(",")
			if parts.size() >= 2:
				var fid_s := parts[0].strip_edges()
				var fval_s := parts[1].strip_edges()
				if fid_s.is_valid_int() and fval_s.is_valid_int():
					var fid := int(fid_s)
					if fid > 0:
						ch.set_flag(fid, int(fval_s))


func _reset_visual_effects() -> void:
	_stop_screen_shake()
	_weather_explicit_off = false
	_set_weather("none", false)
	_typewriter_active = false
	if _text_lbl != null:
		_text_lbl.visible_characters = -1
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _fade_rect != null:
		_fade_rect.modulate.a = 0.0
	if _bg_tween != null and _bg_tween.is_valid():
		_bg_tween.kill()
	if _bg_prev != null:
		_bg_prev.visible = false
	if _cg_pan_tween != null and _cg_pan_tween.is_valid():
		_cg_pan_tween.kill()
	if _cg_rect != null:
		_cg_rect.position = Vector2.ZERO


func _close_overlay() -> void:
	visible = false
	_waiting_say = false
	_waiting_choice = false
	_reset_visual_effects()
	_stop_vn_bgm()
	_hide_choices()
	var done_key := _script_key
	if not _replay_mode:
		GameState.save_characters()
	finished.emit(done_key)


# ==============================================================================
# ZBB SCRIPT VM INTERPRETER
# ==============================================================================

func _run_vm() -> void:
	var steps := 0
	while _pc >= 0 and _pc < _code.size() and steps < 2500:
		steps += 1
		var ln := str(_code[_pc]).strip_edges()
		_pc += 1
		if ln.is_empty() or ln.begins_with("LABEL "):
			continue

		if ln == "END":
			_finish_or_chain()
			return
		if ln == "RETURN":
			if _call_stack.is_empty():
				_finish_or_chain()
				return
			_pc = _call_stack.pop_back()
			continue
		if ln.begins_with("WHILE "):
			var cond_s := ln.substr(6).strip_edges()
			if _eval_cond(cond_s):
				_while_stack.append({"cond": cond_s, "start_pc": _pc})
			else:
				_pc = _find_matching_wend(_pc)
			continue
		if ln == "WEND":
			if not _while_stack.is_empty():
				var top: Dictionary = _while_stack[_while_stack.size() - 1]
				if _eval_cond(str(top["cond"])):
					_pc = int(top["start_pc"])
				else:
					_while_stack.pop_back()
			continue

		if ln.begins_with("IF "):
			var tpos := ln.find(" THEN ")
			if tpos > 3:
				var cond_s := ln.substr(3, tpos - 3).strip_edges()
				var body_s := ln.substr(tpos + 6).strip_edges()
				if _eval_cond(cond_s):
					if _exec_single_stmt(body_s):
						return
			continue

		if _exec_single_stmt(ln):
			return

	_finish_or_chain()


func _finish_or_chain() -> void:
	if not _pending_chain_event.is_empty():
		var nxt := _pending_chain_event
		_pending_chain_event = ""
		if play_script(nxt, "", _replay_mode, {}, true):
			return
	_close_overlay()


func _find_matching_wend(from_pc: int) -> int:
	var depth := 1
	var p := from_pc
	while p < _code.size():
		var s := str(_code[p]).strip_edges()
		if s.begins_with("WHILE "):
			depth += 1
		elif s == "WEND":
			depth -= 1
			if depth == 0:
				return p + 1
		p += 1
	return _code.size()


## Executes one statement; returns true if VM must pause for player input (SAY / CHOICE) or exited.
func _exec_single_stmt(stmt: String) -> bool:
	var s := stmt.strip_edges()
	if s.is_empty():
		return false
	if not s.begins_with("LABEL ") and s.find(":") > 0:
		for sub in s.split(":"):
			if _exec_single_stmt(sub):
				return true
		return false
	if s == "END":
		_finish_or_chain()
		return true
	if s == "RETURN":
		if _call_stack.is_empty():
			_finish_or_chain()
			return true
		_pc = _call_stack.pop_back()
		return false
	if s.begins_with("GOTO "):
		var lbl := s.substr(5).strip_edges()
		if _labels.has(lbl):
			_pc = int(_labels[lbl]) + 1
		return false
	if s.begins_with("GOSUB "):
		var lbl := s.substr(6).strip_edges()
		if _labels.has(lbl):
			_call_stack.append(_pc)
			_pc = int(_labels[lbl]) + 1
		return false

	# Variable assignment: VAR = EXPR (must not start with @)
	if not s.begins_with("@"):
		var eq := s.find("=")
		if eq > 0:
			var vname := s.substr(0, eq).strip_edges()
			var rhs := s.substr(eq + 1).strip_edges()
			_vars[vname] = _eval_expr(rhs)
		return false

	# Opcode call: @OP_NAME(arg0, arg1, ...)
	var lp := s.find("(")
	var rp := s.rfind(")")
	if lp < 0 or rp < lp:
		return false
	var op := s.substr(1, lp - 1).strip_edges()
	var raw_args := s.substr(lp + 1, rp - lp - 1).strip_edges()
	var args: Array[int] = []
	if not raw_args.is_empty():
		for tok in raw_args.split(","):
			args.append(_eval_expr(tok.strip_edges()))

	match op:
		"SET_BG", "OP_23":
			if args.size() >= 1:
				_set_bg(args[0])
		"OP_24":
			_clear_bg()
		"SET_CG", "OP_27":
			if args.size() >= 1:
				_set_cg(args[0])
		"OP_28":
			_clear_cg()
		"OP_26":
			_pan_cg(args)
		"SHOW_CHARA":
			if args.size() >= 3:
				_show_chara(args[0], args[1], args[2])
			elif args.size() == 2:
				_show_chara(args[0], args[1], 2)
		"MOVE_CHARA":
			if args.size() >= 2:
				_move_chara(args[0], args[1])
		"HIDE_CHARA", "OP_1E":
			if args.size() >= 1:
				_hide_chara(args[0], op == "OP_1E")
		"OP_29", "OP_2B":
			_trigger_fade_in(op == "OP_2B")
		"OP_2A", "OP_2C":
			_trigger_fade_out(op == "OP_2C")
		"OP_2F":
			_start_screen_shake(float(args[0]) if args.size() >= 1 else 4.0)
		"OP_30":
			_stop_screen_shake()
		"OP_31":
			_set_weather("snow", true)
		"OP_32":
			_set_weather("none", true)
		"OP_33":
			_set_weather("rain", true)
		"OP_34":
			_set_weather("none", true)
		"OP_3D":
			_trigger_op_3d(args)
		"OP_13":
			if args.size() >= 2:
				_script_regs[args[0]] = args[1]
				if not _replay_mode:
					var ch_w := GameState.get_active_character()
					if ch_w != null:
						ch_w.set_work_var(args[0], args[1])
		"PLAY_BGM":
			if args.size() >= 1:
				_play_vn_bgm(args[0])
		"STOP_BGM":
			_halt_vn_bgm_stream()
		"SET_FLAG":
			if args.size() >= 2:
				last_script_flags[args[0]] = args[1]
				if _replay_mode:
					_replay_flags[args[0]] = args[1]
				else:
					var ch := GameState.get_active_character()
					if ch != null:
						ch.set_flag(args[0], args[1])
		"SET_PROGRESS":
			if not _replay_mode:
				var ch := GameState.get_active_character()
				if ch != null and args.size() >= 1:
					if args[0] > ch.story_progress:
						ch.story_progress = args[0]
						ch.story_chapter = maxi(ch.story_chapter, clampi(args[0] / 1000 - 1, 0, 7))
		"CALL_EVENT":
			if args.size() >= 1:
				if _replay_mode and args[0] == 9100:
					_close_overlay()
					return true
				var db := _ensure_vn_data()
				var ev_map: Dictionary = db.get("event_id_map", {})
				var sk := str(ev_map.get(str(args[0]), ""))
				if not sk.is_empty():
					_pending_chain_event = sk
					_finish_or_chain()
					return true
		"OP_43":
			# Retail PLAY_MOVIE(movie_num, resume_event_id): after FMV (already marked MOVIEFLAG=1),
			# immediately resume resume_event_id so MOVIE_AFTER dialogue plays seamlessly!
			if args.size() >= 2:
				var db := _ensure_vn_data()
				var ev_map: Dictionary = db.get("event_id_map", {})
				var sk := str(ev_map.get(str(args[1]), _script_key))
				if not sk.is_empty():
					_pending_chain_event = sk
					_finish_or_chain()
					return true
		"SAY", "SAY_KEEP":
			if args.size() >= 2:
				return _begin_say(args[0], args[1])
		"CHOICE":
			return _begin_choice(args)
	return false


func _eval_cond(expr: String) -> bool:
	for op in ["<>", "<=", ">=", "=", "<", ">"]:
		var p := expr.find(op)
		if p > 0:
			var a := _eval_expr(expr.substr(0, p).strip_edges())
			var b := _eval_expr(expr.substr(p + op.length()).strip_edges())
			match op:
				"=": return a == b
				"<>": return a != b
				"<": return a < b
				">": return a > b
				"<=": return a <= b
				">=": return a >= b
	return _eval_expr(expr) != 0


func _eval_expr(expr: String) -> int:
	var s := expr.strip_edges()
	if s.is_empty():
		return 0
	# Strip outer parens if wrapping entire expression
	if s.begins_with("(") and s.ends_with(")"):
		var depth := 0
		var balanced := true
		for i in range(s.length() - 1):
			var c := s[i]
			if c == "(": depth += 1
			elif c == ")":
				depth -= 1
				if depth == 0:
					balanced = false
					break
		if balanced:
			s = s.substr(1, s.length() - 2).strip_edges()

	# Split top-level + or - (right to left, skipping unary leading -)
	var depth := 0
	for i in range(s.length() - 1, 0, -1):
		var c := s[i]
		if c == ")": depth += 1
		elif c == "(": depth -= 1
		elif depth == 0 and (c == "+" or c == "-"):
			var prev := s[i - 1]
			if prev in ["+", "-", "*", "/", "("]:
				continue
			var l := _eval_expr(s.substr(0, i))
			var r := _eval_expr(s.substr(i + 1))
			return (l + r) if c == "+" else (l - r)

	# Split top-level * or /
	depth = 0
	for i in range(s.length() - 1, 0, -1):
		var c := s[i]
		if c == ")": depth += 1
		elif c == "(": depth -= 1
		elif depth == 0 and (c == "*" or c == "/"):
			var l := _eval_expr(s.substr(0, i))
			var r := _eval_expr(s.substr(i + 1))
			if c == "*":
				return l * r
			return (l / r) if r != 0 else 0

	# Function calls
	if s.begins_with("@"):
		var lp := s.find("(")
		var rp := s.rfind(")")
		if lp > 0 and rp > lp:
			var fname := s.substr(1, lp - 1)
			var farg := s.substr(lp + 1, rp - lp - 1).strip_edges()
			var ch := GameState.get_active_character()
			match fname:
				"GET_PROGRESS":
					return ch.get_effective_progress(GameState.db) if ch != null else 1000
				"GET_FLAG":
					var fid_val := _eval_expr(farg)
					if _replay_mode:
						return int(_replay_flags.get(fid_val, 0))
					return ch.get_flag(fid_val) if ch != null else 0
				"GET_SEX":
					return ch.get_gender_index(GameState.db) if ch != null else 0
				"GET_RACE":
					return ch.get_race_index(GameState.db) if ch != null else 0
				"GET_JOB":
					return ch.get_job_index(GameState.db) if ch != null else 0
				"OP_12":
					var ridx := _eval_expr(farg)
					if _script_regs.has(ridx):
						return int(_script_regs[ridx])
					if not _replay_mode and ch != null:
						return ch.get_work_var(ridx)
					return 0
				"GET_RET":
					return int(_vars.get("__RET__", 0))
				_:
					return 0

	if s.is_valid_int():
		return int(s)
	return int(_vars.get(s, 0))


# ==============================================================================
# PORTRAIT, BACKGROUND, CG SHOWCASE & VISUAL EFFECT PRESENTATION
# ==============================================================================

func _set_bg(bg_id: int) -> void:
	_clear_cg()
	_cur_bg_id = clampi(bg_id, 0, 54)
	var p := "%s/bg_b%02d.png" % [BG_DIR, _cur_bg_id]
	var tex := PSZModManager.load_texture(p)
	if tex == null:
		return
	var is_hd := PSZModManager.has_override(p)
	var filt := CanvasItem.TEXTURE_FILTER_LINEAR if (is_hd or PSZModManager.is_enabled("hd_vn_pack")) else CanvasItem.TEXTURE_FILTER_NEAREST
	if not _is_headless() and _bg_rect.visible and _bg_rect.texture != null and _bg_rect.texture != tex:
		_bg_prev.texture = _bg_rect.texture
		_bg_prev.texture_filter = _bg_rect.texture_filter
		_bg_prev.visible = true
		_bg_rect.texture = tex
		_bg_rect.texture_filter = filt
		_bg_rect.visible = true
		_bg_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
		if _bg_tween != null and _bg_tween.is_valid():
			_bg_tween.kill()
		_bg_tween = create_tween()
		_bg_tween.tween_property(_bg_rect, "modulate:a", 0.94, 0.28).set_trans(Tween.TRANS_SINE)
		_bg_tween.tween_callback(func(): _bg_prev.visible = false)
	else:
		_bg_prev.visible = false
		_bg_rect.texture = tex
		_bg_rect.texture_filter = filt
		_bg_rect.visible = true
		_bg_rect.modulate = Color(1.0, 1.0, 1.0, 0.94)
	if _cur_bg_id in SNOW_BG_IDS and not _weather_explicit_off:
		_set_weather("snow", false)
	elif _weather_mode == "snow" and not (_cur_bg_id in SNOW_BG_IDS):
		_set_weather("none", false)


func _clear_bg() -> void:
	_cur_bg_id = -1
	if _bg_prev != null:
		_bg_prev.visible = false
		_bg_prev.texture = null
	if _bg_rect != null:
		_bg_rect.visible = false
		_bg_rect.texture = null


func _set_cg(cg_id: int) -> void:
	_cur_bg_id = -1
	_cur_cg_id = maxi(1, cg_id)
	_clear_portraits()
	var p := "%s/ev_e%02d.png" % [BG_DIR, _cur_cg_id]
	var tex := PSZModManager.load_texture(p)
	if tex == null:
		return
	var is_hd := PSZModManager.has_override(p)
	var filt := CanvasItem.TEXTURE_FILTER_LINEAR if (is_hd or PSZModManager.is_enabled("hd_vn_pack")) else CanvasItem.TEXTURE_FILTER_NEAREST
	if _bg_prev != null:
		_bg_prev.visible = false
	if _bg_rect != null:
		_bg_rect.visible = false
	_cg_backdrop.texture = tex
	_cg_backdrop.visible = true
	_cg_rect.texture = tex
	_cg_rect.texture_filter = filt
	_cg_rect.position = Vector2.ZERO
	_cg_frame.visible = true
	if not _is_headless():
		_cg_frame.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_cg_frame, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_SINE)
	else:
		_cg_frame.modulate.a = 1.0
	if _cur_cg_id in SNOW_CG_IDS and not _weather_explicit_off:
		_set_weather("snow", false)
	elif _weather_mode == "snow" and not (_cur_cg_id in SNOW_CG_IDS):
		_set_weather("none", false)


func _set_weather(mode: String, explicit: bool = false) -> void:
	_weather_mode = mode
	if explicit and mode == "none":
		_weather_explicit_off = true
	elif mode != "none":
		_weather_explicit_off = false
	if _weather_layer != null:
		_weather_layer.set_weather(mode, _is_headless())


func _clear_cg() -> void:
	_cur_cg_id = -1
	if _cg_pan_tween != null and _cg_pan_tween.is_valid():
		_cg_pan_tween.kill()
	if _cg_backdrop != null:
		_cg_backdrop.visible = false
		_cg_backdrop.texture = null
	if _cg_frame != null:
		_cg_frame.visible = false
	if _cg_rect != null:
		_cg_rect.texture = null
		_cg_rect.position = Vector2.ZERO


func _pan_cg(args: Array[int]) -> void:
	if _cg_rect == null or _cg_frame == null or not _cg_frame.visible:
		return
	if _is_headless() or args.size() < 2:
		return
	var axis := args[0]  # 0=X, 1=Y in DS CG pan
	var target_px := clampf(float(args[1]) * 0.28, -28.0, 28.0)
	var dur := clampf(float(args[2]) / 45.0, 0.25, 1.4) if args.size() >= 3 and args[2] > 0 else 0.45
	if _cg_pan_tween != null and _cg_pan_tween.is_valid():
		_cg_pan_tween.kill()
	_cg_pan_tween = create_tween()
	var dest := Vector2(target_px, 0.0) if axis == 0 else Vector2(0.0, target_px)
	_cg_pan_tween.tween_property(_cg_rect, "position", dest, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _trigger_fade_in(is_white: bool) -> void:
	if _fade_rect == null or _is_headless():
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_rect.color = Color(1.0, 1.0, 1.0, 1.0) if is_white else Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.modulate.a = 0.88
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "modulate:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE)


func _trigger_fade_out(is_white: bool) -> void:
	if _fade_rect == null or _is_headless():
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_rect.color = Color(1.0, 1.0, 1.0, 1.0) if is_white else Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.modulate.a = 0.0
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "modulate:a", 0.55 if is_white else 0.72, 0.14)
	_fade_tween.tween_property(_fade_rect, "modulate:a", 0.0, 0.28)


func _start_screen_shake(strength: float) -> void:
	_shake_strength = clampf(maxf(2.0, strength * 1.4), 2.0, 16.0)
	_shake_continuous = true


func _stop_screen_shake() -> void:
	_shake_continuous = false
	_shake_strength = 0.0
	if _stage_root != null:
		_stage_root.position = Vector2.ZERO


func _trigger_op_3d(args: Array[int]) -> void:
	# @OP_3D(bank, sfx_group, sub_id, ...): audio cues + dramatic flash/shake in CG/event scenes
	if args.size() >= 2 and args[1] == 26:
		var act := "attack"
		var sub := args[2] if args.size() >= 3 else 0
		match sub:
			0: act = "appear"
			8: act = "frog"
			9: act = "clows"
			11: act = "drain"
			14, 15: act = "eat"
		PSZAudioFX.play_enemy_sfx(self, "boss_octopus", act)
	elif args.size() >= 2:
		PSZAudioFX.play_hit(self, args[0] >= 4)
	if not _is_headless() and _fade_rect != null and args.size() >= 1 and args[0] >= 4:
		_shake_strength = maxf(_shake_strength, 6.0)
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		_fade_rect.color = Color(0.78, 0.92, 1.0, 1.0)
		_fade_rect.modulate.a = 0.42
		_fade_tween = create_tween()
		_fade_tween.tween_property(_fade_rect, "modulate:a", 0.0, 0.28).set_trans(Tween.TRANS_SINE)


func _find_other_active_bgm(node: Node) -> AudioStreamPlayer:
	if node == self:
		return null
	if node is AudioStreamPlayer and node.name == "BGMPlayer":
		return node as AudioStreamPlayer
	for child in node.get_children():
		var found := _find_other_active_bgm(child)
		if found != null:
			return found
	return null


func _play_vn_bgm(bgm_id: int) -> void:
	if _bgm_player == null:
		return
	var p := str(VN_BGM_TRACKS.get(bgm_id, ""))
	if p.is_empty() or not PSZAssetLoader.exists(p):
		return
	var tree := get_tree()
	if tree != null and tree.root != null:
		var newly := PSZAudioFX.pause_all_other_bgm(_bgm_player, _paused_parent_bgms)
		for other in newly:
			if not (other in _paused_parent_bgms):
				_paused_parent_bgms.append(other)
		_paused_parent_bgm = _paused_parent_bgms[0] if not _paused_parent_bgms.is_empty() else null
	_bgm_player.set_meta("vn_halted", false)
	PSZAudioFX.switch_bgm(_bgm_player, p, 0.72 * GameState.bgm_volume, 0.0)


func _halt_vn_bgm_stream() -> void:
	if _bgm_player != null and is_instance_valid(_bgm_player):
		_bgm_player.set_meta("vn_halted", true)
		_bgm_player.stop()
		_bgm_player.stream_paused = true
		_bgm_player.stream = null
		_bgm_player.set_meta("bgm_path", "")


func _stop_vn_bgm() -> void:
	_halt_vn_bgm_stream()
	var to_resume := _paused_parent_bgms.duplicate()
	_paused_parent_bgms.clear()
	_paused_parent_bgm = null
	for p_other in to_resume:
		if p_other != null and is_instance_valid(p_other):
			PSZAudioFX.resume_bgm(p_other)


func _load_portrait_entry(char_id: int, expr_id: int) -> Dictionary:
	if char_id < 1:
		return {"tex": null, "is_hd": false}
	var eid := clampi(expr_id, 0, 8)
	var exact_p := "%s/c%02d_%d.png" % [PORTRAIT_DIR, char_id, eid]
	if PSZModManager.has_override(exact_p):
		var hd_exact := PSZModManager.load_texture(exact_p)
		if hd_exact != null:
			return {"tex": hd_exact, "is_hd": true}
	var base_p := "%s/c%02d_0.png" % [PORTRAIT_DIR, char_id]
	# Anti-flicker guard: if HD mod covers a character's base portrait, keep HD active on uncovered minor expressions
	if PSZModManager.is_enabled("hd_vn_pack") and PSZModManager.has_override(base_p):
		var hd_base := PSZModManager.load_texture(base_p)
		if hd_base != null:
			return {"tex": hd_base, "is_hd": true}
	var ds_tex := PSZModManager.load_texture(exact_p)
	if ds_tex == null:
		ds_tex = PSZModManager.load_texture(base_p)
	return {"tex": ds_tex, "is_hd": false}


func _load_portrait_tex(char_id: int, expr_id: int) -> Texture2D:
	return _load_portrait_entry(char_id, expr_id).get("tex", null) as Texture2D


func _refresh_hd_toggle_btn() -> void:
	if _hd_btn == null:
		return
	var has_pack := PSZModManager.has_any_pack()
	_hd_btn.visible = has_pack
	if has_pack:
		var on := PSZModManager.is_enabled("hd_vn_pack")
		_hd_btn.text = "HD MOD: ON" if on else "HD MOD: OFF"


func _on_toggle_hd_mod() -> void:
	var on := not PSZModManager.is_enabled("hd_vn_pack")
	PSZModManager.set_enabled("hd_vn_pack", on)
	PSZAudioFX.play_ui_confirm(self)
	_refresh_hd_toggle_btn()
	# Hot-reload current background/CG & portraits live so the player can compare 1:1 DS vs HD!
	if _cur_cg_id >= 1:
		var keep_cg := _cur_cg_id
		_set_cg(keep_cg)
	elif _cur_bg_id >= 0:
		var keep_bg := _cur_bg_id
		_set_bg(keep_bg)
	for k in range(3):
		if _slot_char_ids[k] >= 0:
			var entry := _load_portrait_entry(_slot_char_ids[k], _slot_expr_ids[k])
			var tex: Texture2D = entry.get("tex", null) as Texture2D
			if tex != null:
				var sr := _slot_rect(k)
				var filt := CanvasItem.TEXTURE_FILTER_LINEAR if bool(entry.get("is_hd", false)) else CanvasItem.TEXTURE_FILTER_NEAREST
				sr.texture = tex
				sr.texture_filter = filt
				_sync_slot_shadow(k)


func _slot_rect(slot: int) -> TextureRect:
	match slot:
		0: return _portrait_left
		1: return _portrait_right
		_: return _portrait_center


func _slot_shadow(slot: int) -> TextureRect:
	var s := clampi(slot, 0, 2)
	if s < _portrait_shadows.size():
		return _portrait_shadows[s]
	return null


func _sync_slot_shadow(slot: int) -> void:
	var sr := _slot_rect(slot)
	var sh := _slot_shadow(slot)
	if sh == null or sr == null:
		return
	sh.texture = sr.texture
	sh.texture_filter = sr.texture_filter
	sh.visible = sr.visible
	sh.flip_h = sr.flip_h
	sh.modulate.a = 0.36 * sr.modulate.a


func _clear_portraits() -> void:
	_slot_char_ids = [-1, -1, -1]
	_slot_expr_ids = [0, 0, 0]
	for k in range(3):
		if _slot_tweens[k] != null and _slot_tweens[k].is_valid():
			_slot_tweens[k].kill()
		var sr := _slot_rect(k)
		if sr != null:
			sr.visible = false
			sr.offset_top = 0.0
			sr.offset_bottom = 0.0
		var sh := _slot_shadow(k)
		if sh != null:
			sh.visible = false


func _show_chara(char_id: int, expr_id: int, slot: int) -> void:
	var s := clampi(slot, 0, 2)
	var entry := _load_portrait_entry(char_id, expr_id)
	var tex := entry.get("tex", null) as Texture2D
	if tex == null:
		return
	var newly_appearing := (_slot_char_ids[s] != char_id)
	# Clear same character from other slots so no duplicate bust appears
	for k in range(3):
		if k != s and _slot_char_ids[k] == char_id:
			_slot_char_ids[k] = -1
			_slot_rect(k).visible = false
			_sync_slot_shadow(k)
	_slot_char_ids[s] = char_id
	_slot_expr_ids[s] = clampi(expr_id, 0, 8)
	var tr := _slot_rect(s)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if bool(entry.get("is_hd", false)) else CanvasItem.TEXTURE_FILTER_NEAREST
	tr.texture = tex
	tr.visible = true
	tr.flip_h = (s == 1)  # Right-side character gently faces inward toward Left speaker
	_sync_slot_shadow(s)
	if newly_appearing and not _is_headless():
		if _slot_tweens[s] != null and _slot_tweens[s].is_valid():
			_slot_tweens[s].kill()
		tr.modulate = Color(1.0, 1.0, 1.0, 0.0)
		tr.offset_top = 14.0
		tr.offset_bottom = 14.0
		_sync_slot_shadow(s)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(tr, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)
		tw.tween_property(tr, "offset_top", 0.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(tr, "offset_bottom", 0.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var sh := _slot_shadow(s)
		if sh != null:
			tw.tween_property(sh, "modulate:a", 0.36, 0.16).set_trans(Tween.TRANS_SINE)
		_slot_tweens[s] = tw
	else:
		_highlight_speaker(char_id)


func _move_chara(char_id: int, target_slot: int) -> void:
	var dest := clampi(target_slot, 0, 2)
	var tex: Texture2D = null
	var filt := CanvasItem.TEXTURE_FILTER_NEAREST
	var kept_expr := 0
	for k in range(3):
		if _slot_char_ids[k] == char_id:
			tex = _slot_rect(k).texture
			filt = _slot_rect(k).texture_filter
			kept_expr = _slot_expr_ids[k]
			_slot_char_ids[k] = -1
			_slot_rect(k).visible = false
			_sync_slot_shadow(k)
	if tex == null:
		var entry := _load_portrait_entry(char_id, 0)
		tex = entry.get("tex", null) as Texture2D
		filt = CanvasItem.TEXTURE_FILTER_LINEAR if bool(entry.get("is_hd", false)) else CanvasItem.TEXTURE_FILTER_NEAREST
	if tex != null:
		_slot_char_ids[dest] = char_id
		_slot_expr_ids[dest] = kept_expr
		var tr := _slot_rect(dest)
		tr.texture_filter = filt
		tr.texture = tex
		tr.visible = true
		tr.flip_h = (dest == 1)
		_sync_slot_shadow(dest)
		_highlight_speaker(_last_speaker_id)


func _hide_chara(char_id: int, _immediate: bool = false) -> void:
	for k in range(3):
		if _slot_char_ids[k] == char_id:
			_slot_char_ids[k] = -1
			_slot_rect(k).visible = false
			_sync_slot_shadow(k)


func _highlight_speaker(speaker_id: int) -> void:
	_last_speaker_id = speaker_id
	for k in range(3):
		var tr := _slot_rect(k)
		if not tr.visible:
			continue
		var active := (_slot_char_ids[k] == speaker_id) or (speaker_id <= 0)
		var target_col := Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.62, 0.68, 0.78, 0.94)
		var lift := -6.0 if active else 0.0
		var sh := _slot_shadow(k)
		if _is_headless():
			tr.modulate = target_col
			tr.offset_top = lift
			tr.offset_bottom = lift
			if sh != null:
				sh.offset_top = 8.0 + lift
				sh.offset_bottom = 8.0 + lift
				sh.modulate.a = 0.36 * target_col.a
		else:
			if _slot_tweens[k] != null and _slot_tweens[k].is_valid():
				_slot_tweens[k].kill()
			var tw := create_tween().set_parallel(true)
			tw.tween_property(tr, "modulate", target_col, 0.14).set_trans(Tween.TRANS_SINE)
			tw.tween_property(tr, "offset_top", lift, 0.14).set_trans(Tween.TRANS_SINE)
			tw.tween_property(tr, "offset_bottom", lift, 0.14).set_trans(Tween.TRANS_SINE)
			if sh != null:
				tw.tween_property(sh, "offset_top", 8.0 + lift, 0.14).set_trans(Tween.TRANS_SINE)
				tw.tween_property(sh, "offset_bottom", 8.0 + lift, 0.14).set_trans(Tween.TRANS_SINE)
				tw.tween_property(sh, "modulate:a", 0.36 * target_col.a, 0.14).set_trans(Tween.TRANS_SINE)
			_slot_tweens[k] = tw


func _speaker_name(speaker_id: int) -> String:
	var db := _ensure_vn_data()
	var spks: Array = db.get("speakers", [])
	if speaker_id >= 0 and speaker_id < spks.size():
		var nm := str(spks[speaker_id])
		if nm != "0" and not nm.is_empty():
			return nm
	return "Narration"


func _format_text(raw: String) -> String:
	var ch := GameState.get_active_character()
	var pname := ch.char_name if ch != null else "Hunter"
	return raw.replace("<p_name>", pname).replace("<player>", pname).strip_edges()


func _begin_say(speaker_id: int, text_idx: int) -> bool:
	if text_idx < 0 or text_idx >= _text_bank.size():
		return false
	var raw := _format_text(str(_text_bank[text_idx]))
	if raw.is_empty() or raw == "0":
		return false
	_speaker_lbl.text = _speaker_name(speaker_id)
	_highlight_speaker(speaker_id)
	_pages.clear()
	for part in raw.split("<p>"):
		var clean := part.strip_edges()
		if not clean.is_empty():
			_pages.append(clean)
	if _pages.is_empty():
		return false
	_page_idx = 0
	_waiting_say = true
	_show_current_page()
	return true


func _update_next_btn_prompt() -> void:
	if _next_btn == null:
		return
	if _page_idx + 1 < _pages.size():
		_next_btn.text = "MORE ▼ [A]"
	else:
		_next_btn.text = "NEXT  [A]"


func _show_current_page() -> void:
	if _page_idx >= _pages.size():
		_waiting_say = false
		_typewriter_active = false
		_run_vm()
		return
	_text_lbl.text = _pages[_page_idx]
	_page_lbl.text = "Page %d / %d" % [_page_idx + 1, _pages.size()] if _pages.size() > 1 else ""
	_next_btn.visible = true
	if _is_headless():
		_typewriter_active = false
		_text_lbl.visible_characters = -1
		_update_next_btn_prompt()
	else:
		_typewriter_chars = 0.0
		_typewriter_active = true
		_text_lbl.visible_characters = 1 if _text_lbl.text.length() > 0 else -1
		_next_btn.text = "REVEAL [A]"


func _on_user_advance_pressed() -> void:
	if not _waiting_say:
		return
	if _typewriter_active and _text_lbl != null:
		_typewriter_active = false
		_text_lbl.visible_characters = -1
		_update_next_btn_prompt()
		PSZAudioFX.play_ui_cursor(self)
		return
	_on_next_pressed()


func _on_next_pressed() -> void:
	if not _waiting_say:
		return
	_typewriter_active = false
	if _text_lbl != null:
		_text_lbl.visible_characters = -1
	PSZAudioFX.play_ui_message(self)
	_page_idx += 1
	if _page_idx < _pages.size():
		_show_current_page()
	else:
		_waiting_say = false
		if _code.is_empty():
			_close_overlay()
		else:
			_run_vm()


func _begin_choice(args: Array[int]) -> bool:
	# args: [opt0, opt1, opt2, opt3, opt4, default_idx] where -1 means unused slot
	var opts: Array[String] = []
	for i in range(mini(5, args.size())):
		var tidx := args[i]
		if tidx >= 0 and tidx < _text_bank.size():
			opts.append(_format_text(str(_text_bank[tidx])).replace("\n", " "))
	if opts.is_empty():
		_vars["__RET__"] = 0
		return false

	for c in _choice_box.get_children():
		c.queue_free()
	_choice_buttons.clear()
	_choice_sel = 0
	_waiting_choice = true
	_next_btn.visible = false

	var hdr := Label.new()
	hdr.text = "SELECT RESPONSE"
	hdr.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	hdr.add_theme_font_size_override("font_size", 12)
	_choice_box.add_child(hdr)

	for i in range(opts.size()):
		var btn := Button.new()
		btn.text = opts[i]
		btn.custom_minimum_size = Vector2(0, 36)
		PSZTheme.style_row_button(btn, i == 0)
		var cidx := i
		var pick_cb := func(): _pick_choice(cidx)
		btn.pressed.connect(pick_cb)
		_choice_box.add_child(btn)
		_choice_buttons.append(btn)

	var cp := get_node_or_null("ChoicePanel") as Control
	if cp != null:
		cp.visible = true
	return true


func _hide_choices() -> void:
	_waiting_choice = false
	_choice_buttons.clear()
	var cp := get_node_or_null("ChoicePanel") as Control
	if cp != null:
		cp.visible = false


func _select_choice(idx: int) -> void:
	if _choice_buttons.is_empty():
		return
	PSZAudioFX.play_ui_cursor(self)
	_choice_sel = (idx + _choice_buttons.size()) % _choice_buttons.size()
	for i in range(_choice_buttons.size()):
		PSZTheme.style_row_button(_choice_buttons[i], i == _choice_sel)


func _pick_choice(idx: int) -> void:
	PSZAudioFX.play_ui_confirm(self)
	_vars["__RET__"] = idx
	_hide_choices()
	_run_vm()


func _pretty_script_name(sk: String) -> String:
	match sk:
		"npc10": return "Ohyo"
		"npc11": return "Natsume"
		"npc12": return "Millio"
		"npc13": return "Cyan"
		"npc20": return "Mayor Dairon"
		"npc21": return "Lindow"
		"npc22": return "Gray"
		"npc23": return "Ana"
		"npc30": return "Naura's Bakery"
		_: return sk.to_upper()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# X-Input / Gamepad + UI actions (A=Next/Select, D-Pad=Choice, B/Start=Skip)
	if not event.is_echo():
		if _waiting_choice:
			if event.is_action_pressed("ui_up"):
				_select_choice(_choice_sel - 1)
				get_viewport().set_input_as_handled()
				return
			elif event.is_action_pressed("ui_down"):
				_select_choice(_choice_sel + 1)
				get_viewport().set_input_as_handled()
				return
			elif event.is_action_pressed("ui_accept") or event.is_action_pressed("ds_a"):
				_pick_choice(_choice_sel)
				get_viewport().set_input_as_handled()
				return
			elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("ds_start"):
				skip_scene()
				get_viewport().set_input_as_handled()
				return
		elif _waiting_say:
			if event.is_action_pressed("ui_accept") or event.is_action_pressed("ds_a"):
				_on_user_advance_pressed()
				get_viewport().set_input_as_handled()
				return
			elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("ds_start"):
				skip_scene()
				get_viewport().set_input_as_handled()
				return

	if event is InputEventKey and event.pressed and not event.echo:
		if _waiting_choice:
			match event.keycode:
				KEY_UP, KEY_W:
					_select_choice(_choice_sel - 1)
					get_viewport().set_input_as_handled()
				KEY_DOWN, KEY_S:
					_select_choice(_choice_sel + 1)
					get_viewport().set_input_as_handled()
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
					_pick_choice(_choice_sel)
					get_viewport().set_input_as_handled()
				KEY_ESCAPE:
					skip_scene()
					get_viewport().set_input_as_handled()
		elif _waiting_say:
			match event.keycode:
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J, KEY_F:
					_on_user_advance_pressed()
					get_viewport().set_input_as_handled()
				KEY_ESCAPE:
					skip_scene()
					get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _waiting_say:
			_on_user_advance_pressed()
			get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _waiting_say:
			_on_user_advance_pressed()
			accept_event()
