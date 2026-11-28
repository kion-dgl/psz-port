class_name PSZTheme
extends RefCounted
## Authentic Phantasy Star Zero UI Theme — unified with kion-dgl/psz-godot PszStyle
## and original DS ROM textures (mainmenu_bgs_top.png & titleseq_bgs_csel.png).
## Pale icy-blue glass cards with subtle horizontal scanlines, flush dark-slate title bars,
## crisp white pill rows, and vibrant PSZ amber-orange selection highlights.

# ── PszStyle Blue-Glass Palette ──
const COL_WINDOW_BG := Color(0.66, 0.80, 0.91, 0.88)
const COL_WINDOW_BORDER := Color(0.48, 0.63, 0.75, 1.0)
const COL_INNER_BG := Color(1.0, 1.0, 1.0, 0.34)
const COL_INNER_BORDER := Color(0.59, 0.71, 0.82, 0.55)
const COL_INSET_BG := Color(0.957, 0.976, 1.0, 0.90)
const COL_INSET_BORDER := Color(0.431, 0.573, 0.706, 0.55)
const COL_HEADER_BG := Color(0.16, 0.20, 0.28, 1.0)
const COL_FOOTER_BG := Color(0.118, 0.157, 0.220, 0.94)
const COL_HINT_BG := Color(1.0, 1.0, 1.0, 0.78)
const COL_SCANLINE := Color(0.47, 0.627, 0.784, 0.08)

# ── Text Colors ──
const COL_TEXT_DARK := Color(0.10, 0.10, 0.17, 1.0)
const COL_TEXT_LIGHT := Color(0.23, 0.29, 0.35, 1.0)
const COL_TEXT_MUTED := Color(0.40, 0.45, 0.55, 1.0)
const COL_TEXT_WHITE := Color(1.0, 1.0, 1.0, 1.0)
const COL_TEXT_UP := Color(0.086, 0.431, 0.196, 1.0)
const COL_TEXT_DOWN := Color(0.706, 0.137, 0.137, 1.0)
const COL_TEXT_MESETA := Color(0.82, 0.58, 0.05, 1.0)
const COL_TEXT_GOLD := Color(1.0, 0.831, 0.376, 1.0)

# ── Pill / Selection Accent Colors ──
const COL_PILL_BG := Color(1.0, 1.0, 1.0, 0.86)
const COL_PILL_BORDER := Color(0.59, 0.71, 0.82, 0.45)
const COL_ORANGE := Color(0.941, 0.627, 0.125, 1.0)
const COL_ORANGE_HOVER := Color(0.98, 0.72, 0.24, 1.0)
const COL_ORANGE_BORDER := Color(0.82, 0.50, 0.06, 1.0)
const COL_COBALT := Color(0.18, 0.45, 0.76, 1.0)
const COL_COBALT_HOVER := Color(0.26, 0.56, 0.88, 1.0)

# ── HUD Plate Colors ──
const COL_HUD_BG := Color(0.10, 0.16, 0.29, 0.86)
const COL_HUD_BORDER := Color(0.45, 0.82, 1.0, 0.92)

const TEX_MENU_BACKDROP := "res://assets/textures/ui/psz_menu_backdrop.png"
const TEX_FRAME_WINDOW := "res://assets/textures/ui/psz_frame_window.png"
const TEX_FRAME_HUD := "res://assets/textures/ui/psz_frame_hud.png"
const TEX_FRAME_RIBBON := "res://assets/textures/ui/psz_frame_ribbon.png"
const TEX_PILL_NORMAL := "res://assets/textures/ui/psz_pill_normal.png"
const TEX_PILL_ACTIVE := "res://assets/textures/ui/psz_pill_active.png"

static var _cached_theme: Theme = null
static var _scanline_tex: Texture2D = null
static var _tex_cache: Dictionary = {}


static func _load_ui_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var t: Texture2D = PSZAssetLoader.load_texture(path)
	if t != null:
		_tex_cache[path] = t
	return t


static func _make_9slice(path: String, margin: float, pad_x: float, pad_y: float, modulate_col: Color = Color.WHITE) -> StyleBoxTexture:
	var tex := _load_ui_tex(path)
	if tex == null:
		return null
	var st := StyleBoxTexture.new()
	st.texture = tex
	st.texture_margin_left = margin
	st.texture_margin_right = margin
	st.texture_margin_top = margin
	st.texture_margin_bottom = margin
	st.content_margin_left = pad_x
	st.content_margin_right = pad_x
	st.content_margin_top = pad_y
	st.content_margin_bottom = pad_y
	st.modulate_color = modulate_col
	return st


static func make_chamfer_ribbon() -> StyleBox:
	var st := _make_9slice(TEX_FRAME_RIBBON, 14.0, 18.0, 6.0)
	if st != null:
		return st
	return make_header_style(false)


static func style_outlined_title(lbl: Label, font_size: int = 20) -> void:
	lbl.add_theme_color_override("font_color", COL_TEXT_WHITE)
	lbl.add_theme_color_override("font_outline_color", Color(0.08, 0.14, 0.26, 0.98))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.add_theme_font_size_override("font_size", font_size)


static func scanline_texture() -> Texture2D:
	if _scanline_tex != null:
		return _scanline_tex
	var img := Image.create(1, 4, false, Image.FORMAT_RGBA8)
	img.set_pixel(0, 0, Color(0, 0, 0, 0))
	img.set_pixel(0, 1, Color(0, 0, 0, 0))
	img.set_pixel(0, 2, COL_SCANLINE)
	img.set_pixel(0, 3, COL_SCANLINE)
	_scanline_tex = ImageTexture.create_from_image(img)
	return _scanline_tex


static func attach_scanlines(panel: Control) -> void:
	if panel == null:
		return
	var overlay: TextureRect = panel.get_node_or_null("ScanlineOverlay")
	if overlay == null:
		overlay = TextureRect.new()
		overlay.name = "ScanlineOverlay"
		overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		overlay.texture = scanline_texture()
		overlay.stretch_mode = TextureRect.STRETCH_TILE
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(overlay)
	panel.move_child(overlay, 0)


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()

	t.set_color("font_color", "Label", COL_TEXT_DARK)
	t.set_font_size("font_size", "Label", 14)

	t.set_stylebox("panel", "PanelContainer", make_window_style())

	# Crisp white-glass pills that highlight in PSZ amber-orange
	t.set_stylebox("normal", "Button", make_pill_style(false))
	t.set_stylebox("hover", "Button", make_button_style(Color(1.0, 0.80, 0.42, 0.95), COL_ORANGE_BORDER, 2))
	t.set_stylebox("pressed", "Button", make_pill_style(true))
	t.set_stylebox("focus", "Button", make_button_style(Color(1.0, 0.84, 0.50, 0.96), COL_ORANGE_BORDER, 2))
	t.set_stylebox("disabled", "Button", make_button_style(Color(0.86, 0.90, 0.94, 0.65), COL_PILL_BORDER, 1))
	t.set_color("font_color", "Button", COL_TEXT_DARK)
	t.set_color("font_hover_color", "Button", COL_TEXT_DARK)
	t.set_color("font_focus_color", "Button", COL_TEXT_DARK)
	t.set_color("font_pressed_color", "Button", COL_TEXT_DARK)
	t.set_color("font_disabled_color", "Button", COL_TEXT_MUTED)
	t.set_font_size("font_size", "Button", 14)

	t.set_stylebox("normal", "OptionButton", make_pill_style(false))
	t.set_stylebox("hover", "OptionButton", make_button_style(Color(1.0, 0.80, 0.42, 0.95), COL_ORANGE_BORDER, 2))
	t.set_color("font_color", "OptionButton", COL_TEXT_DARK)
	t.set_color("font_hover_color", "OptionButton", COL_TEXT_DARK)

	t.set_stylebox("normal", "LineEdit", make_inset_style())
	t.set_stylebox("focus", "LineEdit", make_button_style(Color.WHITE, COL_ORANGE, 2))
	t.set_color("font_color", "LineEdit", COL_TEXT_DARK)
	t.set_color("caret_color", "LineEdit", COL_ORANGE)
	t.set_color("selection_color", "LineEdit", Color(0.35, 0.72, 1.0, 0.45))

	t.set_stylebox("panel", "ItemList", make_inset_style())
	t.set_stylebox("selected", "ItemList", make_pill_style(true))
	t.set_stylebox("selected_focus", "ItemList", make_pill_style(true))
	t.set_color("font_color", "ItemList", COL_TEXT_DARK)
	t.set_color("font_selected_color", "ItemList", COL_TEXT_DARK)
	t.set_color("font_hovered_color", "ItemList", COL_COBALT)
	t.set_font_size("font_size", "ItemList", 14)

	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.12, 0.20, 0.32, 0.92)
	pb_bg.border_color = Color(0.55, 0.75, 0.92, 0.9)
	pb_bg.set_border_width_all(1)
	pb_bg.set_corner_radius_all(3)
	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(1.0, 1.0, 1.0, 1.0)
	pb_fill.set_corner_radius_all(2)
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	t.set_color("default_color", "RichTextLabel", COL_TEXT_DARK)

	_cached_theme = t
	return t


static func apply(node: Control) -> void:
	if node != null:
		node.theme = get_theme()


static func make_window_style(alpha: float = 0.94) -> StyleBox:
	var st := _make_9slice(TEX_FRAME_WINDOW, 18.0, 8.0, 8.0, Color(1.0, 1.0, 1.0, alpha))
	if st != null:
		return st
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(COL_WINDOW_BG.r, COL_WINDOW_BG.g, COL_WINDOW_BG.b, alpha)
	sb.border_color = COL_WINDOW_BORDER
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 3.0
	sb.content_margin_right = 3.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	sb.shadow_color = Color(0.02, 0.06, 0.14, 0.36)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_inner_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_INNER_BG
	sb.border_color = COL_INNER_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func make_inset_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_INSET_BG
	sb.border_color = COL_INSET_BORDER
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func make_header_style(gold_rule: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_HEADER_BG
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	if gold_rule:
		sb.border_color = COL_ORANGE
		sb.border_width_bottom = 2
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 7.0
	return sb


static func make_footer_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_FOOTER_BG
	sb.border_color = Color(1.0, 1.0, 1.0, 0.14)
	sb.border_width_top = 1
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func make_hint_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_HINT_BG
	sb.border_color = COL_WINDOW_BORDER
	sb.border_width_top = 1
	sb.corner_radius_bottom_left = 3
	sb.corner_radius_bottom_right = 3
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


static func make_hud_style() -> StyleBox:
	var st := _make_9slice(TEX_FRAME_HUD, 16.0, 8.0, 6.0, Color(1.0, 1.0, 1.0, 0.94))
	if st != null:
		return st
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_HUD_BG
	sb.border_color = COL_HUD_BORDER
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.shadow_color = Color(0.0, 0.04, 0.10, 0.45)
	sb.shadow_size = 5
	return sb


static func make_pill_style(selected: bool) -> StyleBox:
	var st := _make_9slice(TEX_PILL_ACTIVE if selected else TEX_PILL_NORMAL, 12.0, 12.0, 6.0)
	if st != null:
		return st
	var sb := StyleBoxFlat.new()
	if selected:
		sb.bg_color = COL_ORANGE
		sb.border_color = COL_ORANGE_BORDER
		sb.set_border_width_all(2)
	else:
		sb.bg_color = COL_PILL_BG
		sb.border_color = COL_PILL_BORDER
		sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	return sb


static func make_button_style(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	return sb


static func style_primary_button(btn: Button) -> void:
	btn.add_theme_stylebox_override("normal", make_pill_style(true))
	btn.add_theme_stylebox_override("hover", make_button_style(COL_ORANGE_HOVER, COL_ORANGE_BORDER, 2))
	btn.add_theme_stylebox_override("pressed", make_button_style(Color(0.82, 0.46, 0.05, 1.0), COL_ORANGE_BORDER, 2))
	btn.add_theme_stylebox_override("focus", make_button_style(COL_ORANGE_HOVER, Color.WHITE, 2))
	btn.add_theme_stylebox_override("disabled", make_button_style(Color(0.76, 0.82, 0.88, 0.72), COL_WINDOW_BORDER, 1))
	btn.add_theme_color_override("font_color", COL_TEXT_DARK)
	btn.add_theme_color_override("font_hover_color", COL_TEXT_DARK)
	btn.add_theme_color_override("font_focus_color", COL_TEXT_DARK)
	btn.add_theme_color_override("font_disabled_color", COL_TEXT_MUTED)


static func style_tab_button(btn: Button, active: bool) -> void:
	var st := make_pill_style(active)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", make_button_style(COL_ORANGE_HOVER if active else Color(1.0, 0.86, 0.56, 0.94), COL_ORANGE_BORDER, 2 if active else 1))
	btn.add_theme_stylebox_override("pressed", make_pill_style(true))
	btn.add_theme_stylebox_override("focus", st)
	btn.add_theme_color_override("font_color", COL_TEXT_DARK)
	btn.add_theme_color_override("font_hover_color", COL_TEXT_DARK)
	btn.add_theme_font_size_override("font_size", 12)


static func style_row_button(btn: Button, selected: bool) -> void:
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var st := make_pill_style(selected)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", make_button_style(COL_ORANGE_HOVER if selected else Color(1.0, 0.88, 0.62, 0.95), COL_ORANGE_BORDER, 2 if selected else 1))
	btn.add_theme_stylebox_override("pressed", make_pill_style(true))
	btn.add_theme_stylebox_override("focus", st)
	btn.add_theme_color_override("font_color", COL_TEXT_DARK)
	btn.add_theme_color_override("font_hover_color", COL_TEXT_DARK)
