extends Node

# Central progression, economy, tools, upgrades, USB laptop slots, clues, and persistence.

signal money_changed(new_money: float, delta: float)
signal state_changed
signal toast_requested(text: String, accent: Color)
signal usb_scan_finished(slot_index: int, result: Dictionary)
signal virus_popup_triggered(slot_index: int, popup: Dictionary)
signal vault_ready(slot_index: int, usb: Dictionary)
signal victory_achieved(summary: Dictionary)
signal upgrade_purchased(upgrade_id: String, new_level: int)

const SAVE_PATH: String = "user://verlorener_bitcoin_save_v1.json"

const UPGRADES: Array[Dictionary] = [
	# --- WERKZEUGE (TOOLS) ---
	{
		"id": "gloves",
		"tab": "tools",
		"name": "Greif-Werkzeug",
		"desc": "Mehr Tragekraft & schnelleres Greifen (Hand → Handschuhe → Greifzange → Hydraulik-Kralle).",
		"base_cost": 35,
		"mult": 3.2,
		"max_level": 3,
	},
	{
		"id": "vacuum",
		"tab": "tools",
		"name": "Müll-Staubsauger [Taste 2]",
		"desc": "Saugt Müllhaufen blitzschnell ein & schießt sie in den Ofen! Höhere Stufen räumen tiefere Sektoren.",
		"base_cost": 160,
		"mult": 3.4,
		"max_level": 4,
	},
	{
		"id": "tank",
		"tab": "tools",
		"name": "Vakuum-Tank & Rucksack",
		"desc": "Erhöht Sauger-Tank & Hand-Kapazität (+50% pro Stufe) für riesige Ofen-Combos!",
		"base_cost": 120,
		"mult": 2.5,
		"max_level": 5,
	},
	{
		"id": "detector",
		"tab": "tools",
		"name": "USB-Detektor & Magnet [Taste 3]",
		"desc": "Lv1: Pieps-Radar • Lv2: Magnet-Impuls zieht vergrabene USBs raus • Lv3: Tiefen-Scanner!",
		"base_cost": 260,
		"mult": 3.6,
		"max_level": 3,
	},
	{
		"id": "boots",
		"tab": "tools",
		"name": "Deponie-Sprungstiefel",
		"desc": "Schnelleres Laufen & höheres Klettern über riesige Müllberge.",
		"base_cost": 140,
		"mult": 2.6,
		"max_level": 3,
	},

	# --- SCHMELZOFEN (SMELTER) ---
	{
		"id": "smelter_value",
		"tab": "smelter",
		"name": "Gold-Raffinerie",
		"desc": "+45% mehr Goldmünzen pro geschmolzenem Müllteil & höherer Combo-Multiplikator!",
		"base_cost": 65,
		"mult": 3.1,
		"max_level": 5,
	},
	{
		"id": "smelter_speed",
		"tab": "smelter",
		"name": "Turbo-Brenner",
		"desc": "Hält die Schmelz-Combo länger & erhöht die maximale Flammen-Combo bis x3.5!",
		"base_cost": 150,
		"mult": 3.0,
		"max_level": 4,
	},
	{
		"id": "field_shredder",
		"tab": "smelter",
		"name": "Kompakt-Recycler",
		"desc": "Wenn dein Sauger voll ist, wird überschüssiger Müll direkt zu 60% Wert vor Ort geschmolzen!",
		"base_cost": 1800,
		"mult": 1.0,
		"max_level": 1,
	},

	# --- LAPTOP & USB-STATION ---
	{
		"id": "usb_hub",
		"tab": "laptop",
		"name": "USB-Hub-Turm (Ports)",
		"desc": "Schaltet parallele USB-Steckplätze am Laptop frei (1 → 2 → 3 → 4 gleichzeitige Scans)!",
		"base_cost": 190,
		"mult": 3.5,
		"max_level": 3,
	},
	{
		"id": "laptop_cpu",
		"tab": "laptop",
		"name": "DumpOS CPU-Overclock",
		"desc": "Scannt USB-Sticks deutlich schneller (5.0s → 3.4s → 2.2s → 1.3s → 0.75s)!",
		"base_cost": 130,
		"mult": 2.8,
		"max_level": 4,
	},
	{
		"id": "antivirus",
		"tab": "laptop",
		"name": "MüllDefend Antivirus",
		"desc": "Blockt & schreddert fiese Virus-Popups auf dem Laptop automatisch!",
		"base_cost": 520,
		"mult": 1.0,
		"max_level": 1,
	},
	{
		"id": "bruteforce",
		"tab": "laptop",
		"name": "Brute-Force-Skript",
		"desc": "Knackt verschlüsselte Tresor-Sticks vollautomatisch + 25% Extra-Gold!",
		"base_cost": 2200,
		"mult": 1.0,
		"max_level": 1,
	},

	# --- MASCHINEN & HELFER ---
	{
		"id": "helper_bot",
		"tab": "machines",
		"name": "Schrott-Bot „Rosti“",
		"desc": "Ein blauer Ketten-Roboter fährt in die Müllberge, schmilzt Schrott & bringt gefundene USBs!",
		"base_cost": 1200,
		"mult": 3.4,
		"max_level": 3,
	},
]

var money: float = 0.0
var total_earned: float = 0.0
var map_seed: int = 0
var play_time: float = 0.0
var active_tool: int = 0 # 0 = Hand/Greifer, 1 = Staubsauger, 2 = USB-Detektor/Magnet

var upgrades: Dictionary = {}
var carried_trash: Array[Dictionary] = []
var usb_pouch: Array[Dictionary] = []
var laptop_slots: Array[Dictionary] = []
var scan_log: Array[Dictionary] = []

var smelter_combo: float = 1.0
var smelter_combo_timer: float = 0.0
var bot_income_per_min: float = 0.0

var trash_total: int = 0
var trash_remaining: int = 0
var trash_smelted: int = 0
var usbs_found_count: int = 0
var usbs_scanned_count: int = 0
var clues_found: int = 0

var real_usb_pos: Vector3 = Vector3(0, 1, -35)
var real_usb_sector: int = 3
var real_usb_uncovered: bool = false
var real_usb_in_pouch: bool = false
var victory_achieved_flag: bool = false
var endless_mode: bool = false

var sensitivity: float = 1.0

func _ready() -> void:
	_init_laptop_slots()
	if not load_game():
		start_new_run()

func _init_laptop_slots() -> void:
	laptop_slots.clear()
	for i in range(4):
		laptop_slots.append({
			"index": i,
			"occupied": false,
			"usb": {},
			"progress": 0.0,
			"duration": 5.0,
			"state": "empty", # empty | scanning | virus_blocked | vault_locked | done
			"result": {},
		})

func start_new_run(custom_seed: int = 0) -> void:
	money = 0.0
	total_earned = 0.0
	play_time = 0.0
	active_tool = 0
	upgrades.clear()
	carried_trash.clear()
	usb_pouch.clear()
	scan_log.clear()
	smelter_combo = 1.0
	smelter_combo_timer = 0.0
	bot_income_per_min = 0.0
	trash_smelted = 0
	usbs_found_count = 0
	usbs_scanned_count = 0
	clues_found = 0
	real_usb_uncovered = false
	real_usb_in_pouch = false
	victory_achieved_flag = false
	endless_mode = false
	if custom_seed == 0:
		map_seed = int(Time.get_unix_time_from_system()) ^ randi()
	else:
		map_seed = custom_seed
	_init_laptop_slots()
	state_changed.emit()

func get_level(id: String) -> int:
	return int(upgrades.get(id, 0))

func get_upgrade_def(id: String) -> Dictionary:
	for u in UPGRADES:
		if str(u["id"]) == id:
			return u
	return {}

func get_upgrade_cost(id: String) -> int:
	var u: Dictionary = get_upgrade_def(id)
	if u.is_empty():
		return 999999
	var lvl: int = get_level(id)
	return int(round(float(u["base_cost"]) * pow(float(u["mult"]), float(lvl))))

func can_buy(id: String) -> bool:
	var u: Dictionary = get_upgrade_def(id)
	if u.is_empty():
		return false
	var lvl: int = get_level(id)
	if lvl >= int(u["max_level"]):
		return false
	return money >= float(get_upgrade_cost(id))

func buy_upgrade(id: String) -> bool:
	if not can_buy(id):
		return false
	var cost: int = get_upgrade_cost(id)
	money -= float(cost)
	var new_lvl: int = get_level(id) + 1
	upgrades[id] = new_lvl
	SoundFX.play("buy", 1.0 + float(new_lvl) * 0.05)
	money_changed.emit(money, -float(cost))
	upgrade_purchased.emit(id, new_lvl)
	# Auto-select newly unlocked tools for instant feedback!
	if id == "vacuum" and new_lvl == 1:
		active_tool = 1
		toast_requested.emit("Müll-Staubsauger freigeschaltet! [LMB] Saugen, [RMB] in den Ofen pusten!", Color(0.98, 0.72, 0.2))
	elif id == "detector" and new_lvl == 1:
		active_tool = 2
		toast_requested.emit("USB-Detektor aktiv! Halte Ausschau nach dem Radar-Balken!", Color(0.25, 0.9, 0.95))
	elif id == "helper_bot" and new_lvl == 1:
		toast_requested.emit("Schrott-Bot „Rosti“ startet seine Schicht!", Color(0.35, 0.85, 1.0))
	save_game()
	state_changed.emit()
	return true

# --- Derived stats ---

func get_hand_capacity() -> int:
	var base_caps: Array[int] = [3, 6, 10, 18]
	var base: int = base_caps[clampi(get_level("gloves"), 0, 3)]
	var bonus: float = 1.0 + float(get_level("tank")) * 0.35
	return int(round(float(base) * bonus))

func get_hand_grab_count() -> int:
	var counts: Array[int] = [1, 1, 2, 4]
	return counts[clampi(get_level("gloves"), 0, 3)]

func get_hand_cooldown() -> float:
	var cds: Array[float] = [0.42, 0.28, 0.20, 0.14]
	return cds[clampi(get_level("gloves"), 0, 3)]

func get_vacuum_capacity() -> int:
	var lvl: int = get_level("vacuum")
	if lvl <= 0:
		return 0
	var base_caps: Array[int] = [0, 24, 58, 125, 250]
	var base: int = base_caps[clampi(lvl, 0, 4)]
	var bonus: float = 1.0 + float(get_level("tank")) * 0.5
	return int(round(float(base) * bonus))

func get_vacuum_rate() -> float:
	# Trash pieces sucked per second
	var rates: Array[float] = [0.0, 5.5, 13.0, 26.0, 50.0]
	return rates[clampi(get_level("vacuum"), 0, 4)]

func get_vacuum_range() -> float:
	var ranges: Array[float] = [0.0, 5.8, 7.8, 10.5, 13.5]
	return ranges[clampi(get_level("vacuum"), 0, 4)]

func get_vacuum_cone_radius() -> float:
	var radii: Array[float] = [0.0, 1.35, 2.0, 2.9, 4.0]
	return radii[clampi(get_level("vacuum"), 0, 4)]

func get_current_capacity() -> int:
	if active_tool == 1 and get_level("vacuum") > 0:
		return get_vacuum_capacity()
	return maxi(get_hand_capacity(), get_vacuum_capacity())

func get_max_clearable_sector() -> int:
	# Let players freely grab trash in ANY sector from minute 1 (no frustrating invisible walls!)
	# Deeper sectors naturally reward stronger vacuums & tanks with bigger piles and higher payouts.
	return 3

func get_unlocked_usb_ports() -> int:
	return clampi(1 + get_level("usb_hub"), 1, 4)

func get_scan_duration() -> float:
	var times: Array[float] = [5.0, 3.4, 2.2, 1.3, 0.75]
	return times[clampi(get_level("laptop_cpu"), 0, 4)]

func get_smelter_multiplier() -> float:
	return (1.0 + float(get_level("smelter_value")) * 0.45) * smelter_combo

func get_max_combo() -> float:
	return 1.6 + float(get_level("smelter_speed")) * 0.45 + float(get_level("smelter_value")) * 0.1

func get_combo_hold_time() -> float:
	return 3.5 + float(get_level("smelter_speed")) * 1.1

func get_move_speed() -> float:
	return 6.4 + float(get_level("boots")) * 1.4

func get_detector_range() -> float:
	var r: Array[float] = [0.0, 11.0, 19.0, 30.0]
	return r[clampi(get_level("detector"), 0, 3)]

# --- Actions ---

func add_money(amount: float, from_smelter: bool = false) -> void:
	if amount <= 0.0:
		return
	money += amount
	total_earned += amount
	if from_smelter:
		smelter_combo = minf(get_max_combo(), smelter_combo + 0.035)
		smelter_combo_timer = get_combo_hold_time()
	money_changed.emit(money, amount)
	VibeBridge.submit_score(int(total_earned), false)

func record_smelted_trash(base_value: float) -> float:
	var earned: float = base_value * get_smelter_multiplier()
	trash_smelted += 1
	add_money(earned, true)
	return earned

func collect_usb(usb: Dictionary) -> void:
	usb_pouch.append(usb)
	usbs_found_count += 1
	if str(usb.get("kind", "")) == "bitcoin":
		real_usb_in_pouch = true
		SoundFX.play("usb_found", 1.25)
		toast_requested.emit("Schwerer, seltsam glänzender USB-Stick gefunden! Schnell an den Laptop!", Color(1.0, 0.85, 0.2))
	else:
		SoundFX.play("usb_found", randf_range(0.95, 1.15))
	state_changed.emit()

func insert_usbs_into_laptop() -> int:
	var inserted: int = 0
	var max_ports: int = get_unlocked_usb_ports()
	for i in range(max_ports):
		if usb_pouch.is_empty():
			break
		var slot: Dictionary = laptop_slots[i]
		if not bool(slot["occupied"]):
			var stick: Dictionary = usb_pouch.pop_front()
			slot["occupied"] = true
			slot["usb"] = stick
			slot["progress"] = 0.0
			slot["duration"] = get_scan_duration()
			if str(stick.get("kind", "")) == "bitcoin":
				slot["duration"] = maxf(3.8, get_scan_duration() * 1.8)
			slot["state"] = "scanning"
			slot["result"] = {}
			inserted += 1
	if inserted > 0:
		SoundFX.play("plug_in", 1.0 + float(inserted) * 0.08)
		state_changed.emit()
	return inserted

func clear_virus_slot(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= laptop_slots.size():
		return
	var slot: Dictionary = laptop_slots[slot_index]
	if str(slot["state"]) != "virus_blocked":
		return
	var res: Dictionary = slot["result"]
	add_money(float(res.get("payout", 15)), false)
	_finalize_slot(slot_index, res)

func complete_vault_slot(slot_index: int, success: bool) -> void:
	if slot_index < 0 or slot_index >= laptop_slots.size():
		return
	var slot: Dictionary = laptop_slots[slot_index]
	if str(slot["state"]) != "vault_locked":
		return
	var res: Dictionary = slot["result"]
	if success:
		add_money(float(res.get("payout", 500)), false)
		SoundFX.play("scan_wallet", 1.15)
		toast_requested.emit("Tresor geknackt! +%s" % format_money(float(res.get("payout", 500))), Color(1.0, 0.8, 0.2))
		_finalize_slot(slot_index, res)
	else:
		SoundFX.play("scan_dud", 0.9)

func tick(dt: float, paused: bool) -> void:
	if paused:
		return
	play_time += dt

	# Smelter combo decay
	if smelter_combo_timer > 0.0:
		smelter_combo_timer -= dt
	elif smelter_combo > 1.0:
		smelter_combo = maxf(1.0, smelter_combo - dt * 0.25)

	# Laptop USB scanning slots
	var any_changed: bool = false
	for i in range(get_unlocked_usb_ports()):
		var slot: Dictionary = laptop_slots[i]
		if bool(slot["occupied"]) and str(slot["state"]) == "scanning":
			slot["progress"] = float(slot["progress"]) + dt / maxf(0.2, float(slot["duration"]))
			if float(slot["progress"]) >= 1.0:
				slot["progress"] = 1.0
				_on_slot_scan_reached_100(i)
				any_changed = true
	if any_changed:
		state_changed.emit()

func _on_slot_scan_reached_100(slot_index: int) -> void:
	var slot: Dictionary = laptop_slots[slot_index]
	var usb: Dictionary = slot["usb"]
	var payout_mult: float = 1.0 + float(get_level("smelter_value")) * 0.2
	var res: Dictionary = UsbCatalog.resolve_usb_scan(usb, clues_found, payout_mult)
	var kind: String = str(res["kind"])

	if kind == "virus" and get_level("antivirus") == 0:
		slot["state"] = "virus_blocked"
		slot["result"] = res
		SoundFX.play("scan_virus")
		virus_popup_triggered.emit(slot_index, res)
		toast_requested.emit("VIRUS auf Port #%d! Öffne den Laptop zum Wegklicken!" % (slot_index + 1), Color(1.0, 0.3, 0.3))
		return

	if kind == "vault" and get_level("bruteforce") == 0:
		slot["state"] = "vault_locked"
		slot["result"] = res
		SoundFX.play("plug_in", 0.75)
		vault_ready.emit(slot_index, res)
		toast_requested.emit("Tresor-Stick auf Port #%d! Öffne den Laptop zum Knacken!" % (slot_index + 1), Color(1.0, 0.65, 0.2))
		return

	# Auto-resolved outcomes
	var payout: float = float(res.get("payout", 0))
	if kind == "vault" and get_level("bruteforce") > 0:
		payout = round(payout * 1.25)
		res["payout"] = int(payout)

	if kind == "bitcoin":
		add_money(payout, false)
		victory_achieved_flag = true
		SoundFX.play("victory")
		_finalize_slot(slot_index, res)
		var time_bonus: int = maxi(0, int((2400.0 - play_time) * 25.0))
		var final_score: int = int(total_earned) + time_bonus
		VibeBridge.submit_score(final_score, true)
		NetworkManager.broadcast_victory(play_time)
		victory_achieved.emit({
			"play_time": play_time,
			"trash_smelted": trash_smelted,
			"usbs_scanned": usbs_scanned_count,
			"total_earned": total_earned,
			"score": final_score,
		})
		return

	if kind == "clue":
		clues_found = mini(3, clues_found + 1)
		add_money(payout, false)
		SoundFX.play("scan_clue")
		NetworkManager.broadcast_clue_found(clues_found)
		toast_requested.emit("SPUR #%d GEFUNDEN: %s" % [clues_found, get_clue_summary()], Color(0.2, 0.95, 0.9))
	elif kind == "virus":
		# Auto-blocked by Antivirus!
		res["note"] = "MüllDefend Antivirus hat den Virus geschreddert! (+Schrottgold)"
		add_money(payout, false)
		SoundFX.play("coin", 0.95)
	elif kind == "wallet" or kind == "vault":
		add_money(payout, false)
		SoundFX.play("scan_wallet")
		toast_requested.emit("%s → +%s" % [str(res["file"]), format_money(payout)], Color(0.4, 0.95, 0.55))
	else:
		add_money(payout, false)
		if str(res.get("special", "")) == "mixtape":
			SoundFX.play("mixtape")
			toast_requested.emit("🎵 %s — Ohren zuhalten! (+%s)" % [str(res["file"]), format_money(payout)], Color(0.95, 0.65, 0.35))
		else:
			SoundFX.play("scan_dud")
			toast_requested.emit("Niete: %s (+%s Schrott)" % [str(res["file"]), format_money(payout)], Color(0.75, 0.8, 0.88))

	_finalize_slot(slot_index, res)

func _finalize_slot(slot_index: int, res: Dictionary) -> void:
	usbs_scanned_count += 1
	scan_log.push_front(res)
	if scan_log.size() > 30:
		scan_log.resize(30)
	var slot: Dictionary = laptop_slots[slot_index]
	slot["occupied"] = false
	slot["usb"] = {}
	slot["progress"] = 0.0
	slot["state"] = "empty"
	slot["result"] = {}
	usb_scan_finished.emit(slot_index, res)
	# Auto-feed next stick if player has more in pouch? Let player bring sticks, or pull from pouch if already at desk:
	state_changed.emit()

func get_clue_summary() -> String:
	if clues_found <= 0:
		return "Noch keine Spur. Finde Archiv-USBs im Müll!"
	var sec_name: String = UsbCatalog.get_sector_name(real_usb_sector)
	if clues_found == 1:
		return "Gesucht in: %s" % sec_name
	var ns: String = "Norden (tief)" if real_usb_pos.z < -28.0 else "Mitte"
	var ew: String = "Westen (links)" if real_usb_pos.x < 0.0 else "Osten (rechts)"
	if clues_found == 2:
		return "%s • Bereich: %s / %s" % [sec_name, ns, ew]
	return "%s • %s / %s • Signal-Pinger AKTIV!" % [sec_name, ns, ew]

func format_money(val: float) -> String:
	var n: int = int(floor(val))
	if n >= 1_000_000_000:
		return "%.2f Mrd $" % (float(n) / 1_000_000_000.0)
	if n >= 1_000_000:
		return "%.2f Mio $" % (float(n) / 1_000_000.0)
	if n >= 10_000:
		return "%.1fk $" % (float(n) / 1000.0)
	return "%d $" % n

func format_time(sec: float) -> String:
	var total: int = int(sec)
	var m: int = total / 60
	var s: int = total % 60
	return "%02d:%02d" % [m, s]

func save_game() -> void:
	var payload: Dictionary = {
		"money": money,
		"total_earned": total_earned,
		"map_seed": map_seed,
		"play_time": play_time,
		"upgrades": upgrades,
		"trash_smelted": trash_smelted,
		"usbs_found_count": usbs_found_count,
		"usbs_scanned_count": usbs_scanned_count,
		"clues_found": clues_found,
		"victory": victory_achieved_flag,
		"sensitivity": sensitivity,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(payload))

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	money = float(parsed.get("money", 0.0))
	total_earned = float(parsed.get("total_earned", 0.0))
	map_seed = int(parsed.get("map_seed", 0))
	if map_seed == 0:
		map_seed = int(Time.get_unix_time_from_system())
	play_time = float(parsed.get("play_time", 0.0))
	upgrades = parsed.get("upgrades", {})
	trash_smelted = int(parsed.get("trash_smelted", 0))
	usbs_found_count = int(parsed.get("usbs_found_count", 0))
	usbs_scanned_count = int(parsed.get("usbs_scanned_count", 0))
	clues_found = int(parsed.get("clues_found", 0))
	victory_achieved_flag = bool(parsed.get("victory", false))
	sensitivity = float(parsed.get("sensitivity", 1.0))
	return true

func clear_save_and_reset() -> void:
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	start_new_run(0)
