class_name PSZPasswordUI
extends Control
## Dedicated 1:1 Password Vending Machine Terminal (Underground Sewer s00e_sa4, ROM shop_id=9).
## Authentic 8-digit numeric entry (XXXX-XXXX) with clickable/touchable keypad + keyboard input.
## Redeems official NA/EU Phantasy Star Zero secret passwords once per character.

signal closed()

const PASSWORD_TABLE := {
	"78393594": {"label": "Blade Cannon", "item_id": "wpn_222", "item_type": "weapon", "qty": 1},
	"57038252": {"label": "Selvaria's Spear", "item_id": "wpn_086", "item_type": "weapon", "qty": 1},
	"42942273": {"label": "Selvaria's Shield", "item_id": "wpn_127", "item_type": "weapon", "qty": 1},
	"51396877": {"label": "Caduceus", "item_id": "wpn_299", "item_type": "weapon", "qty": 1},
	"91856189": {"label": "CONSOLES+", "item_id": "wpn_208", "item_type": "weapon", "qty": 1},
	"71625792": {"label": "Game Master", "item_id": "wpn_206", "item_type": "weapon", "qty": 1},
	"55310215": {"label": "InGame:Greg&Kiri", "item_id": "wpn_240", "item_type": "weapon", "qty": 1},
	"31710109": {"label": "Nintendo Power", "item_id": "wpn_265", "item_type": "weapon", "qty": 1},
	"47757197": {"label": "Lassi Soul x5", "item_id": "itm_lassi_soul", "item_type": "consumable", "qty": 5},
	"34701424": {"label": "Puyo Soul x5", "item_id": "itm_puyo_soul", "item_type": "consumable", "qty": 5},
	"94756843": {"label": "Toppi Soul x5", "item_id": "itm_toppi_soul", "item_type": "consumable", "qty": 5},
}

var _digits: String = ""
var _slot_panels: Array[PanelContainer] = []
var _slot_labels: Array[Label] = []
var _status_lbl: Label
var _submit_btn: Button
var _first_key_btn: Button


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _ready() -> void:
	PSZTheme.apply(self)

	# Subtle dim backdrop so the terminal stands out cleanly over the sewer vending machine
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.05, 0.10, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.name = "PasswordTerminalCard"
	card.custom_minimum_size = Vector2(440.0, 0.0)
	card.add_theme_stylebox_override("panel", PSZTheme.make_window_style(0.92))
	PSZTheme.attach_scanlines(card)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	# Header Bar
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", PSZTheme.make_header_style(true))
	vb.add_child(hdr)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 8)
	hdr.add_child(hrow)

	var title := Label.new()
	title.text = "PASSWORD VENDING MACHINE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", PSZTheme.COL_TEXT_WHITE)
	title.add_theme_font_size_override("font_size", 15)
	hrow.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "[B] CLOSE"
	close_btn.custom_minimum_size = Vector2(64, 24)
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.pressed.connect(close_machine)
	hrow.add_child(close_btn)

	# Inner Frosted Body
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 14)
	pad.add_theme_constant_override("margin_right", 14)
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_bottom", 6)
	vb.add_child(pad)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	pad.add_child(body)

	var prompt := Label.new()
	prompt.text = "Enter an 8-digit Password to receive a special item."
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
	prompt.add_theme_font_size_override("font_size", 13)
	body.add_child(prompt)

	# 8-Digit Code Display (XXXX - XXXX)
	var disp_inset := PanelContainer.new()
	disp_inset.add_theme_stylebox_override("panel", PSZTheme.make_inset_style())
	body.add_child(disp_inset)

	var drow := HBoxContainer.new()
	drow.alignment = BoxContainer.ALIGNMENT_CENTER
	drow.add_theme_constant_override("separation", 6)
	disp_inset.add_child(drow)

	_slot_panels.clear()
	_slot_labels.clear()
	for i in range(8):
		if i == 4:
			var dash := Label.new()
			dash.text = "-"
			dash.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
			dash.add_theme_font_size_override("font_size", 20)
			drow.add_child(dash)
		var sp := PanelContainer.new()
		sp.custom_minimum_size = Vector2(36, 44)
		var sl := Label.new()
		sl.text = "_"
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl.add_theme_font_size_override("font_size", 22)
		sl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK)
		sp.add_child(sl)
		drow.add_child(sp)
		_slot_panels.append(sp)
		_slot_labels.append(sl)

	# 3x4 Numeric Keypad
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)

	var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "CLR", "0", "DEL"]
	for k in keys:
		var btn := Button.new()
		btn.text = k
		btn.custom_minimum_size = Vector2(0, 42)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 16)
		var key_val: String = k
		btn.pressed.connect(func(): _on_keypad_pressed(key_val))
		grid.add_child(btn)
		if _first_key_btn == null:
			_first_key_btn = btn

	# Submit Pill Button
	_submit_btn = Button.new()
	_submit_btn.text = "ENTER PASSWORD"
	_submit_btn.custom_minimum_size = Vector2(0, 40)
	_submit_btn.add_theme_font_size_override("font_size", 14)
	PSZTheme.style_primary_button(_submit_btn)
	_submit_btn.pressed.connect(_on_submit_pressed)
	body.add_child(_submit_btn)

	# Status Message Banner
	_status_lbl = Label.new()
	_status_lbl.text = "Use keypad or number keys (0-9). Enter to confirm."
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_LIGHT)
	_status_lbl.add_theme_font_size_override("font_size", 12)
	body.add_child(_status_lbl)

	# Footer Hint
	var foot := PanelContainer.new()
	foot.add_theme_stylebox_override("panel", PSZTheme.make_hint_style())
	vb.add_child(foot)
	var flbl := Label.new()
	flbl.text = "0-9: Input   Backspace: Erase   Enter: Submit   Esc: Leave"
	flbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_LIGHT)
	flbl.add_theme_font_size_override("font_size", 11)
	foot.add_child(flbl)

	_refresh_display()
	if _first_key_btn != null:
		_first_key_btn.grab_focus()


func open_machine() -> void:
	_digits = ""
	visible = true
	if _status_lbl != null:
		_status_lbl.text = "Enter an 8-digit NA/EU password."
		_status_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_LIGHT)
	_refresh_display()
	if _first_key_btn != null:
		_first_key_btn.grab_focus()


func close_machine() -> void:
	if visible:
		PSZAudioFX.play_ui_cancel(self)
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		if not event.is_echo():
			close_machine()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ds_b"):
		if not event.is_echo():
			_pop_digit()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ds_start") or event.is_action_pressed("ds_x"):
		if not event.is_echo():
			_on_submit_pressed()
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey) or not event.pressed:
		return
	var kc: int = event.keycode
	if kc >= KEY_0 and kc <= KEY_9:
		_push_digit(str(kc - KEY_0))
		get_viewport().set_input_as_handled()
	elif kc >= KEY_KP_0 and kc <= KEY_KP_9:
		_push_digit(str(kc - KEY_KP_0))
		get_viewport().set_input_as_handled()
	elif kc == KEY_BACKSPACE:
		_pop_digit()
		get_viewport().set_input_as_handled()
	elif kc == KEY_DELETE or kc == KEY_C:
		_clear_digits()
		get_viewport().set_input_as_handled()
	elif kc == KEY_ENTER or kc == KEY_KP_ENTER:
		if not event.echo:
			_on_submit_pressed()
		get_viewport().set_input_as_handled()
	elif kc == KEY_ESCAPE:
		if not event.echo:
			close_machine()
		get_viewport().set_input_as_handled()


func _on_keypad_pressed(k: String) -> void:
	if k == "CLR":
		_clear_digits()
	elif k == "DEL":
		_pop_digit()
	else:
		_push_digit(k)


func _push_digit(d: String) -> void:
	if _digits.length() >= 8:
		return
	_digits += d
	PSZAudioFX.play_ui_cursor(self)
	_refresh_display()
	if _first_key_btn != null:
		_first_key_btn.grab_focus()


func _pop_digit() -> void:
	if _digits.is_empty():
		return
	_digits = _digits.substr(0, _digits.length() - 1)
	PSZAudioFX.play_ui_cursor(self)
	_refresh_display()
	if _first_key_btn != null:
		_first_key_btn.grab_focus()


func _clear_digits() -> void:
	_digits = ""
	PSZAudioFX.play_ui_cursor(self)
	_refresh_display()
	if _first_key_btn != null:
		_first_key_btn.grab_focus()


func _refresh_display() -> void:
	if _slot_labels.is_empty():
		return
	for i in range(8):
		var has_d := i < _digits.length()
		var is_cur := i == _digits.length()
		_slot_labels[i].text = _digits[i] if has_d else "_"
		var s := StyleBoxFlat.new()
		s.bg_color = Color(1.0, 0.96, 0.86, 0.95) if is_cur else Color(1.0, 1.0, 1.0, 0.85)
		s.border_color = PSZTheme.COL_ORANGE if is_cur else Color(0.45, 0.60, 0.76, 0.75)
		s.set_border_width_all(2 if is_cur else 1)
		s.set_corner_radius_all(4)
		_slot_panels[i].add_theme_stylebox_override("panel", s)
	if _submit_btn != null:
		_submit_btn.disabled = _digits.length() < 8


static func hash_password_fullwidth_md5(digits: String) -> String:
	var bytes := PackedByteArray()
	bytes.resize(digits.length() * 2)
	for i in range(digits.length()):
		var cp := digits.unicode_at(i)
		var fw := 0xFF10 + (cp - 0x30) if (cp >= 0x30 and cp <= 0x39) else cp
		bytes[i * 2] = fw & 0xFF
		bytes[i * 2 + 1] = (fw >> 8) & 0xFF
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(bytes)
	return ctx.finish().hex_encode().to_lower()


func _on_submit_pressed() -> void:
	var res := submit_code(_digits)
	if bool(res.get("ok", false)):
		PSZAudioFX.play_ui_confirm(self)
		_status_lbl.text = str(res["message"])
		_status_lbl.add_theme_color_override("font_color", Color(0.10, 0.56, 0.24))
		_digits = ""
		_refresh_display()
		if _first_key_btn != null:
			_first_key_btn.grab_focus()
	else:
		PSZAudioFX.play_ui_cancel(self)
		_status_lbl.text = str(res["message"])
		_status_lbl.add_theme_color_override("font_color", Color(0.78, 0.20, 0.20))


func submit_code(raw_code: String) -> Dictionary:
	var clean := raw_code.replace("-", "").replace(" ", "").strip_edges()
	if clean.length() != 8:
		return {"ok": false, "reason": "incomplete", "message": "Please enter all 8 digits."}
	var md5_hex := hash_password_fullwidth_md5(clean)
	var entry: Dictionary = {}
	GameState.db.ensure_loaded()
	for pe in GameState.db.passwords_list:
		var pd: Dictionary = pe as Dictionary
		if str(pd.get("md5_utf16le_fw", "")).to_lower() == md5_hex:
			entry = pd
			break
	if entry.is_empty() and GameState.db.passwords_list.is_empty() and PASSWORD_TABLE.has(clean):
		entry = PASSWORD_TABLE[clean]
	if entry.is_empty():
		return {"ok": false, "reason": "invalid", "message": "Invalid password. Please check the 8-digit code."}
	var ch := GameState.get_active_character()
	if ch == null:
		return {"ok": false, "reason": "no_char", "message": "No active character."}
	var formatted := "%s-%s" % [clean.substr(0, 4), clean.substr(4, 4)]
	var fkey := "pw_" + formatted
	if int(ch.story_flags.get(fkey, 0)) > 0:
		return {"ok": false, "reason": "used", "message": "Password %s has already been used." % formatted}
	ch.story_flags[fkey] = 1
	ch.add_item(str(entry["item_id"]), str(entry.get("item_type", "weapon")), int(entry.get("qty", 1)))
	GameState.save_characters()
	return {
		"ok": true,
		"reason": "redeemed",
		"item_id": str(entry["item_id"]),
		"label": str(entry.get("label", str(entry["item_id"]))),
		"message": "Password accepted! Received %s!" % str(entry.get("label", str(entry["item_id"]))),
	}
