extends Node

# Real-time WebSocket Multiplayer Manager — works identically on Desktop AND WebGL2!
# - Desktop players can 1-click Host a WebSocket room (ws://IP:9080) or Join any Host.
# - WebGL2 players on vibegames.space can connect to any wss:// WebSocket relay/host.
# - Syncs shared map_seed, carved trash craters, uncovered/collected USBs, player avatars,
#   Smelter coin bursts, Clue discoveries, and Co-op/Race Bitcoin Victory!

signal lobby_status_changed(status_text: String, connected: bool)
signal peer_list_changed(peers: Dictionary)
signal peer_state_received(peer_id: int, pos: Vector3, yaw: float, tool: int, sucking: bool)
signal remote_trash_removed(trash_idx: int)
signal remote_usb_collected(usb_idx: int)
signal remote_smelter_burst(count: int)
signal remote_seed_received(seed_val: int, removed_trash: PackedInt32Array, collected_usbs: PackedInt32Array)
signal remote_victory_announced(winner_name: String, play_time: float)
signal mp_feed_event(text: String, col: Color)

const DEFAULT_PORT: int = 9080
const AVATAR_COLORS: Array[Color] = [
	Color(0.95, 0.42, 0.14), # Safety Orange
	Color(0.18, 0.72, 0.96), # Cyan
	Color(0.32, 0.88, 0.42), # Neon Green
	Color(0.84, 0.36, 0.96), # Purple
	Color(0.96, 0.28, 0.38), # Crimson
	Color(0.98, 0.82, 0.18), # Gold
]

var player_name: String = "Mülljäger"
var is_multiplayer: bool = false
var is_host: bool = false
var room_code: String = ""
var peers_info: Dictionary = {} # peer_id -> { "name": String, "color": Color, "money": int, "usbs": int }

var _ws_peer: WebSocketMultiplayerPeer
var _send_timer: float = 0.0
var _last_pos: Vector3 = Vector3.ZERO
var _last_yaw: float = 0.0
var _last_tool: int = 0
var _last_sucking: bool = false

# Callbacks provided by Main.gd for late-join snapshot export
var snapshot_provider: Callable

func _ready() -> void:
	randomize()
	player_name = "Jäger-%d" % randi_range(100, 999)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func host_game(port: int = DEFAULT_PORT, custom_name: String = "") -> bool:
	disconnect_session()
	if not custom_name.strip_edges().is_empty():
		player_name = custom_name.strip_edges().substr(0, 16)
	if OS.has_feature("web"):
		lobby_status_changed.emit("Im Browser bitte einer Host-URL (wss://...) beitreten!", false)
		return false

	_ws_peer = WebSocketMultiplayerPeer.new()
	var err: Error = _ws_peer.create_server(port)
	if err != OK:
		lobby_status_changed.emit("Server-Start auf Port %d fehlgeschlagen (Fehler %d)" % [port, int(err)], false)
		return false

	multiplayer.multiplayer_peer = _ws_peer
	is_multiplayer = true
	is_host = true
	room_code = "ws://127.0.0.1:%d" % port
	peers_info.clear()
	peers_info[1] = {"name": player_name, "color": AVATAR_COLORS[0], "money": int(GameState.money), "usbs": GameState.usbs_scanned_count}
	lobby_status_changed.emit("HOST AKTIV auf Port %d! Freunde verbinden über: ws://<DEINE-IP>:%d" % [port, port], true)
	peer_list_changed.emit(peers_info)
	mp_feed_event.emit("🌐 Multiplayer-Host gestartet (Port %d)!" % port, Color(0.35, 0.95, 0.65))
	return true

func join_game(url: String, custom_name: String = "") -> bool:
	disconnect_session()
	if not custom_name.strip_edges().is_empty():
		player_name = custom_name.strip_edges().substr(0, 16)
	var clean_url: String = url.strip_edges()
	if clean_url.is_empty():
		clean_url = "ws://127.0.0.1:%d" % DEFAULT_PORT
	elif not clean_url.begins_with("ws://") and not clean_url.begins_with("wss://"):
		clean_url = "ws://" + clean_url
	if clean_url.count(":") == 1:
		clean_url += ":%d" % DEFAULT_PORT

	_ws_peer = WebSocketMultiplayerPeer.new()
	var err: Error = _ws_peer.create_client(clean_url)
	if err != OK:
		lobby_status_changed.emit("Verbindung zu %s fehlgeschlagen (Fehler %d)" % [clean_url, int(err)], false)
		return false

	multiplayer.multiplayer_peer = _ws_peer
	is_multiplayer = true
	is_host = false
	room_code = clean_url
	lobby_status_changed.emit("Verbinde mit %s ..." % clean_url, false)
	return true

func disconnect_session() -> void:
	if _ws_peer:
		_ws_peer.close()
		_ws_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_multiplayer = false
	is_host = false
	room_code = ""
	peers_info.clear()
	peer_list_changed.emit(peers_info)

func update_local_transform(pos: Vector3, yaw: float, tool: int, sucking: bool, dt: float) -> void:
	if not is_multiplayer or multiplayer.multiplayer_peer == null:
		return
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_send_timer += dt
	if _send_timer < 0.05:
		return
	if pos.distance_squared_to(_last_pos) < 0.0004 and absf(yaw - _last_yaw) < 0.01 and tool == _last_tool and sucking == _last_sucking:
		return
	_send_timer = 0.0
	_last_pos = pos
	_last_yaw = yaw
	_last_tool = tool
	_last_sucking = sucking
	_rpc_player_state.rpc(pos, yaw, tool, sucking)

func broadcast_trash_removed(trash_idx: int) -> void:
	if _is_online():
		_rpc_trash_removed.rpc(trash_idx)

func broadcast_usb_collected(usb_idx: int, label: String) -> void:
	if _is_online():
		_rpc_usb_collected.rpc(usb_idx, player_name, label)

func broadcast_smelter_burst(count: int) -> void:
	if _is_online():
		_rpc_smelter_burst.rpc(count, int(GameState.money), GameState.usbs_scanned_count)

func broadcast_clue_found(new_clues: int) -> void:
	if _is_online():
		_rpc_clue_shared.rpc(new_clues, player_name)

func broadcast_victory(play_time: float) -> void:
	if _is_online():
		_rpc_victory_announced.rpc(player_name, play_time)

func _is_online() -> bool:
	return is_multiplayer and multiplayer.multiplayer_peer != null and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

# --- Multiplayer Signals ---

func _on_peer_connected(id: int) -> void:
	if is_host:
		var col: Color = AVATAR_COLORS[peers_info.size() % AVATAR_COLORS.size()]
		peers_info[id] = {"name": "Spieler #%d" % id, "color": col, "money": 0, "usbs": 0}
		# Send full world seed & carved crater snapshot to the newly joined peer!
		var removed_trash := PackedInt32Array()
		var collected_usbs := PackedInt32Array()
		if snapshot_provider.is_valid():
			var snap: Dictionary = snapshot_provider.call()
			removed_trash = snap.get("removed_trash", PackedInt32Array())
			collected_usbs = snap.get("collected_usbs", PackedInt32Array())
		_rpc_world_snapshot.rpc_id(id, GameState.map_seed, removed_trash, collected_usbs, GameState.clues_found)
		_rpc_sync_peer_list.rpc(peers_info)
		peer_list_changed.emit(peers_info)

func _on_peer_disconnected(id: int) -> void:
	var old_name: String = str((peers_info.get(id, {}) as Dictionary).get("name", "Spieler"))
	peers_info.erase(id)
	peer_list_changed.emit(peers_info)
	mp_feed_event.emit("👋 %s hat die Müllhalde verlassen." % old_name, Color(0.85, 0.72, 0.55))
	if is_host:
		_rpc_sync_peer_list.rpc(peers_info)

func _on_connected_to_server() -> void:
	lobby_status_changed.emit("Verbunden mit %s! Lade gemeinsame Müllhalde..." % room_code, true)
	_rpc_register_player.rpc_id(1, player_name)
	mp_feed_event.emit("🌐 Erfolgreich dem Multiplayer-Raum beigetreten!", Color(0.35, 0.95, 0.65))

func _on_connection_failed() -> void:
	disconnect_session()
	lobby_status_changed.emit("Verbindung fehlgeschlagen — läuft der Host?", false)

func _on_server_disconnected() -> void:
	disconnect_session()
	lobby_status_changed.emit("Verbindung zum Host getrennt.", false)
	mp_feed_event.emit("⚠️ Verbindung zum Host verloren — Solo-Modus aktiv.", Color(1.0, 0.45, 0.35))

# --- RPC Definitions ---

@rpc("any_peer", "reliable")
func _rpc_register_player(p_name: String) -> void:
	if not is_host:
		return
	var sender: int = multiplayer.get_remote_sender_id()
	var col: Color = AVATAR_COLORS[peers_info.size() % AVATAR_COLORS.size()]
	peers_info[sender] = {"name": p_name.substr(0, 16), "color": col, "money": 0, "usbs": 0}
	_rpc_sync_peer_list.rpc(peers_info)
	peer_list_changed.emit(peers_info)
	_rpc_announce_join.rpc(p_name)

@rpc("authority", "call_local", "reliable")
func _rpc_announce_join(p_name: String) -> void:
	mp_feed_event.emit("👷 %s ist der Müllhalde beigetreten!" % p_name, Color(0.45, 0.96, 0.72))

@rpc("authority", "reliable")
func _rpc_sync_peer_list(all_peers: Dictionary) -> void:
	peers_info = all_peers
	peer_list_changed.emit(peers_info)

@rpc("authority", "reliable")
func _rpc_world_snapshot(seed_val: int, removed_trash: PackedInt32Array, collected_usbs: PackedInt32Array, shared_clues: int) -> void:
	GameState.clues_found = maxi(GameState.clues_found, shared_clues)
	remote_seed_received.emit(seed_val, removed_trash, collected_usbs)

@rpc("any_peer", "unreliable_ordered")
func _rpc_player_state(pos: Vector3, yaw: float, tool: int, sucking: bool) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	peer_state_received.emit(sender, pos, yaw, tool, sucking)

@rpc("any_peer", "reliable")
func _rpc_trash_removed(trash_idx: int) -> void:
	remote_trash_removed.emit(trash_idx)

@rpc("any_peer", "reliable")
func _rpc_usb_collected(usb_idx: int, finder_name: String, label: String) -> void:
	remote_usb_collected.emit(usb_idx)
	mp_feed_event.emit("💾 %s hat gefunden: %s" % [finder_name, label], Color(0.55, 0.92, 1.0))

@rpc("any_peer", "unreliable")
func _rpc_smelter_burst(count: int, peer_money: int, peer_usbs: int) -> void:
	var sender: int = multiplayer.get_remote_sender_id()
	if peers_info.has(sender):
		peers_info[sender]["money"] = peer_money
		peers_info[sender]["usbs"] = peer_usbs
		peer_list_changed.emit(peers_info)
	remote_smelter_burst.emit(count)

@rpc("any_peer", "reliable")
func _rpc_clue_shared(new_clues: int, finder_name: String) -> void:
	if new_clues > GameState.clues_found:
		GameState.clues_found = new_clues
		GameState.state_changed.emit()
		mp_feed_event.emit("🔍 %s hat eine Bitcoin-Spur geteilt (%d/3)!" % [finder_name, new_clues], Color(0.22, 0.96, 0.96))

@rpc("any_peer", "reliable")
func _rpc_victory_announced(winner_name: String, play_time: float) -> void:
	remote_victory_announced.emit(winner_name, play_time)
	mp_feed_event.emit("🏆 %s HAT DEN VERLORENEN BITCOIN-STICK GEFUNDEN!!" % winner_name, Color(1.0, 0.88, 0.22))
