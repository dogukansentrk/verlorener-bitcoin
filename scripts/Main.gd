extends Node3D

# Root scene coordinator wiring BaseBuilder, TrashField, PlayerController, HelperBot, and GameHUD.

var base_builder: BaseBuilder
var trash_field: TrashField
var player: PlayerController
var helper_bot: HelperBot
var hud: GameHUD

var _remote_players_root: Node3D
var _remote_players: Dictionary = {} # peer_id -> RemotePlayer
var _autosave_timer: float = 0.0
var _coin_sound_cd: float = 0.0

func _ready() -> void:
	base_builder = BaseBuilder.new()
	base_builder.name = "BaseBuilder"
	add_child(base_builder)

	trash_field = TrashField.new()
	trash_field.name = "TrashField"
	add_child(trash_field)

	player = PlayerController.new()
	player.name = "Player"
	player.trash_field = trash_field
	player.base_builder = base_builder
	add_child(player)

	helper_bot = HelperBot.new()
	helper_bot.name = "HelperBot"
	helper_bot.trash_field = trash_field
	helper_bot.base_builder = base_builder
	add_child(helper_bot)

	hud = GameHUD.new()
	hud.name = "HUD"
	add_child(hud)

	_remote_players_root = Node3D.new()
	_remote_players_root.name = "RemotePlayers"
	add_child(_remote_players_root)

	# Wire Multiplayer Manager
	NetworkManager.snapshot_provider = func() -> Dictionary:
		return trash_field.get_world_snapshot()
	NetworkManager.peer_list_changed.connect(_sync_remote_player_nodes)
	NetworkManager.peer_state_received.connect(_on_peer_state_received)
	NetworkManager.remote_trash_removed.connect(func(idx: int): trash_field.remove_trash_remote(idx))
	NetworkManager.remote_usb_collected.connect(func(uidx: int): trash_field.collect_world_usb_remote(uidx))
	NetworkManager.remote_smelter_burst.connect(func(cnt: int): base_builder.spawn_coin_burst(cnt))
	NetworkManager.remote_seed_received.connect(_on_remote_seed_received)
	NetworkManager.remote_victory_announced.connect(_on_remote_victory)
	NetworkManager.mp_feed_event.connect(func(txt: String, col: Color): hud.show_toast(txt, col))

	# Wire signals cleanly
	trash_field.trash_smelted_visual.connect(_on_trash_smelted_visual)
	trash_field.usb_uncovered_alert.connect(_on_usb_uncovered)

	player.open_laptop_requested.connect(func(): hud.open_laptop())
	player.open_shop_requested.connect(func(): hud.open_shop())
	player.context_prompt_changed.connect(func(txt: String): hud.set_context_prompt(txt))
	player.target_info_changed.connect(func(info: Dictionary): hud.set_target_info(info))
	player.detector_updated.connect(func(info: Dictionary): hud.update_detector_hud(info))

	hud.start_game_clicked.connect(_on_start_or_resume)
	hud.resume_game_clicked.connect(_on_start_or_resume)
	hud.new_run_requested.connect(_on_new_run_requested)
	hud.modal_state_changed.connect(_on_modal_state_changed)

	if OS.get_cmdline_user_args().has("--capture-test"):
		call_deferred("_run_visual_capture_test")
	elif OS.get_cmdline_user_args().has("--server"):
		var port: int = NetworkManager.DEFAULT_PORT
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--port="):
				port = int(arg.substr(7))
		NetworkManager.host_game(port, "Dedicated-Host")
		print("DEDICATED_SERVER_STARTED|port=%d|seed=%d" % [port, GameState.map_seed])

func _on_start_or_resume() -> void:
	player.input_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_modal_state_changed(any_open: bool) -> void:
	player.input_enabled = not any_open
	if any_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_new_run_requested() -> void:
	GameState.clear_save_and_reset()
	trash_field.generate_landfill(GameState.map_seed)
	player.reset_to_spawn()
	helper_bot.position = BaseBuilder.BOT_HOME_POS
	_on_start_or_resume()
	GameState.toast_requested.emit("Neue zufällige Müllhalde generiert! Viel Glück bei der Bitcoin-Jagd!", Color(1.0, 0.85, 0.25))

func _on_trash_smelted_visual(_pos: Vector3, earned: float) -> void:
	base_builder.spawn_coin_burst(4)
	base_builder.spawn_smelter_world_popup(earned)
	NetworkManager.broadcast_smelter_burst(3)
	hud.spawn_floating_gain(earned)
	if _coin_sound_cd <= 0.0:
		_coin_sound_cd = 0.065
		var pitch_val: float = clampf(0.95 + (GameState.smelter_combo - 1.0) * 0.28, 0.9, 1.8)
		SoundFX.play("smelt", randf_range(0.9, 1.1), -5.0)
		SoundFX.play("coin", pitch_val, -2.0)

func _sync_remote_player_nodes(peers: Dictionary) -> void:
	var my_id: int = multiplayer.get_unique_id() if NetworkManager.is_multiplayer else -1
	# Remove disconnected avatars
	for pid in _remote_players.keys():
		if not peers.has(pid) or int(pid) == my_id:
			(_remote_players[pid] as Node).queue_free()
			_remote_players.erase(pid)
	# Spawn newly connected avatars
	for pid_raw in peers.keys():
		var pid: int = int(pid_raw)
		if pid == my_id or _remote_players.has(pid):
			continue
		var info: Dictionary = peers[pid_raw]
		var rp := RemotePlayer.new()
		rp.setup(pid, str(info.get("name", "Spieler")), info.get("color", Color(0.95, 0.45, 0.15)))
		rp.position = Vector3(float((pid % 5) - 2) * 1.4, 0.0, 5.2)
		_remote_players_root.add_child(rp)
		_remote_players[pid] = rp

func _on_peer_state_received(peer_id: int, pos: Vector3, yaw_val: float, tool_idx: int, sucking: bool) -> void:
	if _remote_players.has(peer_id):
		(_remote_players[peer_id] as RemotePlayer).apply_network_state(pos, yaw_val, tool_idx, sucking)

func _on_remote_seed_received(seed_val: int, removed_trash: PackedInt32Array, collected_usbs: PackedInt32Array) -> void:
	GameState.map_seed = seed_val
	trash_field.generate_landfill(seed_val)
	trash_field.apply_world_snapshot(removed_trash, collected_usbs)
	player.reset_to_spawn()
	GameState.state_changed.emit()

func _on_remote_victory(winner_name: String, run_time: float) -> void:
	SoundFX.play("victory")
	hud.show_toast("🏆 %s hat den Bitcoin-USB in %s gefunden!" % [winner_name, GameState.format_time(run_time)], Color(1.0, 0.88, 0.22))

func _on_usb_uncovered(_pos: Vector3, is_bitcoin: bool) -> void:
	if is_bitcoin:
		SoundFX.play("usb_found", 1.35)
		GameState.toast_requested.emit("✨ Etwas Schweres & Goldenes blitzt im Müllhaufen auf!", Color(1.0, 0.88, 0.22))
	else:
		SoundFX.play("usb_found", randf_range(0.9, 1.08), -4.0)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and not hud.is_modal_open():
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				player.input_enabled = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			hud.toggle_pause()
		elif event.is_action_pressed("shop"):
			if not hud.is_modal_open() or hud._active_modal == "shop":
				hud.open_shop()
		elif event.physical_keycode == KEY_M:
			var is_muted: bool = SoundFX.toggle_mute()
			hud.show_toast("🔇 Ton stummgeschaltet" if is_muted else "🔊 Ton aktiviert", Color(0.75, 0.85, 0.95))

func _process(dt: float) -> void:
	_coin_sound_cd = maxf(0.0, _coin_sound_cd - dt)
	var paused: bool = hud.is_modal_open() and hud._active_modal != "laptop"
	GameState.tick(dt, paused)

	_autosave_timer += dt
	if _autosave_timer >= 20.0:
		_autosave_timer = 0.0
		GameState.save_game()

	if NetworkManager.is_multiplayer:
		NetworkManager.update_local_transform(player.position, player.yaw, GameState.active_tool, player.is_vacuum_sucking, dt)

func _run_visual_capture_test() -> void:
	var out_dir: String = "user://qa_shots"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. Start screen
	await get_tree().process_frame
	await get_tree().process_frame
	_save_shot(out_dir.path_join("01_start.png"))

	# 2. In-game view of Smelter, Laptop, Multiplayer Buddy & Landfill from Base Pad
	hud._set_modal("none")
	var demo_buddy := RemotePlayer.new()
	demo_buddy.setup(2, "Lisa-MP", Color(0.18, 0.72, 0.96))
	demo_buddy.position = Vector3(-1.1, 0.0, 1.8)
	demo_buddy.target_pos = Vector3(-1.1, 0.0, 1.8)
	demo_buddy.target_yaw = 2.6
	demo_buddy.active_tool = 1
	_remote_players_root.add_child(demo_buddy)

	player.position = Vector3(0.8, 0.0, 6.2)
	player.yaw = 0.14
	player.pitch = -0.09
	player.rotation.y = player.yaw
	player.camera.rotation.x = player.pitch
	base_builder.spawn_coin_burst(14)
	hud.spawn_floating_gain(48.50)
	hud.set_target_info({"title": "Kaputter Toaster", "tag": "Sektor 2 · ~14 $", "tag_col": Color(0.38, 0.84, 1.0), "hint": "[Linksklick / E] Greifen (0/3)  ·  [B] Schrott-Shop", "warn": ""})
	await get_tree().process_frame
	await get_tree().process_frame
	_save_shot(out_dir.path_join("02_base_smelter_laptop.png"))

	# 3. View over the massive landfill with Vacuum unlocked + Rosti active!
	GameState.money = 3500.0
	GameState.buy_upgrade("vacuum")
	GameState.buy_upgrade("detector")
	GameState.buy_upgrade("helper_bot")
	GameState.active_tool = 1
	player.position = Vector3(-1.5, trash_field.get_ground_height(-1.5, -8.0), -8.0)
	player.yaw = 0.05
	player.pitch = -0.14
	player.rotation.y = player.yaw
	player.camera.rotation.x = player.pitch
	GameState.state_changed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	_save_shot(out_dir.path_join("03_landfill_vacuum.png"))

	# 3b. Steep downward ground & dug-crater verification shot (proves opaque solid terrain!)
	trash_field._carve_terrain_at(Vector3(-1.5, 0.0, -14.0), 3.0, 1.4)
	trash_field._rebuild_terrain_mesh()
	player.position = Vector3(-1.5, trash_field.get_ground_height(-1.5, -11.0), -11.0)
	player.yaw = 0.0
	player.pitch = -0.58
	player.rotation.y = player.yaw
	player.camera.rotation.x = player.pitch
	await get_tree().process_frame
	await get_tree().process_frame
	_save_shot(out_dir.path_join("06_ground_crater_check.png"))

	# 4. DumpOS Laptop Inspector UI with active USB scans + log entries
	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	GameState.buy_upgrade("usb_hub")
	GameState.buy_upgrade("usb_hub")
	GameState.collect_usb(UsbCatalog.roll_decoy_usb(0, rng))
	GameState.collect_usb(UsbCatalog.roll_decoy_usb(2, rng))
	GameState.collect_usb(UsbCatalog.make_clue_usb(1))
	GameState.insert_usbs_into_laptop()
	GameState.tick(1.8, false)
	hud.open_laptop()
	await get_tree().process_frame
	await get_tree().process_frame
	_save_shot(out_dir.path_join("04_laptop_usb.png"))

	# 5. Werkzeug-Shop UI
	hud.close_modals()
	hud.open_shop()
	await get_tree().process_frame
	await get_tree().process_frame
	_save_shot(out_dir.path_join("05_shop.png"))

	print("QA_CAPTURE_DONE|" + out_dir)
	get_tree().quit()

func _save_shot(path: String) -> void:
	var img: Image = get_viewport().get_texture().get_image()
	if img:
		img.save_png(path)
