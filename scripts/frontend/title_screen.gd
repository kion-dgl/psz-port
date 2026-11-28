extends Control
## Phantasy Star Zero Title Screen — ported 1:1 from kion-dgl/psz-godot:
## Full 3D Celestial Pillar & Moon backdrop (PSZTitleBackdrop), crisp transparent official
## PHANTASY STAR Ø logo (assets/title/logo.png), blinking gold "Press Start" prompt,
## and authentic Nintendo DS Title BGM!

const LOGO_TEX := "res://assets/title/logo.png"

var prompt_label: Label
var version_label: Label
var _blink_timer: float = 0.0
var _prompt_visible: bool = true
var _transitioning: bool = false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	PSZTheme.apply(self)

	# Fullscreen 3D SubViewport hosting PSZTitleBackdrop (Moon, Halo, Horizon, Ground, Scrolling Clouds & Beam, Stars)
	var bg_container := SubViewportContainer.new()
	bg_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_container.stretch = true
	bg_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg_container)

	var vp := SubViewport.new()
	vp.handle_input_locally = false
	vp.size = Vector2i(1280, 720)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	bg_container.add_child(vp)

	var backdrop := PSZTitleBackdrop.new()
	backdrop.name = "TitleBackdrop"
	vp.add_child(backdrop)

	# Official Transparent Phantasy Star Zero Logo (positioned identically to psz-godot scenes/2d/title.tscn!)
	var logo_tex := PSZAssetLoader.load_texture(LOGO_TEX)
	if logo_tex != null:
		var logo := TextureRect.new()
		logo.anchor_left = 0.5
		logo.anchor_right = 0.5
		logo.anchor_top = 0.0
		logo.anchor_bottom = 0.0
		logo.offset_left = -336.0
		logo.offset_right = 336.0
		logo.offset_top = 29.0
		logo.offset_bottom = 309.0
		logo.texture = logo_tex
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(logo)

	# Bottom "Press Start" + Version Typography (exact kion-dgl/psz-godot styling!)
	var vb := VBoxContainer.new()
	vb.anchor_left = 0.0
	vb.anchor_right = 1.0
	vb.anchor_top = 1.0
	vb.anchor_bottom = 1.0
	vb.offset_top = -125.0
	vb.offset_bottom = -42.0
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vb)

	prompt_label = Label.new()
	prompt_label.text = "Press Start"
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var title_font := SystemFont.new()
	title_font.font_names = PackedStringArray(["Arial", "Helvetica", "sans-serif"])
	title_font.font_weight = 600
	var spaced_font := FontVariation.new()
	spaced_font.base_font = title_font
	spaced_font.spacing_glyph = 2
	var prompt_settings := LabelSettings.new()
	prompt_settings.font_color = Color("ffcc00")
	prompt_settings.font = spaced_font
	prompt_settings.font_size = 27
	prompt_settings.shadow_color = Color(0.0, 0.0, 0.0, 0.85)
	prompt_settings.shadow_offset = Vector2(2, 2)
	prompt_settings.shadow_size = 3
	prompt_label.label_settings = prompt_settings
	vb.add_child(prompt_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 14)
	vb.add_child(spacer)

	version_label = Label.new()
	version_label.text = "Phantasy Star Zero (NTR-C24E) — Godot 1:1 Port"
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ver_settings := LabelSettings.new()
	ver_settings.font_color = Color(0.706, 0.706, 0.706, 0.75)
	var ver_font := SystemFont.new()
	ver_font.font_names = PackedStringArray(["Menlo", "Consolas", "monospace"])
	ver_settings.font = ver_font
	ver_settings.font_size = 14
	ver_settings.shadow_color = Color(0.0, 0.0, 0.0, 0.8)
	ver_settings.shadow_offset = Vector2(2, 2)
	ver_settings.shadow_size = 3
	version_label.label_settings = ver_settings
	vb.add_child(version_label)

	var bgm := PSZAudioFX.BGM_TITLE if PSZAssetLoader.exists(PSZAudioFX.BGM_TITLE) else PSZAudioFX.BGM_OPENING
	PSZAudioFX.create_bgm_player(self, bgm, GameState.bgm_volume)


func _process(delta: float) -> void:
	_blink_timer += delta
	if _blink_timer >= 0.6:
		_blink_timer = 0.0
		_prompt_visible = not _prompt_visible
		if prompt_label != null and prompt_label.label_settings != null:
			prompt_label.label_settings.font_color = Color("ffcc00") if _prompt_visible else Color("e6edf3")


func _input(event: InputEvent) -> void:
	if _transitioning:
		return
	if event.is_action_pressed("ui_accept") \
			or (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]) \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed) \
			or (event is InputEventJoypadButton and event.pressed):
		_advance()


func _advance() -> void:
	if _transitioning:
		return
	_transitioning = true
	PSZAudioFX.play_ui_confirm(self)
	# Retail NDS Phantasy Star Zero order: Title -> Character Select -> Mode Select (Single / Multi-Play)
	get_tree().change_scene_to_file("res://scenes/frontend/offline_hub.tscn")
