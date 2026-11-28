extends Control
## Dual-Screen Port Progress Tracker backed by res://port/manifest.json.

const ASSET_CREDIT := {"extracted": 0.15, "converted": 0.85, "ported": 0.85, "verified": 1.0}
const CONTENT_CREDIT := {"in_progress": 0.25, "ported": 0.85, "verified": 1.0}
const CODE_CREDIT := {"in_progress": 0.25, "ported": 0.85, "verified": 1.0}

var shell: PSZDualScreen
var top_text: RichTextLabel
var bot_text: RichTextLabel


func _ready() -> void:
	shell = PSZDualScreen.new()
	add_child(shell)
	shell.build(false)

	var bm := MarginContainer.new()
	bm.set_anchors_preset(Control.PRESET_FULL_RECT)
	bm.add_theme_constant_override("margin_left", 40)
	bm.add_theme_constant_override("margin_right", 40)
	bm.add_theme_constant_override("margin_top", 28)
	bm.add_theme_constant_override("margin_bottom", 28)
	shell.bottom_root.add_child(bm)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 14)
	bm.add_child(bvb)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 24)
	bvb.add_child(cols)

	top_text = RichTextLabel.new()
	top_text.bbcode_enabled = true
	top_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(top_text)

	bot_text = RichTextLabel.new()
	bot_text.bbcode_enabled = true
	bot_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(bot_text)

	var back_btn := Button.new()
	back_btn.custom_minimum_size = Vector2(0, 44)
	back_btn.text = "< BACK TO MODE SELECT"
	back_btn.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/frontend/mode_select.tscn"))
	bvb.add_child(back_btn)
	back_btn.grab_focus()
	_populate()


func _populate() -> void:
	var m := GameState.load_port_manifest()
	if m.is_empty():
		top_text.text = "No manifest found."
		return
	var a_tot := 0; var a_conv := 0; var a_cr := 0.0; var a_cats := {}
	for d in m.get("data_files", []):
		if d.get("scope", "offline") != "offline": continue
		a_tot += 1
		var st := str(d.get("status", "todo"))
		a_cr += ASSET_CREDIT.get(st, 0.0)
		if st in ["converted", "ported", "verified"]: a_conv += 1
		var cat := str(d.get("category", "other"))
		if not a_cats.has(cat): a_cats[cat] = {"total": 0, "conv": 0}
		a_cats[cat]["total"] += 1
		if st in ["converted", "ported", "verified"]: a_cats[cat]["conv"] += 1

	var c_tot := 0; var c_done := 0; var c_cr := 0.0
	for arr in m.get("content", {}).values():
		for item in arr:
			if item.get("scope", "offline") == "offline":
				c_tot += 1
				var st := str(item.get("status", "todo"))
				c_cr += CONTENT_CREDIT.get(st, 0.0)
				if st in ["ported", "verified"]: c_done += 1

	var l_tot := 0; var l_cr := 0.0; var u_tot := 0; var u_done := 0
	for u in m.get("units", []):
		if u.get("scope", "offline") == "offline":
			u_tot += 1
			var lines := int(u.get("lines", 0))
			var st := str(u.get("status", "todo"))
			l_tot += lines; l_cr += float(lines) * CODE_CREDIT.get(st, 0.0)
			if st in ["ported", "verified"]: u_done += 1

	var a_pct := (a_cr / float(a_tot) * 100.0) if a_tot > 0 else 0.0
	var c_pct := (c_cr / float(c_tot) * 100.0) if c_tot > 0 else 0.0
	var u_pct := (l_cr / float(l_tot) * 100.0) if l_tot > 0 else 0.0
	var overall := a_pct * 0.30 + c_pct * 0.25 + u_pct * 0.45

	top_text.text = "\n".join([
		"[b][color=#38d6ff]PSZ-GODOT-PORT // PORT TRACKER[/color][/b]",
		"Clean-Room BYO-ROM | OFFLINE=ON | WI-FI=OFF",
		"",
		"[b][color=#1fe0b0]OVERALL OFFLINE PORT: %.2f%%[/color][/b]" % overall,
		"1. Open Assets (30%%): %.2f%% (%d / %d)" % [a_pct, a_conv, a_tot],
		"2. Content     (25%%): %.2f%% (%d / %d)" % [c_pct, c_done, c_tot],
		"3. Game Logic  (45%%): %.2f%% (%d / %d units)" % [u_pct, u_done, u_tot],
	])

	var bl := PackedStringArray(["[b][color=#38d6ff]Asset Categories (Converted / Total)[/color][/b]"])
	var ak := a_cats.keys()
	ak.sort()
	for k in ak:
		bl.append(" • %-16s %4d / %d" % [k, a_cats[k]["conv"], a_cats[k]["total"]])
	bot_text.text = "\n".join(bl)
