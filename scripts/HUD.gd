extends CanvasLayer
class_name GameHUD

# Overhauled YouTube-inspired ("Lost Bitcoin") Dark Industrial Glass + Safety Amber UI:
# - Top-Left: Capsule Gold Coin Pill + Floating "+XX $" Gain Popups + Left-Center Quest Stepper Card ([J])
# - Top-Right: Stacked Status Pills (Rosti Income/min, Trash Remaining, Live Multiplayer Crew Card)
# - Bottom-Center: Rich Target Item Inspector Pill (item name, sector, est. value, USB burn warning) + Key Hints
# - Bottom-Left: Square Keycap Tool Hotbar (glowing amber active slot) + Active Tool Label
# - Bottom-Right: Stacked Equipment Meter Bars (Rucksack/Tank, USB-Tasche, Magnet-Puls ready status)
# - SCHROTT-SHOP: Interactive Blueprint Node-Graph Skill Tree with orthogonal connectors, notification dots & live stat-diff Inspector!
# - DumpOS v2.4 Laptop Inspector + Start/Multiplayer Lobby (Solo, Host, Join)!

signal start_game_clicked
signal resume_game_clicked
signal new_run_requested
signal modal_state_changed(any_open: bool)

const COL_DARK := Color(0.06, 0.07, 0.09, 0.88)
const COL_DARK_SOLID := Color(0.08, 0.09, 0.12, 0.97)
const COL_AMBER := Color(0.96, 0.64, 0.12)
const COL_GOLD := Color(1.0, 0.84, 0.24)
const COL_GREEN := Color(0.22, 0.86, 0.44)
const COL_MUTED := Color(0.58, 0.63, 0.70)
const COL_CYAN := Color(0.24, 0.86, 0.96)

# Skill-tree node layout per tab (normalized x,y inside 540x360 graph canvas + parent id)
const TREE_LAYOUT: Dictionary = {
	"tools": [
		{"id": "gloves", "x": 145, "y": 115, "parent": "START", "icon": "🧤"},
		{"id": "tank", "x": 355, "y": 82, "parent": "gloves", "icon": "🎒"},
		{"id": "vacuum", "x": 355, "y": 192, "parent": "gloves", "icon": "🌪️"},
		{"id": "detector", "x": 145, "y": 258, "parent": "START", "icon": "📡"},
		{"id": "boots", "x": 355, "y": 302, "parent": "detector", "icon": "🥾"},
	],
	"smelter": [
		{"id": "smelter_value", "x": 165, "y": 95, "parent": "START", "icon": "🪙"},
		{"id": "smelter_speed", "x": 165, "y": 235, "parent": "START", "icon": "🔥"},
		{"id": "field_shredder", "x": 385, "y": 165, "parent": "smelter_value", "icon": "⚙️"},
	],
	"laptop": [
		{"id": "laptop_cpu", "x": 155, "y": 90, "parent": "START", "icon": "⚡"},
		{"id": "usb_hub", "x": 155, "y": 235, "parent": "START", "icon": "🔌"},
		{"id": "antivirus", "x": 370, "y": 90, "parent": "laptop_cpu", "icon": "🛡️"},
		{"id": "bruteforce", "x": 370, "y": 235, "parent": "usb_hub", "icon": "🔓"},
	],
	"machines": [
		{"id": "helper_bot", "x": 225, "y": 165, "parent": "START", "icon": "🤖"},
	],
}

class SkillTreeCanvas extends Control:
	var tab_id: String = "tools"
	var selected_id: String = "gloves"
	var on_node_hover: Callable
	var on_node_click: Callable
	var _node_buttons: Dictionary = {}

	func rebuild(tab: String, sel_id: String) -> void:
		tab_id = tab
		selected_id = sel_id
		for c in get_children():
			c.queue_free()
		_node_buttons.clear()

		# Watermark label in bottom-right corner (just like the video!)
		var wm := Label.new()
		wm.text = tab.to_upper()
		wm.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		wm.offset_left = -220
		wm.offset_top = -54
		wm.offset_right = -14
		wm.offset_bottom = -8
		wm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		wm.add_theme_font_size_override("font_size", 32)
		wm.add_theme_color_override("font_color", Color(1, 1, 1, 0.06))
		wm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(wm)

		# Legend top-right
		var leg := Label.new()
		leg.text = "● gekauft   ● frei   ● gesperrt"
		leg.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		leg.offset_left = -250
		leg.offset_top = 8
		leg.offset_right = -12
		leg.offset_bottom = 28
		leg.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		leg.add_theme_font_size_override("font_size", 12)
		leg.add_theme_color_override("font_color", Color(0.68, 0.74, 0.80))
		leg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(leg)

		# START root circle pill on left
		var start_p := PanelContainer.new()
		start_p.position = Vector2(18, 138)
		start_p.custom_minimum_size = Vector2(76, 76)
		var sp_sb := StyleBoxFlat.new()
		sp_sb.bg_color = Color(0.10, 0.16, 0.13, 0.96)
		sp_sb.border_color = Color(0.22, 0.86, 0.44, 0.95)
		sp_sb.set_border_width_all(3)
		sp_sb.set_corner_radius_all(38)
		start_p.add_theme_stylebox_override("panel", sp_sb)
		var sl := Label.new()
		sl.text = "START"
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl.add_theme_font_size_override("font_size", 13)
		sl.add_theme_color_override("font_color", Color(0.55, 1.0, 0.68))
		start_p.add_child(sl)
		add_child(start_p)

		var nodes: Array = TREE_LAYOUT.get(tab_id, [])
		for nd in nodes:
			var uid: String = str(nd["id"])
			var u: Dictionary = GameState.get_upgrade_def(uid)
			if u.is_empty():
				continue
			var lvl: int = GameState.get_level(uid)
			var max_lvl: int = int(u["max_level"])
			var cost: int = GameState.get_upgrade_cost(uid)
			var maxed: bool = lvl >= max_lvl
			var affordable: bool = GameState.can_buy(uid)
			var is_sel: bool = (uid == selected_id)

			var bcol: Color = Color(0.22, 0.86, 0.44) if maxed else (Color(0.98, 0.68, 0.14) if affordable else Color(0.32, 0.36, 0.42))
			var bg: Color = Color(0.09, 0.17, 0.12, 0.96) if maxed else (Color(0.18, 0.14, 0.08, 0.96) if affordable else Color(0.10, 0.12, 0.16, 0.94))
			if is_sel:
				bg = bg.lightened(0.10)

			var btn := Button.new()
			btn.position = Vector2(float(nd["x"]), float(nd["y"]) - 36.0)
			btn.custom_minimum_size = Vector2(154, 78)
			btn.focus_mode = Control.FOCUS_NONE
			var sb := StyleBoxFlat.new()
			sb.bg_color = bg
			sb.border_color = Color(1.0, 0.92, 0.48) if is_sel else bcol
			sb.set_border_width_all(3 if is_sel else 2)
			sb.set_corner_radius_all(12)
			sb.content_margin_left = 10
			sb.content_margin_right = 10
			sb.content_margin_top = 6
			sb.content_margin_bottom = 6
			btn.add_theme_stylebox_override("normal", sb)
			var sbh: StyleBoxFlat = sb.duplicate()
			sbh.bg_color = bg.lightened(0.12)
			btn.add_theme_stylebox_override("hover", sbh)
			btn.add_theme_stylebox_override("pressed", sbh)

			var badge: String = "✓ MAX" if maxed else (("! %s" % GameState.format_money(float(cost))) if affordable else GameState.format_money(float(cost)))
			var short_name: String = str(u["name"]).split(" [")[0]
			btn.text = "%s %s\nLv %d/%d  •  %s" % [str(nd["icon"]), short_name, lvl, max_lvl, badge]
			btn.add_theme_font_size_override("font_size", 12)
			btn.add_theme_color_override("font_color", Color(0.65, 1.0, 0.72) if maxed else (Color(1.0, 0.92, 0.62) if affordable else Color(0.75, 0.80, 0.86)))

			btn.mouse_entered.connect(func():
				if on_node_hover.is_valid():
					on_node_hover.call(uid)
			)
			btn.pressed.connect(func():
				if on_node_click.is_valid():
					on_node_click.call(uid)
			)
			add_child(btn)
			_node_buttons[uid] = btn

		queue_redraw()

	func _draw() -> void:
		# Dotted dark blueprint background grid (inspired directly by SCHROTT-SHOP!)
		var step: float = 24.0
		var dot_col := Color(1.0, 1.0, 1.0, 0.065)
		var x: float = 12.0
		while x < size.x:
			var y: float = 12.0
			while y < size.y:
				draw_circle(Vector2(x, y), 1.5, dot_col)
				y += step
			x += step

		# Draw orthogonal right-angle skill-tree connector lines
		var centers: Dictionary = {"START": Vector2(56.0, 176.0)}
		var nodes: Array = TREE_LAYOUT.get(tab_id, [])
		for nd in nodes:
			centers[str(nd["id"])] = Vector2(float(nd["x"]) + 77.0, float(nd["y"]) + 3.0)

		for nd in nodes:
			var uid: String = str(nd["id"])
			var pid: String = str(nd["parent"])
			if not centers.has(pid):
				continue
			var p0: Vector2 = centers[pid]
			var p1: Vector2 = centers[uid]
			var lvl: int = GameState.get_level(uid)
			var line_col: Color = Color(0.22, 0.86, 0.44, 0.9) if lvl > 0 else (Color(0.96, 0.64, 0.14, 0.85) if GameState.can_buy(uid) else Color(0.32, 0.36, 0.42, 0.55))
			var mid_x: float = (p0.x + p1.x) * 0.5
			draw_line(p0, Vector2(mid_x, p0.y), line_col, 3.0, true)
			draw_line(Vector2(mid_x, p0.y), Vector2(mid_x, p1.y), line_col, 3.0, true)
			draw_line(Vector2(mid_x, p1.y), p1, line_col, 3.0, true)

# --- HUD Nodes ---
var _hud_root: Control
var _money_lbl: Label
var _combo_lbl: Label
var _float_gains_root: Control
var _quest_panel: PanelContainer
var _quest_header_lbl: Label
var _quest_steps_box: VBoxContainer
var _quest_visible: bool = true
var _clue_lbl: Label

var _trash_left_lbl: Label
var _bot_pill: PanelContainer
var _bot_rate_lbl: Label
var _mp_crew_panel: PanelContainer
var _mp_crew_box: VBoxContainer

var _target_pill: PanelContainer
var _target_title_lbl: Label
var _target_tag_lbl: Label
var _target_warn_lbl: Label
var _key_hint_lbl: Label
var _click_hint_lbl: Label
var _crosshair: PanelContainer

var _radar_panel: PanelContainer
var _radar_bar: ProgressBar
var _radar_lbl: Label

var _hotbar_panels: Array[PanelContainer] = []
var _hotbar_icons: Array[Label] = []
var _hotbar_active_name: Label

var _carry_lbl: Label
var _carry_bar: ProgressBar
var _pouch_lbl: Label
var _pouch_bar: ProgressBar
var _magnet_row: PanelContainer
var _magnet_lbl: Label

var _toast_box: VBoxContainer

# Overlays
var _start_overlay: Control
var _start_name_edit: LineEdit
var _start_url_edit: LineEdit
var _start_mp_status: Label

var _shop_overlay: Control
var _shop_money_lbl: Label
var _shop_tab: String = "tools"
var _shop_selected_id: String = "gloves"
var _shop_tab_btns: Dictionary = {}
var _shop_tree_canvas: SkillTreeCanvas
var _shop_mp_panel: VBoxContainer
var _shop_mp_status_lbl: Label
var _shop_mp_url_edit: LineEdit
var _shop_mp_name_edit: LineEdit
var _shop_inspector_panel: PanelContainer
var _insp_title: Label
var _insp_badge: Label
var _insp_desc: Label
var _insp_diff: Label
var _insp_buy_btn: Button

var _laptop_overlay: Control
var _laptop_pouch_btn: Button
var _laptop_log_hdr: Label
var _laptop_slot_cards: Array[Dictionary] = []
var _laptop_log_box: VBoxContainer
var _vault_panel: PanelContainer
var _vault_slot_idx: int = -1
var _vault_stage: int = 0
var _vault_cursor: float = 0.0
var _vault_dir: float = 1.0
var _vault_zone_start: float = 0.35
var _vault_zone_width: float = 0.24
var _vault_bar_bg: ColorRect
var _vault_zone_rect: ColorRect
var _vault_cursor_rect: ColorRect
var _vault_stage_lbl: Label

var _pause_overlay: Control
var _victory_overlay: Control
var _victory_stats_lbl: Label

var _toasts: Array[Dictionary] = []
var _floating_gains: Array[Dictionary] = []
var _active_modal: String = "start"

func _ready() -> void:
	layer = 10
	_build_hud()
	_build_start_overlay()
	_build_shop_overlay()
	_build_laptop_overlay()
	_build_pause_overlay()
	_build_victory_overlay()

	GameState.state_changed.connect(_refresh_all)
	GameState.money_changed.connect(_on_money_changed)
	GameState.toast_requested.connect(show_toast)
	GameState.usb_scan_finished.connect(_on_usb_scan_finished)
	GameState.victory_achieved.connect(_on_victory)
	NetworkManager.lobby_status_changed.connect(_on_lobby_status_changed)
	NetworkManager.peer_list_changed.connect(_on_peer_list_changed)

	_set_modal("start")
	_refresh_all()

func _style_box(bg: Color, border: Color = Color(1, 1, 1, 0.14), radius: int = 10, bw: int = 1, pad: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = int(pad * 0.72)
	sb.content_margin_bottom = int(pad * 0.72)
	return sb

func _style_progress_bar(pb: ProgressBar, bg_col: Color, fill_col: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.set_corner_radius_all(5)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_col
	fill.set_corner_radius_all(5)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fill)

func _make_btn(text: String, bg: Color, text_col: Color = Color.WHITE, font_size: int = 15) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", text_col)
	b.add_theme_stylebox_override("normal", _style_box(bg, Color(1, 1, 1, 0.18), 9, 1, 10))
	b.add_theme_stylebox_override("hover", _style_box(bg.lightened(0.14), Color(1, 1, 1, 0.35), 9, 1, 10))
	b.add_theme_stylebox_override("pressed", _style_box(bg.darkened(0.14), Color(1, 1, 1, 0.25), 9, 1, 10))
	b.add_theme_stylebox_override("disabled", _style_box(Color(0.15, 0.17, 0.20, 0.8), Color(1, 1, 1, 0.06), 9, 1, 10))
	b.focus_mode = Control.FOCUS_NONE
	return b

func _build_hud() -> void:
	_hud_root = Control.new()
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud_root)

	# --- TOP-LEFT: Capsule Gold Coin Pill + Floating Gain Anchor ---
	var coin_pill := PanelContainer.new()
	coin_pill.position = Vector2(18, 16)
	coin_pill.add_theme_stylebox_override("panel", _style_box(COL_DARK, Color(0.98, 0.74, 0.18, 0.65), 24, 2, 12))
	_hud_root.add_child(coin_pill)

	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 10)
	coin_pill.add_child(crow)

	var coin_badge := PanelContainer.new()
	coin_badge.custom_minimum_size = Vector2(32, 32)
	coin_badge.add_theme_stylebox_override("panel", _style_box(COL_AMBER, COL_GOLD, 16, 2, 2))
	crow.add_child(coin_badge)
	var cb_lbl := Label.new()
	cb_lbl.text = "₿"
	cb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cb_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cb_lbl.add_theme_font_size_override("font_size", 18)
	cb_lbl.add_theme_color_override("font_color", Color(0.10, 0.06, 0.01))
	coin_badge.add_child(cb_lbl)

	_money_lbl = Label.new()
	_money_lbl.text = "0,00 $"
	_money_lbl.add_theme_font_size_override("font_size", 24)
	_money_lbl.add_theme_color_override("font_color", Color.WHITE)
	crow.add_child(_money_lbl)

	_combo_lbl = Label.new()
	_combo_lbl.text = "🔥 x1.00"
	_combo_lbl.add_theme_font_size_override("font_size", 15)
	_combo_lbl.add_theme_color_override("font_color", Color(1.0, 0.62, 0.20))
	crow.add_child(_combo_lbl)

	_float_gains_root = Control.new()
	_float_gains_root.position = Vector2(46, 68)
	_float_gains_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_float_gains_root)

	# --- LEFT-CENTER: Quest / Objective Stepper Card (inspired by DEIN ERSTER MINER 3/4!) ---
	_quest_panel = PanelContainer.new()
	_quest_panel.position = Vector2(18, 114)
	_quest_panel.custom_minimum_size = Vector2(288, 0)
	_quest_panel.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.07, 0.10, 0.84), Color(1, 1, 1, 0.12), 12, 1, 12))
	_hud_root.add_child(_quest_panel)

	var qv := VBoxContainer.new()
	qv.add_theme_constant_override("separation", 6)
	_quest_panel.add_child(qv)

	_quest_header_lbl = Label.new()
	_quest_header_lbl.text = "⚡ BITCOIN-JAGD   0/6"
	_quest_header_lbl.add_theme_font_size_override("font_size", 14)
	_quest_header_lbl.add_theme_color_override("font_color", COL_GOLD)
	qv.add_child(_quest_header_lbl)

	_quest_steps_box = VBoxContainer.new()
	_quest_steps_box.add_theme_constant_override("separation", 4)
	qv.add_child(_quest_steps_box)

	_clue_lbl = Label.new()
	_clue_lbl.text = "🔍 Spuren (0/3): Finde Archiv-USBs!"
	_clue_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clue_lbl.add_theme_font_size_override("font_size", 12)
	_clue_lbl.add_theme_color_override("font_color", COL_CYAN)
	qv.add_child(_clue_lbl)

	var q_foot := Label.new()
	q_foot.text = "[J] Ein-/Ausblenden  •  [B] Schrott-Shop"
	q_foot.add_theme_font_size_override("font_size", 11)
	q_foot.add_theme_color_override("font_color", COL_MUTED)
	qv.add_child(q_foot)

	# --- TOP-CENTER: USB Detector Radar + Floating Toasts ---
	var tc := VBoxContainer.new()
	tc.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tc.offset_left = -220
	tc.offset_right = 220
	tc.offset_top = 16
	tc.offset_bottom = 260
	tc.add_theme_constant_override("separation", 8)
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(tc)

	_radar_panel = PanelContainer.new()
	_radar_panel.add_theme_stylebox_override("panel", _style_box(Color(0.05, 0.11, 0.09, 0.88), Color(0.24, 0.92, 0.56, 0.72), 18, 2, 9))
	_radar_panel.visible = false
	tc.add_child(_radar_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	_radar_panel.add_child(rv)
	_radar_lbl = Label.new()
	_radar_lbl.text = "📡 USB-DETEKTOR: Kein Signal"
	_radar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radar_lbl.add_theme_font_size_override("font_size", 13)
	_radar_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
	rv.add_child(_radar_lbl)
	_radar_bar = ProgressBar.new()
	_radar_bar.min_value = 0.0
	_radar_bar.max_value = 100.0
	_radar_bar.show_percentage = false
	_radar_bar.custom_minimum_size = Vector2(360, 10)
	_style_progress_bar(_radar_bar, Color(0.08, 0.14, 0.12), Color(0.24, 0.96, 0.62))
	rv.add_child(_radar_bar)

	_toast_box = VBoxContainer.new()
	_toast_box.add_theme_constant_override("separation", 6)
	_toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc.add_child(_toast_box)

	# --- TOP-RIGHT: Stacked Status Pills (strictly anchored inside right edge at ANY resolution!) ---
	var tr := VBoxContainer.new()
	tr.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tr.offset_left = -260
	tr.offset_right = -16
	tr.offset_top = 16
	tr.offset_bottom = 320
	tr.add_theme_constant_override("separation", 6)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(tr)

	_bot_pill = PanelContainer.new()
	_bot_pill.add_theme_stylebox_override("panel", _style_box(COL_DARK, Color(0.24, 0.86, 0.46, 0.55), 16, 1, 9))
	tr.add_child(_bot_pill)
	_bot_rate_lbl = Label.new()
	_bot_rate_lbl.text = "🤖 Rosti: Inaktiv (Shop [B])"
	_bot_rate_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_bot_rate_lbl.add_theme_font_size_override("font_size", 13)
	_bot_rate_lbl.add_theme_color_override("font_color", Color(0.48, 0.96, 0.64))
	_bot_pill.add_child(_bot_rate_lbl)

	var trash_pill := PanelContainer.new()
	trash_pill.add_theme_stylebox_override("panel", _style_box(COL_DARK, Color(0.96, 0.64, 0.14, 0.45), 16, 1, 9))
	tr.add_child(trash_pill)
	_trash_left_lbl = Label.new()
	_trash_left_lbl.text = "🗑️ 0 übrig  •  ⏱️ 00:00"
	_trash_left_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_trash_left_lbl.add_theme_font_size_override("font_size", 14)
	_trash_left_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.66))
	trash_pill.add_child(_trash_left_lbl)

	_mp_crew_panel = PanelContainer.new()
	_mp_crew_panel.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.10, 0.14, 0.86), Color(0.26, 0.82, 0.98, 0.55), 12, 1, 9))
	_mp_crew_panel.visible = false
	tr.add_child(_mp_crew_panel)
	_mp_crew_box = VBoxContainer.new()
	_mp_crew_box.add_theme_constant_override("separation", 3)
	_mp_crew_panel.add_child(_mp_crew_box)

	# --- CENTER DYNAMIC CROSSHAIR ---
	_crosshair = PanelContainer.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -5
	_crosshair.offset_right = 5
	_crosshair.offset_top = -5
	_crosshair.offset_bottom = 5
	_crosshair.add_theme_stylebox_override("panel", _style_box(Color(1, 1, 1, 0.85), Color(0, 0, 0, 0.8), 5, 1, 0))
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(_crosshair)

	_click_hint_lbl = Label.new()
	_click_hint_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_click_hint_lbl.offset_left = -210
	_click_hint_lbl.offset_right = 210
	_click_hint_lbl.offset_top = -152
	_click_hint_lbl.offset_bottom = -126
	_click_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_click_hint_lbl.text = "🖱️ Klicke ins Bild für Maus-Steuerung"
	_click_hint_lbl.add_theme_font_size_override("font_size", 13)
	_click_hint_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35, 0.88))
	_click_hint_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_click_hint_lbl.add_theme_constant_override("outline_size", 4)
	_click_hint_lbl.visible = false
	_hud_root.add_child(_click_hint_lbl)

	# --- BOTTOM-CENTER: Contextual Target Inspector Pill + Low-Contrast Key Hint Bar ---
	var bc := VBoxContainer.new()
	bc.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	bc.offset_left = -270
	bc.offset_right = 270
	bc.offset_top = -124
	bc.offset_bottom = -16
	bc.alignment = BoxContainer.ALIGNMENT_END
	bc.add_theme_constant_override("separation", 5)
	bc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(bc)

	_target_pill = PanelContainer.new()
	_target_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_target_pill.add_theme_stylebox_override("panel", _style_box(COL_DARK, Color(1, 1, 1, 0.16), 14, 1, 10))
	_target_pill.visible = false
	bc.add_child(_target_pill)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	_target_pill.add_child(tv)

	var trow := HBoxContainer.new()
	trow.alignment = BoxContainer.ALIGNMENT_CENTER
	trow.add_theme_constant_override("separation", 10)
	tv.add_child(trow)

	_target_title_lbl = Label.new()
	_target_title_lbl.add_theme_font_size_override("font_size", 16)
	_target_title_lbl.add_theme_color_override("font_color", Color.WHITE)
	trow.add_child(_target_title_lbl)

	_target_tag_lbl = Label.new()
	_target_tag_lbl.add_theme_font_size_override("font_size", 13)
	trow.add_child(_target_tag_lbl)

	_target_warn_lbl = Label.new()
	_target_warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_warn_lbl.add_theme_font_size_override("font_size", 12)
	_target_warn_lbl.add_theme_color_override("font_color", COL_GOLD)
	_target_warn_lbl.visible = false
	tv.add_child(_target_warn_lbl)

	_key_hint_lbl = Label.new()
	_key_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key_hint_lbl.text = "[WASD] Laufen · [LMB/E] Greifen · [RMB/Q] Ofen · [B] Schrott-Shop · [ESC] Menü"
	_key_hint_lbl.add_theme_font_size_override("font_size", 12)
	_key_hint_lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.92, 0.85))
	_key_hint_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_key_hint_lbl.add_theme_constant_override("outline_size", 4)
	bc.add_child(_key_hint_lbl)

	# --- BOTTOM-LEFT: Iconic Square Tool Hotbar + Active Name Beside It ---
	var bl := HBoxContainer.new()
	bl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl.offset_left = 18
	bl.offset_right = 420
	bl.offset_top = -82
	bl.offset_bottom = -18
	bl.add_theme_constant_override("separation", 8)
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(bl)

	var icons: Array[String] = ["✋", "🌪️", "📡"]
	for i in range(3):
		var slot_p := PanelContainer.new()
		slot_p.custom_minimum_size = Vector2(60, 60)
		slot_p.add_theme_stylebox_override("panel", _style_box(COL_DARK, Color(1, 1, 1, 0.16), 12, 2, 4))
		bl.add_child(slot_p)

		var ov := Control.new()
		ov.custom_minimum_size = Vector2(52, 52)
		slot_p.add_child(ov)

		var key_badge := PanelContainer.new()
		key_badge.position = Vector2(0, 0)
		key_badge.custom_minimum_size = Vector2(18, 18)
		key_badge.add_theme_stylebox_override("panel", _style_box(Color(0.05, 0.06, 0.08, 0.92), Color(1, 1, 1, 0.2), 5, 1, 1))
		ov.add_child(key_badge)
		var kl := Label.new()
		kl.text = str(i + 1)
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kl.add_theme_font_size_override("font_size", 11)
		kl.add_theme_color_override("font_color", Color.WHITE)
		key_badge.add_child(kl)

		var ic := Label.new()
		ic.text = icons[i]
		ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ic.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ic.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ic.add_theme_font_size_override("font_size", 24)
		ov.add_child(ic)

		_hotbar_panels.append(slot_p)
		_hotbar_icons.append(ic)

	_hotbar_active_name = Label.new()
	_hotbar_active_name.text = "Hand"
	_hotbar_active_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hotbar_active_name.add_theme_font_size_override("font_size", 17)
	_hotbar_active_name.add_theme_color_override("font_color", Color.WHITE)
	_hotbar_active_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_hotbar_active_name.add_theme_constant_override("outline_size", 4)
	bl.add_child(_hotbar_active_name)

	# --- BOTTOM-RIGHT: Stacked Dynamic Equipment Meter Bars (strictly anchored inside bottom-right!) ---
	var br := VBoxContainer.new()
	br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	br.grow_vertical = Control.GROW_DIRECTION_BEGIN
	br.offset_left = -260
	br.offset_right = -16
	br.offset_top = -170
	br.offset_bottom = -16
	br.alignment = BoxContainer.ALIGNMENT_END
	br.add_theme_constant_override("separation", 6)
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.add_child(br)

	# Row 1: Magnet Pulse Status (visible when Detector Lv2+)
	_magnet_row = PanelContainer.new()
	_magnet_row.add_theme_stylebox_override("panel", _style_box(COL_DARK, Color(0.24, 0.86, 0.96, 0.45), 10, 1, 8))
	_magnet_row.visible = false
	br.add_child(_magnet_row)
	_magnet_lbl = Label.new()
	_magnet_lbl.text = "🧲 Magnet-Puls: bereit"
	_magnet_lbl.add_theme_font_size_override("font_size", 13)
	_magnet_lbl.add_theme_color_override("font_color", COL_GREEN)
	_magnet_row.add_child(_magnet_lbl)

	# Row 2: USB Pouch + Laptop Status
	var pouch_p := PanelContainer.new()
	pouch_p.add_theme_stylebox_override("panel", _style_box(COL_DARK, Color(0.24, 0.88, 0.48, 0.45), 10, 1, 8))
	br.add_child(pouch_p)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 3)
	pouch_p.add_child(pv)
	_pouch_lbl = Label.new()
	_pouch_lbl.text = "💾 USB-Tasche: 0  ·  Laptop 0/1"
	_pouch_lbl.add_theme_font_size_override("font_size", 13)
	_pouch_lbl.add_theme_color_override("font_color", Color(0.56, 0.98, 0.70))
	pv.add_child(_pouch_lbl)
	_pouch_bar = ProgressBar.new()
	_pouch_bar.min_value = 0.0
	_pouch_bar.max_value = 100.0
	_pouch_bar.show_percentage = false
	_pouch_bar.custom_minimum_size = Vector2(215, 7)
	_style_progress_bar(_pouch_bar, Color(0.10, 0.14, 0.12), COL_GREEN)
	pv.add_child(_pouch_bar)

	# Row 3: Rucksack / Sauger-Tank
	var tank_p := PanelContainer.new()
	tank_p.add_theme_stylebox_override("panel", _style_box(COL_DARK, Color(0.96, 0.64, 0.14, 0.55), 10, 1, 8))
	br.add_child(tank_p)
	var tkv := VBoxContainer.new()
	tkv.add_theme_constant_override("separation", 3)
	tank_p.add_child(tkv)
	_carry_lbl = Label.new()
	_carry_lbl.text = "🎒 Rucksack: 0 / 3"
	_carry_lbl.add_theme_font_size_override("font_size", 13)
	_carry_lbl.add_theme_color_override("font_color", Color.WHITE)
	tkv.add_child(_carry_lbl)
	_carry_bar = ProgressBar.new()
	_carry_bar.min_value = 0.0
	_carry_bar.max_value = 100.0
	_carry_bar.show_percentage = false
	_carry_bar.custom_minimum_size = Vector2(215, 8)
	_style_progress_bar(_carry_bar, Color(0.14, 0.14, 0.16), COL_AMBER)
	tkv.add_child(_carry_bar)

func _build_start_overlay() -> void:
	_start_overlay = ColorRect.new()
	_start_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_overlay.color = Color(0.05, 0.04, 0.03, 0.78)
	add_child(_start_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_start_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(680, 0)
	card.add_theme_stylebox_override("panel", _style_box(Color(0.09, 0.08, 0.08, 0.97), Color(0.98, 0.68, 0.14, 0.90), 16, 2, 24))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var tag := Label.new()
	tag.text = "3D CO-OP & SOLO MÜLLHALDEN-JAGD  •  ZUFÄLLIGE KARTE"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", COL_AMBER)
	vb.add_child(tag)

	var title := Label.new()
	title.text = "VERLORENER BITCOIN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", COL_GOLD)
	vb.add_child(title)

	var desc := Label.new()
	desc.text = "Irgendwo unter Bergen aus kaputten Toastern, Röhrenmonitoren und Pizzakartons liegt dein verlorener Bitcoin-USB-Stick. Schmelze Müll für Gold, bau deinen Skill-Tree aus — allein oder im Multiplayer mit Freunden!"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.add_theme_font_size_override("font_size", 14)
	desc.add_theme_color_override("font_color", Color(0.86, 0.86, 0.84))
	vb.add_child(desc)

	var solo_btn := _make_btn("🚀 SOLO SCHICHT STARTEN", COL_AMBER, Color(0.08, 0.05, 0.01), 19)
	solo_btn.custom_minimum_size = Vector2(0, 50)
	solo_btn.pressed.connect(func():
		NetworkManager.disconnect_session()
		_set_modal("none")
		start_game_clicked.emit()
	)
	vb.add_child(solo_btn)

	# Integrated Multiplayer Lobby Box
	var mp_box := PanelContainer.new()
	mp_box.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.10, 0.14, 0.95), Color(0.24, 0.80, 0.98, 0.55), 12, 1, 14))
	vb.add_child(mp_box)
	var mpv := VBoxContainer.new()
	mpv.add_theme_constant_override("separation", 8)
	mp_box.add_child(mpv)

	var mph := Label.new()
	mph.text = "🌐 MULTIPLAYER LOBBY (CO-OP / WETTSUCHE)"
	mph.add_theme_font_size_override("font_size", 14)
	mph.add_theme_color_override("font_color", COL_CYAN)
	mpv.add_child(mph)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	mpv.add_child(row1)

	_start_name_edit = LineEdit.new()
	_start_name_edit.text = NetworkManager.player_name
	_start_name_edit.placeholder_text = "Dein Spielername"
	_start_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(_start_name_edit)

	_start_url_edit = LineEdit.new()
	_start_url_edit.text = "ws://127.0.0.1:9080"
	_start_url_edit.placeholder_text = "ws://IP:9080 oder wss://..."
	_start_url_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(_start_url_edit)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	mpv.add_child(row2)

	var host_btn := _make_btn("📡 RAUM HOSTEN (Port 9080)", Color(0.14, 0.54, 0.30), Color.WHITE, 14)
	host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_btn.pressed.connect(func():
		if NetworkManager.host_game(NetworkManager.DEFAULT_PORT, _start_name_edit.text):
			_set_modal("none")
			start_game_clicked.emit()
	)
	row2.add_child(host_btn)

	var join_btn := _make_btn("🤝 RAUM BEITRETEN", Color(0.16, 0.44, 0.72), Color.WHITE, 14)
	join_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_btn.pressed.connect(func():
		if NetworkManager.join_game(_start_url_edit.text, _start_name_edit.text):
			_set_modal("none")
			start_game_clicked.emit()
	)
	row2.add_child(join_btn)

	_start_mp_status = Label.new()
	_start_mp_status.text = "Tipp: Ein Spieler klickt auf Host, Freunde treten mit der Host-IP bei!"
	_start_mp_status.add_theme_font_size_override("font_size", 12)
	_start_mp_status.add_theme_color_override("font_color", COL_MUTED)
	mpv.add_child(_start_mp_status)

func _build_shop_overlay() -> void:
	_shop_overlay = ColorRect.new()
	_shop_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop_overlay.color = Color(0.02, 0.03, 0.05, 0.82)
	_shop_overlay.visible = false
	add_child(_shop_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop_overlay.add_child(center)

	var win := PanelContainer.new()
	win.custom_minimum_size = Vector2(960, 590)
	win.add_theme_stylebox_override("panel", _style_box(COL_DARK_SOLID, Color(0.96, 0.68, 0.14, 0.78), 16, 2, 18))
	center.add_child(win)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	win.add_child(vb)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	vb.add_child(hdr)
	var t := Label.new()
	t.text = "🛠️ SCHROTT-SHOP  —  UPGRADE-BAUM"
	t.add_theme_font_size_override("font_size", 23)
	t.add_theme_color_override("font_color", COL_GOLD)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)

	_shop_money_lbl = Label.new()
	_shop_money_lbl.text = "₿ 0,00 $"
	_shop_money_lbl.add_theme_font_size_override("font_size", 20)
	_shop_money_lbl.add_theme_color_override("font_color", COL_GREEN)
	hdr.add_child(_shop_money_lbl)

	var close_btn := _make_btn("✕ Schließen [B]", Color(0.32, 0.15, 0.15), Color.WHITE, 14)
	close_btn.pressed.connect(func(): close_modals())
	hdr.add_child(close_btn)

	# Pill Category Tabs (with notification dots for affordable upgrades!)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	vb.add_child(tab_row)
	var tabs: Array[Array] = [
		["tools", "🧤 Werkzeuge"],
		["smelter", "🔥 Ofen"],
		["laptop", "💻 Laptop & USB"],
		["machines", "🤖 Automatik"],
		["multiplayer", "🌐 Multiplayer"],
	]
	for td in tabs:
		var tid: String = str(td[0])
		var tb := _make_btn(str(td[1]), Color(0.14, 0.17, 0.22), Color.WHITE, 14)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(func():
			_shop_tab = tid
			var first_nodes: Array = TREE_LAYOUT.get(tid, [])
			if not first_nodes.is_empty():
				_shop_selected_id = str(first_nodes[0]["id"])
			_rebuild_shop_view()
		)
		tab_row.add_child(tb)
		_shop_tab_btns[tid] = tb

	# Main split body: Left Blueprint Node-Graph Canvas + Right Stat-Diff Inspector
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	vb.add_child(body)

	var canvas_frame := PanelContainer.new()
	canvas_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	canvas_frame.add_theme_stylebox_override("panel", _style_box(Color(0.05, 0.06, 0.08, 0.98), Color(1, 1, 1, 0.10), 12, 1, 4))
	body.add_child(canvas_frame)

	_shop_tree_canvas = SkillTreeCanvas.new()
	_shop_tree_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shop_tree_canvas.custom_minimum_size = Vector2(560, 380)
	_shop_tree_canvas.on_node_hover = func(uid: String):
		_shop_selected_id = uid
		_refresh_shop_inspector()
	_shop_tree_canvas.on_node_click = func(uid: String):
		_shop_selected_id = uid
		if GameState.can_buy(uid):
			GameState.buy_upgrade(uid)
		_rebuild_shop_view()
	canvas_frame.add_child(_shop_tree_canvas)

	# In-shop Multiplayer panel (replaces tree when 🌐 Multiplayer tab active)
	_shop_mp_panel = VBoxContainer.new()
	_shop_mp_panel.add_theme_constant_override("separation", 12)
	_shop_mp_panel.visible = false
	canvas_frame.add_child(_shop_mp_panel)
	var mpt := Label.new()
	mpt.text = "🌐 MULTIPLAYER SITZUNG VERWALTEN"
	mpt.add_theme_font_size_override("font_size", 18)
	mpt.add_theme_color_override("font_color", COL_CYAN)
	_shop_mp_panel.add_child(mpt)

	_shop_mp_status_lbl = Label.new()
	_shop_mp_status_lbl.text = "Status: Solo-Modus"
	_shop_mp_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shop_mp_panel.add_child(_shop_mp_status_lbl)

	_shop_mp_name_edit = LineEdit.new()
	_shop_mp_name_edit.text = NetworkManager.player_name
	_shop_mp_name_edit.placeholder_text = "Spielername"
	_shop_mp_panel.add_child(_shop_mp_name_edit)

	_shop_mp_url_edit = LineEdit.new()
	_shop_mp_url_edit.text = "ws://127.0.0.1:9080"
	_shop_mp_url_edit.placeholder_text = "ws://IP:9080 oder wss://..."
	_shop_mp_panel.add_child(_shop_mp_url_edit)

	var mprow := HBoxContainer.new()
	mprow.add_theme_constant_override("separation", 10)
	_shop_mp_panel.add_child(mprow)
	var hb := _make_btn("📡 Host starten (9080)", Color(0.16, 0.56, 0.30))
	hb.pressed.connect(func(): NetworkManager.host_game(NetworkManager.DEFAULT_PORT, _shop_mp_name_edit.text))
	mprow.add_child(hb)
	var jb := _make_btn("🤝 Beitreten", Color(0.16, 0.44, 0.72))
	jb.pressed.connect(func(): NetworkManager.join_game(_shop_mp_url_edit.text, _shop_mp_name_edit.text))
	mprow.add_child(jb)
	var db := _make_btn("🔌 Trennen", Color(0.55, 0.20, 0.18))
	db.pressed.connect(func(): NetworkManager.disconnect_session())
	mprow.add_child(db)

	# Right Stat-Diff Inspector Card (just like the floating hover card in the video!)
	_shop_inspector_panel = PanelContainer.new()
	_shop_inspector_panel.custom_minimum_size = Vector2(310, 0)
	_shop_inspector_panel.add_theme_stylebox_override("panel", _style_box(Color(0.09, 0.11, 0.15, 0.98), Color(0.96, 0.68, 0.14, 0.55), 12, 2, 16))
	body.add_child(_shop_inspector_panel)

	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 10)
	_shop_inspector_panel.add_child(iv)

	_insp_badge = Label.new()
	_insp_badge.text = "UPGRADE-DETAILS"
	_insp_badge.add_theme_font_size_override("font_size", 11)
	_insp_badge.add_theme_color_override("font_color", COL_AMBER)
	iv.add_child(_insp_badge)

	_insp_title = Label.new()
	_insp_title.text = "Greif-Werkzeug"
	_insp_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_title.add_theme_font_size_override("font_size", 20)
	_insp_title.add_theme_color_override("font_color", Color.WHITE)
	iv.add_child(_insp_title)

	_insp_desc = Label.new()
	_insp_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_desc.add_theme_font_size_override("font_size", 13)
	_insp_desc.add_theme_color_override("font_color", Color(0.80, 0.84, 0.88))
	iv.add_child(_insp_desc)

	var diff_card := PanelContainer.new()
	diff_card.add_theme_stylebox_override("panel", _style_box(Color(0.05, 0.07, 0.10, 0.95), Color(1, 1, 1, 0.10), 8, 1, 10))
	iv.add_child(diff_card)
	_insp_diff = Label.new()
	_insp_diff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_insp_diff.add_theme_font_size_override("font_size", 13)
	_insp_diff.add_theme_color_override("font_color", Color(0.55, 0.98, 0.68))
	diff_card.add_child(_insp_diff)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	iv.add_child(spacer)

	_insp_buy_btn = _make_btn("Kaufen", COL_AMBER, Color(0.08, 0.05, 0.01), 16)
	_insp_buy_btn.custom_minimum_size = Vector2(0, 48)
	_insp_buy_btn.pressed.connect(func():
		if GameState.buy_upgrade(_shop_selected_id):
			_rebuild_shop_view()
	)
	iv.add_child(_insp_buy_btn)

	# Footer keycap legend strip (just like the video!)
	var foot := Label.new()
	foot.text = "[B] / [ESC] Schließen   •   [Hover] Werte vergleichen   •   [Linksklick] Direkt kaufen"
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 12)
	foot.add_theme_color_override("font_color", COL_MUTED)
	vb.add_child(foot)

func _tab_has_affordable(tid: String) -> bool:
	for u in GameState.UPGRADES:
		if str(u["tab"]) == tid and GameState.can_buy(str(u["id"])):
			return true
	return false

func _rebuild_shop_view() -> void:
	if not _shop_tree_canvas:
		return
	var base_labels: Dictionary = {
		"tools": "🧤 Werkzeuge",
		"smelter": "🔥 Ofen",
		"laptop": "💻 Laptop & USB",
		"machines": "🤖 Automatik",
		"multiplayer": "🌐 Multiplayer",
	}
	for tid_raw in _shop_tab_btns.keys():
		var tid: String = str(tid_raw)
		var tb: Button = _shop_tab_btns[tid]
		var active: bool = (tid == _shop_tab)
		var dot: String = "  🟠" if _tab_has_affordable(tid) else ""
		tb.text = str(base_labels[tid]) + dot
		tb.add_theme_stylebox_override("normal", _style_box(COL_AMBER if active else Color(0.13, 0.16, 0.21), Color(1, 1, 1, 0.24), 10, 1, 8))
		tb.add_theme_color_override("font_color", Color(0.08, 0.05, 0.01) if active else Color.WHITE)

	var is_mp: bool = (_shop_tab == "multiplayer")
	_shop_tree_canvas.visible = not is_mp
	_shop_inspector_panel.visible = not is_mp
	_shop_mp_panel.visible = is_mp
	if not is_mp:
		_shop_tree_canvas.rebuild(_shop_tab, _shop_selected_id)
		_refresh_shop_inspector()

func _refresh_shop_inspector() -> void:
	var u: Dictionary = GameState.get_upgrade_def(_shop_selected_id)
	if u.is_empty():
		return
	var uid: String = str(u["id"])
	var lvl: int = GameState.get_level(uid)
	var max_lvl: int = int(u["max_level"])
	var cost: int = GameState.get_upgrade_cost(uid)
	var maxed: bool = lvl >= max_lvl
	var affordable: bool = GameState.can_buy(uid)

	_insp_badge.text = "GEKAUFT (MAX)" if maxed else ("EINMALIG" if max_lvl == 1 else ("STUFE %d / %d" % [lvl, max_lvl]))
	_insp_badge.add_theme_color_override("font_color", COL_GREEN if maxed else COL_AMBER)
	_insp_title.text = str(u["name"])
	_insp_desc.text = str(u["desc"])
	_insp_diff.text = _build_stat_diff(uid, lvl, max_lvl)

	if maxed:
		_insp_buy_btn.text = "✓ VOLL AUSGEBAUT"
		_insp_buy_btn.disabled = true
	else:
		_insp_buy_btn.text = "KAUFEN  •  %s" % GameState.format_money(float(cost))
		_insp_buy_btn.disabled = not affordable
		_insp_buy_btn.add_theme_stylebox_override("normal", _style_box(COL_AMBER if affordable else Color(0.20, 0.22, 0.26), Color(1, 1, 1, 0.2), 10, 1, 10))
		_insp_buy_btn.add_theme_color_override("font_color", Color(0.08, 0.05, 0.01) if affordable else COL_MUTED)

func _build_stat_diff(uid: String, lvl: int, max_lvl: int) -> String:
	var next_l: int = mini(lvl + 1, max_lvl)
	match uid:
		"gloves":
			var caps: Array[int] = [3, 6, 10, 18]
			var grabs: Array[int] = [1, 1, 2, 4]
			return "Hand-Tragekraft:  %d → %d\nTeile pro Griff:  %d → %d" % [caps[lvl], caps[next_l], grabs[lvl], grabs[next_l]]
		"vacuum":
			var rates: Array[float] = [0.0, 5.5, 13.0, 26.0, 50.0]
			var caps: Array[int] = [0, 24, 58, 125, 250]
			return "Saug-Tempo:  %.1f/s → %.1f/s\nBasis-Tank:  %d → %d\nSektor-Power:  bis Sektor %d" % [rates[lvl], rates[next_l], caps[lvl], caps[next_l], mini(4, next_l + 1)]
		"tank":
			return "Kapazitäts-Bonus:  +%d%% → +%d%%" % [lvl * 50, next_l * 50]
		"detector":
			var r: Array[int] = [0, 11, 19, 30]
			return "Radar-Reichweite:  %d m → %d m\nExtras:  %s" % [r[lvl], r[next_l], "Pieps-Radar" if next_l == 1 else ("Magnet-Impuls [LMB]" if next_l == 2 else "Tiefen-Röntgen + Gold-Signal")]
		"boots":
			return "Lauftempo:  %.1f → %.1f m/s" % [6.4 + lvl * 1.4, 6.4 + next_l * 1.4]
		"smelter_value":
			return "Gold-Multiplikator:  x%.2f → x%.2f" % [1.0 + lvl * 0.45, 1.0 + next_l * 0.45]
		"smelter_speed":
			return "Max. Flammen-Combo:  x%.2f → x%.2f\nCombo-Haltezeit:  %.1fs → %.1fs" % [1.6 + lvl * 0.45, 1.6 + next_l * 0.45, 3.5 + lvl * 1.1, 3.5 + next_l * 1.1]
		"usb_hub":
			return "Parallele USB-Ports:  %d → %d" % [1 + lvl, 1 + next_l]
		"laptop_cpu":
			var t: Array[float] = [5.0, 3.4, 2.2, 1.3, 0.75]
			return "Scan-Dauer pro USB:  %.2fs → %.2fs" % [t[lvl], t[next_l]]
		"helper_bot":
			return "Rosti-Kapazität:  %d → %d Teile\nMax. Sektor:  Sektor %d" % [8 + lvl * 8, 8 + next_l * 8, mini(4, next_l + 1)]
		_:
			return "Status:  %s → %s" % ["gesperrt" if lvl == 0 else "aktiv", "aktiv"]

# --- Laptop, Pause & Victory Overlays (preserved + polished) ---

func _build_laptop_overlay() -> void:
	_laptop_overlay = ColorRect.new()
	_laptop_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_laptop_overlay.color = Color(0.02, 0.05, 0.03, 0.82)
	_laptop_overlay.visible = false
	add_child(_laptop_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_laptop_overlay.add_child(center)

	var win := PanelContainer.new()
	win.custom_minimum_size = Vector2(840, 580)
	win.add_theme_stylebox_override("panel", _style_box(Color(0.04, 0.09, 0.06, 0.98), Color(0.28, 0.92, 0.48, 0.82), 14, 2, 18))
	center.add_child(win)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	win.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var title := Label.new()
	title.text = "💻 DUMP-OS v2.4  —  USB-LESER"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.45, 1.0, 0.62))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_laptop_pouch_btn = _make_btn("💾 Sticks einstecken (0)", Color(0.16, 0.54, 0.28), Color.WHITE, 14)
	_laptop_pouch_btn.pressed.connect(func():
		var n: int = GameState.insert_usbs_into_laptop()
		if n == 0:
			show_toast("Keine freien Ports oder keine Sticks in der Tasche!", COL_AMBER)
		_refresh_laptop_ui()
	)
	hdr.add_child(_laptop_pouch_btn)

	var close_btn := _make_btn("✕ Schließen [ESC]", Color(0.32, 0.16, 0.16), Color.WHITE, 14)
	close_btn.pressed.connect(func(): close_modals())
	hdr.add_child(close_btn)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)

	_laptop_slot_cards.clear()
	for i in range(4):
		var slot_idx: int = i
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.custom_minimum_size = Vector2(370, 118)
		pc.add_theme_stylebox_override("panel", _style_box(Color(0.07, 0.13, 0.09, 0.96), Color(0.28, 0.72, 0.42, 0.45), 10, 1, 10))
		grid.add_child(pc)

		var sv := VBoxContainer.new()
		sv.add_theme_constant_override("separation", 6)
		pc.add_child(sv)

		var head := Label.new()
		head.text = "USB-PORT #%d" % (i + 1)
		head.add_theme_font_size_override("font_size", 15)
		head.add_theme_color_override("font_color", Color(0.85, 0.98, 0.88))
		sv.add_child(head)

		var status := Label.new()
		status.text = "Bereit..."
		status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		status.add_theme_font_size_override("font_size", 13)
		sv.add_child(status)

		var bar := ProgressBar.new()
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.custom_minimum_size = Vector2(0, 16)
		_style_progress_bar(bar, Color(0.05, 0.10, 0.07), Color(0.26, 0.92, 0.48))
		sv.add_child(bar)

		var action_btn := _make_btn("Aktion", Color(0.75, 0.22, 0.22), Color.WHITE, 13)
		action_btn.visible = false
		action_btn.pressed.connect(func(): _on_laptop_slot_action(slot_idx))
		sv.add_child(action_btn)

		_laptop_slot_cards.append({"panel": pc, "head": head, "status": status, "bar": bar, "btn": action_btn})

	_vault_panel = PanelContainer.new()
	_vault_panel.add_theme_stylebox_override("panel", _style_box(Color(0.16, 0.10, 0.04, 0.98), Color(1.0, 0.72, 0.15, 0.95), 10, 2, 12))
	_vault_panel.visible = false
	vb.add_child(_vault_panel)

	var vv := VBoxContainer.new()
	vv.add_theme_constant_override("separation", 8)
	_vault_panel.add_child(vv)
	_vault_stage_lbl = Label.new()
	_vault_stage_lbl.text = "🔐 TRESOR-STICK KNACKEN (Stufe 1/3)"
	_vault_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vault_stage_lbl.add_theme_font_size_override("font_size", 15)
	_vault_stage_lbl.add_theme_color_override("font_color", COL_GOLD)
	vv.add_child(_vault_stage_lbl)

	_vault_bar_bg = ColorRect.new()
	_vault_bar_bg.custom_minimum_size = Vector2(520, 24)
	_vault_bar_bg.color = Color(0.12, 0.12, 0.14)
	vv.add_child(_vault_bar_bg)
	_vault_zone_rect = ColorRect.new()
	_vault_zone_rect.color = Color(0.25, 0.92, 0.45, 0.85)
	_vault_zone_rect.size = Vector2(120, 24)
	_vault_bar_bg.add_child(_vault_zone_rect)
	_vault_cursor_rect = ColorRect.new()
	_vault_cursor_rect.color = COL_GOLD
	_vault_cursor_rect.size = Vector2(8, 24)
	_vault_bar_bg.add_child(_vault_cursor_rect)

	var hit_btn := _make_btn("⚡ CODE KNACKEN [LEERTASTE / KLICK]", COL_AMBER, Color(0.08, 0.05, 0.02), 15)
	hit_btn.pressed.connect(_attempt_vault_hit)
	vv.add_child(hit_btn)

	_laptop_log_hdr = Label.new()
	_laptop_log_hdr.text = "📂 LETZTE FUNDE & DATEI-INHALTE (Gesamt gescannt: 0)"
	_laptop_log_hdr.add_theme_font_size_override("font_size", 14)
	_laptop_log_hdr.add_theme_color_override("font_color", Color(0.55, 0.95, 0.70))
	vb.add_child(_laptop_log_hdr)

	var log_scroll := ScrollContainer.new()
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(log_scroll)
	_laptop_log_box = VBoxContainer.new()
	_laptop_log_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_laptop_log_box.add_theme_constant_override("separation", 5)
	log_scroll.add_child(_laptop_log_box)

func _build_pause_overlay() -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.color = Color(0.03, 0.04, 0.06, 0.80)
	_pause_overlay.visible = false
	add_child(_pause_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)

	var win := PanelContainer.new()
	win.custom_minimum_size = Vector2(460, 0)
	win.add_theme_stylebox_override("panel", _style_box(COL_DARK_SOLID, Color(1, 1, 1, 0.20), 14, 2, 22))
	center.add_child(win)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	win.add_child(vb)

	var title := Label.new()
	title.text = "⚙️ PAUSE & EINSTELLUNGEN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	vb.add_child(title)

	var res_btn := _make_btn("▶ WEITERSPIELEN", Color(0.18, 0.62, 0.30), Color.WHITE, 17)
	res_btn.pressed.connect(func():
		close_modals()
		resume_game_clicked.emit()
	)
	vb.add_child(res_btn)

	var mp_btn := _make_btn("🌐 Multiplayer Host / Beitreten", Color(0.16, 0.44, 0.72), Color.WHITE, 15)
	mp_btn.pressed.connect(func():
		_shop_tab = "multiplayer"
		_set_modal("shop")
	)
	vb.add_child(mp_btn)

	var vol_lbl := Label.new()
	vol_lbl.text = "🔊 Lautstärke"
	vb.add_child(vol_lbl)
	var vol_sl := HSlider.new()
	vol_sl.min_value = 0.0
	vol_sl.max_value = 1.0
	vol_sl.step = 0.05
	vol_sl.value = SoundFX.master_volume
	vol_sl.value_changed.connect(func(v: float): SoundFX.set_volume(v))
	vb.add_child(vol_sl)

	var sens_lbl := Label.new()
	sens_lbl.text = "🖱️ Maus-Empfindlichkeit"
	vb.add_child(sens_lbl)
	var sens_sl := HSlider.new()
	sens_sl.min_value = 0.3
	sens_sl.max_value = 2.2
	sens_sl.step = 0.1
	sens_sl.value = GameState.sensitivity
	sens_sl.value_changed.connect(func(v: float): GameState.sensitivity = v)
	vb.add_child(sens_sl)

	var save_btn := _make_btn("💾 Spielstand speichern", Color(0.20, 0.34, 0.52), Color.WHITE, 15)
	save_btn.pressed.connect(func():
		GameState.save_game()
		show_toast("Spielstand gespeichert!", COL_GREEN)
	)
	vb.add_child(save_btn)

	var reset_btn := _make_btn("🔄 Neue Zufalls-Müllhalde starten", Color(0.55, 0.18, 0.16), Color.WHITE, 15)
	reset_btn.pressed.connect(func():
		_set_modal("none")
		new_run_requested.emit()
	)
	vb.add_child(reset_btn)

func _build_victory_overlay() -> void:
	_victory_overlay = ColorRect.new()
	_victory_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.color = Color(0.08, 0.05, 0.01, 0.86)
	_victory_overlay.visible = false
	add_child(_victory_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.add_child(center)

	var win := PanelContainer.new()
	win.custom_minimum_size = Vector2(600, 0)
	win.add_theme_stylebox_override("panel", _style_box(Color(0.12, 0.09, 0.04, 0.98), Color(1.0, 0.82, 0.18, 0.95), 16, 3, 26))
	center.add_child(win)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	win.add_child(vb)

	var h := Label.new()
	h.text = "🏆 JACKPOT! 7.500 BITCOIN GEFUNDEN! 🏆"
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 28)
	h.add_theme_color_override("font_color", COL_GOLD)
	vb.add_child(h)

	var sub := Label.new()
	sub.text = "SATOSHI_GENESIS_2010.wallet wurde erfolgreich wiederhergestellt!"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	vb.add_child(sub)

	_victory_stats_lbl = Label.new()
	_victory_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_victory_stats_lbl.add_theme_font_size_override("font_size", 16)
	_victory_stats_lbl.add_theme_color_override("font_color", Color(0.65, 0.96, 0.72))
	vb.add_child(_victory_stats_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	vb.add_child(row)

	var cont_btn := _make_btn("⛏️ Endlos weiterspielen", Color(0.18, 0.56, 0.28), Color.WHITE, 16)
	cont_btn.pressed.connect(func():
		GameState.endless_mode = true
		close_modals()
		resume_game_clicked.emit()
	)
	row.add_child(cont_btn)

	var new_btn := _make_btn("🎲 Neue Zufalls-Karte", COL_AMBER, Color(0.08, 0.05, 0.02), 16)
	new_btn.pressed.connect(func():
		_set_modal("none")
		new_run_requested.emit()
	)
	row.add_child(new_btn)

# --- Modals & Input ---

func is_modal_open() -> bool:
	return _active_modal != "none"

func _set_modal(m: String) -> void:
	_active_modal = m
	_start_overlay.visible = (m == "start")
	_shop_overlay.visible = (m == "shop")
	_laptop_overlay.visible = (m == "laptop")
	_pause_overlay.visible = (m == "pause")
	_victory_overlay.visible = (m == "victory")
	_hud_root.visible = (m != "start")
	if m == "shop":
		_rebuild_shop_view()
	elif m == "laptop":
		_refresh_laptop_ui()
	else:
		_vault_panel.visible = false
		_vault_slot_idx = -1
	modal_state_changed.emit(is_modal_open())

func open_shop() -> void:
	if _active_modal == "shop":
		close_modals()
	elif _active_modal == "none":
		_set_modal("shop")

func open_laptop() -> void:
	if _active_modal == "none":
		_set_modal("laptop")

func toggle_pause() -> void:
	if _active_modal == "none":
		_set_modal("pause")
	elif _active_modal != "start" and _active_modal != "victory":
		close_modals()
		resume_game_clicked.emit()

func close_modals() -> void:
	_set_modal("none")
	resume_game_clicked.emit()

func toggle_quest_card() -> void:
	_quest_visible = not _quest_visible
	if _quest_panel:
		_quest_panel.visible = _quest_visible

func _input(event: InputEvent) -> void:
	if _active_modal == "laptop" and _vault_panel.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_SPACE:
			_attempt_vault_hit()
			get_viewport().set_input_as_handled()
	elif _active_modal == "none" and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_J:
		toggle_quest_card()

# --- Laptop Logic ---

func _on_laptop_slot_action(slot_idx: int) -> void:
	var slot: Dictionary = GameState.laptop_slots[slot_idx]
	var st: String = str(slot["state"])
	if st == "virus_blocked":
		GameState.clear_virus_slot(slot_idx)
		SoundFX.play("coin", 1.1)
		_refresh_laptop_ui()
	elif st == "vault_locked":
		_start_vault_cracker(slot_idx)

func _start_vault_cracker(slot_idx: int) -> void:
	_vault_slot_idx = slot_idx
	_vault_stage = 0
	_vault_cursor = 0.0
	_vault_dir = 1.0
	_roll_vault_zone()
	_vault_panel.visible = true

func _roll_vault_zone() -> void:
	_vault_zone_width = maxf(0.14, 0.28 - float(_vault_stage) * 0.05)
	_vault_zone_start = randf_range(0.12, 0.88 - _vault_zone_width)
	_vault_stage_lbl.text = "🔐 TRESOR-STICK KNACKEN (Stufe %d / 3) — Triff den grünen Bereich!" % (_vault_stage + 1)

func _attempt_vault_hit() -> void:
	if _vault_slot_idx < 0 or not _vault_panel.visible:
		return
	if _vault_cursor >= _vault_zone_start and _vault_cursor <= (_vault_zone_start + _vault_zone_width):
		_vault_stage += 1
		SoundFX.play("plug_in", 1.1 + float(_vault_stage) * 0.15)
		if _vault_stage >= 3:
			var sidx: int = _vault_slot_idx
			_vault_panel.visible = false
			_vault_slot_idx = -1
			GameState.complete_vault_slot(sidx, true)
			_refresh_laptop_ui()
		else:
			_roll_vault_zone()
	else:
		SoundFX.play("scan_dud", 0.85)
		_vault_stage = 0
		_roll_vault_zone()

func _refresh_laptop_ui() -> void:
	if not _laptop_overlay or not _laptop_overlay.visible:
		return
	_laptop_pouch_btn.text = "💾 Sticks einstecken (%d in Tasche)" % GameState.usb_pouch.size()
	if _laptop_log_hdr:
		_laptop_log_hdr.text = "📂 LETZTE FUNDE & DATEI-INHALTE (Gesamt gescannt: %d)" % GameState.usbs_scanned_count
	var unlocked: int = GameState.get_unlocked_usb_ports()

	for i in range(4):
		var c: Dictionary = _laptop_slot_cards[i]
		var slot: Dictionary = GameState.laptop_slots[i]
		var head: Label = c["head"]
		var status: Label = c["status"]
		var bar: ProgressBar = c["bar"]
		var btn: Button = c["btn"]
		var panel: PanelContainer = c["panel"]

		if i >= unlocked:
			head.text = "USB-PORT #%d  [GESPERRT]" % (i + 1)
			status.text = "Schalte weitere Ports im Schrott-Shop [B] frei!"
			bar.value = 0.0
			btn.visible = false
			panel.add_theme_stylebox_override("panel", _style_box(Color(0.10, 0.08, 0.08, 0.85), Color(0.5, 0.2, 0.2, 0.4), 10, 1, 10))
			continue

		panel.add_theme_stylebox_override("panel", _style_box(Color(0.07, 0.14, 0.10, 0.96), Color(0.30, 0.85, 0.48, 0.55), 10, 1, 10))
		if not bool(slot["occupied"]):
			head.text = "USB-PORT #%d  —  FREI" % (i + 1)
			status.text = "STICK ANSTECKEN..."
			bar.value = 0.0
			btn.visible = false
		else:
			var usb: Dictionary = slot["usb"]
			var st: String = str(slot["state"])
			head.text = "USB-PORT #%d  —  %s" % [i + 1, str(usb.get("label", "USB-Stick"))]
			bar.value = float(slot["progress"]) * 100.0
			if st == "virus_blocked":
				var res: Dictionary = slot["result"]
				status.text = "⚠️ %s: %s" % [str(res.get("title", "VIRUS")), str(res.get("note", ""))]
				btn.text = str(res.get("btn", "VIRUS WEGKLICKEN!"))
				btn.visible = true
				panel.add_theme_stylebox_override("panel", _style_box(Color(0.24, 0.06, 0.06, 0.98), Color(1.0, 0.25, 0.25, 0.9), 10, 2, 10))
			elif st == "vault_locked":
				status.text = "🔐 Verschlüsselter Tresor! Knacke den Code für fettes Gold!"
				btn.text = "🔐 TRESOR KNACKEN"
				btn.visible = true
				panel.add_theme_stylebox_override("panel", _style_box(Color(0.22, 0.14, 0.04, 0.98), Color(1.0, 0.75, 0.15, 0.9), 10, 2, 10))
			else:
				status.text = "Lese Dateien... %d%%" % int(round(float(slot["progress"]) * 100.0))
				btn.visible = false

	for child in _laptop_log_box.get_children():
		child.queue_free()
	if GameState.scan_log.is_empty():
		var empty_l := Label.new()
		empty_l.text = "Noch keine USB-Sticks geprüft. Wühl im Müll und bring deine ersten Funde hierher!"
		empty_l.add_theme_color_override("font_color", Color(0.65, 0.72, 0.68))
		_laptop_log_box.add_child(empty_l)
	else:
		for entry in GameState.scan_log:
			var kind: String = str(entry.get("kind", "dud"))
			var l := Label.new()
			var prefix: String = "📄"
			var col: Color = Color(0.80, 0.84, 0.86)
			if kind == "bitcoin":
				prefix = "🏆"
				col = COL_GOLD
			elif kind == "clue":
				prefix = "🔍"
				col = COL_CYAN
			elif kind == "wallet" or kind == "vault":
				prefix = "💰"
				col = Color(0.45, 0.98, 0.58)
			elif kind == "virus":
				prefix = "☣️"
				col = Color(1.0, 0.45, 0.45)
			l.text = "%s %s (+%s) — %s" % [prefix, str(entry.get("file", "")), GameState.format_money(float(entry.get("payout", 0))), str(entry.get("note", ""))]
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_font_size_override("font_size", 13)
			l.add_theme_color_override("font_color", col)
			_laptop_log_box.add_child(l)

# --- Live HUD Callbacks ---

func spawn_floating_gain(amount: float) -> void:
	if not _float_gains_root or amount <= 0.0:
		return
	var l := Label.new()
	l.text = "+%.2f $" % amount
	l.position = Vector2(randf_range(-8.0, 26.0), 0.0)
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", COL_GOLD)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 4)
	_float_gains_root.add_child(l)
	_floating_gains.append({"node": l, "life": 1.15, "max_life": 1.15})

func set_context_prompt(_txt: String) -> void:
	pass

func set_target_info(info: Dictionary) -> void:
	if not _target_pill:
		return
	var title: String = str(info.get("title", ""))
	if _crosshair:
		var active: bool = not title.is_empty()
		var sz: float = 7.0 if active else 4.0
		_crosshair.offset_left = -sz
		_crosshair.offset_right = sz
		_crosshair.offset_top = -sz
		_crosshair.offset_bottom = sz
		_crosshair.add_theme_stylebox_override(
			"panel",
			_style_box(Color(1.0, 0.82, 0.20, 0.45) if active else Color(1, 1, 1, 0.85), COL_GOLD if active else Color(0, 0, 0, 0.85), int(sz), 2 if active else 1, 0)
		)
	if title.is_empty():
		_target_pill.visible = false
		_key_hint_lbl.text = "[WASD] Laufen · [LMB/E] Greifen · [RMB/Q] Ofen · [1-3] Werkzeuge · [B] Schrott-Shop"
		return
	_target_pill.visible = true
	_target_title_lbl.text = title
	_target_tag_lbl.text = str(info.get("tag", ""))
	_target_tag_lbl.add_theme_color_override("font_color", info.get("tag_col", COL_GOLD))
	var warn: String = str(info.get("warn", ""))
	_target_warn_lbl.visible = not warn.is_empty()
	_target_warn_lbl.text = warn
	_key_hint_lbl.text = str(info.get("hint", ""))

func update_detector_hud(info: Dictionary) -> void:
	if not _radar_panel:
		return
	var enabled: bool = bool(info.get("enabled", false))
	var clue_dist: float = float(info.get("clue_dist", -1.0))
	_radar_panel.visible = enabled or clue_dist >= 0.0

	if _magnet_row:
		var has_mag: bool = GameState.get_level("detector") >= 2
		_magnet_row.visible = has_mag
		if has_mag:
			var cd: float = float(info.get("magnet_cd", 0.0))
			if cd <= 0.05:
				_magnet_lbl.text = "🧲 Magnet-Puls [Taste 3 + LMB]: bereit"
				_magnet_lbl.add_theme_color_override("font_color", COL_GREEN)
			else:
				_magnet_lbl.text = "🧲 Magnet-Puls lädt... %.1fs" % cd
				_magnet_lbl.add_theme_color_override("font_color", COL_AMBER)

	if not _radar_panel.visible:
		return
	if clue_dist >= 0.0 and clue_dist <= 28.0:
		_radar_lbl.text = "🏆 BITCOIN-SIGNAL-PINGER: %.1f m entfernt!!" % clue_dist
		_radar_lbl.add_theme_color_override("font_color", COL_GOLD)
		_radar_bar.value = clampf((1.0 - clue_dist / 28.0) * 100.0, 5.0, 100.0)
	elif bool(info.get("found", false)):
		var dist: float = float(info.get("dist", 0.0))
		var near_btc: bool = bool(info.get("near_bitcoin", false))
		if near_btc and GameState.get_level("detector") >= 3:
			_radar_lbl.text = "✨ MASSIVES GOLD-SIGNAL IN DER NÄHE! (%.1f m)" % dist
			_radar_lbl.add_theme_color_override("font_color", COL_GOLD)
		else:
			_radar_lbl.text = "📡 USB-SIGNAL: %.1f m entfernt" % dist
			_radar_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
		_radar_bar.value = float(info.get("strength", 0.0)) * 100.0
	else:
		_radar_lbl.text = "📡 USB-DETEKTOR: Kein Stick in Reichweite"
		_radar_lbl.add_theme_color_override("font_color", COL_MUTED)
		_radar_bar.value = 0.0

func show_toast(text: String, accent: Color = COL_GOLD) -> void:
	if not _toast_box:
		return
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style_box(Color(0.06, 0.07, 0.10, 0.94), accent, 10, 2, 8))
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color.WHITE)
	p.add_child(l)
	_toast_box.add_child(p)
	_toasts.append({"node": p, "life": 3.8})
	while _toasts.size() > 3:
		var old: Dictionary = _toasts.pop_front()
		(old["node"] as Node).queue_free()

func _on_money_changed(_new_money: float, delta: float) -> void:
	if delta > 0.0:
		spawn_floating_gain(delta)
	_refresh_all()

func _on_usb_scan_finished(_slot: int, _res: Dictionary) -> void:
	if _active_modal == "laptop":
		_refresh_laptop_ui()

func _on_lobby_status_changed(txt: String, _connected: bool) -> void:
	if _start_mp_status:
		_start_mp_status.text = txt
	if _shop_mp_status_lbl:
		_shop_mp_status_lbl.text = txt

func _on_peer_list_changed(peers: Dictionary) -> void:
	if not _mp_crew_panel:
		return
	_mp_crew_panel.visible = NetworkManager.is_multiplayer and not peers.is_empty()
	for c in _mp_crew_box.get_children():
		c.queue_free()
	var hdr := Label.new()
	hdr.text = "🌐 CREW (%d online)" % peers.size()
	hdr.add_theme_font_size_override("font_size", 12)
	hdr.add_theme_color_override("font_color", COL_CYAN)
	_mp_crew_box.add_child(hdr)
	for pid in peers.keys():
		var p: Dictionary = peers[pid]
		var l := Label.new()
		l.text = "● %s  (%s · %d USB)" % [str(p.get("name", "Spieler")), GameState.format_money(float(p.get("money", 0))), int(p.get("usbs", 0))]
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", p.get("color", Color.WHITE))
		_mp_crew_box.add_child(l)

func _on_victory(summary: Dictionary) -> void:
	_victory_stats_lbl.text = (
		"⏱️ Spielzeit: %s\n🗑️ Geschmolzener Müll: %d Teile\n💾 Geprüfte USB-Sticks: %d\n🪙 Gesamtverdienst: %s\n🏆 VibeGames Score: %d"
		% [
			GameState.format_time(float(summary.get("play_time", 0.0))),
			int(summary.get("trash_smelted", 0)),
			int(summary.get("usbs_scanned", 0)),
			GameState.format_money(float(summary.get("total_earned", 0.0))),
			int(summary.get("score", 0)),
		]
	)
	_set_modal("victory")

func _rebuild_quest_card() -> void:
	if not _quest_steps_box:
		return
	var steps: Array[Dictionary] = [
		{"title": "Müll im Ofen schmelzen", "hint": "Greif Schrott [LMB] & wirf ihn in den Ofen [Q]", "done": GameState.trash_smelted >= 5},
		{"title": "Ersten USB-Stick prüfen", "hint": "Finde einen USB & stecke ihn am Laptop [E] ein", "done": GameState.usbs_scanned_count >= 1},
		{"title": "Müll-Staubsauger kaufen", "hint": "Öffne den Schrott-Shop [B] → Skill-Tree", "done": GameState.get_level("vacuum") >= 1},
		{"title": "USB-Detektor & Hub ausbauen", "hint": "Scanne mehrere USBs & orte vergrabene Sticks", "done": GameState.get_level("detector") >= 1 and GameState.get_level("usb_hub") >= 1},
		{"title": "Spuren in Sektor 2–4 sammeln", "hint": "Suche blaue Archiv-USBs für die Bitcoin-Fährte", "done": GameState.clues_found >= 2},
		{"title": "Verlorenen Bitcoin-USB finden!", "hint": "Scanne SATOSHI_GENESIS_2010.wallet am Laptop", "done": GameState.victory_achieved_flag},
	]
	var done_cnt: int = 0
	for s in steps:
		if bool(s["done"]):
			done_cnt += 1
	_quest_header_lbl.text = "⚡ BITCOIN-JAGD   %d/%d" % [done_cnt, steps.size()]

	for c in _quest_steps_box.get_children():
		c.queue_free()

	var shown_active: bool = false
	for s in steps:
		var is_done: bool = bool(s["done"])
		if is_done:
			var l := Label.new()
			l.text = "✓  " + str(s["title"])
			l.add_theme_font_size_override("font_size", 12)
			l.add_theme_color_override("font_color", Color(0.32, 0.86, 0.48, 0.72))
			_quest_steps_box.add_child(l)
		elif not shown_active:
			shown_active = true
			var hi := PanelContainer.new()
			hi.add_theme_stylebox_override("panel", _style_box(Color(0.96, 0.60, 0.10, 0.20), Color(0.96, 0.68, 0.14, 0.72), 8, 1, 7))
			var hv := VBoxContainer.new()
			hv.add_theme_constant_override("separation", 2)
			hi.add_child(hv)
			var hl := Label.new()
			hl.text = "○  " + str(s["title"])
			hl.add_theme_font_size_override("font_size", 13)
			hl.add_theme_color_override("font_color", Color.WHITE)
			hv.add_child(hl)
			var hh := Label.new()
			hh.text = str(s["hint"])
			hh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hh.add_theme_font_size_override("font_size", 11)
			hh.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62))
			hv.add_child(hh)
			_quest_steps_box.add_child(hi)
		else:
			var fl := Label.new()
			fl.text = "·  " + str(s["title"])
			fl.add_theme_font_size_override("font_size", 11)
			fl.add_theme_color_override("font_color", Color(0.55, 0.58, 0.64, 0.75))
			_quest_steps_box.add_child(fl)

func _refresh_all() -> void:
	if not _money_lbl:
		return
	_money_lbl.text = "%.2f $" % GameState.money if GameState.money < 10000.0 else GameState.format_money(GameState.money)
	_combo_lbl.text = "🔥 x%.2f" % GameState.smelter_combo
	_clue_lbl.text = "🔍 Spuren (%d/3): %s" % [GameState.clues_found, GameState.get_clue_summary()]
	_rebuild_quest_card()

	if GameState.get_level("helper_bot") > 0:
		_bot_rate_lbl.text = "🏭 Rosti Lv%d: +%s / Min" % [GameState.get_level("helper_bot"), GameState.format_money(GameState.bot_income_per_min)]
	else:
		_bot_rate_lbl.text = "🤖 Rosti: Parkt (Shop [B])"

	var cap: int = GameState.get_current_capacity()
	var carried: int = GameState.carried_trash.size()
	var full: bool = (carried >= cap and cap > 0)
	var tank_word: String = "🌪️ Sauger-Tank" if GameState.active_tool == 1 else "🎒 Rucksack"
	_carry_lbl.text = "%s: %d / %d" % [tank_word, carried, cap]
	_carry_lbl.add_theme_color_override("font_color", COL_GOLD if full else Color.WHITE)
	_carry_bar.value = (float(carried) / float(maxi(1, cap))) * 100.0

	var p_cnt: int = GameState.usb_pouch.size()
	var active_scans: int = 0
	for s in GameState.laptop_slots:
		if bool(s["occupied"]):
			active_scans += 1
	_pouch_lbl.text = "💾 USB-Tasche: %d  ·  Laptop %d/%d" % [p_cnt, active_scans, GameState.get_unlocked_usb_ports()]
	_pouch_bar.value = clampf(float(p_cnt) * 16.0, 0.0, 100.0)

	# Square Hotbar Styling (amber glowing active slot like the video!)
	var vac_lvl: int = GameState.get_level("vacuum")
	var det_lvl: int = GameState.get_level("detector")
	var glv_lvl: int = GameState.get_level("gloves")
	var unlocked: Array[bool] = [true, vac_lvl > 0, det_lvl > 0]
	var tool_names: Array[String] = [
		"Hand (Lv %d)" % glv_lvl,
		"Staubsauger (Lv %d)" % vac_lvl,
		"Detektor (Lv %d)" % det_lvl,
	]
	_hotbar_active_name.text = tool_names[clampi(GameState.active_tool, 0, 2)]

	for i in range(3):
		var is_sel: bool = (GameState.active_tool == i)
		var is_un: bool = unlocked[i]
		_hotbar_panels[i].add_theme_stylebox_override(
			"panel",
			_style_box(
				COL_AMBER if is_sel else (COL_DARK if is_un else Color(0.05, 0.06, 0.08, 0.55)),
				Color(1.0, 0.92, 0.50) if is_sel else (Color(1, 1, 1, 0.22) if is_un else Color(1, 1, 1, 0.07)),
				12,
				2,
				4
			)
		)
		_hotbar_icons[i].modulate = Color(0.08, 0.05, 0.01) if is_sel else (Color.WHITE if is_un else Color(0.45, 0.48, 0.52, 0.5))

	if _shop_money_lbl:
		_shop_money_lbl.text = "₿ %s" % GameState.format_money(GameState.money)
	if _active_modal == "shop":
		_rebuild_shop_view()

func _process(dt: float) -> void:
	if _trash_left_lbl:
		_trash_left_lbl.text = "🗑️ %d übrig  •  ⏱️ %s" % [GameState.trash_remaining, GameState.format_time(GameState.play_time)]
	if _combo_lbl:
		_combo_lbl.text = "🔥 x%.2f" % GameState.smelter_combo

	if _click_hint_lbl:
		_click_hint_lbl.visible = (_active_modal == "none" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED)

	# Animate floating "+XX $" currency popups beneath coin pill!
	for i in range(_floating_gains.size() - 1, -1, -1):
		var fg: Dictionary = _floating_gains[i]
		var lbl: Label = fg["node"]
		fg["life"] = float(fg["life"]) - dt
		var ratio: float = clampf(float(fg["life"]) / float(fg["max_life"]), 0.0, 1.0)
		lbl.position.y -= 28.0 * dt
		lbl.modulate.a = ratio
		if float(fg["life"]) <= 0.0:
			lbl.queue_free()
			_floating_gains.remove_at(i)

	# Smooth laptop bars
	if _active_modal == "laptop":
		for i in range(GameState.get_unlocked_usb_ports()):
			var slot: Dictionary = GameState.laptop_slots[i]
			if bool(slot["occupied"]) and str(slot["state"]) == "scanning":
				var c: Dictionary = _laptop_slot_cards[i]
				(c["bar"] as ProgressBar).value = float(slot["progress"]) * 100.0
				(c["status"] as Label).text = "Lese Dateien... %d%%" % int(round(float(slot["progress"]) * 100.0))

	# Vault cracker bar
	if _vault_panel.visible and _vault_bar_bg:
		var speed: float = 0.85 + float(_vault_stage) * 0.35
		_vault_cursor += _vault_dir * speed * dt
		if _vault_cursor >= 1.0:
			_vault_cursor = 1.0
			_vault_dir = -1.0
		elif _vault_cursor <= 0.0:
			_vault_cursor = 0.0
			_vault_dir = 1.0
		var w: float = maxf(200.0, _vault_bar_bg.size.x)
		_vault_zone_rect.position.x = _vault_zone_start * w
		_vault_zone_rect.size.x = _vault_zone_width * w
		_vault_cursor_rect.position.x = clampf(_vault_cursor * w - 4.0, 0.0, w - 8.0)

	# Toasts
	for i in range(_toasts.size() - 1, -1, -1):
		var t: Dictionary = _toasts[i]
		t["life"] = float(t["life"]) - dt
		if float(t["life"]) <= 0.0:
			(t["node"] as Node).queue_free()
			_toasts.remove_at(i)
