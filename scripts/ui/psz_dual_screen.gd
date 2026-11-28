class_name PSZDualScreen
extends Control
## Single Widescreen (1280x720) default viewport shell with F2 toggle to Classic DS Dual-Screen.
## In Widescreen mode (default):
##   - top_root fills the entire 1280x720 screen (full-bleed 3D gameplay / visuals).
##   - bottom_root overlays transparently (1280x720) for HUD, Shop/Guild/Pause panels, and frontend UI.
## Pressing F2 toggles between Single Widescreen and Classic DS Dual-Screen.

const WIDE_W := 1280
const WIDE_H := 720
const DS_W := 480
const DS_H := 360

var top_root: Control
var top_viewport_container: SubViewportContainer
var top_viewport: SubViewport
var top_overlay: Control
var bottom_root: Control
var bot_bg: ColorRect
var hinge_bar: ColorRect
var is_widescreen: bool = true
var _use_3d_top: bool = true


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		toggle_layout_mode()


func toggle_layout_mode() -> void:
	is_widescreen = not is_widescreen
	_apply_layout()


func _apply_layout() -> void:
	if top_root == null or bottom_root == null or hinge_bar == null:
		return
	if is_widescreen:
		# Single Full-Bleed Widescreen View (1280x720)
		top_root.position = Vector2(0, 0)
		top_root.size = Vector2(WIDE_W, WIDE_H)
		hinge_bar.visible = false
		bottom_root.position = Vector2(0, 0)
		bottom_root.size = Vector2(WIDE_W, WIDE_H)
		bottom_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if bot_bg != null:
			bot_bg.visible = not _use_3d_top
	else:
		# Classic Centered DS Dual-Screen (Top 480x360 + Bottom 480x360 inside 1280x720)
		var x0 := float(WIDE_W - DS_W) * 0.5
		top_root.position = Vector2(x0, 0)
		top_root.size = Vector2(DS_W, DS_H)
		hinge_bar.visible = true
		hinge_bar.position = Vector2(x0, DS_H - 1)
		hinge_bar.size = Vector2(DS_W, 2)
		bottom_root.position = Vector2(x0, DS_H)
		bottom_root.size = Vector2(DS_W, DS_H)
		bottom_root.mouse_filter = Control.MOUSE_FILTER_PASS
		if bot_bg != null:
			bot_bg.visible = true


func build(use_3d_top: bool = true) -> void:
	_use_3d_top = use_3d_top
	for c in get_children():
		c.queue_free()

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.04, 0.09, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Primary Viewport / Visual Layer (1280x720 in Widescreen)
	top_root = Control.new()
	top_root.name = "TopScreen"
	top_root.position = Vector2(0, 0)
	top_root.size = Vector2(WIDE_W, WIDE_H)
	top_root.clip_contents = true
	add_child(top_root)

	if use_3d_top:
		top_viewport_container = SubViewportContainer.new()
		top_viewport_container.name = "TopViewportContainer"
		top_viewport_container.set_anchors_preset(Control.PRESET_FULL_RECT)
		top_viewport_container.stretch = true
		top_root.add_child(top_viewport_container)

		top_viewport = SubViewport.new()
		top_viewport.name = "TopViewport"
		top_viewport.size = Vector2i(WIDE_W, WIDE_H)
		top_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		top_viewport.own_world_3d = true
		top_viewport_container.add_child(top_viewport)

	top_overlay = Control.new()
	top_overlay.name = "TopOverlay"
	top_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	top_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_root.add_child(top_overlay)

	# DS Hinge Divider (only shown in F2 Dual-Screen mode)
	hinge_bar = ColorRect.new()
	hinge_bar.name = "DSHinge"
	hinge_bar.color = Color(0.14, 0.28, 0.46, 1.0)
	hinge_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hinge_bar)

	# Interactive UI / HUD / Overlay Layer (transparent full-screen overlay in Widescreen!)
	bottom_root = Control.new()
	bottom_root.name = "BottomScreen"
	bottom_root.position = Vector2(0, 0)
	bottom_root.size = Vector2(WIDE_W, WIDE_H)
	bottom_root.clip_contents = true
	add_child(bottom_root)

	bot_bg = ColorRect.new()
	bot_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bot_bg.color = Color(0.04, 0.08, 0.16, 0.88)
	bot_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_root.add_child(bot_bg)

	_apply_layout()
