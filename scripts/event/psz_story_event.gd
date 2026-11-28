extends Control
## Standalone Story Event Scene (ov017) — delegates directly to the 1:1 ZBB Visual Novel Engine (PSZVNOverlay).

var vn_overlay: PSZVNOverlay


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	GameState.db.ensure_loaded()
	var ch := GameState.ensure_default_character()
	var r := ch.get_race_index(GameState.db)
	var chap := clampi(ch.get_effective_progress(GameState.db) / 1000, 1, 7)

	var sk := "st01h_ev00"
	if chap <= 3:
		var rch := "n" if r == 1 else ("c" if r == 2 else "h")
		sk = "st%02d%s_ev00" % [chap, rch]
	elif chap <= 6:
		sk = "st%02ds_ev00" % chap
	else:
		sk = "st07h_ev00" if r == 0 else "st07nc_ev00"

	vn_overlay = PSZVNOverlay.new()
	add_child(vn_overlay)
	vn_overlay.finished.connect(_on_finished)

	var bgm := "res://assets/audio/bgm/seq_bgm_light_hero1.mp3"
	if not PSZAssetLoader.exists(bgm):
		bgm = PSZAudioFX.BGM_CITY
	var fallback_bgm := PSZAudioFX.create_bgm_player(self, bgm, GameState.bgm_volume, true, false)

	if not vn_overlay.play_script(sk):
		vn_overlay.play_script("st01h_ev00")
	if not PSZAudioFX._has_playing_vn_bgm_global(get_tree()):
		PSZAudioFX.resume_bgm(fallback_bgm)


func _on_finished(_sk: String) -> void:
	GameState.enter_area("00")
