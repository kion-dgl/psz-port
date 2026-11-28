extends Control
## Dual-Screen Boot Sequence ported from retail DS C reference ov005 (512x768 portrait DS window @ 30 Hz).

enum Phase { FADE_IN, HOLD, FADE_OUT, DONE }

var shell: PSZDualScreen
var top_logo: TextureRect
var top_fade: ColorRect
var bot_fade: ColorRect
var bot_sub: Label

var _logos: Array[Texture2D] = []
var _idx: int = 0
var _phase: int = Phase.FADE_IN
var _hold_frames: int = 0
var _hold_target: int = 45
var _fade_alpha: float = 1.0
var _fade_speed: float = 2.8


func _ready() -> void:
	if not PSZAssetLoader.has_rom_ready():
		get_tree().change_scene_to_file.call_deferred("res://scenes/frontend/rom_setup.tscn")
		return
	shell = PSZDualScreen.new()
	add_child(shell)
	shell.build(false)

	var top_bg := ColorRect.new()
	top_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	top_bg.color = Color.WHITE
	shell.top_root.add_child(top_bg)

	top_logo = TextureRect.new()
	top_logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	top_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shell.top_root.add_child(top_logo)

	top_fade = ColorRect.new()
	top_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	top_fade.color = Color(0, 0, 0, 1)
	shell.top_root.add_child(top_fade)

	if shell.bot_bg != null:
		shell.bot_bg.visible = false

	bot_sub = Label.new()
	bot_sub.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_sub.offset_top = -84
	bot_sub.offset_bottom = -20
	bot_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bot_sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bot_sub.add_theme_color_override("font_color", Color(0.2, 0.25, 0.35))
	bot_sub.add_theme_font_size_override("font_size", 15)
	bot_sub.text = "PHANTASY STAR ZERO  —  Click or Press Any Key to Skip"
	shell.bottom_root.add_child(bot_sub)

	bot_fade = ColorRect.new()
	bot_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	bot_fade.color = Color(0, 0, 0, 0)
	bot_fade.visible = false
	shell.bottom_root.add_child(bot_fade)

	var cfg := GameState.boot_config
	if cfg != null and not cfg.logo_screens.is_empty():
		_logos = cfg.logo_screens
		_hold_target = cfg.logo_hold_frames_30hz
		_fade_speed = 1.0 / maxf(0.1, cfg.logo_fade_seconds)
	else:
		_logos = []
		for stem: String in ["bgm_logo_nin", "bgm_logo_sega", "bgm_logo_cri", "bgm_logo_mobi", "bgm_logo_wifi"]:
			var tex: Texture2D = PSZAssetLoader.load_texture("res://assets/textures/logos/%s.png" % stem)
			if tex != null:
				_logos.append(tex)
		_hold_target = 45
		_fade_speed = 2.8
	if _logos.is_empty():
		_go_to_title()
		return
	_show_logo(0)


func _show_logo(i: int) -> void:
	if i >= _logos.size():
		_phase = Phase.DONE
		_go_to_title()
		return
	_idx = i
	top_logo.texture = _logos[i]
	_phase = Phase.FADE_IN
	_hold_frames = 0
	_fade_alpha = 1.0
	top_fade.color.a = 1.0
	bot_fade.color.a = 1.0


func _input(event: InputEvent) -> void:
	if _phase == Phase.DONE:
		return
	if (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventScreenTouch and event.pressed) \
		or event.is_action_pressed("ui_accept") \
		or event.is_action_pressed("ui_cancel") \
		or (event is InputEventJoypadButton and event.pressed):
		_phase = Phase.FADE_OUT


func _physics_process(delta: float) -> void:
	match _phase:
		Phase.FADE_IN:
			_fade_alpha = maxf(0.0, _fade_alpha - _fade_speed * delta)
			top_fade.color.a = _fade_alpha
			bot_fade.color.a = _fade_alpha
			if _fade_alpha <= 0.0:
				_phase = Phase.HOLD
				_hold_frames = 0
		Phase.HOLD:
			_hold_frames += 1
			if _hold_frames > _hold_target:
				_phase = Phase.FADE_OUT
		Phase.FADE_OUT:
			_fade_alpha = minf(1.0, _fade_alpha + _fade_speed * delta)
			top_fade.color.a = _fade_alpha
			bot_fade.color.a = _fade_alpha
			if _fade_alpha >= 1.0:
				_show_logo(_idx + 1)


func _go_to_title() -> void:
	get_tree().change_scene_to_file("res://scenes/frontend/title_screen.tscn")
