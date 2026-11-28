class_name PSZShopUI
extends Control
## Diegetic Phantasy Star Zero Counter & Shop UI — modeled directly after kion-dgl/psz-godot
## PszStyle + ShopDetail ("Style A: PSZ Blue Glass"):
##   - Left-anchored 2-card frosted blue glass overlay (~810px wide on 1280x720), leaving the
##     right ~440px open so the 3D Dairon City shopkeeper stays visible beside the menu!
##   - Left Body Card (448px): dark-slate title bar, orange/white pill tabs, scrollable split
##     pill rows (name left | price right), and persistent hint + Meseta footer bar.
##   - Right Detail Card (346px): dark-slate header with 2px gold rule + rarity/category badge,
##     frosted ice-white 1-attribute-per-row stat comparison inset (green/red equip deltas),
##     orange confirm pill, and dark status footer.
##   - Full keyboard + mouse flow: Up/Down/W/S move cursor, Left/Right/A/D switch tabs,
##     Enter/Space/J or double-click / Confirm button acts, Esc/K closes.

signal closed()
signal city_district_requested(room_id: String, sub_dir: String, title: String)
signal quest_deploy_requested(quest: Dictionary)
signal vn_event_requested(script_key: String, title: String)
signal theater_event_requested(script_key: String, title: String, initial_regs: Dictionary)

const THEATER_FILTERS: Array[String] = ["all", "story", "sub", "extras", "other_routes"]
const THEATER_FILTER_LABELS := {
	"all": "ALL SCENES",
	"story": "STORY (CH.1-7)",
	"sub": "SUB-QUESTS (SQ.1-15)",
	"extras": "EPILOGUES & CREDITS",
	"other_routes": "OTHER RACE ROUTES",
}
const SUBQUEST_TITLES: Array[String] = [
	"A Small Friend", "Waltz of Rage", "Mayor's Mission", "Devilish Return",
	"Get Connected", "Future Hunters", "Fallen Flowers", "Ana's Request",
	"Mother's Memory", "Third Daughter", "Eternal Tower", "Mayor's Quest",
	"I Love Ruins!", "2 Sets of Heroes", "To the Future",
]
const STORY_ROUTE_CHAPTERS: Dictionary = {
	"h_1": [
		["st01h_ev00", "Ch.1 Opening — Gate to the Surface"],
		["st01h_ev01", "Ch.1 — Hunters' Guild Orientation"],
		["st01h_ev02", "Ch.1 — Mayor Dairon's First Briefing"],
		["st01h_ev03", "Ch.1 — Partnering at the Guild Counter"],
		["st01h_ev04", "Ch.1 — Arrival at Gurhacia Valley"],
		["st01h_ev05", "Ch.1 — Clearing the Valley Trail"],
		["st01h_ev06", "Ch.1 — Finding Sarisa in the Valley"],
		["st01h_ev07", "Ch.1 — Confronting Reyburn!"],
		["st01h_ev08", "Ch.1 — Victory Over Reyburn & Return"],
	],
	"n_1": [
		["st01n_ev00", "Ch.1 Opening — Awakening in Ozette"],
		["st01n_ev10", "Ch.1 — Reunion in the Misty Forest"],
		["st01n_ev01", "Ch.1 — Dairon City Guild Arrival"],
		["st01n_ev02", "Ch.1 — Searching for Kai in Ozette"],
		["st01n_ev03", "Ch.1 — Deeper into the Wetlands"],
		["st01n_ev04", "Ch.1 — Taking a Breather in the Swamp"],
		["st01n_ev05", "Ch.1 — Closing In on Kai"],
		["st01n_ev06", "Ch.1 — Octo Diablo & Rescuing Kai!"],
		["st01n_ev07", "Ch.1 — Escaping Ozette Together"],
	],
	"c_1": [
		["st01c_ev00", "Ch.1 Opening — Waking Beneath Rioh"],
		["st01c_ev01", "Ch.1 — Settling into Dairon City"],
		["st01c_ev02", "Ch.1 — First Footsteps on the Snow"],
		["st01c_ev03", "Ch.1 — Midpoint Snowfield Rest"],
		["st01c_ev04", "Ch.1 — Fragments of Lost Memory"],
		["st01c_ev05", "Ch.1 — Signals in the Frozen Air"],
		["st01c_ev06", "Ch.1 — Confronting the Rioh Beast"],
		["st01c_ev07", "Ch.1 — Defeating Chaos & Mobius"],
	],
	"h_2": [
		["st02h_ev00", "Ch.2 — Back at the Guild Counter"],
		["st02h_ev01", "Ch.2 — Sarisa's Surface Promenade"],
		["st02h_ev02", "Ch.2 — Mayor Dairon's Snowfield Mandate"],
		["st02h_ev03", "Ch.2 — Gray's Briefing with Kai"],
		["st02h_ev04", "Ch.2 — Entering Rioh Snowfield"],
		["st02h_ev05", "Ch.2 — Truth About the Great Blank"],
		["st02h_ev06", "Ch.2 — Searching Through the Blizzards"],
		["st02h_ev07", "Ch.2 — Cries for Help in the Snow"],
		["st02h_ev08", "Ch.2 — Rescuing Expedition Member Doug"],
		["st02h_ev09", "Ch.2 — Defeating the Rioh Pack & Return"],
	],
	"n_2": [
		["st02n_ev00", "Ch.2 — Guild Victory Celebration"],
		["st02n_ev01", "Ch.2 — Dairon Sightseeing Story"],
		["st02n_ev02", "Ch.2 — Mayor Dairon's Valley Mandate"],
		["st02n_ev03", "Ch.2 — Kai's Counter Introduction"],
		["st02n_ev04", "Ch.2 — Returning to Gurhacia Valley"],
		["st02n_ev05", "Ch.2 — Finding the Missing Expedition"],
		["st02n_ev06", "Ch.2 — Confronting Reyburn in the Valley"],
		["st02n_ev07", "Ch.2 — Gurhacia Rescue Complete"],
	],
	"c_2": [
		["st02c_ev00", "Ch.2 — Home Safely from Rioh"],
		["st02c_ev01", "Ch.2 — Sunlight Over Dairon Plaza"],
		["st02c_ev02", "Ch.2 — Mayor Dairon's Ozette Mandate"],
		["st02c_ev03", "Ch.2 — Rejoining Sarisa at the Guild"],
		["st02c_ev04", "Ch.2 — Into the Ozette Wetlands"],
		["st02c_ev05", "Ch.2 — Distress Cries in the Marsh"],
		["st02c_ev06", "Ch.2 — Following Mohn's Trail"],
		["st02c_ev07", "Ch.2 — Closing on the Swamp Clearing"],
		["st02c_ev08", "Ch.2 — Rescuing Scientist Mohn"],
		["st02c_ev09", "Ch.2 — Victory in Ozette & Return"],
	],
	"h_3": [
		["st03h_ev00", "Ch.3 — Recovered Expedition at the Guild"],
		["st03h_ev01", "Ch.3 — Mayor Dairon's Investigation Order"],
		["st03h_ev02", "Ch.3 — Nicolas Reveals Ogi & the Artifact"],
		["st03h_ev03", "Ch.3 — Deploying to Ozette Wetlands"],
		["st03h_ev04", "Ch.3 — Deep-Swamp CAST Tracks"],
		["st03h_ev05", "Ch.3 — Octo Diablo Ambush!"],
		["st03h_ev06", "Ch.3 — Ozette Investigation Report"],
	],
	"n_3": [
		["st03n_ev00", "Ch.3 — Summoned to the Mayor's Office"],
		["st03n_ev01", "Ch.3 — Mayor Dairon's Rioh Briefing"],
		["st03n_ev02", "Ch.3 — Nicolas & the Relics Discovery"],
		["st03n_ev03", "Ch.3 — Deploying to Rioh Snowfield"],
		["st03n_ev04", "Ch.3 — Tracking Rogue CASTs in the Ice"],
		["st03n_ev05", "Ch.3 — Rioh Snowfield Boss Clash!"],
		["st03n_ev06", "Ch.3 — Snowfield Sweep Debriefing"],
	],
	"c_3": [
		["st03c_ev00", "Ch.3 — Mayor Dairon's Gurhacia Order"],
		["st03c_ev01", "Ch.3 — Nicolas Inspects the Memory Core"],
		["st03c_ev02", "Ch.3 — Return to Gurhacia Valley"],
		["st03c_ev03", "Ch.3 — Clues Along the Valley Cliffs"],
		["st03c_ev04", "Ch.3 — Showdown with Reyburn!"],
		["st03c_ev05", "Ch.3 — Gurhacia Findings Confirmed"],
	],
	"s_4": [
		["st04s_ev00", "Ch.4 — Ogi's Damaged Frame at Mayor's Office"],
		["st04s_ev01", "Ch.4 — Descending into Makara Ruins"],
		["st04s_ev02", "Ch.4 — Ancient Seals Below the Surface"],
		["st04s_ev03", "Ch.4 — Defense Drones & Ogi's Warning"],
		["st04s_ev04", "Ch.4 — Unlocking the Security Archive"],
		["st04s_ev05", "Ch.4 — Confronting Captain Reve"],
	],
	"s_5": [
		["st05s_ev00", "Ch.5 — Ogi's New Body & Departure"],
		["st05s_ev01", "Ch.5 — Path to Oblivion City Paru"],
		["st05s_ev02", "Ch.5 — Kai's Story on the Road"],
		["st05s_ev03", "Ch.5 — Ogi's Question for Sarisa"],
		["st05s_ev04", "Ch.5 — The Celestial Teleporter"],
		["st05s_ev05", "Ch.5 — Kai's Sacrifice — Launch to Arca!"],
	],
	"s_6": [
		["st06s_ev00", "Ch.6 — Arrival at Arca Plant & Ana's Call"],
		["st06s_ev01", "Ch.6 — The Forgotten CAST Graveyard"],
		["st06s_ev02", "Ch.6 — Static in the Machine Hall"],
		["st06s_ev03", "Ch.6 — Humilias, Reve & Mother Trinity"],
	],
	"h_7": [
		["st07h_ev00", "Ch.7 — Reuniting with Ana in Darkness"],
		["st07h_ev01", "Ch.7 — Assault on the Dark Shrine"],
		["st07h_ev02", "Ch.7 — Breaking the Shrine Barriers"],
		["st07h_ev03", "Ch.7 — The Chamber of Mother Trinity"],
		["st07h_ev04", "Ch.7 — Dark Falz Awakes!"],
		["st07h_ev05", "Ch.7 — Final Victory Over Dark Falz"],
	],
	"nc_7": [
		["st07nc_ev00", "Ch.7 — Reuniting with Ana in Darkness"],
		["st07nc_ev01", "Ch.7 — Assault on the Dark Shrine"],
		["st07nc_ev02", "Ch.7 — Breaking the Shrine Barriers"],
		["st07nc_ev03", "Ch.7 — The Chamber of Mother Trinity"],
		["st07nc_ev04", "Ch.7 — Dark Falz Awakes!"],
		["st07nc_ev05", "Ch.7 — Final Victory Over Dark Falz"],
	],
}

const GUILD_BG_TEX := "res://assets/textures/ui/quest_counter_bgs_qtc.png"

# PszStyle diegetic overlay geometry (matches kion-dgl/psz-godot)
const LEFT_MARGIN := 24.0
const TOP_MARGIN := 24.0
const BOTTOM_MARGIN := 24.0
const SHOP_BODY_W := 448.0
const SHOP_DETAIL_W := 346.0

# ShopDetail row tints
const C_ROW_BG := Color(1.0, 1.0, 1.0, 0.78)
const C_ROW_BORDER := Color(0.510, 0.643, 0.769, 0.42)
const C_ROW_UP_BG := Color(0.180, 0.627, 0.322, 0.14)
const C_ROW_DOWN_BG := Color(0.855, 0.267, 0.267, 0.14)
const C_KEY_TEXT := Color(0.271, 0.353, 0.439, 1.0)
const C_COL_HDR := Color(0.357, 0.443, 0.541, 1.0)

var _title_lbl: Label
var _tab_row: HBoxContainer
var _list_scroll: ScrollContainer
var _list_box: VBoxContainer
var _hint_lbl: Label
var _meseta_lbl: Label

# Right Style-A Detail Card
var _detail_card: PanelContainer
var _detail_title: Label
var _detail_badge_panel: PanelContainer
var _detail_badge_lbl: Label
var _detail_inset_vb: VBoxContainer
var _detail_portrait: TextureRect
var _detail_scroll: ScrollContainer
var _detail_body: VBoxContainer
var _action_btn: Button
var _detail_footer_left: Label
var _detail_footer_right: Label

var _player: PSZPlayer
var _mode: String = ""
var _active_tab: String = ""
var _tabs_meta: Array = []
var _selected_idx: int = -1
var _row_panels: Array[PanelContainer] = []
var _items_data: Array = []
var _action_cb: Callable
var _theater_filter: String = "all"


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _ready() -> void:
	PSZTheme.apply(self)

	# Diegetic left-anchored container: leaves right side open for the 3D shopkeeper!
	var outer := HBoxContainer.new()
	outer.anchor_left = 0.0
	outer.anchor_top = 0.0
	outer.anchor_right = 0.0
	outer.anchor_bottom = 1.0
	outer.offset_left = LEFT_MARGIN
	outer.offset_top = TOP_MARGIN
	outer.offset_right = LEFT_MARGIN + SHOP_BODY_W + 12.0 + SHOP_DETAIL_W
	outer.offset_bottom = -BOTTOM_MARGIN
	outer.add_theme_constant_override("separation", 12)
	add_child(outer)

	# ==========================================================================
	# LEFT: SHOP BODY CARD (Title / Pill Tabs / Scrollable Pill Rows / Footer)
	# ==========================================================================
	var body_card := PanelContainer.new()
	body_card.name = "ShopBodyCard"
	body_card.custom_minimum_size = Vector2(SHOP_BODY_W, 0.0)
	body_card.size_flags_horizontal = Control.SIZE_FILL
	body_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_card.add_theme_stylebox_override("panel", PSZTheme.make_window_style(0.86))
	PSZTheme.attach_scanlines(body_card)
	outer.add_child(body_card)

	var body_vb := VBoxContainer.new()
	body_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_vb.add_theme_constant_override("separation", 6)
	body_card.add_child(body_vb)

	# Flush Dark Slate Title Bar
	var hdr_panel := PanelContainer.new()
	hdr_panel.add_theme_stylebox_override("panel", PSZTheme.make_header_style(false))
	body_vb.add_child(hdr_panel)
	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	hdr_panel.add_child(hdr_row)

	_title_lbl = Label.new()
	_title_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_WHITE)
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr_row.add_child(_title_lbl)

	var close_btn := Button.new()
	close_btn.text = "[B] CLOSE"
	close_btn.custom_minimum_size = Vector2(64, 24)
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.pressed.connect(close_menu)
	hdr_row.add_child(close_btn)

	# Category Tab Row (padded)
	var tab_pad := MarginContainer.new()
	tab_pad.add_theme_constant_override("margin_left", 6)
	tab_pad.add_theme_constant_override("margin_right", 6)
	body_vb.add_child(tab_pad)
	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 4)
	tab_pad.add_child(_tab_row)

	# Inner Frosted List Frame
	var list_pad := MarginContainer.new()
	list_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_pad.add_theme_constant_override("margin_left", 6)
	list_pad.add_theme_constant_override("margin_right", 6)
	body_vb.add_child(list_pad)

	var list_panel := PanelContainer.new()
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.add_theme_stylebox_override("panel", PSZTheme.make_inner_style())
	list_pad.add_child(list_panel)

	_list_scroll = ScrollContainer.new()
	_list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	list_panel.add_child(_list_scroll)

	var scroll_margin := MarginContainer.new()
	scroll_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_margin.add_theme_constant_override("margin_right", 6)
	_list_scroll.add_child(scroll_margin)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 3)
	scroll_margin.add_child(_list_box)

	# Flush Bottom Hint + Meseta Footer
	var foot_panel := PanelContainer.new()
	foot_panel.add_theme_stylebox_override("panel", PSZTheme.make_hint_style())
	body_vb.add_child(foot_panel)
	var foot_hb := HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 8)
	foot_panel.add_child(foot_hb)

	_hint_lbl = Label.new()
	_hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_LIGHT)
	_hint_lbl.add_theme_font_size_override("font_size", 12)
	_hint_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	foot_hb.add_child(_hint_lbl)

	_meseta_lbl = Label.new()
	_meseta_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_MESETA)
	_meseta_lbl.add_theme_font_size_override("font_size", 14)
	_meseta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot_hb.add_child(_meseta_lbl)

	# ==========================================================================
	# RIGHT: STYLE-A BLUE GLASS DETAIL CARD (Top-Aligned, Compact Height)
	# ==========================================================================
	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(SHOP_DETAIL_W, 0.0)
	right_col.size_flags_horizontal = Control.SIZE_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(right_col)

	_detail_card = PanelContainer.new()
	_detail_card.name = "DetailPanel"
	_detail_card.custom_minimum_size = Vector2(SHOP_DETAIL_W, 390.0)
	_detail_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail_card.add_theme_stylebox_override("panel", PSZTheme.make_window_style(0.88))
	PSZTheme.attach_scanlines(_detail_card)
	right_col.add_child(_detail_card)

	var droot := VBoxContainer.new()
	droot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	droot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	droot.add_theme_constant_override("separation", 0)
	_detail_card.add_child(droot)

	# Detail Dark Header + 2px Gold Rule + Rarity/Tag Pill Badge
	var dhdr := PanelContainer.new()
	dhdr.add_theme_stylebox_override("panel", PSZTheme.make_header_style(true))
	droot.add_child(dhdr)
	var dhdr_row := HBoxContainer.new()
	dhdr_row.add_theme_constant_override("separation", 6)
	dhdr.add_child(dhdr_row)

	_detail_title = Label.new()
	_detail_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_title.add_theme_color_override("font_color", PSZTheme.COL_TEXT_WHITE)
	_detail_title.add_theme_font_size_override("font_size", 14)
	_detail_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	dhdr_row.add_child(_detail_title)

	_detail_badge_panel = PanelContainer.new()
	_detail_badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bstyle := StyleBoxFlat.new()
	bstyle.bg_color = Color(0.04, 0.06, 0.10, 0.65)
	bstyle.border_color = PSZTheme.COL_ORANGE
	bstyle.set_border_width_all(1)
	bstyle.set_corner_radius_all(3)
	bstyle.content_margin_left = 5.0
	bstyle.content_margin_right = 5.0
	bstyle.content_margin_top = 1.0
	bstyle.content_margin_bottom = 1.0
	_detail_badge_panel.add_theme_stylebox_override("panel", bstyle)
	_detail_badge_lbl = Label.new()
	_detail_badge_lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_GOLD)
	_detail_badge_lbl.add_theme_font_size_override("font_size", 11)
	_detail_badge_panel.add_child(_detail_badge_lbl)
	dhdr_row.add_child(_detail_badge_panel)

	# Detail Frosted Ice-White Body Inset
	var dpad := MarginContainer.new()
	dpad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dpad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dpad.add_theme_constant_override("margin_left", 6)
	dpad.add_theme_constant_override("margin_right", 6)
	dpad.add_theme_constant_override("margin_top", 5)
	dpad.add_theme_constant_override("margin_bottom", 5)
	droot.add_child(dpad)

	var dinset := PanelContainer.new()
	dinset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dinset.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dinset.add_theme_stylebox_override("panel", PSZTheme.make_inset_style())
	dpad.add_child(dinset)

	_detail_inset_vb = VBoxContainer.new()
	_detail_inset_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_inset_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_inset_vb.add_theme_constant_override("separation", 6)
	dinset.add_child(_detail_inset_vb)

	_detail_portrait = TextureRect.new()
	_detail_portrait.custom_minimum_size = Vector2(0, 118)
	_detail_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_detail_portrait.visible = false
	_detail_inset_vb.add_child(_detail_portrait)

	_detail_scroll = ScrollContainer.new()
	_detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_detail_inset_vb.add_child(_detail_scroll)

	_detail_body = VBoxContainer.new()
	_detail_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_body.add_theme_constant_override("separation", 4)
	_detail_scroll.add_child(_detail_body)

	# Confirm Action Pill Button
	_action_btn = Button.new()
	_action_btn.custom_minimum_size = Vector2(0, 36)
	_action_btn.add_theme_font_size_override("font_size", 14)
	_action_btn.clip_text = true
	_action_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	PSZTheme.style_primary_button(_action_btn)
	_action_btn.pressed.connect(_on_action_pressed)
	_detail_inset_vb.add_child(_action_btn)

	# Flush Dark Slate Footer inside Detail Card
	var dfoot := PanelContainer.new()
	dfoot.add_theme_stylebox_override("panel", PSZTheme.make_footer_style())
	droot.add_child(dfoot)
	var dfrow := HBoxContainer.new()
	dfrow.add_theme_constant_override("separation", 6)
	dfoot.add_child(dfrow)

	_detail_footer_left = Label.new()
	_detail_footer_left.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_detail_footer_left.add_theme_color_override("font_color", PSZTheme.COL_TEXT_GOLD)
	_detail_footer_left.add_theme_font_size_override("font_size", 12)
	dfrow.add_child(_detail_footer_left)

	_detail_footer_right = Label.new()
	_detail_footer_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_footer_right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_detail_footer_right.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_detail_footer_right.add_theme_color_override("font_color", Color(0.68, 0.80, 0.92))
	_detail_footer_right.add_theme_font_size_override("font_size", 12)
	dfrow.add_child(_detail_footer_right)


var _nav_stick_cd: float = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	if _nav_stick_cd > 0.0:
		_nav_stick_cd -= delta
		return
	for jid in Input.get_connected_joypads():
		var ly := Input.get_joy_axis(jid, JOY_AXIS_LEFT_Y)
		if ly < -0.55 and not _items_data.is_empty():
			_select_row((_selected_idx - 1 + _items_data.size()) % _items_data.size())
			_nav_stick_cd = 0.16
			return
		elif ly > 0.55 and not _items_data.is_empty():
			_select_row((_selected_idx + 1) % _items_data.size())
			_nav_stick_cd = 0.16
			return
		var lx := Input.get_joy_axis(jid, JOY_AXIS_LEFT_X)
		if lx < -0.65 and _tabs_meta.size() > 1:
			_cycle_tab(-1)
			_nav_stick_cd = 0.24
			return
		elif lx > 0.65 and _tabs_meta.size() > 1:
			_cycle_tab(1)
			_nav_stick_cd = 0.24
			return


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	# X-Input / Gamepad + Standard UI actions (D-Pad, A=Confirm, B=Cancel, LB/RB=Tabs)
	if event.is_action_pressed("ui_up"):
		if not _items_data.is_empty():
			_select_row((_selected_idx - 1 + _items_data.size()) % _items_data.size())
			get_viewport().set_input_as_handled()
			return
	elif event.is_action_pressed("ui_down"):
		if not _items_data.is_empty():
			_select_row((_selected_idx + 1) % _items_data.size())
			get_viewport().set_input_as_handled()
			return
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ds_l"):
		if _tabs_meta.size() > 1:
			_cycle_tab(-1)
			get_viewport().set_input_as_handled()
			return
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ds_r"):
		if _tabs_meta.size() > 1:
			_cycle_tab(1)
			get_viewport().set_input_as_handled()
			return
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("ds_a"):
		if not event.is_echo() and _action_btn != null and _action_btn.visible and not _action_btn.disabled:
			_on_action_pressed()
			get_viewport().set_input_as_handled()
			return
	elif event.is_action_pressed("ui_cancel"):
		if not event.is_echo():
			close_menu()
			get_viewport().set_input_as_handled()
			return

	if not (event is InputEventKey) or not event.pressed:
		return
	match event.keycode:
		KEY_UP, KEY_W:
			if not _items_data.is_empty():
				_select_row((_selected_idx - 1 + _items_data.size()) % _items_data.size())
				get_viewport().set_input_as_handled()
		KEY_DOWN, KEY_S:
			if not _items_data.is_empty():
				_select_row((_selected_idx + 1) % _items_data.size())
				get_viewport().set_input_as_handled()
		KEY_LEFT, KEY_A:
			if _tabs_meta.size() > 1:
				_cycle_tab(-1)
				get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_D:
			if _tabs_meta.size() > 1:
				_cycle_tab(1)
				get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J:
			if not event.echo and _action_btn != null and _action_btn.visible and not _action_btn.disabled:
				_on_action_pressed()
				get_viewport().set_input_as_handled()
		KEY_ESCAPE, KEY_K:
			if not event.echo:
				close_menu()
				get_viewport().set_input_as_handled()


func _cycle_tab(delta: int) -> void:
	var cur := 0
	for i in range(_tabs_meta.size()):
		if str(_tabs_meta[i][1]) == _active_tab:
			cur = i
			break
	var nxt := (cur + delta + _tabs_meta.size()) % _tabs_meta.size()
	_switch_tab(str(_tabs_meta[nxt][1]))


func _reset_ui(title: String, tabs: Array, show_guild_portrait: bool = false) -> void:
	visible = true
	_title_lbl.text = title
	_tabs_meta = tabs
	_update_meseta()
	_hint_lbl.text = "D-Pad/W/S: Select  LB/RB: Tab  A/Enter: Confirm  B/Esc: Back" if tabs.size() > 1 else "D-Pad/W/S: Select  A/Enter: Confirm  B/Esc: Leave"
	_detail_portrait.visible = show_guild_portrait
	if show_guild_portrait:
		_detail_portrait.texture = PSZAssetLoader.load_texture(GUILD_BG_TEX)

	var no_detail_scroll := (_mode == "quest_counter")
	if _detail_scroll != null and _detail_body != null and _detail_inset_vb != null:
		if no_detail_scroll:
			_detail_scroll.visible = false
			_detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			if _detail_body.get_parent() != _detail_inset_vb:
				_detail_body.get_parent().remove_child(_detail_body)
				_detail_inset_vb.add_child(_detail_body)
				_detail_inset_vb.move_child(_detail_body, _detail_scroll.get_index())
			_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		else:
			_detail_scroll.visible = true
			_detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
			if _detail_body.get_parent() != _detail_scroll:
				_detail_body.get_parent().remove_child(_detail_body)
				_detail_scroll.add_child(_detail_body)
			_detail_body.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	for c in _tab_row.get_children():
		c.queue_free()
	_tab_row.get_parent().visible = not tabs.is_empty()
	for tb in tabs:
		var btn := Button.new()
		btn.text = str(tb[0])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 28)
		var tkey: String = str(tb[1])
		PSZTheme.style_tab_button(btn, tkey == _active_tab)
		var tab_cb := func(): _switch_tab(tkey)
		btn.pressed.connect(tab_cb)
		_tab_row.add_child(btn)


func _update_meseta() -> void:
	var ch := GameState.get_active_character()
	if _mode == "photon_collector":
		var pds := ch.get_item_qty("itm_photon_drop") if ch != null else 0
		_meseta_lbl.text = "Photon Drops: %d PD" % pds
	else:
		_meseta_lbl.text = "Meseta: %d" % (ch.meseta if ch != null else 0)


# ==============================================================================
# SPLIT PILL ROW BUILDER (Matches PszStyle.shop_row)
# ==============================================================================
func _populate_rows(entries: Array, empty_msg: String = "No items available.") -> void:
	for c in _list_box.get_children():
		c.queue_free()
	_row_panels.clear()
	_items_data = entries
	_selected_idx = -1

	if entries.is_empty():
		var lbl := Label.new()
		lbl.text = empty_msg
		lbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_MUTED)
		lbl.add_theme_font_size_override("font_size", 13)
		_list_box.add_child(lbl)
		_detail_title.text = _title_lbl.text
		_detail_badge_panel.visible = false
		_clear_detail_body()
		_add_prose(empty_msg, PSZTheme.COL_TEXT_MUTED)
		_action_btn.visible = false
		_detail_footer_left.text = ""
		_detail_footer_right.text = ""
		return

	for i in range(entries.size()):
		var e: Dictionary = entries[i]
		var pill := PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.add_theme_stylebox_override("panel", PSZTheme.make_pill_style(false))
		pill.mouse_filter = Control.MOUSE_FILTER_STOP
		pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(hb)

		var muted := bool(e.get("muted", false))
		var col_l := PSZTheme.COL_TEXT_MUTED if muted else PSZTheme.COL_TEXT_DARK
		var col_r := PSZTheme.COL_TEXT_MUTED if muted else PSZTheme.COL_TEXT_LIGHT

		var tag := str(e.get("tag", ""))
		if not tag.is_empty():
			var tlbl := Label.new()
			tlbl.text = tag
			tlbl.custom_minimum_size = Vector2(28, 0)
			tlbl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_MUTED if muted else PSZTheme.COL_COBALT)
			tlbl.add_theme_font_size_override("font_size", 11)
			tlbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(tlbl)

		var left_lbl := Label.new()
		left_lbl.text = str(e.get("name", e.get("row", "Item")))
		left_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		left_lbl.add_theme_color_override("font_color", col_l)
		left_lbl.add_theme_font_size_override("font_size", 14)
		left_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(left_lbl)

		var right_txt := str(e.get("right", ""))
		if not right_txt.is_empty():
			var right_lbl := Label.new()
			right_lbl.text = right_txt
			right_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			right_lbl.add_theme_color_override("font_color", col_r)
			right_lbl.add_theme_font_size_override("font_size", 13)
			right_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(right_lbl)

		var idx := i
		var click_cb := func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				if ev.double_click:
					_select_row(idx)
					if _action_btn.visible and not _action_btn.disabled:
						_on_action_pressed()
				else:
					_select_row(idx)
		pill.gui_input.connect(click_cb)

		_list_box.add_child(pill)
		_row_panels.append(pill)

	_select_row(0)


func _select_row(idx: int) -> void:
	if idx < 0 or idx >= _items_data.size():
		return
	var old_idx := _selected_idx
	if old_idx != -1 and old_idx != idx:
		PSZAudioFX.play_ui_cursor(self)
	_selected_idx = idx
	if old_idx >= 0 and old_idx < _row_panels.size():
		_row_panels[old_idx].add_theme_stylebox_override("panel", PSZTheme.make_pill_style(false))
	if idx >= 0 and idx < _row_panels.size():
		_row_panels[idx].add_theme_stylebox_override("panel", PSZTheme.make_pill_style(true))
		_scroll_row_into_view.call_deferred(_row_panels[idx])

	var e: Dictionary = _items_data[idx]
	_render_detail_card(e)

	var act_lbl := str(e.get("action_label", ""))
	_action_btn.visible = not act_lbl.is_empty()
	_action_btn.text = act_lbl
	_action_btn.disabled = bool(e.get("disabled", false))
	_action_cb = e.get("action", Callable())


func _scroll_row_into_view(row: Control) -> void:
	if not is_instance_valid(_list_scroll) or not is_instance_valid(row):
		return
	var view_h := _list_scroll.size.y
	var row_top := row.position.y
	var row_h := row.size.y
	var margin := row_h + 4.0
	var v := float(_list_scroll.scroll_vertical)
	if v > row_top - margin:
		v = row_top - margin
	elif v < row_top + row_h + margin - view_h:
		v = row_top + row_h + margin - view_h
	_list_scroll.scroll_vertical = int(maxf(0.0, v))


# ==============================================================================
# STYLE-A BLUE GLASS DETAIL CARD RENDERER (Matches psz-godot ShopDetail)
# ==============================================================================
func _clear_detail_body() -> void:
	for c in _detail_body.get_children():
		c.queue_free()


func _render_detail_card(e: Dictionary) -> void:
	_clear_detail_body()
	_detail_title.text = str(e.get("title", e.get("name", "")))
	var badge := str(e.get("badge", ""))
	_detail_badge_panel.visible = not badge.is_empty()
	_detail_badge_lbl.text = badge

	var sub_l := str(e.get("sub_left", ""))
	var sub_r := str(e.get("sub_right", ""))
	if not sub_l.is_empty() or not sub_r.is_empty():
		var srow := HBoxContainer.new()
		srow.add_theme_constant_override("separation", 6)
		var sl := Label.new()
		sl.text = sub_l
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if sub_r.is_empty():
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_LIGHT)
		sl.add_theme_font_size_override("font_size", 11)
		srow.add_child(sl)
		if not sub_r.is_empty():
			var sr := Label.new()
			sr.text = sub_r
			sr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			sr.add_theme_color_override("font_color", PSZTheme.COL_TEXT_LIGHT)
			sr.add_theme_font_size_override("font_size", 11)
			srow.add_child(sr)
		_detail_body.add_child(srow)
		var sep := ColorRect.new()
		sep.color = Color(0.384, 0.525, 0.659, 0.35)
		sep.custom_minimum_size = Vector2(0, 1)
		_detail_body.add_child(sep)

	# 1-attribute-per-row STAT | ITEM | EQUIPPED comparison table
	var cmp_rows: Array = e.get("compare_rows", [])
	if not cmp_rows.is_empty():
		var hdr := HBoxContainer.new()
		hdr.add_theme_constant_override("separation", 5)
		var hl := Label.new(); hl.text = "STAT"; hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hl.add_theme_color_override("font_color", C_COL_HDR); hl.add_theme_font_size_override("font_size", 10)
		var hm := Label.new(); hm.text = "ITEM"; hm.custom_minimum_size.x = 42; hm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hm.add_theme_color_override("font_color", C_COL_HDR); hm.add_theme_font_size_override("font_size", 10)
		var hr := Label.new(); hr.text = "EQUIPPED"; hr.custom_minimum_size.x = 110; hr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hr.add_theme_color_override("font_color", C_COL_HDR); hr.add_theme_font_size_override("font_size", 10)
		hdr.add_child(hl); hdr.add_child(hm); hdr.add_child(hr)
		_detail_body.add_child(hdr)

		for cr in cmp_rows:
			var diff := int(cr.get("diff", 0))
			var bg := C_ROW_UP_BG if diff > 0 else (C_ROW_DOWN_BG if diff < 0 else C_ROW_BG)
			var box := _make_stat_box(bg)
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 5)
			var kl := Label.new(); kl.text = str(cr.get("stat", "")); kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kl.add_theme_color_override("font_color", C_KEY_TEXT); kl.add_theme_font_size_override("font_size", 12)
			var iv := Label.new(); iv.text = str(cr.get("item", "")); iv.custom_minimum_size.x = 42; iv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			iv.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK); iv.add_theme_font_size_override("font_size", 12)
			var eq_txt := str(cr.get("note", ""))
			var eq_col := PSZTheme.COL_TEXT_MUTED
			if eq_txt.is_empty() and cr.has("from"):
				var sign_s := "+" if diff > 0 else ("+/-" if diff == 0 else "")
				eq_txt = "%d->%d (%s%d)" % [int(cr["from"]), int(cr["to"]), sign_s, diff]
				eq_col = PSZTheme.COL_TEXT_UP if diff > 0 else (PSZTheme.COL_TEXT_DOWN if diff < 0 else PSZTheme.COL_TEXT_MUTED)
			var ev := Label.new(); ev.text = eq_txt; ev.custom_minimum_size.x = 110; ev.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			ev.add_theme_color_override("font_color", eq_col); ev.add_theme_font_size_override("font_size", 12)
			line.add_child(kl); line.add_child(iv); line.add_child(ev)
			box.add_child(line)
			_detail_body.add_child(box)

	# Standard Key-Value attribute rows
	var kv_rows: Array = e.get("kv_rows", [])
	for kv in kv_rows:
		var box := _make_stat_box(C_ROW_BG)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var kl := Label.new(); kl.text = str(kv[0])
		kl.add_theme_color_override("font_color", C_KEY_TEXT); kl.add_theme_font_size_override("font_size", 12)
		var vl := Label.new(); vl.text = str(kv[1]); vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vl.add_theme_color_override("font_color", PSZTheme.COL_TEXT_DARK); vl.add_theme_font_size_override("font_size", 12)
		row.add_child(kl); row.add_child(vl)
		box.add_child(row)
		_detail_body.add_child(box)

	var prose := str(e.get("prose", ""))
	if not prose.is_empty():
		_add_prose(prose, PSZTheme.COL_TEXT_DARK)

	_detail_footer_left.text = str(e.get("footer_left", ""))
	_detail_footer_right.text = str(e.get("footer_right", ""))
	var fstatus_col := Color(0.50, 0.92, 0.56) if not bool(e.get("disabled", false)) else Color(1.0, 0.52, 0.48)
	_detail_footer_right.add_theme_color_override("font_color", fstatus_col)


func _make_stat_box(bg: Color) -> PanelContainer:
	var box := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = C_ROW_BORDER
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 6.0
	s.content_margin_right = 6.0
	s.content_margin_top = 3.0
	s.content_margin_bottom = 3.0
	box.add_theme_stylebox_override("panel", s)
	return box


func _add_prose(text: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = text.strip_edges()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_font_size_override("font_size", 12)
	_detail_body.add_child(lbl)


func _on_action_pressed() -> void:
	if _action_cb.is_valid():
		PSZAudioFX.play_ui_confirm(self)
		_action_cb.call()
		_update_meseta()


func _switch_tab(tkey: String) -> void:
	if _active_tab != tkey:
		PSZAudioFX.play_ui_cursor(self)
	_active_tab = tkey
	match _mode:
		"weapon_shop": _build_weapon_shop()
		"item_shop": _build_item_shop()
		"custom_shop": _build_custom_shop()
		"photon_collector": _build_photon_collector()
		"enemy_collector": _build_enemy_collector()
		"joint_trunk": _build_joint_trunk()
		"quest_counter": _build_quest_counter()
		"sewer_shop": _build_sewer_shop()
		"bakery_shop": _build_bakery_shop()


# ==============================================================================
# 1. WEAPON & ARMOR SHOP
# ==============================================================================
func open_weapon_shop(player: PSZPlayer) -> void:
	_player = player
	_mode = "weapon_shop"
	_active_tab = "weapons"
	_build_weapon_shop()


func _build_weapon_shop() -> void:
	var ch := GameState.get_active_character()
	var tier := clampi(1 + (ch.level / 8 if ch != null else 0), 1, 7)
	_reset_ui("Weapon Shop  (Tier %d)" % tier, [
		["Weapons", "weapons"], ["Armors", "armors"], ["Units", "units"], ["Sell", "sell"]
	])
	var entries: Array = []
	if _active_tab == "weapons":
		var cur_w := GameState.db.get_weapon(ch.equipped_weapon_id) if ch != null else {}
		var cur_atp := int(cur_w.get("atp", 0))
		var cur_ata := int(cur_w.get("ata", 100))
		var cur_mst := int(cur_w.get("mst", 0))
		for w in GameState.db.get_shop_weapons(tier, 30):
			var wid := str(w.get("id", ""))
			var nm := str(w.get("name", wid))
			var cat := str(w.get("category", "Saber"))
			var atp := int(w.get("atp", 0))
			var ata := int(w.get("ata", 100))
			var mst := int(w.get("mst", 0))
			var price := int(w.get("price", 200))
			var rar := int(w.get("rarity", 1))
			var can_buy := ch != null and ch.meseta >= price
			var is_eq := ch != null and ch.equipped_weapon_id == wid
			var chk_w := ch.can_equip_weapon(wid, GameState.db) if ch != null else {"ok": true, "req_lv": 1, "classes_label": "All Classes", "reason": ""}
			var can_eq := bool(chk_w.get("ok", true))
			var buy_cb := func(): _buy_item(_player, wid, "weapon", nm, price)
			var w_tag := "[E]" if is_eq else ("" if can_eq else "[X]")
			var w_action := ("BUY & EQUIP (%d M)" if can_eq else "BUY TO PACK (%d M)") % price
			var w_footer := ("Ready" if can_eq else str(chk_w.get("reason", "Cannot equip"))) if can_buy else "Not enough Meseta"
			entries.append({
				"tag": w_tag,
				"name": nm,
				"right": "%d M" % price,
				"muted": is_eq or not can_eq,
				"title": nm,
				"badge": "*%d" % rar,
				"sub_left": cat,
				"sub_right": "Max Grind +%d" % int(w.get("max_grind", 15)),
				"compare_rows": [
					{"stat": "ATP", "item": str(atp), "from": cur_atp, "to": atp, "diff": atp - cur_atp},
					{"stat": "ATA", "item": str(ata), "from": cur_ata, "to": ata, "diff": ata - cur_ata},
					{"stat": "MST", "item": str(mst), "from": cur_mst, "to": mst, "diff": mst - cur_mst},
				],
				"kv_rows": [
					["Photon Art", str(w.get("pa", "Force Ride"))],
					["Req Level", "Lv.%d" % int(chk_w.get("req_lv", 1))],
					["Classes", str(chk_w.get("classes_label", "All Classes"))],
				],
				"action_label": w_action,
				"disabled": not can_buy,
				"footer_left": "Buy: %d M" % price,
				"footer_right": w_footer,
				"action": buy_cb,
			})
	elif _active_tab == "armors":
		var cur_a := GameState.db.get_armor(ch.equipped_armor_id) if ch != null else {}
		var cur_dfp := int(cur_a.get("dfp", 0))
		var cur_evp := int(cur_a.get("evp", 0))
		var cur_slots := int(cur_a.get("slots", 0))
		for a in GameState.db.get_shop_armors(tier, 20):
			var aid := str(a.get("id", ""))
			var nm := str(a.get("name", aid))
			var dfp := int(a.get("dfp", 10))
			var evp := int(a.get("evp", 12))
			var slots := int(a.get("slots", 1))
			var price := int(a.get("price", 180))
			var can_buy := ch != null and ch.meseta >= price
			var is_eq := ch != null and ch.equipped_armor_id == aid
			var chk_a := ch.can_equip_armor(aid, GameState.db) if ch != null else {"ok": true, "req_lv": 1, "classes_label": "All Classes", "reason": ""}
			var can_eq_a := bool(chk_a.get("ok", true))
			var buy_cb := func(): _buy_item(_player, aid, "armor", nm, price)
			var a_tag := "[E]" if is_eq else ("" if can_eq_a else "[X]")
			var a_action := ("BUY & EQUIP (%d M)" if can_eq_a else "BUY TO PACK (%d M)") % price
			var a_footer := ("Ready" if can_eq_a else str(chk_a.get("reason", "Cannot equip"))) if can_buy else "Not enough Meseta"
			entries.append({
				"tag": a_tag,
				"name": nm,
				"right": "%d M" % price,
				"muted": is_eq or not can_eq_a,
				"title": nm,
				"badge": "%d SLOTS" % slots,
				"sub_left": "Frame / Armor",
				"sub_right": "Tier %d" % tier,
				"compare_rows": [
					{"stat": "DFP", "item": str(dfp), "from": cur_dfp, "to": dfp, "diff": dfp - cur_dfp},
					{"stat": "EVP", "item": str(evp), "from": cur_evp, "to": evp, "diff": evp - cur_evp},
					{"stat": "SLOTS", "item": str(slots), "from": cur_slots, "to": slots, "diff": slots - cur_slots},
				],
				"kv_rows": [
					["Req Level", "Lv.%d" % int(chk_a.get("req_lv", 1))],
					["Classes", str(chk_a.get("classes_label", "All Classes"))],
				],
				"action_label": a_action,
				"disabled": not can_buy,
				"footer_left": "Buy: %d M" % price,
				"footer_right": a_footer,
				"action": buy_cb,
			})
	elif _active_tab == "units":
		for u in GameState.db.get_shop_units(tier, 20):
			var uid := str(u.get("id", ""))
			var nm := str(u.get("name", uid))
			var bonus_txt := GameState.db.format_unit_effect_short(u)
			var price := int(u.get("price", 400))
			var can_buy := ch != null and ch.meseta >= price
			var buy_cb := func(): _buy_item(_player, uid, "unit", nm, price)
			entries.append({
				"name": nm,
				"right": "%d M" % price,
				"title": nm,
				"badge": "UNIT",
				"sub_left": "Armor Slot Unit",
				"kv_rows": [
					["Effect", bonus_txt],
				],
				"prose": "Equip into your Armor's Unit Slots from the [ESC] Main Menu.",
				"action_label": "PURCHASE UNIT (%d M)" % price,
				"disabled": not can_buy,
				"footer_left": "Buy: %d M" % price,
				"footer_right": "Fits slotted Armor" if can_buy else "Not enough Meseta",
				"action": buy_cb,
			})
	else:
		entries = _build_sell_entries()
	_populate_rows(entries)



# ==============================================================================
# 2. ITEM SHOP
# ==============================================================================
func open_item_shop(player: PSZPlayer) -> void:
	_player = player
	_mode = "item_shop"
	_active_tab = "buy"
	_build_item_shop()


func _build_item_shop() -> void:
	var ch := GameState.get_active_character()
	_reset_ui("Item Shop", [["Buy", "buy"], ["Sell", "sell"]])
	var entries: Array = []
	if _active_tab == "buy":
		var tier := clampi(1 + (ch.level / 8 if ch != null else 0), 0, 8)
		var catalog: Array = []
		for sr in GameState.db.get_shop_entries("item_shop", tier):
			var c_row := GameState.db.get_consumable(str(sr.get("item_id", "")))
			if not c_row.is_empty():
				catalog.append(c_row)
		if catalog.is_empty():
			catalog = GameState.db.consumables_list
		for it in catalog:
			if bool(it.get("sewer_only", false)):
				continue
			var iid := str(it.get("id", ""))
			var nm := str(it.get("name", iid))
			if iid == "itm_scape_doll" or nm.contains("Helion") or nm.contains("Scape Doll"):
				continue
			var price := int(it.get("price", 50))
			var owned := ch.get_item_qty(iid) if ch != null else 0
			var can_buy := ch != null and ch.meseta >= price and owned < 10
			var buy_cb := func():
				_buy_item(_player, iid, "consumable", nm, price)
				_build_item_shop()
			entries.append({
				"name": nm,
				"right": "%d M" % price,
				"title": nm,
				"badge": "HELD %d/10" % owned,
				"sub_left": "Consumable Supply",
				"kv_rows": [
					["Effect", str(it.get("effect", "Restore"))],
					["Power", str(int(it.get("power", 0)))],
					["Pack Stack", "%d / 10" % owned],
				],
				"action_label": "BUY 1x %s (%d M)" % [nm.to_upper(), price],
				"disabled": not can_buy,
				"footer_left": "Buy: %d M" % price,
				"footer_right": "Pack Full" if owned >= 10 else ("Can Buy" if can_buy else "Not enough Meseta"),
				"action": buy_cb,
			})
	else:
		entries = _build_sell_entries()
	_populate_rows(entries)



static func calc_sell_price(item_type: String, base_price: int, grind: int = 0, elem_lv: int = 0, attr_sum: int = 0) -> int:
	GameState.db.ensure_loaded()
	var pricing: Dictionary = GameState.db.shop_tables.get("custom_shop_pricing", {})
	var pcts: Dictionary = pricing.get("sell_percent_by_category", {})
	var cap := int(pricing.get("sell_cap", 10000000))
	var cat_key := "general"
	var pct_def := 10
	match item_type:
		"weapon":
			cat_key = "weapon"; pct_def = 10
		"armor":
			cat_key = "armor"; pct_def = 10
		"unit":
			cat_key = "unit"; pct_def = 20
	var pct := int(pcts.get(cat_key, pct_def))
	var raw := int(round(float(maxi(10, base_price)) * float(pct) / 100.0))
	if item_type == "weapon" or item_type == "armor":
		raw += grind * 20 + elem_lv * 50 + attr_sum * 5
	return clampi(raw, 1, cap)


func _build_sell_entries() -> Array:
	var entries: Array = []
	var ch := GameState.get_active_character()
	if ch == null:
		return entries
	var eq_w_uid := str(ch.equipped_weapon_instance.get("uid", ""))
	var eq_a_uid := str(ch.equipped_armor_instance.get("uid", ""))
	for entry in ch.inventory.duplicate():
		var iid := str(entry.get("id", ""))
		var uid := str(entry.get("uid", ""))
		var is_eq := ((iid == ch.equipped_weapon_id and (uid.is_empty() or eq_w_uid.is_empty() or uid == eq_w_uid))
			or (iid == ch.equipped_armor_id and (uid.is_empty() or eq_a_uid.is_empty() or uid == eq_a_uid)))
		var itype := str(entry.get("type", "consumable"))
		var qty := int(entry.get("qty", 1))
		var gr := int(entry.get("grind", 0))
		var elv := int(entry.get("element_lv", 0))
		var attrs: Dictionary = entry.get("attrs", {})
		var attr_sum := 0
		for av in attrs.values():
			attr_sum += int(av)
		var nm := iid
		var base_p := 50
		if itype == "weapon":
			var w := GameState.db.get_weapon(iid); nm = str(w.get("name", iid)); base_p = int(w.get("price", 200))
		elif itype == "armor":
			var a := GameState.db.get_armor(iid); nm = str(a.get("name", iid)); base_p = int(a.get("price", 160))
		elif itype == "unit":
			var u := GameState.db.get_unit(iid); nm = str(u.get("name", iid)); base_p = int(u.get("price", 300))
		else:
			var it := GameState.db.get_consumable(iid); nm = str(it.get("name", iid)); base_p = int(it.get("price", 50))
		var val := calc_sell_price(itype, base_p, gr, elv, attr_sum)
		var sell_cb := func():
			if ch.consume_item(iid):
				ch.meseta += val
				GameState.save_characters()
				_hint_lbl.text = "Sold %s (+%d M)" % [nm, val]
				_switch_tab(_active_tab)
		entries.append({
			"tag": "[E]" if is_eq else "",
			"name": "%s%s" % [nm, (" x%d" % qty) if qty > 1 else ""],
			"right": "+%d M" % val,
			"muted": is_eq,
			"title": nm,
			"badge": itype.to_upper(),
			"sub_left": "Sell from Pack",
			"kv_rows": [
				["Sell Value", "+%d Meseta" % val],
				["Owned", str(qty)],
			],
			"action_label": "EQUIPPED - CANNOT SELL" if is_eq else "SELL 1x FOR +%d M" % val,
			"disabled": is_eq,
			"footer_left": "Sell: +%d M" % val,
			"footer_right": "[E] Equipped" if is_eq else "Ready to sell",
			"action": sell_cb,
		})
	return entries


# ==============================================================================
# 3. CUSTOM / TEKKER / MAG SHOP
# ==============================================================================
func open_custom_tekker(player: PSZPlayer) -> void:
	_player = player
	_mode = "custom_shop"
	_active_tab = "grind"
	_build_custom_shop()


func _build_custom_shop() -> void:
	var ch := GameState.get_active_character()
	_reset_ui("Custom Shop", [
		["Grind", "grind"], ["Element", "synth"], ["Fortify", "attr"]
	])
	var entries: Array = []
	if ch == null:
		_populate_rows(entries)

		return
	var w := GameState.db.get_weapon(ch.equipped_weapon_id)
	var wname := str(w.get("name", "Saber"))
	var base_atp := int(w.get("atp", 40))
	var max_gr := int(w.get("max_grind", 15))
	var rar := int(w.get("rarity", 1))
	var pricing: Dictionary = GameState.db.shop_tables.get("custom_shop_pricing", {})
	var grind_fee := int(pricing.get("grind_fee", 200))
	var elem_fee := int(pricing.get("element_change_fee", 1000))
	var fortify_costs: Array = pricing.get("fortify_costs", [1000, 2500, 6000, 15000, 25000, 45000, 120000])

	if _active_tab == "grind":
		var gcost := grind_fee
		var next_gr := mini(max_gr, ch.weapon_grind + 1)
		var can_gr := ch.weapon_grind < max_gr and ch.meseta >= gcost
		var grind_cb := func():
			ch.meseta -= gcost
			ch.weapon_grind += 1
			ch.equipped_weapon_instance["grind"] = ch.weapon_grind
			GameState.save_characters()
			if _player != null: _player.sync_stats_from_record(true)
			_hint_lbl.text = "Grind succeeded! %s +%d" % [wname, ch.weapon_grind]
			_build_custom_shop()
		entries.append({
			"tag": "[E]",
			"name": "%s (+%d)" % [wname, ch.weapon_grind],
			"right": "%d M" % gcost,
			"title": wname,
			"badge": "+%d / +%d" % [ch.weapon_grind, max_gr],
			"sub_left": "Weapon Grinding",
			"compare_rows": [
				{"stat": "GRIND", "item": "+%d" % next_gr, "from": ch.weapon_grind, "to": next_gr, "diff": next_gr - ch.weapon_grind},
				{"stat": "ATP", "item": str(base_atp + next_gr * 2), "from": base_atp + ch.weapon_grind * 2, "to": base_atp + next_gr * 2, "diff": (next_gr - ch.weapon_grind) * 2},
			],
			"action_label": "GRIND WEAPON (%d M)" % gcost,
			"disabled": not can_gr,
			"footer_left": "Cost: %d M" % gcost,
			"footer_right": "MAXED" if ch.weapon_grind >= max_gr else ("Ready" if can_gr else "Not enough Meseta"),
			"action": grind_cb,
		})
	elif _active_tab == "synth":
		for elem in [["Heat", "Burn DoT (+Fire vs Valley/Snow)"], ["Ice", "Freeze (+Ice vs Makara)"], ["Stun", "Paralyze (+Lightning vs Wetlands/Paru/Arca)"], ["Light", "Bonus vs Dark Shrine & Eternal Tower"], ["Dark", "High raw photon edge"]]:
			var ename: String = elem[0]
			var edesc: String = elem[1]
			var cost := elem_fee
			var can_syn := ch.meseta >= cost
			var synth_cb := func():
				ch.meseta -= cost
				ch.weapon_element = ename
				ch.weapon_element_lv = 3
				ch.equipped_weapon_instance["element"] = ename
				ch.equipped_weapon_instance["element_lv"] = 3
				GameState.save_characters()
				if _player != null: _player.sync_stats_from_record(true)
				_hint_lbl.text = "Customized %s Lv.3 on %s" % [ename, wname]
				_build_custom_shop()
			entries.append({
				"name": "%s Lv.3" % ename,
				"right": "%d M" % cost,
				"title": "%s Element Lv.3" % ename,
				"badge": "ELEMENT",
				"sub_left": "Target: %s" % wname,
				"sub_right": "Now: %s Lv.%d" % [ch.weapon_element, ch.weapon_element_lv],
				"prose": edesc,
				"action_label": "ATTACH %s (%d M)" % [ename.to_upper(), cost],
				"disabled": not can_syn,
				"footer_left": "Cost: %d M" % cost,
				"footer_right": "Ready" if can_syn else "Not enough Meseta",
				"action": synth_cb,
			})
	else:
		var fcost := int(fortify_costs[clampi(rar - 1, 0, fortify_costs.size() - 1)])
		var w_attrs: Dictionary = ch.equipped_weapon_instance.get("attrs", {})
		for fk in ["native", "beast", "machine", "dark"]:
			var cur_pct := int(w_attrs.get(fk, 0))
			var next_pct := mini(60, cur_pct + 5)
			var can_fort := cur_pct < 60 and ch.meseta >= fcost
			var fort_cb := func():
				ch.meseta -= fcost
				if not ch.equipped_weapon_instance.has("attrs"):
					ch.equipped_weapon_instance["attrs"] = {}
				(ch.equipped_weapon_instance["attrs"] as Dictionary)[fk] = next_pct
				GameState.save_characters()
				if _player != null: _player.sync_stats_from_record(true)
				_hint_lbl.text = "Fortified %s attribute to %d%%!" % [fk.capitalize(), next_pct]
				_build_custom_shop()
			entries.append({
				"name": "Fortify %s" % fk.capitalize(),
				"right": "%d M" % fcost,
				"title": "Photon Fortification (%s)" % fk.capitalize(),
				"badge": "%d%% -> %d%%" % [cur_pct, next_pct],
				"sub_left": "%s (*%d)" % [wname, rar],
				"prose": "Raise %s attribute percentage by +5%% (cap 60%%) using Photon Fortify curve." % fk.capitalize(),
				"action_label": "FORTIFY +5%% (%d M)" % fcost,
				"disabled": not can_fort,
				"footer_left": "Cost: %d M" % fcost,
				"footer_right": "MAX 60%" if cur_pct >= 60 else ("Ready" if can_fort else "Not enough Meseta"),
				"action": fort_cb,
			})
	_populate_rows(entries)



func open_sewer_shop(player: PSZPlayer) -> void:
	_player = player
	_mode = "sewer_shop"
	_active_tab = "buy"
	_build_sewer_shop()


func _build_sewer_shop() -> void:
	_reset_ui("Sewer Secret Shop", [["Buy", "buy"], ["Sell", "sell"]])
	var entries: Array = []
	if _active_tab == "buy":
		entries = _build_retail_shop_entries("sewer_shop", 8)
	else:
		entries = _build_sell_entries()
	_populate_rows(entries)



func open_bakery_shop(player: PSZPlayer) -> void:
	_player = player
	_mode = "bakery_shop"
	_active_tab = "buy"
	_build_bakery_shop()


func _build_bakery_shop() -> void:
	_reset_ui("Coco's / Naura's Bakery Shop", [["Buy", "buy"], ["Sell", "sell"]])
	var entries: Array = []
	if _active_tab == "buy":
		entries = _build_retail_shop_entries("bakery_pizza_shop", 8)
	else:
		entries = _build_sell_entries()
	_populate_rows(entries)



func _build_retail_shop_entries(shop_key: String, max_tier: int) -> Array:
	var ch := GameState.get_active_character()
	var entries: Array = []
	for row in GameState.db.get_shop_entries(shop_key, max_tier):
		var iid := str(row.get("item_id", ""))
		var nm := str(row.get("name", iid))
		var itype := "weapon" if iid.begins_with("wpn_") else ("armor" if iid.begins_with("arm_") else ("unit" if iid.begins_with("uni_") else "consumable"))
		var rec := {}
		if itype == "weapon": rec = GameState.db.get_weapon(iid)
		elif itype == "armor": rec = GameState.db.get_armor(iid)
		elif itype == "unit": rec = GameState.db.get_unit(iid)
		else: rec = GameState.db.get_consumable(iid)
		var price := int(rec.get("price", 300))
		var can_buy := ch != null and ch.meseta >= price
		var buy_cb := func():
			_buy_item(_player, iid, itype, nm, price)
			_switch_tab(_active_tab)
		entries.append({
			"name": nm,
			"right": "%d M" % price,
			"title": nm,
			"badge": itype.to_upper(),
			"action_label": "BUY (%d M)" % price,
			"disabled": not can_buy,
			"footer_left": "Buy: %d M" % price,
			"footer_right": "Ready" if can_buy else "Not enough Meseta",
			"action": buy_cb,
		})
	return entries


# ==============================================================================
# 3B. UNDERGROUND SEWER — PHOTON COLLECTOR (ROM s00e_sa4 shop_id=5, np_018)
# ==============================================================================
const PHOTON_COLLECTOR_WEAPONS := [
	{"id": "wpn_223", "cost": 5},       # 8-Ouncer
	{"id": "wpn_265", "cost": 5},       # Grow Shower
	{"id": "wpn_240", "cost": 10},      # Animal Hand
	{"id": "wpn_206", "cost": 10},      # Harisen
	{"id": "wpn_316", "cost": 15},      # Witch Broom
	{"id": "wpn_311", "cost": 20},      # Berry Ice Beam
	{"id": "wpn_254", "cost": 30},      # Doppel Scythe
	{"id": "wpn_208", "cost": 40},      # Twinkle Star
	{"id": "wpn_282", "cost": 50},      # Missouri CX4
	{"id": "wpn_266", "cost": 60},      # Bloom Shower
	{"id": "wpn_mechgun", "cost": 99},  # Hocho
]

const PHOTON_COLLECTOR_GRINDERS := [
	{"id": "itm_monogrinder", "cost": 1},
	{"id": "itm_digrinder", "cost": 3},
	{"id": "itm_trigrinder", "cost": 5},
]

const PHOTON_COLLECTOR_MATERIALS := [
	{"id": "itm_scape_doll", "cost": 5},
	{"id": "itm_hp_material", "cost": 5},
	{"id": "itm_pp_material", "cost": 5},
	{"id": "itm_power_material", "cost": 5},
	{"id": "itm_guard_material", "cost": 5},
	{"id": "itm_hit_material", "cost": 5},
	{"id": "itm_mind_material", "cost": 5},
	{"id": "itm_swift_material", "cost": 5},
	{"id": "itm_reset_material", "cost": 5},
]

const ENEMY_COLLECTOR_RECIPES := [
	{"part": "part_helion_mane", "weapon": "wpn_032", "cost": 500},         # Helion's Mane -> Helion Roar
	{"part": "part_rohjade_scales", "weapon": "wpn_034", "cost": 2500},     # Rohjade Scales -> Jade Hulse
	{"part": "part_black_barrel", "weapon": "wpn_307", "cost": 5000},       # Black Barrel -> Chaos Cannon
	{"part": "part_black_drill", "weapon": "wpn_231", "cost": 5000},        # Black Drill -> Mobius Drill
	{"part": "part_slimy_tentacle", "weapon": "wpn_301", "cost": 5000},     # Slimy Tentacle -> Octo Bazooka
	{"part": "part_broken_horn", "weapon": "wpn_227", "cost": 5000},        # Broken Horn -> Scarred Horn
	{"part": "part_burning_mane", "weapon": "wpn_033", "cost": 25000},      # Burning Mane -> Blaze Roar
	{"part": "part_phobos_shard", "weapon": "wpn_276", "cost": 25000},      # Phobos Shard -> Phobos Shoot
	{"part": "part_garapython_fang", "weapon": "wpn_026", "cost": 25000},   # Garapython Fang -> Python Bite
	{"part": "part_black_shard", "weapon": "wpn_277", "cost": 50000},       # Black Shard -> Black Phobos
	{"part": "part_rohcrysta_scales", "weapon": "wpn_035", "cost": 50000},  # Rohcrysta Scales -> Crysta Hulse
	{"part": "part_squirmy_tentacle", "weapon": "wpn_302", "cost": 50000},  # Squirmy Tentacle -> Devil Bazooka
	{"part": "part_dragon_horn", "weapon": "wpn_228", "cost": 50000},       # Dragon's Horn -> Dragon Horn
	{"part": "part_white_drill", "weapon": "wpn_232", "cost": 50000},       # White Drill -> Hemera Drill
	{"part": "part_garahadan_fang", "weapon": "wpn_027", "cost": 100000},   # Garahadan Fang -> Hadan Bite
	{"part": "part_white_barrel", "weapon": "wpn_wand", "cost": 100000},    # White Barrel -> Tartaros Cannon
]


func open_photon_collector(player: PSZPlayer) -> void:
	_player = player
	_mode = "photon_collector"
	_active_tab = "weapons"
	_build_photon_collector()


func _build_photon_collector() -> void:
	var ch := GameState.get_active_character()
	_reset_ui("Photon Collector  (Photon Drop Trade)", [
		["Weapons", "weapons"], ["Grinders", "grinders"], ["Materials", "materials"]
	])
	var entries: Array = []
	if ch == null:
		_populate_rows(entries)

		return
	var pd_owned := ch.get_item_qty("itm_photon_drop")

	if _active_tab == "weapons":
		var cur_w := GameState.db.get_weapon(ch.equipped_weapon_id)
		var cur_atp := int(cur_w.get("atp", 0))
		var cur_ata := int(cur_w.get("ata", 100))
		var cur_mst := int(cur_w.get("mst", 0))
		for row in PHOTON_COLLECTOR_WEAPONS:
			var wid: String = str(row["id"])
			var cost: int = int(row["cost"])
			var w := GameState.db.get_weapon(wid)
			var nm := str(w.get("name", wid))
			var cat := str(w.get("category", "Weapon"))
			var atp := int(w.get("atp", 0))
			var ata := int(w.get("ata", 100))
			var mst := int(w.get("mst", 0))
			var rar := int(w.get("rarity", 3))
			var can_trade := pd_owned >= cost
			var trade_cb := func():
				if not ch.consume_items("itm_photon_drop", cost):
					_hint_lbl.text = "Not enough Photon Drops! Need %d PD." % cost
					return
				ch.add_item(wid, "weapon", 1)
				GameState.save_characters()
				_hint_lbl.text = "Traded %d Photon Drops for %s!" % [cost, nm]
				_build_photon_collector()
			entries.append({
				"name": nm,
				"right": "%d PD" % cost,
				"muted": not can_trade,
				"title": nm,
				"badge": "*%d" % rar,
				"sub_left": cat,
				"sub_right": "Max Grind +%d" % int(w.get("max_grind", 15)),
				"compare_rows": [
					{"stat": "ATP", "item": str(atp), "from": cur_atp, "to": atp, "diff": atp - cur_atp},
					{"stat": "ATA", "item": str(ata), "from": cur_ata, "to": ata, "diff": ata - cur_ata},
					{"stat": "MST", "item": str(mst), "from": cur_mst, "to": mst, "diff": mst - cur_mst},
				],
				"prose": "I like what you're choosing. I can trade you it for %d Photon Drops. Well?" % cost,
				"action_label": "TRADE %d PHOTON DROP%s" % [cost, "" if cost == 1 else "S"],
				"disabled": not can_trade,
				"footer_left": "Cost: %d PD  (Have %d)" % [cost, pd_owned],
				"footer_right": "Ready" if can_trade else "Need %d more PD" % (cost - pd_owned),
				"action": trade_cb,
			})
	else:
		var src := PHOTON_COLLECTOR_GRINDERS if _active_tab == "grinders" else PHOTON_COLLECTOR_MATERIALS
		for row in src:
			var iid: String = str(row["id"])
			var cost: int = int(row["cost"])
			var it := GameState.db.get_consumable(iid)
			var nm := str(it.get("name", iid))
			var eff := str(it.get("effect", "Special Item"))
			var owned := ch.get_item_qty(iid)
			var can_trade := pd_owned >= cost and owned < 99
			var trade_cb := func():
				if not ch.consume_items("itm_photon_drop", cost):
					_hint_lbl.text = "Not enough Photon Drops! Need %d PD." % cost
					return
				ch.add_item(iid, "consumable", 1)
				GameState.save_characters()
				_hint_lbl.text = "Traded %d PD for %s!" % [cost, nm]
				_build_photon_collector()
			entries.append({
				"name": nm,
				"right": "%d PD" % cost,
				"muted": not can_trade,
				"title": nm,
				"badge": "HELD %d" % owned,
				"sub_left": "Photon Drop Trade",
				"kv_rows": [
					["Effect", eff],
					["Exchange", "%d Photon Drop%s" % [cost, "" if cost == 1 else "s"]],
					["Held", "%d" % owned],
				],
				"action_label": "TRADE %d PD FOR %s" % [cost, nm.to_upper()],
				"disabled": not can_trade,
				"footer_left": "Cost: %d PD  (Have %d)" % [cost, pd_owned],
				"footer_right": "Ready" if can_trade else "Need %d more PD" % maxi(0, cost - pd_owned),
				"action": trade_cb,
			})
	_populate_rows(entries)



# ==============================================================================
# 3C. UNDERGROUND SEWER — WEAPON COLLECTOR (ROM s00e_sa4 shop_id=6, np_017)
# ==============================================================================
func open_enemy_collector(player: PSZPlayer) -> void:
	_player = player
	_mode = "enemy_collector"
	_active_tab = ""
	_build_enemy_collector()


func _build_enemy_collector() -> void:
	var ch := GameState.get_active_character()
	_reset_ui("Weapon Collector  (Enemy Drop Synthesis)", [])
	var entries: Array = []
	if ch == null:
		_populate_rows(entries)

		return
	var cur_w := GameState.db.get_weapon(ch.equipped_weapon_id)
	var cur_atp := int(cur_w.get("atp", 0))
	var cur_ata := int(cur_w.get("ata", 100))
	var cur_mst := int(cur_w.get("mst", 0))

	for rec in ENEMY_COLLECTOR_RECIPES:
		var part_id: String = str(rec["part"])
		var wid: String = str(rec["weapon"])
		var cost: int = int(rec["cost"])
		var part_info := GameState.db.get_consumable(part_id)
		var part_name := str(part_info.get("name", part_id))
		var owned_parts := ch.get_item_qty(part_id)
		var w := GameState.db.get_weapon(wid)
		var wname := str(w.get("name", wid))
		var cat := str(w.get("category", "Weapon"))
		var atp := int(w.get("atp", 0))
		var ata := int(w.get("ata", 100))
		var mst := int(w.get("mst", 0))
		var rar := int(w.get("rarity", 4))
		var has_part := owned_parts >= 1
		var has_meseta := ch.meseta >= cost
		var can_synth := has_part and has_meseta
		var synth_cb := func():
			if ch.get_item_qty(part_id) < 1 or ch.meseta < cost:
				_hint_lbl.text = "Bring me enemy drops that I can synthesize, will you?"
				return
			ch.consume_items(part_id, 1)
			ch.meseta -= cost
			ch.add_item(wid, "weapon", 1)
			GameState.save_characters()
			_hint_lbl.text = "Synthesized %s from %s!" % [wname, part_name]
			_build_enemy_collector()
		var status_txt := "Ready to Synthesize"
		if not has_part:
			status_txt = "Need 1x %s" % part_name
		elif not has_meseta:
			status_txt = "Need %d Meseta" % cost
		entries.append({
			"tag": "OK" if has_part else "",
			"name": "%s  <-  %s" % [wname, part_name],
			"right": "%d M" % cost,
			"muted": not can_synth,
			"title": wname,
			"badge": "*%d" % rar,
			"sub_left": cat,
			"sub_right": "Material: %s (x%d)" % [part_name, owned_parts],
			"compare_rows": [
				{"stat": "ATP", "item": str(atp), "from": cur_atp, "to": atp, "diff": atp - cur_atp},
				{"stat": "ATA", "item": str(ata), "from": cur_ata, "to": ata, "diff": ata - cur_ata},
				{"stat": "MST", "item": str(mst), "from": cur_mst, "to": mst, "diff": mst - cur_mst},
			],
			"kv_rows": [
				["Enemy Part", "%s  (Held: %d)" % [part_name, owned_parts]],
				["Synthesis Fee", "%d Meseta" % cost],
			],
			"prose": "%s? You'll have me synthesize this?" % part_name if has_part else "Bring me enemy drops that I can synthesize, will you?",
			"action_label": "SYNTHESIZE %s (%d M)" % [wname.to_upper(), cost],
			"disabled": not can_synth,
			"footer_left": "Fee: %d M" % cost,
			"footer_right": status_txt,
			"action": synth_cb,
		})
	_populate_rows(entries)



# ==============================================================================
# 4. JOINT TRUNK (SHARED STORAGE COUNTER)
# ==============================================================================
func open_joint_trunk(player: PSZPlayer) -> void:
	_player = player
	_mode = "joint_trunk"
	_active_tab = "deposit"
	_build_joint_trunk()


func _resolve_trunk_item_info(entry: Dictionary) -> Dictionary:
	var iid := str(entry.get("id", ""))
	var itype := str(entry.get("type", "consumable"))
	var rid := GameState.db.resolve_item_id(iid)
	var grind := int(entry.get("grind", 0))
	var el := str(entry.get("element", "None"))
	var elv := int(entry.get("element_lv", 0))

	var disp_name := iid
	var badge := itype.to_upper()
	var kv_rows: Array = []
	var desc := ""

	if (itype == "weapon" or iid.begins_with("wpn_")) and GameState.db.weapons_by_id.has(rid):
		var w: Dictionary = GameState.db.weapons_by_id[rid]
		var base_nm := str(w.get("name", iid))
		disp_name = "%s +%d" % [base_nm, grind] if grind > 0 else base_nm
		badge = str(w.get("category", "WEAPON")).to_upper()
		kv_rows.append(["Category", str(w.get("category", "Weapon"))])
		kv_rows.append(["ATP", str(int(w.get("atp", 0)) + grind * 2)])
		if el != "None" and not el.is_empty() and elv > 0:
			kv_rows.append(["Element", "%s Lv.%d" % [el, elv]])
		kv_rows.append(["Rarity", "%d*" % int(w.get("rarity", 1))])
		desc = str(w.get("description", ""))
	elif (itype == "armor" or iid.begins_with("arm_")) and GameState.db.armors_by_id.has(rid):
		var a: Dictionary = GameState.db.armors_by_id[rid]
		var base_nm := str(a.get("name", iid))
		disp_name = "%s +%d" % [base_nm, grind] if grind > 0 else base_nm
		badge = "ARMOR"
		kv_rows.append(["DFP", str(int(a.get("dfp", 0)) + grind * 2)])
		kv_rows.append(["Slots", str(int(entry.get("slots", a.get("slots", 0))))])
		kv_rows.append(["Rarity", "%d*" % int(a.get("rarity", 1))])
		desc = str(a.get("description", ""))
	elif (itype == "unit" or iid.begins_with("uni_")) and GameState.db.units_by_id.has(rid):
		var u: Dictionary = GameState.db.units_by_id[rid]
		disp_name = str(u.get("name", iid))
		badge = "UNIT"
		var stat_nm := str(u.get("stat", ""))
		if not stat_nm.is_empty():
			kv_rows.append(["Bonus", "%s +%d" % [stat_nm.to_upper(), int(u.get("bonus", 5))]])
		kv_rows.append(["Rarity", "%d*" % int(u.get("rarity", 1))])
		desc = str(u.get("description", ""))
	elif itype == "disk" or iid.begins_with("disk_") or iid.begins_with("tech_"):
		var t: Dictionary = {}
		if GameState.db.techniques_by_id.has(rid):
			t = GameState.db.techniques_by_id[rid]
		elif iid.begins_with("disk_"):
			var tidx := int(iid.substr(5))
			for tc in GameState.db.techniques_list:
				if int(tc.get("tech_id", -1)) == tidx:
					t = tc
					break
		var tname := str(t.get("name", iid))
		var tlv := int(entry.get("lv", entry.get("level", 0)))
		disp_name = "%s Disk%s" % [tname, (" Lv.%d" % tlv) if tlv > 0 else ""]
		badge = "DISK"
		if not t.is_empty():
			kv_rows.append(["Element", str(t.get("element", "Technique"))])
			kv_rows.append(["PP Cost", str(int(t.get("pp_cost", 5)))])
		desc = str(t.get("description", "Technique Disk stored in trunk."))
	else:
		var c: Dictionary = GameState.db.consumables_by_id.get(rid, {})
		if c.is_empty():
			if GameState.db.weapons_by_id.has(rid):
				c = GameState.db.weapons_by_id[rid]
			elif GameState.db.armors_by_id.has(rid):
				c = GameState.db.armors_by_id[rid]
			elif GameState.db.units_by_id.has(rid):
				c = GameState.db.units_by_id[rid]
			elif GameState.db.techniques_by_id.has(rid):
				c = GameState.db.techniques_by_id[rid]
		if not c.is_empty():
			disp_name = str(c.get("name", iid))
			desc = str(c.get("description", ""))
		if iid == "itm_photon_drop":
			badge = "COLLECTIBLE"
		elif iid.begins_with("part_"):
			badge = "ENEMY PART"
		elif iid.begins_with("elm_"):
			badge = "ELEMENT"

	return {
		"name": disp_name,
		"badge": badge,
		"kv_rows": kv_rows,
		"desc": desc,
	}


func _build_joint_trunk() -> void:
	var ch := GameState.get_active_character()
	var pers := GameState.get_personal_trunk()
	_reset_ui("Trunk  (J:%d/%d P:%d/%d | Bank:%d M)" % [
		GameState.storage_items.size(), GameState.JOINT_TRUNK_CAP,
		pers.size(), PSZCharacterRecord.PERSONAL_TRUNK_CAP,
		GameState.storage_meseta
	], [
		["Store Joint", "deposit"], ["Store Pers.", "dep_personal"],
		["Joint", "withdraw"], ["Personal", "personal"], ["Bank", "bank"]
	])
	var entries: Array = []
	if ch == null:
		_populate_rows(entries)

		return
	if _active_tab == "deposit" or _active_tab == "dep_personal":
		var to_pers := (_active_tab == "dep_personal")
		var eq_w_uid := str(ch.equipped_weapon_instance.get("uid", ""))
		var eq_a_uid := str(ch.equipped_armor_instance.get("uid", ""))
		for entry in ch.inventory.duplicate():
			var iid := str(entry.get("id", ""))
			var uid := str(entry.get("uid", ""))
			var itype := str(entry.get("type", "consumable"))
			var is_eq := ((itype == "weapon" and iid == ch.equipped_weapon_id and (uid.is_empty() or eq_w_uid.is_empty() or uid == eq_w_uid))
				or (itype == "armor" and iid == ch.equipped_armor_id and (uid.is_empty() or eq_a_uid.is_empty() or uid == eq_a_uid))
				or (itype == "unit" and ch.equipped_units.has(iid)))
			if is_eq:
				continue
			var qty := int(entry.get("qty", 1))
			var info := _resolve_trunk_item_info(entry)
			var disp_name := str(info["name"])
			var consume_key := uid if not uid.is_empty() else iid
			var stored_entry: Dictionary = entry.duplicate(true)
			stored_entry["qty"] = 1
			var store_cb := func():
				if ch.consume_item(consume_key):
					var payload := stored_entry if itype in ["weapon", "armor", "unit"] else {"id": iid, "type": itype, "qty": 1}
					if GameState.deposit_to_trunk(payload, to_pers):
						GameState.save_characters()
						_hint_lbl.text = "Stored %s in %s Trunk." % [disp_name, "Personal" if to_pers else "Joint"]
					else:
						if itype in ["weapon", "armor", "unit"]:
							ch.add_item_instance(stored_entry)
						else:
							ch.add_item(iid, itype, 1)
						_hint_lbl.text = "%s Trunk is full!" % ("Personal" if to_pers else "Joint")
					_build_joint_trunk()
			var prose_txt := str(info["desc"])
			if prose_txt.is_empty():
				prose_txt = "Personal Trunk holds up to 100 character-bound items; Joint Trunk holds up to 200 items shared across all save slots."
			entries.append({
				"name": disp_name,
				"right": "x%d" % qty,
				"title": disp_name,
				"badge": str(info["badge"]),
				"sub_left": "Deposit to %s Trunk" % ("Personal (100)" if to_pers else "Joint (200)"),
				"kv_rows": info["kv_rows"],
				"prose": prose_txt,
				"action_label": "STORE IN %s" % ("PERSONAL" if to_pers else "JOINT TRUNK"),
				"footer_left": "In Pack: %d" % qty,
				"footer_right": "Ready",
				"action": store_cb,
			})
	elif _active_tab == "withdraw" or _active_tab == "personal":
		var from_pers := (_active_tab == "personal")
		var src_arr: Array = pers if from_pers else GameState.storage_items
		for i in range(src_arr.size()):
			var se: Dictionary = src_arr[i]
			var qty := int(se.get("qty", 1))
			var info := _resolve_trunk_item_info(se)
			var disp_name := str(info["name"])
			var idx := i
			var take_cb := func():
				var taken := GameState.withdraw_from_trunk(idx, from_pers)
				if not taken.is_empty():
					var ttype := str(taken.get("type", "consumable"))
					if ttype in ["weapon", "armor", "unit"]:
						ch.add_item_instance(taken)
					else:
						ch.add_item(str(taken.get("id", "")), ttype, int(taken.get("qty", 1)))
					GameState.save_characters()
					_hint_lbl.text = "Withdrew %s." % disp_name
				_build_joint_trunk()
			var prose_txt := str(info["desc"])
			if prose_txt.is_empty():
				prose_txt = "Move this item from your %s Trunk into your character's pack." % ("Personal" if from_pers else "Joint")
			entries.append({
				"name": "%s%s" % [disp_name, (" x%d" % qty) if qty > 1 else ""],
				"right": "Personal" if from_pers else "Joint",
				"title": disp_name,
				"badge": str(info["badge"]),
				"sub_left": "Withdraw to Character Pack",
				"kv_rows": info["kv_rows"],
				"prose": prose_txt,
				"action_label": "TAKE INTO PACK",
				"footer_left": "Stored: %d / %d" % [src_arr.size(), PSZCharacterRecord.PERSONAL_TRUNK_CAP if from_pers else GameState.JOINT_TRUNK_CAP],
				"footer_right": "Ready",
				"action": take_cb,
			})
	else:
		var dep_cb := func():
			ch.meseta -= 250; GameState.storage_meseta += 250; GameState.save_characters()
			_hint_lbl.text = "Deposited 250 M"
			_build_joint_trunk()
		var wdr_cb := func():
			GameState.storage_meseta -= 250; ch.meseta += 250; GameState.save_characters()
			_hint_lbl.text = "Withdrew 250 M"
			_build_joint_trunk()
		entries = [
			{
				"name": "Deposit 250 Meseta",
				"right": "-> Trunk",
				"title": "Meseta Bank - Deposit",
				"badge": "BANK",
				"kv_rows": [["Wallet", "%d M" % ch.meseta], ["Trunk Bank", "%d M" % GameState.storage_meseta]],
				"action_label": "DEPOSIT 250 M",
				"disabled": ch.meseta < 250,
				"footer_left": "Bank: %d M" % GameState.storage_meseta,
				"footer_right": "Ready" if ch.meseta >= 250 else "Need 250 M",
				"action": dep_cb,
			},
			{
				"name": "Withdraw 250 Meseta",
				"right": "<- Trunk",
				"title": "Meseta Bank - Withdraw",
				"badge": "BANK",
				"kv_rows": [["Wallet", "%d M" % ch.meseta], ["Trunk Bank", "%d M" % GameState.storage_meseta]],
				"action_label": "WITHDRAW 250 M",
				"disabled": GameState.storage_meseta < 250,
				"footer_left": "Bank: %d M" % GameState.storage_meseta,
				"footer_right": "Ready" if GameState.storage_meseta >= 250 else "Bank < 250 M",
				"action": wdr_cb,
			},
		]
	_populate_rows(entries, "No items stored here yet.")


# ==============================================================================
# 5. GUILD QUEST COUNTER (VISIBLE CATALOG + 1:1 PROGRESSION GATING + ACCEPT/REPORT)
# ==============================================================================
func open_quest_counter() -> void:
	_mode = "quest_counter"
	_active_tab = "free" if GameState.is_multi_play() else "story"
	_build_quest_counter()


func _build_quest_counter() -> void:
	var ch := GameState.get_active_character()
	var chap := clampi(ch.get_effective_progress(GameState.db) / 1000, 1, 8) if ch != null else 1
	_reset_ui("Guild Counter  (Ch.%d)" % chap, [
		["Story", "story"], ["Sub-Quests", "sub"], ["Free Fields", "free"], ["Theater", "theater"]
	], false)
	var entries: Array = []

	# 0. Retail DS Guild Counter Difficulty Selector (NORMAL -> HARD -> SUPER HARD)
	if _active_tab != "theater":
		var diffs := ["NORMAL", "HARD", "SUPER HARD"]
		var cur_di := maxi(0, diffs.find(GameState.selected_difficulty))
		var next_diff: String = diffs[(cur_di + 1) % diffs.size()]
		var diff_cb := func():
			GameState.selected_difficulty = next_diff
			_hint_lbl.text = "Quest Difficulty set to %s!" % next_diff
			_build_quest_counter()
		entries.append({
			"tag": "DIFF",
			"name": "Quest Difficulty: %s" % GameState.selected_difficulty,
			"right": "-> %s" % next_diff,
			"title": "Quest Difficulty (%s)" % GameState.selected_difficulty,
			"badge": GameState.selected_difficulty,
			"sub_left": "Guild Counter Setting",
			"prose": "Select the field difficulty for your next mission (NORMAL, HARD, or SUPER HARD).",
			"action_label": "SWITCH TO %s" % next_diff,
			"footer_left": "Current: %s" % GameState.selected_difficulty,
			"footer_right": "Ready",
			"action": diff_cb,
		})

	# 1. Always surface REPORT or CANCEL at top when a quest is active (matches retail PSZ & psz-godot!)
	if QuestManager.has_completed_quest():
		var cq: Dictionary = QuestManager.active_quest
		var ctitle := str(cq.get("title", "Quest"))
		var crm := QuestManager.get_quest_reward_meseta(cq)
		var cre := int(cq.get("reward_exp", 200))
		var report_cb := func():
			var done := QuestManager.report_completed_quest()
			if not done.is_empty():
				PSZAudioFX.play_ui_confirm(self)
			close_menu()
		entries.append({
			"tag": "*",
			"name": "REPORT: %s" % ctitle,
			"right": "+%d M" % crm,
			"title": "Report: %s" % ctitle,
			"badge": "COMPLETE",
			"sub_left": "Mission Objective Cleared!",
			"kv_rows": [
				["Reward Meseta", "+%d M" % crm],
				["Reward EXP", "+%d EXP" % cre],
			],
			"prose": "Turn in your mission report to collect rewards and unlock the next Story Chapter & areas!",
			"action_label": "REPORT QUEST & COLLECT REWARD",
			"footer_left": "+%d M / +%d EXP" % [crm, cre],
			"footer_right": "* Ready to Report",
			"action": report_cb,
		})
	elif QuestManager.has_active_quest():
		var aq: Dictionary = QuestManager.active_quest
		var atitle := str(aq.get("title", "Quest"))
		var aarea := str(GameState.db.get_area(str(aq.get("zone_code", "01"))).get("name", "Field"))
		var cancel_cb := func():
			QuestManager.abandon_quest()
			_hint_lbl.text = "Cancelled quest: %s" % atitle
			_build_quest_counter()
		entries.append({
			"tag": ">",
			"name": "ACTIVE: %s (Cancel)" % atitle,
			"right": aarea,
			"title": "Active Quest: %s" % atitle,
			"badge": "ACTIVE",
			"sub_left": "Walk north into the Teleporter Room (s00e_sa3) to depart!",
			"prose": "Your quest is registered! Shop or chat with Dairon City citizens, then walk straight through the North Gate into the Teleporter Room (s00e_sa3) and step onto the glowing center pad to deploy.\n\nOr cancel below to pick a different mission.",
			"action_label": "CANCEL ACTIVE QUEST",
			"footer_left": aarea,
			"footer_right": "Awaiting Departure",
			"action": cancel_cb,
		})

	if _active_tab == "theater":
		entries.append_array(_build_theater_entries(ch))
	else:
		# Show only quests available to the active character's race (hide other races' exclusive routes)!
		var ordered_quests: Array = []
		var race_idx := ch.get_race_index(GameState.db) if ch != null else 0
		if _active_tab == "story":
			var own_route: Array = []
			for q in GameState.db.quests_list:
				if str(q.get("category", "")) != "story":
					continue
				var rf := int(q.get("race_filter", -1))
				if rf == -1 or rf == race_idx:
					own_route.append(q)
			own_route.sort_custom(func(a, b): return int(a.get("chapter", 1)) < int(b.get("chapter", 1)))
			ordered_quests.append_array(own_route)
		else:
			for q in GameState.db.quests_list:
				var rf := int(q.get("race_filter", -1))
				if rf != -1 and rf != race_idx:
					continue
				var qcat := str(q.get("category", "free"))
				if qcat == _active_tab or (_active_tab == "free" and qcat == "tower"):
					ordered_quests.append(q)

		for q in ordered_quests:
			var cat := str(q.get("category", "free"))
			var qid := str(q.get("id", ""))
			var zc := str(q.get("zone_code", "01"))
			var area := GameState.db.get_area(zc)
			var aname := str(area.get("name", "Eternal Tower" if zc == "08" else "Field"))
			var title := str(q.get("title", qid))
			var desc := str(q.get("description", ""))
			var rm := QuestManager.get_quest_reward_meseta(q)
			var re := int(q.get("reward_exp", 200))
			var qchap := int(q.get("chapter", 1))
			var st := QuestManager.get_quest_status(q, ch)
			var unlocked := bool(st.get("unlocked", false))
			var cleared := bool(st.get("cleared", false))
			var reason := str(st.get("reason", ""))
			var blocked_by_active := QuestManager.has_active_quest()
			var can_accept := unlocked and not blocked_by_active

			var tag := "[OK]" if cleared else ("" if unlocked else "[X]")
			var badge_txt := ("CH.%d" % qchap) if cat == "story" else ("SUB" if cat == "sub" else "FREE")
			if cleared:
				badge_txt += " OK"
			elif not unlocked:
				badge_txt = "LOCKED"

			var row_name := title
			if cat == "story":
				row_name = "Ch.%d: %s" % [qchap, title]

			var accept_cb := func():
				QuestManager.accept_quest(qid)
				close_menu()

			var btn_lbl := "ACCEPT QUEST  (GO TO TELEPORTER)"
			if not unlocked:
				btn_lbl = "LOCKED - %s" % reason.to_upper()
			elif blocked_by_active:
				btn_lbl = "FINISH OR CANCEL ACTIVE QUEST FIRST"

			entries.append({
				"tag": tag,
				"name": row_name,
				"right": "%d M" % rm if unlocked else "LOCKED",
				"muted": not unlocked,
				"title": title,
				"badge": badge_txt,
				"sub_left": aname,
				"sub_right": GameState.selected_difficulty,
				"kv_rows": [
					["Area", aname],
					["Blocks / Boss", "%d Blocks  |  Boss: %s" % [int(q.get("target_rooms", 3)), "YES" if bool(q.get("has_boss", true)) else "NO"]],
					["Reward", "%d M  /  %d EXP" % [rm, re]],
					["Status", reason],
				],
				"prose": desc,
				"action_label": btn_lbl,
				"disabled": not can_accept,
				"footer_left": "Reward: %d M" % rm,
				"footer_right": reason,
				"action": accept_cb,
			})
	_populate_rows(entries)


func _make_theater_entry(
	tag: String,
	skey: String,
	title: String,
	subtitle: String,
	badge_base: String,
	init_regs: Dictionary = {},
) -> Dictionary:
	var is_credits := (skey == "__credits__")
	var info := PSZVNOverlay.get_script_preview(skey) if not is_credits else {"say_count": 0, "has_cg": false, "preview": ""}
	var says := int(info.get("say_count", 0))
	var has_cg := bool(info.get("has_cg", false))
	var excerpt := str(info.get("preview", ""))
	var badge_txt := badge_base + (" / CG" if has_cg else "")
	var right_txt := "446L" if is_credits else ("%dL" % says if says > 0 else "VN")
	var kv: Array = []
	if is_credits:
		kv = [
			["Scene Key", "ov006 (Ending Credits)"],
			["Illustrations", "17 Retail Ending Scenes"],
			["Staff Lines", "446 Lines (STRM_ENDING)"],
		]
	else:
		kv = [
			["Script Key", skey],
			["Dialogue Lines", str(says)],
			["CG Artwork", "Yes" if has_cg else "Visual Novel BG"],
		]
	var prose_txt := subtitle
	if not excerpt.is_empty():
		prose_txt += "\n\n\"" + excerpt + "\""
	var play_cb := func():
		close_menu()
		if is_credits:
			get_tree().change_scene_to_file("res://scenes/frontend/ending_sequence.tscn")
		else:
			theater_event_requested.emit(skey, title.to_upper(), init_regs.duplicate())
	return {
		"tag": tag,
		"name": title,
		"right": right_txt,
		"title": title,
		"badge": badge_txt,
		"sub_left": subtitle,
		"kv_rows": kv,
		"prose": prose_txt,
		"action_label": "WATCH CREDITS" if is_credits else "WATCH SCENE",
		"footer_left": "Theater Replay",
		"footer_right": "Safe (No Progress Change)",
		"action": play_cb,
	}


func _collect_story_theater_scenes(route_race: int, out: Array, route_prefix: String = "") -> void:
	var rch := "n" if route_race == 1 else ("c" if route_race == 2 else "h")
	var rlbl := "Newman" if route_race == 1 else ("CAST" if route_race == 2 else "Human")
	for ch_num in range(1, 8):
		var key := ""
		var badge := "CH.%d" % ch_num
		if ch_num <= 3:
			key = "%s_%d" % [rch, ch_num]
			badge = "CH.%d %s" % [ch_num, rlbl.to_upper()]
		elif ch_num <= 6:
			key = "s_%d" % ch_num
		else:
			key = "h_7" if route_race == 0 else "nc_7"
			badge = "CH.7 %s" % rlbl.to_upper()
		var sub := "Chapter %d Story Scene (%s Route)" % [ch_num, rlbl] if ch_num <= 3 or ch_num == 7 else "Chapter %d Main Story" % ch_num
		for pair in STORY_ROUTE_CHAPTERS.get(key, []):
			var skey: String = str(pair[0])
			var sttl: String = route_prefix + str(pair[1])
			if PSZVNOverlay.has_script(skey):
				out.append(_make_theater_entry("CH.%d" % ch_num, skey, sttl, sub, badge))


func _collect_subquest_theater_scenes(out: Array) -> void:
	for sq_idx in range(1, SUBQUEST_TITLES.size() + 1):
		var qtitle := SUBQUEST_TITLES[sq_idx - 1]
		var found: Array[String] = []
		for ev_i in range(12):
			var skey := "sq%02d_ev%02d" % [sq_idx, ev_i]
			if not PSZVNOverlay.has_script(skey):
				continue
			if int(PSZVNOverlay.get_script_preview(skey).get("say_count", 0)) <= 0:
				continue
			found.append(skey)
		for pos in range(found.size()):
			var skey := found[pos]
			var beat := "Briefing" if pos == 0 else ("Epilogue" if pos == found.size() - 1 else ("Field Arrival" if pos == 1 else ("Climax" if pos == found.size() - 2 and found.size() >= 4 else "Scene %d" % pos)))
			if found.size() == 1:
				beat = "Guild Notice"
			var sttl := "SQ.%02d: %s — %s" % [sq_idx, qtitle, beat]
			var sub := "Sub-Quest %d: %s (%s)" % [sq_idx, qtitle, beat]
			out.append(_make_theater_entry("SQ.%02d" % sq_idx, skey, sttl, sub, "SUB-QUEST"))


func _collect_extras_theater_scenes(out: Array) -> void:
	var epilogues := [
		["Sarisa Epilogue", {0: 20}, "Partner ending cutscene with Sarisa"],
		["Kai Epilogue", {1: 20}, "Partner ending cutscene with Kai"],
		["Ogi Epilogue", {2: 20}, "Partner ending cutscene with Ogi"],
		["Reve Epilogue", {3: 20}, "Partner ending cutscene with Reve"],
		["Dairon Citizens Epilogue", {}, "Ending scene with Mayor Dairon & Dairon City residents"],
	]
	for ep in epilogues:
		if PSZVNOverlay.has_script("ending"):
			out.append(_make_theater_entry("END", "ending", "Epilogue — " + str(ep[0]), str(ep[2]), "EPILOGUE", ep[1]))
	out.append(_make_theater_entry("CREDITS", "__credits__", "Ending Scenes & Staff Credits", "17 retail ending scenes + full 446-line staff credits", "CREDITS"))
	if PSZVNOverlay.has_script("npc20"):
		out.append(_make_theater_entry("CH", "npc20", "Mayor Dairon's Office (Current Ch.)", "Current chapter briefing with Mayor Dairon", "BRIEFING"))
	if PSZVNOverlay.has_script("tutorial_kai"):
		out.append(_make_theater_entry("TUT", "tutorial_kai", "Tactics Tutorial — Kai", "Combat & Action Palette tactical review with Kai", "TUTORIAL"))
	if PSZVNOverlay.has_script("tutorial_sarisa"):
		out.append(_make_theater_entry("TUT", "tutorial_sarisa", "Tactics Tutorial — Sarisa", "Combat & Technique tactical review with Sarisa", "TUTORIAL"))


func _build_theater_entries(ch: PSZCharacterRecord) -> Array:
	var entries: Array = []
	var cur_fi := maxi(0, THEATER_FILTERS.find(_theater_filter))
	var next_filter: String = THEATER_FILTERS[(cur_fi + 1) % THEATER_FILTERS.size()]
	var cur_lbl := str(THEATER_FILTER_LABELS.get(_theater_filter, "ALL SCENES"))
	var next_lbl := str(THEATER_FILTER_LABELS.get(next_filter, "ALL SCENES"))
	var filter_cb := func():
		_theater_filter = next_filter
		_hint_lbl.text = "Theater Filter: %s" % next_lbl
		_build_quest_counter()
	entries.append({
		"tag": "FILT",
		"name": "Theater Filter: %s" % cur_lbl,
		"right": "-> %s" % next_lbl,
		"title": "Theater Category (%s)" % cur_lbl,
		"badge": "FILTER",
		"sub_left": "Switch Theater Category",
		"prose": "Cycle between Story Campaign (Ch.1-7), Sub-Quests (SQ.1-15), Epilogues & Staff Credits, Other Race Routes, or All Scenes.",
		"action_label": "SWITCH TO %s" % next_lbl,
		"footer_left": "Filter: %s" % cur_lbl,
		"footer_right": "Theater",
		"action": filter_cb,
	})

	var race_idx := ch.get_race_index(GameState.db) if ch != null else 0
	if _theater_filter == "all":
		_collect_story_theater_scenes(race_idx, entries)
		_collect_subquest_theater_scenes(entries)
		_collect_extras_theater_scenes(entries)
	elif _theater_filter == "story":
		_collect_story_theater_scenes(race_idx, entries)
	elif _theater_filter == "sub":
		_collect_subquest_theater_scenes(entries)
	elif _theater_filter == "extras":
		_collect_extras_theater_scenes(entries)
	elif _theater_filter == "other_routes":
		var route_names := {0: "Human", 1: "Newman", 2: "CAST"}
		for alt_race in [0, 1, 2]:
			if alt_race == race_idx:
				continue
			var rprefix := "[%s] " % str(route_names.get(alt_race, "Alt"))
			var all_alt: Array = []
			_collect_story_theater_scenes(alt_race, all_alt, rprefix)
			for ent in all_alt:
				var stag := str((ent as Dictionary).get("tag", ""))
				if stag in ["CH.1", "CH.2", "CH.3", "CH.7"]:
					if not (alt_race == 2 and race_idx == 1 and stag == "CH.7"):
						entries.append(ent)
	return entries


# ==============================================================================
# 6. TELEPORTER GATE, CITY DISTRICTS & NPC DIALOG
# ==============================================================================
func open_warp_gate() -> void:
	_mode = "warp_gate"
	_active_tab = ""
	var ch := GameState.get_active_character()
	_reset_ui("Planetary Teleporter", [])
	var entries: Array = []

	# If player accepted a quest at the Guild Counter, show ONLY DEPLOY QUEST (hide Free Field areas)!
	if QuestManager.has_accepted_quest():
		var aq: Dictionary = QuestManager.active_quest
		var zc := str(aq.get("zone_code", "01"))
		var aname := str(GameState.db.get_area(zc).get("name", "Eternal Tower" if zc == "08" else "Field"))
		var qtitle := str(aq.get("title", "Mission"))
		var deploy_cb := func():
			close_menu()
			quest_deploy_requested.emit(aq.duplicate(true))
		entries.append({
			"tag": ">",
			"name": "DEPLOY: %s" % qtitle,
			"right": aname,
			"title": qtitle,
			"badge": "ACTIVE QUEST",
			"sub_left": "Destination: %s" % aname,
			"kv_rows": [
				["Area", aname],
				["Difficulty", GameState.selected_difficulty],
				["Reward", "%d M  /  %d EXP" % [int(aq.get("reward_meseta", 500)), int(aq.get("reward_exp", 200))]],
			],
			"prose": str(aq.get("description", "Step into the Teleporter to begin your accepted mission.")),
			"action_label": "DEPLOY TO %s" % aname.to_upper(),
			"footer_left": "Quest Ready",
			"footer_right": "Online",
			"action": deploy_cb,
		})
		_populate_rows(entries)

		return
	elif QuestManager.has_completed_quest():
		var cq: Dictionary = QuestManager.active_quest
		var qtitle := str(cq.get("title", "Mission"))
		var close_cb := func():
			close_menu()
		entries.append({
			"tag": "!",
			"name": "REPORT READY: %s" % qtitle,
			"right": "GUILD",
			"title": qtitle,
			"badge": "COMPLETED",
			"sub_left": "Report at the Guild Quest Counter",
			"prose": "Your mission is complete! Head south to Main Gate & Guild and speak with the Guild Quest Counter clerk to report your results and claim your reward.",
			"action_label": "CLOSE",
			"footer_left": "Quest Complete",
			"footer_right": "Return to Guild",
			"action": close_cb,
		})
		_populate_rows(entries)

		return

	for ar in GameState.db.areas_list:
		var code := str(ar.get("code", "00"))
		if code == "00":
			continue
		var aname := str(ar.get("name", ""))
		var binfo := GameState.db.get_enemy(str(ar.get("boss_id", "")))
		var bname := str(binfo.get("name", str(ar.get("boss_id", ""))))
		var unlocked := QuestManager.is_area_unlocked(code, ch)
		var warp_cb := func():
			close_menu()
			GameState.enter_area(code)
		var lock_reason := "Clear Main Story (Ch.7) to unlock" if code == "08" else "Clear %s Story Quest first" % aname
		entries.append({
			"tag": code if unlocked else "[X]",
			"name": aname,
			"right": "FREE WARP" if unlocked else "LOCKED",
			"muted": not unlocked,
			"title": aname,
			"badge": ("AREA %s" % code) if unlocked else "LOCKED",
			"kv_rows": [
				["Rooms", str(int(ar.get("room_count", 0)))],
				["Area Boss", bname],
				["Difficulty", GameState.selected_difficulty],
			],
			"prose": "Free-field exploration warp." if unlocked else ("Accept Story Quests at the Guild Counter to unlock this zone. (%s)" % lock_reason),
			"action_label": ("FREE WARP TO %s" % aname.to_upper()) if unlocked else ("LOCKED - %s" % lock_reason.to_upper()),
			"disabled": not unlocked,
			"footer_left": "Area %s" % code,
			"footer_right": "Unlocked" if unlocked else "Story Locked",
			"action": warp_cb,
		})
	_populate_rows(entries)



func open_city_districts() -> void:
	_mode = "districts"
	_active_tab = ""
	_reset_ui("Dairon City Districts", [])
	var districts := [
		["s00e_sa1", "e", "Main Plaza", "Weapon Shop, Item Shop, Custom Shop, Sewer Manhole, and Town NPCs."],
		["s00e_sa2", "e", "Main Gate & Guild", "Guild Quest Counter, Joint Trunk Clerk, and Mayor Dairon's Office."],
		["s00e_sa3", "e", "Teleporter Room", "Planetary Teleporter Chamber north of Main Gate."],
		["s00e_sa4", "e", "Underground Sewer", "Photon Collector, Weapon Collector, and Password Machine."],
		["s00a_nr1", "a", "Secret: Naura's Bakery", "The famous Cake Shop hidden in the fields!"],
		["s00a_nr2", "a", "Secret: Rappy Nest", "Hidden field encounter room."],
		["s00a_nr3", "a", "Secret: Booma Nest", "Hidden field encounter room."],
		["s00a_nr4", "a", "Secret: Usanny Nest", "Hidden field encounter room."],
		["s00a_nr5", "a", "Secret: Coco Hut", "Hidden field encounter room."],
	]
	var entries: Array = []
	var sewer_ok := QuestManager.is_sewer_unlocked(GameState.get_active_character())
	for d in districts:
		var rid: String = d[0]; var sub: String = d[1]; var ttl: String = d[2]; var desc: String = d[3]
		var is_locked := (rid == "s00e_sa4" and not sewer_ok)
		var travel_cb := func():
			close_menu()
			city_district_requested.emit(rid, sub, ttl)
		entries.append({
			"name": ttl,
			"right": "LOCKED" if is_locked else rid,
			"title": ttl,
			"badge": rid,
			"prose": "Locked until Nicolas tells you about the manhole at Mayor Dairon's Office (start of Ch.4)." if is_locked else desc,
			"action_label": "LOCKED - NICOLAS'S TIP (CH.4)" if is_locked else "TRAVEL HERE",
			"disabled": is_locked,
			"footer_left": "Dairon City",
			"footer_right": "Story Locked" if is_locked else "Open",
			"action": travel_cb,
		})
	_populate_rows(entries)



func open_npc_dialog(npc_name: String, lines: Array) -> void:
	_mode = "dialog"
	_active_tab = ""
	_reset_ui(npc_name, [])
	var joined := ""
	for ln in lines:
		joined += "\"%s\"\n\n" % str(ln)
	var close_cb := func(): close_menu()
	_populate_rows([{
		"name": "Talk to %s" % npc_name,
		"right": "",
		"title": npc_name,
		"badge": "CITIZEN",
		"prose": joined.strip_edges(),
		"action_label": "CLOSE [ESC]",
		"footer_left": "Dairon City",
		"footer_right": "NPC",
		"action": close_cb,
	}])


func _buy_item(player: PSZPlayer, item_id: String, item_type: String, label: String, price: int) -> void:
	var ch := GameState.get_active_character()
	if ch == null:
		return
	if ch.meseta < price:
		_hint_lbl.text = "Not enough Meseta!"
		return
	ch.meseta -= price
	var bought_entry: Variant = item_id
	if item_type == "weapon" or item_type == "armor":
		bought_entry = ch.add_item_instance(ch._build_default_instance(item_id, item_type, GameState.db))
	else:
		ch.add_item(item_id, item_type, 1)
	var hint_msg := "Purchased %s!" % label
	if item_type == "weapon":
		var eres := ch.equip_weapon_instance(bought_entry, GameState.db)
		if not bool(eres.get("ok", false)):
			hint_msg = "Purchased %s -> Pack (%s)" % [label, str(eres.get("msg", "Cannot equip"))]
	elif item_type == "armor":
		var ares := ch.equip_armor_instance(bought_entry, GameState.db)
		if not bool(ares.get("ok", false)):
			hint_msg = "Purchased %s -> Pack (%s)" % [label, str(ares.get("msg", "Cannot equip"))]
	if player != null:
		player.sync_stats_from_record(true)
	GameState.save_characters()
	_update_meseta()
	_hint_lbl.text = hint_msg
	if _mode == "weapon_shop":
		_build_weapon_shop()


func close_menu() -> void:
	if visible:
		PSZAudioFX.play_ui_cancel(self)
	visible = false
	closed.emit()
