class_name VoiceChatManager
extends Node

## Real-time 3D Proximity & Global Voice Chat for Stare Duel 3D:
## - Uses Godot AudioStreamMicrophone + AudioEffectCapture on a muted local bus (zero echo)
## - Encodes mono 16 kHz companded 8-bit packets (~480 B / 30ms -> ultra-low bandwidth over Steam/LAN)
## - Plays remote peers via AudioStreamPlayer3D on their HeadPivot (real 3D proximity!) or 2D in Lobby/Global

const VOICE_RATE: int = 16000
const CHUNK_SAMPLES: int = 480 # 30ms @ 16kHz
const OPEN_MIC_RMS_THRESH: float = 0.016
const INV_LOG_17: float = 0.3529561238647612 # 1.0 / log(17.0)

static var _decode_lut: PackedFloat32Array = PackedFloat32Array()

var match_controller: Node = null
var is_local_transmitting: bool = false
var speaking_peers: Dictionary = {} # peer_id -> remaining indicator seconds

var _mic_bus_idx: int = -1
var _capture: AudioEffectCapture = null
var _mic_player: AudioStreamPlayer = null
var _mic_ready: bool = false
var _sample_accum: PackedFloat32Array = PackedFloat32Array()
var _open_mic_hold: float = 0.0

# peer_id -> { "player": Node, "playback": AudioStreamGeneratorPlayback, "is_3d": bool }
var _peer_streams: Dictionary = {}


func _ready() -> void:
	_ensure_decode_lut()
	NetworkManager.voice_packet_received.connect(_on_voice_packet_received)
	NetworkManager.players_updated.connect(_prune_disconnected_peer_streams)
	GameState.voice_settings_changed.connect(_sync_mic_running)
	if DisplayServer.get_name() != "headless":
		_init_mic_capture()


func _exit_tree() -> void:
	if NetworkManager.voice_packet_received.is_connected(_on_voice_packet_received):
		NetworkManager.voice_packet_received.disconnect(_on_voice_packet_received)
	if NetworkManager.players_updated.is_connected(_prune_disconnected_peer_streams):
		NetworkManager.players_updated.disconnect(_prune_disconnected_peer_streams)
	if GameState.voice_settings_changed.is_connected(_sync_mic_running):
		GameState.voice_settings_changed.disconnect(_sync_mic_running)
	clear_peer_streams()


func _prune_disconnected_peer_streams() -> void:
	for pid in _peer_streams.keys():
		if not NetworkManager.players.has(pid):
			var entry: Dictionary = _peer_streams[pid]
			var pl: Node = entry.get("player", null)
			if pl != null and is_instance_valid(pl):
				if pl.get_parent() != null:
					pl.get_parent().remove_child(pl)
				pl.queue_free()
			_peer_streams.erase(pid)
			speaking_peers.erase(pid)


static func _ensure_decode_lut() -> void:
	if _decode_lut.size() == 256:
		return
	_decode_lut.resize(256)
	for b in range(256):
		var comp := (float(b) / 255.0) * 2.0 - 1.0
		var sgn := -1.0 if comp < 0.0 else 1.0
		_decode_lut[b] = sgn * ((pow(17.0, absf(comp)) - 1.0) / 16.0)


func _init_mic_capture() -> void:
	_mic_bus_idx = AudioServer.get_bus_index(&"MicRecord")
	if _mic_bus_idx == -1:
		_mic_bus_idx = AudioServer.bus_count
		AudioServer.add_bus(_mic_bus_idx)
		AudioServer.set_bus_name(_mic_bus_idx, &"MicRecord")
		AudioServer.set_bus_send(_mic_bus_idx, &"Master")
	# Keep bus unmuted so AudioEffectCapture receives live samples, then attenuate to -80 dB AFTER capture (zero echo!)
	AudioServer.set_bus_mute(_mic_bus_idx, false)

	_capture = null
	var has_silence_amp := false
	for ei in range(AudioServer.get_bus_effect_count(_mic_bus_idx)):
		var eff := AudioServer.get_bus_effect(_mic_bus_idx, ei)
		if eff is AudioEffectCapture:
			_capture = eff as AudioEffectCapture
		elif eff is AudioEffectAmplify:
			has_silence_amp = true
	if _capture == null:
		_capture = AudioEffectCapture.new()
		_capture.buffer_length = 0.25
		AudioServer.add_bus_effect(_mic_bus_idx, _capture, 0)
	if not has_silence_amp:
		var amp := AudioEffectAmplify.new()
		amp.volume_db = -80.0
		AudioServer.add_bus_effect(_mic_bus_idx, amp)

	_mic_player = AudioStreamPlayer.new()
	_mic_player.name = "MicCapturePlayer"
	_mic_player.stream = AudioStreamMicrophone.new()
	_mic_player.bus = &"MicRecord"
	add_child(_mic_player)
	_mic_ready = true
	_sync_mic_running()


func _sync_mic_running() -> void:
	if not _mic_ready or _mic_player == null:
		return
	var want_active := (GameState.voice_mode != 2)
	if want_active and not _mic_player.playing:
		_mic_player.play()
	elif not want_active and _mic_player.playing:
		_mic_player.stop()
		if _capture != null:
			_capture.clear_buffer()


func clear_peer_streams() -> void:
	for pid in _peer_streams.keys():
		var entry: Dictionary = _peer_streams[pid]
		var pl: Node = entry.get("player", null)
		if pl != null and is_instance_valid(pl):
			if pl.get_parent() != null:
				pl.get_parent().remove_child(pl)
			pl.queue_free()
	_peer_streams.clear()
	speaking_peers.clear()


func _process(delta: float) -> void:
	# Decay speaking badges
	for pid in speaking_peers.keys():
		var rem: float = float(speaking_peers[pid]) - delta
		if rem <= 0.0:
			speaking_peers.erase(pid)
		else:
			speaking_peers[pid] = rem

	if not _mic_ready or _capture == null or GameState.voice_mode == 2:
		is_local_transmitting = false
		return

	var connected := (NetworkManager.transport_mode == GameState.TransportMode.STEAM or NetworkManager.transport_mode == GameState.TransportMode.ENET_LOCAL)
	if not connected or NetworkManager.players.size() <= 1:
		is_local_transmitting = false
		if _capture.get_frames_available() > 0:
			_capture.clear_buffer()
		return

	var typing_text := get_viewport() != null and (get_viewport().gui_get_focus_owner() is LineEdit)
	var ptt_down := (not typing_text) and (GameState.voice_mode == 0) and Input.is_action_pressed(&"voice_ptt")
	var open_mic := (GameState.voice_mode == 1)
	if not ptt_down and not open_mic:
		is_local_transmitting = false
		if _capture.get_frames_available() > 0:
			_capture.clear_buffer()
		_sample_accum.clear()
		return

	var avail := _capture.get_frames_available()
	if avail <= 0:
		return
	var frames: PackedVector2Array = _capture.get_buffer(avail)
	var mix_rate := float(maxi(int(AudioServer.get_mix_rate()), 16000))
	var step := mix_rate / float(VOICE_RATE)

	var idx_f: float = 0.0
	var fcount := frames.size()
	while int(idx_f) < fcount:
		var fr := frames[int(idx_f)]
		_sample_accum.append((fr.x + fr.y) * 0.5)
		idx_f += step

	while _sample_accum.size() >= CHUNK_SAMPLES:
		var chunk := _sample_accum.slice(0, CHUNK_SAMPLES)
		_sample_accum = _sample_accum.slice(CHUNK_SAMPLES)

		var rms_sum: float = 0.0
		for s in chunk:
			rms_sum += s * s
		var rms := sqrt(rms_sum / float(CHUNK_SAMPLES))

		if open_mic:
			if rms >= OPEN_MIC_RMS_THRESH:
				_open_mic_hold = 0.25
			else:
				_open_mic_hold = maxf(0.0, _open_mic_hold - 0.03)
			if _open_mic_hold <= 0.0:
				is_local_transmitting = false
				continue

		is_local_transmitting = true
		var encoded := _encode_companded_8bit(chunk)
		NetworkManager.send_voice_packet(encoded)


func _on_voice_packet_received(sender_pid: int, pcm_bytes: PackedByteArray) -> void:
	if GameState.voice_volume <= 0.005 or pcm_bytes.is_empty():
		return
	speaking_peers[sender_pid] = 0.35

	var want_3d := GameState.voice_proximity and (match_controller != null and is_instance_valid(match_controller))
	var target_parent: Node = self
	if want_3d:
		var sp: Dictionary = match_controller.get("spawned_players")
		if sp != null and sp.has(sender_pid) and is_instance_valid(sp[sender_pid]):
			var p_node: Node = sp[sender_pid]
			var hp := p_node.get_node_or_null("HeadPivot")
			target_parent = hp if hp != null else p_node
		else:
			want_3d = false

	var entry: Dictionary = _peer_streams.get(sender_pid, {})
	var pl: Node = entry.get("player", null)
	if pl == null or not is_instance_valid(pl) or bool(entry.get("is_3d", false)) != want_3d or pl.get_parent() != target_parent:
		if pl != null and is_instance_valid(pl):
			if pl.get_parent() != null:
				pl.get_parent().remove_child(pl)
			pl.queue_free()
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = float(VOICE_RATE)
		gen.buffer_length = 0.22
		if want_3d:
			var p3 := AudioStreamPlayer3D.new()
			p3.name = "Voice3D_%d" % sender_pid
			p3.stream = gen
			p3.bus = &"Voice"
			p3.unit_size = 5.5
			p3.max_distance = 36.0
			p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			target_parent.add_child(p3)
			p3.play()
			entry = {"player": p3, "playback": p3.get_stream_playback(), "is_3d": true}
		else:
			var p2 := AudioStreamPlayer.new()
			p2.name = "Voice2D_%d" % sender_pid
			p2.stream = gen
			p2.bus = &"Voice"
			add_child(p2)
			p2.play()
			entry = {"player": p2, "playback": p2.get_stream_playback(), "is_3d": false}
		_peer_streams[sender_pid] = entry

	var pb := entry.get("playback", null) as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var can_push := mini(pb.get_frames_available(), pcm_bytes.size())
	if can_push <= 0:
		return
	var out_frames := PackedVector2Array()
	out_frames.resize(can_push)
	for i in range(can_push):
		var s := _decode_companded_8bit(pcm_bytes[i])
		out_frames[i] = Vector2(s, s)
	pb.push_buffer(out_frames)


static func _encode_companded_8bit(samples: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(samples.size())
	for i in range(samples.size()):
		var x := clampf(samples[i], -1.0, 1.0)
		var sgn := -1.0 if x < 0.0 else 1.0
		var comp := sgn * (log(1.0 + 16.0 * absf(x)) * INV_LOG_17)
		out[i] = clampi(int(round((comp * 0.5 + 0.5) * 255.0)), 0, 255)
	return out


static func _decode_companded_8bit(b: int) -> float:
	if _decode_lut.size() == 256:
		return _decode_lut[b & 255]
	var comp := (float(b) / 255.0) * 2.0 - 1.0
	var sgn := -1.0 if comp < 0.0 else 1.0
	return sgn * ((pow(17.0, absf(comp)) - 1.0) / 16.0)


func get_active_speaker_names() -> Array[String]:
	var out: Array[String] = []
	for pid_var in speaking_peers.keys():
		var pid: int = int(pid_var)
		var pname := str(NetworkManager.players.get(pid, {}).get("name", "Jugador"))
		out.append(pname)
	return out
