extends Node

signal players_updated
signal settings_updated
signal status_message(text: String)
signal connection_succeeded
signal connection_failed(reason: String)
signal match_start_requested
signal return_to_lobby_requested
signal steam_lobby_ready(lobby_id: int)
signal steam_invite_received(inviter_name: String, lobby_id: int)
signal chat_message_received(sender_name: String, text: String, col: Color)
signal voice_packet_received(sender_pid: int, pcm_bytes: PackedByteArray)
signal pings_updated

const DEFAULT_PORT: int = 7777
const STEAM_TEST_APP_ID: int = 480 # Spacewar AppID for testing GodotSteam

var transport_mode: int = GameState.TransportMode.NONE
var local_player_name: String = "Jugador"
var local_shooter_skin: int = 0
var local_entity_skin: int = 0
var local_glove_skin: int = 0
var local_knife_skin: int = 0

# peer_id (int) -> { "name": String, "steam_id": int, "score": int, "role": int, "shooter_skin": int, "entity_skin": int, "glove_skin": int }
var players: Dictionary = {}
# peer_id (int) -> RTT ping in ms (0 for host / bots)
var player_pings: Dictionary = {}
# peer_id (int) -> { "kills": int, "headshots": int, "freezes": int, "max_bhop": int, "survive_sec": float, "deaths": int }
var match_stats: Dictionary = {}
var _ping_send_accum: float = 0.0
var _ping_bcast_accum: float = 0.0

# Steam runtime bridge (zero compile errors even when GodotSteam GDExtension is not yet installed)
var steam_available: bool = false
var steam_peer_available: bool = false
var steam_initialized: bool = false
var steam_id: int = 0
var steam_lobby_id: int = 0
var _steam_singleton: Object = null


func _ready() -> void:
	local_player_name = "Player_%d" % (randi() % 900 + 100)
	local_shooter_skin = clampi(GameState.saved_shooter_skin, 0, CharacterCatalog.SHOOTER_SKINS.size() - 1)
	local_entity_skin = clampi(GameState.saved_entity_skin, 0, CharacterCatalog.ENTITY_SKINS.size() - 1)
	local_glove_skin = clampi(GameState.saved_glove_skin, 0, CharacterCatalog.GLOVE_SKINS.size() - 1)
	local_knife_skin = clampi(GameState.knife_skin_id, 0, GameState.KNIFE_SKINS.size() - 1)
	_detect_and_init_steam()

	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	if steam_initialized and _steam_singleton != null:
		_steam_singleton.call("run_callbacks")
	if multiplayer.multiplayer_peer != null and transport_mode != GameState.TransportMode.NONE and transport_mode != GameState.TransportMode.SOLO_PRACTICE:
		if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			if is_host():
				_ping_bcast_accum += delta
				if _ping_bcast_accum >= 1.8:
					_ping_bcast_accum = 0.0
					player_pings[1] = 0
					_rpc_sync_pings.rpc(player_pings)
			else:
				_ping_send_accum += delta
				if _ping_send_accum >= 1.5:
					_ping_send_accum = 0.0
					_rpc_ping_req.rpc_id(1, Time.get_ticks_msec())


func _detect_and_init_steam() -> void:
	steam_available = Engine.has_singleton("Steam")
	steam_peer_available = ClassDB.class_exists(&"SteamMultiplayerPeer")

	if not steam_available:
		return

	_steam_singleton = Engine.get_singleton("Steam")
	if _steam_singleton == null:
		steam_available = false
		return

	var init_result: Variant
	if _steam_singleton.has_method("steamInitEx"):
		init_result = _steam_singleton.call("steamInitEx", STEAM_TEST_APP_ID, false)
	elif _steam_singleton.has_method("steamInit"):
		init_result = _steam_singleton.call("steamInit", STEAM_TEST_APP_ID)
	else:
		return

	var init_ok: bool = false
	if init_result is Dictionary:
		var status_code: int = int(init_result.get("status", -1))
		# GodotSteam steamInitEx: 0 == OK; steamInit legacy: 1 == OK
		init_ok = (status_code == 0 or status_code == 1)
	elif init_result is bool:
		init_ok = init_result

	if not init_ok:
		status_message.emit("Steam detectado, pero no se pudo inicializar. ¿Está abierto el cliente de Steam?")
		return

	steam_initialized = true
	if _steam_singleton.has_method("initRelayNetworkAccess"):
		_steam_singleton.call("initRelayNetworkAccess")
	steam_id = int(_steam_singleton.call("getSteamID"))
	var persona_name: String = str(_steam_singleton.call("getPersonaName"))
	if not persona_name.is_empty():
		local_player_name = persona_name

	if _steam_singleton.has_signal("lobby_created"):
		_steam_singleton.connect("lobby_created", Callable(self, "_on_steam_lobby_created"))
	if _steam_singleton.has_signal("lobby_joined"):
		_steam_singleton.connect("lobby_joined", Callable(self, "_on_steam_lobby_joined"))
	if _steam_singleton.has_signal("join_requested"):
		_steam_singleton.connect("join_requested", Callable(self, "_on_steam_join_requested"))
	if _steam_singleton.has_signal("lobby_invite"):
		_steam_singleton.connect("lobby_invite", Callable(self, "_on_steam_lobby_invite"))

	# Auto-join if launched from a Steam friend invite (+connect_lobby <lobby_id>)
	call_deferred("_check_steam_cmdline_invite")


func _check_steam_cmdline_invite() -> void:
	if not is_steam_ready():
		return
	var args := OS.get_cmdline_args()
	for i in range(args.size() - 1):
		if args[i] == "+connect_lobby":
			var raw_id := str(args[i + 1]).strip_edges()
			if raw_id.is_valid_int():
				join_steam(local_player_name, int(raw_id))
				return


func is_steam_ready() -> bool:
	return steam_available and steam_peer_available and steam_initialized


func get_steam_status_text() -> String:
	if is_steam_ready():
		return "Steam conectado (%s)" % local_player_name
	if not steam_available or not steam_peer_available:
		return "GodotSteam no instalado aún (usa LAN/Local o instala GodotSteam desde AssetLib)"
	return "GodotSteam instalado, pero abre Steam en tu PC para conectarte"


# ==============================================================================
# SOLO PRACTICE (1 player local for testing bhop & shooting)
# ==============================================================================
func start_solo_practice(player_name: String, map_id: int = -1) -> void:
	disconnect_session()
	local_player_name = _clean_name(player_name)
	if map_id >= 0:
		GameState.selected_map_id = clampi(map_id, 0, ArenaBuilder.MAPS.size() - 1)

	# Use OfflineMultiplayerPeer for Solo Practice: zero UDP socket overhead, never conflicts with port 7777!
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	transport_mode = GameState.TransportMode.SOLO_PRACTICE
	players.clear()
	players[1] = _make_player_entry(local_player_name, steam_id)
	players_updated.emit()
	connection_succeeded.emit()
	match_start_requested.emit()


# ==============================================================================
# LAN / ENET MULTIPLAYER (Great for testing 3 local instances or Radmin/ZeroTier)
# ==============================================================================
func host_enet(player_name: String, port: int = DEFAULT_PORT) -> void:
	disconnect_session()
	local_player_name = _clean_name(player_name)

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, GameState.MAX_PLAYERS)
	if err != OK:
		connection_failed.emit("No se pudo crear servidor ENet en puerto %d (error %d)" % [port, err])
		return

	multiplayer.multiplayer_peer = peer
	transport_mode = GameState.TransportMode.ENET_LOCAL
	players.clear()
	players[1] = _make_player_entry(local_player_name, steam_id)
	players_updated.emit()
	status_message.emit("Sala LAN creada en puerto %d. Esperando jugadores (1/%d)..." % [port, GameState.MAX_PLAYERS])
	connection_succeeded.emit()


func join_enet(player_name: String, ip: String, port: int = DEFAULT_PORT) -> void:
	disconnect_session()
	local_player_name = _clean_name(player_name)

	var target_ip := ip.strip_edges()
	if target_ip.is_empty():
		target_ip = "127.0.0.1"

	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(target_ip, port)
	if err != OK:
		connection_failed.emit("Error al conectar a %s:%d (error %d)" % [target_ip, port, err])
		return

	multiplayer.multiplayer_peer = peer
	transport_mode = GameState.TransportMode.ENET_LOCAL
	status_message.emit("Conectando a %s:%d..." % [target_ip, port])


# ==============================================================================
# STEAM MULTIPLAYER (GodotSteam + SteamMultiplayerPeer)
# ==============================================================================
func host_steam(player_name: String) -> void:
	if not is_steam_ready():
		connection_failed.emit(get_steam_status_text())
		return

	disconnect_session()
	local_player_name = _clean_name(player_name)
	transport_mode = GameState.TransportMode.STEAM
	status_message.emit("Creando lobby en Steam...")
	# LOBBY_TYPE_PUBLIC = 2 (allows both friend invites & lobby ID joins)
	_steam_singleton.call("createLobby", 2, GameState.MAX_PLAYERS)


func join_steam(player_name: String, target_lobby_id: int) -> void:
	if not is_steam_ready():
		connection_failed.emit(get_steam_status_text())
		return

	disconnect_session()
	local_player_name = _clean_name(player_name)
	transport_mode = GameState.TransportMode.STEAM
	status_message.emit("Uniéndose al lobby Steam %d..." % target_lobby_id)
	_steam_singleton.call("joinLobby", target_lobby_id)


func is_steam_overlay_enabled() -> bool:
	if not is_steam_ready() or _steam_singleton == null:
		return false
	if _steam_singleton.has_method("isOverlayEnabled"):
		return bool(_steam_singleton.call("isOverlayEnabled"))
	return false


func open_steam_invite_overlay() -> bool:
	if not is_steam_ready() or steam_lobby_id == 0 or _steam_singleton == null:
		return false
	if not is_steam_overlay_enabled():
		status_message.emit("Overlay de Steam desactivado (ejecuta el juego desde Steam para activarlo). Usa la lista integrada de amigos.")
		return false
	_steam_singleton.call("activateGameOverlayInviteDialog", steam_lobby_id)
	return true


func get_steam_friends_list() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not is_steam_ready() or _steam_singleton == null:
		return result
	if not _steam_singleton.has_method("getFriendCount") or not _steam_singleton.has_method("getFriendByIndex"):
		return result

	# FRIEND_FLAG_IMMEDIATE = 4 (regular Steam friends)
	var count: int = int(_steam_singleton.call("getFriendCount", 4))
	var has_game_fn: bool = _steam_singleton.has_method("getFriendGamePlayed")
	for i in range(count):
		var fid: int = int(_steam_singleton.call("getFriendByIndex", i, 4))
		if fid == 0 or fid == steam_id:
			continue
		var fname: String = str(_steam_singleton.call("getFriendPersonaName", fid)).strip_edges()
		if fname.is_empty():
			fname = "Steam_%d" % (fid % 10000)
		var state: int = int(_steam_singleton.call("getFriendPersonaState", fid))
		var playing_same_game: bool = false
		var playing_other_game: bool = false
		if has_game_fn and state > 0:
			var ginfo: Variant = _steam_singleton.call("getFriendGamePlayed", fid)
			if ginfo is Dictionary:
				var gid: int = int(ginfo.get("id", 0))
				if gid == STEAM_TEST_APP_ID:
					playing_same_game = true
				elif gid > 0:
					playing_other_game = true
		var sort_rank: int = 3
		if playing_same_game:
			sort_rank = 0
		elif state == 1 or state == 6:
			sort_rank = 1
		elif state > 0:
			sort_rank = 2
		result.append({
			"id": fid,
			"name": fname,
			"state": state,
			"online": state > 0,
			"playing_same": playing_same_game,
			"playing_other": playing_other_game,
			"sort_rank": sort_rank,
		})

	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: int = int(a["sort_rank"])
		var rb: int = int(b["sort_rank"])
		if ra != rb:
			return ra < rb
		return str(a["name"]).to_lower() < str(b["name"]).to_lower()
	)
	return result


func invite_steam_friend(friend_steam_id: int, friend_name: String = "") -> bool:
	if not is_steam_ready() or steam_lobby_id == 0 or _steam_singleton == null:
		status_message.emit("Crea primero una sala de Steam para poder invitar amigos.")
		return false
	if not _steam_singleton.has_method("inviteUserToLobby"):
		status_message.emit("Tu versión de GodotSteam no soporta invitaciones directas.")
		return false
	var ok: bool = bool(_steam_singleton.call("inviteUserToLobby", steam_lobby_id, friend_steam_id))
	var display_name: String = friend_name if not friend_name.is_empty() else str(friend_steam_id)
	if ok:
		status_message.emit("Invitación enviada por chat de Steam a %s." % display_name)
	else:
		status_message.emit("No se pudo enviar la invitación a %s." % display_name)
	return ok


func _on_steam_lobby_created(connect_result: int, created_lobby_id: int) -> void:
	if transport_mode != GameState.TransportMode.STEAM:
		if connect_result == 1 and _steam_singleton != null:
			_steam_singleton.call("leaveLobby", created_lobby_id)
		return
	if connect_result != 1:
		connection_failed.emit("Steam no pudo crear el lobby (código %d)." % connect_result)
		disconnect_session()
		return

	steam_lobby_id = created_lobby_id
	_steam_singleton.call("setLobbyData", steam_lobby_id, "name", "%s's Stare Duel" % local_player_name)
	_steam_singleton.call("setLobbyJoinable", steam_lobby_id, true)

	var peer: MultiplayerPeer = ClassDB.instantiate(&"SteamMultiplayerPeer")
	if peer == null:
		connection_failed.emit("No se pudo instanciar SteamMultiplayerPeer.")
		disconnect_session()
		return
	peer.set("server_relay", true)
	peer.set("no_nagle", true)
	peer.set("no_delay", true)

	var err: int = int(peer.call("create_host", 0))
	if err != OK:
		connection_failed.emit("Error al iniciar SteamMultiplayerPeer host (%d)." % err)
		disconnect_session()
		return

	multiplayer.multiplayer_peer = peer
	players.clear()
	players[1] = _make_player_entry(local_player_name, steam_id)
	players_updated.emit()
	steam_lobby_ready.emit(steam_lobby_id)
	status_message.emit("Lobby Steam listo! ID: %d (usa 'Invitar Amigos' o comparte el ID)" % steam_lobby_id)
	connection_succeeded.emit()


func _on_steam_lobby_joined(joined_lobby_id: int, _permissions: int, _locked: bool, response: int) -> void:
	if transport_mode != GameState.TransportMode.STEAM:
		if steam_initialized and _steam_singleton != null and joined_lobby_id != 0:
			_steam_singleton.call("leaveLobby", joined_lobby_id)
		return
	if response != 1:
		connection_failed.emit("No se pudo entrar al lobby de Steam (código %d)." % response)
		disconnect_session()
		return

	steam_lobby_id = joined_lobby_id
	var owner_steam_id: int = int(_steam_singleton.call("getLobbyOwner", steam_lobby_id))
	if owner_steam_id == steam_id:
		return # We are the host, already initialized

	var peer: MultiplayerPeer = ClassDB.instantiate(&"SteamMultiplayerPeer")
	if peer == null:
		connection_failed.emit("No se pudo instanciar SteamMultiplayerPeer cliente.")
		disconnect_session()
		return
	peer.set("server_relay", true)
	peer.set("no_nagle", true)
	peer.set("no_delay", true)

	var err: int = int(peer.call("create_client", owner_steam_id, 0))
	if err != OK:
		connection_failed.emit("Error al conectar con el host Steam (%d)." % err)
		disconnect_session()
		return

	multiplayer.multiplayer_peer = peer
	steam_lobby_ready.emit(steam_lobby_id)
	status_message.emit("Conectado al lobby Steam %d..." % steam_lobby_id)


func _on_steam_join_requested(joined_lobby_id: int, _friend_steam_id: int) -> void:
	join_steam(local_player_name, joined_lobby_id)


func _on_steam_lobby_invite(inviter_steam_id: int, invited_lobby_id: int, _game_id: int) -> void:
	if invited_lobby_id == 0 or invited_lobby_id == steam_lobby_id:
		return
	var inviter_name: String = "Un amigo de Steam"
	if _steam_singleton != null and _steam_singleton.has_method("getFriendPersonaName"):
		var raw_name: String = str(_steam_singleton.call("getFriendPersonaName", inviter_steam_id)).strip_edges()
		if not raw_name.is_empty():
			inviter_name = raw_name
	status_message.emit("¡%s te ha invitado a su sala de Steam!" % inviter_name)
	steam_invite_received.emit(inviter_name, invited_lobby_id)


# ==============================================================================
# SESSION MANAGEMENT & MULTIPLAYER CALLBACKS
# ==============================================================================
func disconnect_session() -> void:
	if steam_initialized and steam_lobby_id != 0 and _steam_singleton != null:
		_steam_singleton.call("leaveLobby", steam_lobby_id)
	steam_lobby_id = 0

	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null

	players.clear()
	player_pings.clear()
	match_stats.clear()
	transport_mode = GameState.TransportMode.NONE
	GameState.current_phase = GameState.MatchPhase.LOBBY
	players_updated.emit()


func is_host() -> bool:
	return multiplayer.multiplayer_peer != null and multiplayer.is_server()


func _on_peer_connected(peer_id: int) -> void:
	if is_host():
		if GameState.current_phase != GameState.MatchPhase.LOBBY:
			status_message.emit("Partida en curso, rechazando conexión tardía (%d)." % peer_id)
			multiplayer.multiplayer_peer.disconnect_peer(peer_id)
			return
		if players.size() >= GameState.MAX_PLAYERS:
			status_message.emit("Sala llena, rechazando jugador %d." % peer_id)
			multiplayer.multiplayer_peer.disconnect_peer(peer_id)
			return
		# Wait for client to send its display name via _rpc_register_player
		status_message.emit("Jugador conectándose (ID %d)..." % peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	player_pings.erase(peer_id)
	if players.has(peer_id):
		var left_name: String = str(players[peer_id].get("name", "Jugador"))
		players.erase(peer_id)
		if GameState.chosen_entity_peer_id == peer_id:
			GameState.chosen_entity_peer_id = 0
		status_message.emit("%s salió de la partida." % left_name)
		if is_host():
			_sync_lobby_state_to_all()
		else:
			players_updated.emit()


func _on_connected_to_server() -> void:
	status_message.emit("Conectado a la sala!")
	_rpc_register_player.rpc_id(1, local_player_name, steam_id, local_shooter_skin, local_entity_skin, local_glove_skin, local_knife_skin)
	connection_succeeded.emit()


func _on_connection_failed() -> void:
	disconnect_session()
	connection_failed.emit("No se pudo conectar con el host.")


func _on_server_disconnected() -> void:
	disconnect_session()
	connection_failed.emit("El host cerró la partida.")
	return_to_lobby_requested.emit()


@rpc("any_peer", "reliable")
func _rpc_register_player(player_name: String, player_steam_id: int, shooter_skin: int, entity_skin: int, glove_skin: int, knife_skin: int = 0) -> void:
	if not is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if not players.has(sender_id):
		if GameState.current_phase != GameState.MatchPhase.LOBBY or players.size() >= GameState.MAX_PLAYERS:
			if multiplayer.multiplayer_peer != null:
				multiplayer.multiplayer_peer.disconnect_peer(sender_id)
			return
	players[sender_id] = _make_player_entry(_clean_name(player_name), player_steam_id, shooter_skin, entity_skin, glove_skin, knife_skin)
	_sync_lobby_state_to_all()


func set_local_knife_skin(knife_skin: int) -> void:
	local_knife_skin = clampi(knife_skin, 0, GameState.KNIFE_SKINS.size() - 1)
	GameState.knife_skin_id = local_knife_skin
	GameState.save_user_settings()
	if multiplayer.multiplayer_peer == null:
		return
	if is_host():
		if players.has(1):
			players[1]["knife_skin"] = local_knife_skin
			_sync_lobby_state_to_all()
	else:
		_rpc_update_knife_skin.rpc_id(1, local_knife_skin)


@rpc("any_peer", "reliable")
func _rpc_update_knife_skin(knife_skin: int) -> void:
	if not is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if players.has(sender_id):
		players[sender_id]["knife_skin"] = clampi(knife_skin, 0, GameState.KNIFE_SKINS.size() - 1)
		_sync_lobby_state_to_all()


func set_local_character_skins(shooter_skin: int, entity_skin: int, glove_skin: int) -> void:
	local_shooter_skin = clampi(shooter_skin, 0, CharacterCatalog.SHOOTER_SKINS.size() - 1)
	local_entity_skin = clampi(entity_skin, 0, CharacterCatalog.ENTITY_SKINS.size() - 1)
	local_glove_skin = clampi(glove_skin, 0, CharacterCatalog.GLOVE_SKINS.size() - 1)
	GameState.saved_shooter_skin = local_shooter_skin
	GameState.saved_entity_skin = local_entity_skin
	GameState.saved_glove_skin = local_glove_skin
	GameState.save_user_settings()
	if multiplayer.multiplayer_peer == null:
		return
	if is_host():
		if players.has(1):
			players[1]["shooter_skin"] = local_shooter_skin
			players[1]["entity_skin"] = local_entity_skin
			players[1]["glove_skin"] = local_glove_skin
			_sync_lobby_state_to_all()
	else:
		_rpc_update_player_skins.rpc_id(1, local_shooter_skin, local_entity_skin, local_glove_skin)


@rpc("any_peer", "reliable")
func _rpc_update_player_skins(shooter_skin: int, entity_skin: int, glove_skin: int) -> void:
	if not is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if players.has(sender_id):
		players[sender_id]["shooter_skin"] = clampi(shooter_skin, 0, CharacterCatalog.SHOOTER_SKINS.size() - 1)
		players[sender_id]["entity_skin"] = clampi(entity_skin, 0, CharacterCatalog.ENTITY_SKINS.size() - 1)
		players[sender_id]["glove_skin"] = clampi(glove_skin, 0, CharacterCatalog.GLOVE_SKINS.size() - 1)
		_sync_lobby_state_to_all()


func host_update_settings(rounds_to_win: int, entity_mode: int, chosen_entity_id: int, map_id: int = -1, mode_id: int = -1, round_duration: int = -1, gaze_mode: int = -1, match_opts: Dictionary = {}) -> void:
	if not is_host():
		return
	GameState.rounds_to_win = clampi(rounds_to_win, 1, 30)
	GameState.entity_select_mode = entity_mode
	GameState.chosen_entity_peer_id = chosen_entity_id
	if map_id >= 0:
		GameState.selected_map_id = clampi(map_id, 0, ArenaBuilder.MAPS.size() - 1)
	if mode_id >= 0:
		GameState.game_mode = clampi(mode_id, 0, GameState.MODE_NAMES.size() - 1)
	if round_duration >= 15:
		GameState.round_duration_seconds = clampi(round_duration, 15, 300)
	if gaze_mode >= 0:
		GameState.entity_gaze_mode = clampi(gaze_mode, 0, 3)
	if not match_opts.is_empty():
		GameState.apply_match_options_dict(match_opts)
	_sync_lobby_state_to_all()


func host_start_match() -> void:
	if not is_host():
		return
	var total_participants := players.size() + GameState.bot_fill_count
	if total_participants < 2 and transport_mode != GameState.TransportMode.SOLO_PRACTICE:
		status_message.emit("Se necesitan al menos 2 jugadores (o activa Bots IA) para iniciar.")
		return
	for pid in players.keys():
		players[pid]["score"] = 0
	reset_match_stats()
	if steam_initialized and steam_lobby_id != 0 and _steam_singleton != null and _steam_singleton.has_method("setLobbyJoinable"):
		_steam_singleton.call("setLobbyJoinable", steam_lobby_id, false)
	_sync_lobby_state_to_all()
	_rpc_start_match.rpc()


func reset_match_stats() -> void:
	match_stats.clear()
	for pid in players.keys():
		ensure_stat_entry(int(pid))


func ensure_stat_entry(pid: int) -> Dictionary:
	if not match_stats.has(pid):
		match_stats[pid] = {
			"kills": 0,
			"headshots": 0,
			"freezes": 0,
			"max_bhop": 0,
			"survive_sec": 0.0,
			"deaths": 0,
		}
	return match_stats[pid]


func record_stat_add(pid: int, key: String, delta_val: float = 1.0) -> void:
	var st := ensure_stat_entry(pid)
	if key == "survive_sec":
		st[key] = float(st.get(key, 0.0)) + delta_val
	else:
		st[key] = int(st.get(key, 0)) + int(round(delta_val))


func report_local_max_bhop(speed_u: int) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	var local_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	var st := ensure_stat_entry(local_id)
	if speed_u <= int(st.get("max_bhop", 0)):
		return
	st["max_bhop"] = speed_u
	if not is_host():
		_rpc_report_max_bhop.rpc_id(1, speed_u)


func report_peer_max_bhop(pid: int, speed_u: int) -> void:
	if not is_host():
		return
	var st := ensure_stat_entry(pid)
	if speed_u > int(st.get("max_bhop", 0)):
		st["max_bhop"] = clampi(speed_u, 0, 2000)


@rpc("any_peer", "unreliable")
func _rpc_report_max_bhop(speed_u: int) -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var st := ensure_stat_entry(sender_id)
	if speed_u > int(st.get("max_bhop", 0)):
		st["max_bhop"] = clampi(speed_u, 0, 2000)


# ==============================================================================
# REAL PING (ms), TEXT CHAT & 3D PROXIMITY VOICE RELAY
# ==============================================================================
@rpc("any_peer", "unreliable")
func _rpc_ping_req(client_ts: int) -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	_rpc_ping_ack.rpc_id(sender_id, client_ts)


@rpc("authority", "unreliable")
func _rpc_ping_ack(client_ts: int) -> void:
	var rtt := clampi(Time.get_ticks_msec() - client_ts, 1, 999)
	var my_id := multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1
	player_pings[my_id] = rtt
	_rpc_report_ping.rpc_id(1, rtt)


@rpc("any_peer", "unreliable")
func _rpc_report_ping(rtt_ms: int) -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	player_pings[sender_id] = clampi(rtt_ms, 1, 999)


@rpc("authority", "call_local", "unreliable")
func _rpc_sync_pings(synced: Dictionary) -> void:
	player_pings = synced.duplicate()
	pings_updated.emit()


func get_player_ping(pid: int) -> int:
	return int(player_pings.get(pid, 0))


func send_chat_message(text: String) -> void:
	var clean := text.strip_edges().substr(0, 140)
	if clean.is_empty():
		return
	if multiplayer.multiplayer_peer == null or transport_mode == GameState.TransportMode.SOLO_PRACTICE:
		chat_message_received.emit(local_player_name, clean, Color(0.55, 0.92, 1.0))
		return
	if is_host():
		_rpc_broadcast_chat.rpc(1, local_player_name, clean)
	else:
		_rpc_client_send_chat.rpc_id(1, clean)


@rpc("any_peer", "reliable")
func _rpc_client_send_chat(text: String) -> void:
	if not is_host():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var sname: String = str(players.get(sender_id, {}).get("name", "Jugador"))
	var clean := text.strip_edges().substr(0, 140)
	if not clean.is_empty():
		_rpc_broadcast_chat.rpc(sender_id, sname, clean)


@rpc("authority", "call_local", "reliable")
func _rpc_broadcast_chat(sender_id: int, sender_name: String, text: String) -> void:
	var role_i: int = int(players.get(sender_id, {}).get("role", 0))
	var col := Color(1.0, 0.42, 0.48) if role_i == GameState.Role.ENTITY else Color(0.55, 0.92, 1.0)
	chat_message_received.emit(sender_name, text, col)


func send_voice_packet(pcm_bytes: PackedByteArray) -> void:
	if pcm_bytes.is_empty() or multiplayer.multiplayer_peer == null:
		return
	if transport_mode == GameState.TransportMode.NONE or transport_mode == GameState.TransportMode.SOLO_PRACTICE:
		return
	if is_host():
		for other_pid in multiplayer.get_peers():
			_rpc_host_relay_voice.rpc_id(other_pid, 1, pcm_bytes)
	else:
		_rpc_client_send_voice.rpc_id(1, pcm_bytes)


@rpc("any_peer", "unreliable")
func _rpc_client_send_voice(pcm_bytes: PackedByteArray) -> void:
	if not is_host() or pcm_bytes.is_empty() or pcm_bytes.size() > 8192:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	voice_packet_received.emit(sender_id, pcm_bytes)
	for other_pid in multiplayer.get_peers():
		if other_pid != sender_id:
			_rpc_host_relay_voice.rpc_id(other_pid, sender_id, pcm_bytes)


@rpc("authority", "call_remote", "unreliable")
func _rpc_host_relay_voice(sender_pid: int, pcm_bytes: PackedByteArray) -> void:
	if pcm_bytes.is_empty():
		return
	voice_packet_received.emit(sender_pid, pcm_bytes)


func host_return_to_lobby() -> void:
	if not is_host():
		return
	if steam_initialized and steam_lobby_id != 0 and _steam_singleton != null and _steam_singleton.has_method("setLobbyJoinable"):
		_steam_singleton.call("setLobbyJoinable", steam_lobby_id, true)
	_rpc_return_to_lobby.rpc()


func _sync_lobby_state_to_all() -> void:
	if not is_host():
		return
	_rpc_receive_lobby_state.rpc(
		players,
		GameState.rounds_to_win,
		GameState.entity_select_mode,
		GameState.chosen_entity_peer_id,
		GameState.selected_map_id,
		GameState.game_mode,
		GameState.round_duration_seconds,
		GameState.entity_gaze_mode,
		GameState.get_match_options_dict()
	)


@rpc("authority", "call_local", "reliable")
func _rpc_receive_lobby_state(
	synced_players: Dictionary,
	synced_rounds_to_win: int,
	synced_entity_mode: int,
	synced_chosen_entity: int,
	synced_map_id: int,
	synced_game_mode: int = 0,
	synced_round_duration: int = 90,
	synced_gaze_mode: int = 0,
	synced_match_opts: Dictionary = {}
) -> void:
	players = synced_players.duplicate(true)
	GameState.rounds_to_win = synced_rounds_to_win
	GameState.entity_select_mode = synced_entity_mode
	GameState.chosen_entity_peer_id = synced_chosen_entity
	GameState.selected_map_id = synced_map_id
	GameState.game_mode = synced_game_mode
	GameState.round_duration_seconds = clampi(synced_round_duration, 15, 300)
	GameState.entity_gaze_mode = clampi(synced_gaze_mode, 0, 3)
	if not synced_match_opts.is_empty():
		GameState.apply_match_options_dict(synced_match_opts)
	players_updated.emit()
	settings_updated.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_start_match() -> void:
	match_start_requested.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_return_to_lobby() -> void:
	GameState.current_phase = GameState.MatchPhase.LOBBY
	return_to_lobby_requested.emit()


func _make_player_entry(p_name: String, p_steam_id: int, p_shooter_skin: int = -1, p_entity_skin: int = -1, p_glove_skin: int = -1, p_knife_skin: int = -1) -> Dictionary:
	return {
		"name": p_name,
		"steam_id": p_steam_id,
		"score": 0,
		"role": GameState.Role.SHOOTER,
		"shooter_skin": local_shooter_skin if p_shooter_skin < 0 else p_shooter_skin,
		"entity_skin": local_entity_skin if p_entity_skin < 0 else p_entity_skin,
		"glove_skin": local_glove_skin if p_glove_skin < 0 else p_glove_skin,
		"knife_skin": local_knife_skin if p_knife_skin < 0 else p_knife_skin,
	}


func _clean_name(raw_name: String) -> String:
	var cleaned := raw_name.strip_edges()
	if cleaned.is_empty():
		return "Jugador"
	return cleaned.substr(0, 18)
