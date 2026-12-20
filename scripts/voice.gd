class_name Voice
extends Node
## Proximity voice chat: you hear the others from where they stand, so only those near you.
## With Steam, voice is recorded and compressed by Steam itself; without it (LAN or direct IP),
## the microphone is captured here, sent as 16 kHz mu-law, and played back the same way.
## Each voice plays from a 3D speaker on that picker's head while out on the meadow, and plainly
## (not placed) in the lobby and on the end screen.

const RATE := 16000
const FRAME := 640                    # 40 ms of voice per packet without Steam
const HEAR_R := 20.0                  # nobody further away than this can be heard
const OPEN_GATE := 0.018              # open mic: how loud before it starts sending
const CODEC_ULAW := 0
const CODEC_STEAM := 1

var mode := "open"                    # "open", "ptt" (hold V) or "off"
var talking := false                  # we are sending right now
var level := 0.0                      # our own mic level, 0..1, for the HUD
var heard := {}                       # peer -> seconds since their last voice packet
var peer_level := {}                  # peer -> how loud their last voice packets were, 0..1
var anchor_for: Callable              # peer -> Node3D to speak from (or null), given by main
var spatial := false                  # true while on the meadow
var test_tone := false                # test runs: send a hummed tone instead of the microphone
var rx_packets := 0                   # test runs: what arrived
var rx_rms := 0.0
var _tone_t := 0.0

var _steam: Object
var _steam_rate := 24000
var _decomp_args := 3
var _mic: AudioStreamPlayer
var _cap: AudioEffectCapture
var _src_rate := 44100.0
var _acc := PackedFloat32Array()
var _phase := 0.0
var _prev := 0.0
var _hang := 0.0
var _peers := {}                      # peer -> {"p3", "p2", "g3", "g2", "rate"}
var _ulaw_dec := PackedFloat32Array()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ulaw_dec.resize(256)
	for i in 256:
		_ulaw_dec[i] = _ulaw_to_lin(i)
	Net.voice.connect(_on_voice)
	Net.roster_changed.connect(_prune)

## Starts listening to the microphone (called when a team session starts).
func start() -> void:
	mode = String(Game.settings.get("voice", "open"))
	if Net.steam and _steam == null:
		_steam = Net.steam
		if _steam.has_method("getVoiceOptimalSampleRate"):
			_steam_rate = int(_steam.call("getVoiceOptimalSampleRate"))
		_steam_rate = clampi(_steam_rate, 11025, 48000)
		for m in _steam.get_method_list():
			if m.name == "decompressVoice":
				_decomp_args = (m.args as Array).size()
		_steam.call("startVoiceRecording")
		return
	if _mic == null and _steam == null:
		var idx := AudioServer.get_bus_index("Mic")
		if idx < 0:
			idx = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, "Mic")
			AudioServer.set_bus_mute(idx, true)      # never hear yourself
			_cap = AudioEffectCapture.new()
			_cap.buffer_length = 0.5
			AudioServer.add_bus_effect(idx, _cap)
		_mic = AudioStreamPlayer.new()
		_mic.stream = AudioStreamMicrophone.new()
		_mic.bus = "Mic"
		add_child(_mic)
		_mic.play()
		_src_rate = AudioServer.get_mix_rate()

func stop() -> void:
	if _steam:
		_steam.call("stopVoiceRecording")
		_steam = null
	if _mic:
		_mic.queue_free()
		_mic = null
	if _cap:
		_cap.clear_buffer()
	for id in _peers.keys():
		_drop_peer(id)
	talking = false
	level = 0.0
	heard.clear()

func _process(dt: float) -> void:
	for id in heard.keys():
		heard[id] = float(heard[id]) + dt
		if float(heard[id]) > 0.12:
			peer_level[id] = move_toward(float(peer_level.get(id, 0.0)), 0.0, dt * 5.0)
	mode = String(Game.settings.get("voice", "open"))
	if not Net.is_online() or mode == "off":
		talking = false
		level = move_toward(level, 0.0, dt * 4.0)
		if _cap:
			_cap.clear_buffer()
		return
	var ptt := Input.is_action_pressed("talk")
	if _steam:
		_steam_send(ptt)
	elif _cap or test_tone:
		_mic_send(dt, ptt)
	_place_speakers()

# --- sending ------------------------------------------------------------------------------------

func _steam_send(ptt: bool) -> void:
	var r = _steam.call("getVoice")
	if typeof(r) != TYPE_DICTIONARY:
		return
	var buf: PackedByteArray = r.get("buffer", PackedByteArray())
	var n := int(r.get("written", buf.size()))
	var has := n > 0 and buf.size() > 0
	talking = has and (mode == "open" or ptt)
	level = 0.6 if talking else move_toward(level, 0.0, 0.1)
	if talking:
		var out := PackedByteArray([CODEC_STEAM])
		out.append_array(buf.slice(0, n))
		Net.send_voice(out)

func _mic_send(dt: float, ptt: bool) -> void:
	if test_tone:
		for i in int(dt * RATE):
			_tone_t += 1.0 / RATE
			_acc.append(0.3 * sin(TAU * 220.0 * _tone_t) * (0.6 + 0.4 * sin(TAU * 3.0 * _tone_t)))
	var n := _cap.get_frames_available() if _cap and not test_tone else 0
	if n > 0:
		var buf := _cap.get_buffer(n)
		# to mono, then down to 16 kHz with a little smoothing against aliasing
		var step := _src_rate / RATE
		for f in buf:
			var s := (f.x + f.y) * 0.5
			_prev += (s - _prev) * 0.45
			_phase += 1.0
			if _phase >= step:
				_phase -= step
				_acc.append(_prev)
	_hang -= dt
	while _acc.size() >= FRAME:
		var frame := _acc.slice(0, FRAME)
		_acc = _acc.slice(FRAME)
		var sum := 0.0
		for s in frame:
			sum += s * s
		var rms := sqrt(sum / FRAME)
		level = lerpf(level, clampf(rms * 8.0, 0.0, 1.0), 0.5)
		if mode == "open":
			if rms > OPEN_GATE:
				_hang = 0.45                     # keep going through short pauses between words
			talking = _hang > 0.0
		else:
			talking = ptt
		if talking:
			var out := PackedByteArray()
			out.resize(FRAME + 1)
			out[0] = CODEC_ULAW
			for i in FRAME:
				out[i + 1] = _lin_to_ulaw(frame[i])
			Net.send_voice(out)
	if _acc.size() > FRAME * 8:
		_acc = PackedFloat32Array()

# --- hearing ------------------------------------------------------------------------------------

func _on_voice(from: int, data: PackedByteArray) -> void:
	if mode == "off" or data.size() < 2 or from == Net.me():
		return
	var pcm := PackedFloat32Array()
	var rate := RATE
	if data[0] == CODEC_ULAW:
		pcm.resize(data.size() - 1)
		for i in pcm.size():
			pcm[i] = _ulaw_dec[data[i + 1]]
	elif data[0] == CODEC_STEAM and Net.steam:
		var body := data.slice(1)
		var r
		if _decomp_args >= 3:
			r = Net.steam.call("decompressVoice", body, body.size(), _steam_rate)
		else:
			r = Net.steam.call("decompressVoice", body, _steam_rate)
		if typeof(r) != TYPE_DICTIONARY:
			return
		var raw: PackedByteArray = r.get("uncompressed", PackedByteArray())
		var count := int(r.get("size", raw.size())) / 2
		pcm.resize(count)
		for i in count:
			pcm[i] = raw.decode_s16(i * 2) / 32768.0
		rate = _steam_rate
	else:
		return
	heard[from] = 0.0
	rx_packets += 1
	var sq := 0.0
	for s in pcm:
		sq += s * s
	rx_rms = sqrt(sq / maxf(1.0, pcm.size()))
	peer_level[from] = lerpf(float(peer_level.get(from, 0.0)), clampf(rx_rms * 8.0, 0.0, 1.0), 0.6)
	var p := _peer(from, rate)
	var g: AudioStreamGeneratorPlayback = p.g3 if spatial and p.p3 != null else p.g2
	if g == null:
		return
	var room := g.get_frames_available()
	var frames := PackedVector2Array()
	frames.resize(mini(room, pcm.size()))
	for i in frames.size():
		frames[i] = Vector2(pcm[i], pcm[i])
	g.push_buffer(frames)

func _peer(id: int, rate: int) -> Dictionary:
	var p: Dictionary = _peers.get(id, {})
	if p.is_empty() or int(p.rate) != rate:
		_drop_peer(id)
		p = {"rate": rate, "p3": null, "g3": null}
		var p2 := AudioStreamPlayer.new()
		p2.stream = _gen(rate)
		p2.bus = _voice_bus()
		add_child(p2)
		p2.play()
		p["p2"] = p2
		p["g2"] = p2.get_stream_playback()
		_peers[id] = p
	return p

func _gen(rate: int) -> AudioStreamGenerator:
	var g := AudioStreamGenerator.new()
	g.mix_rate = rate
	g.buffer_length = 0.35
	return g

## Keeps every voice's 3D speaker on that picker's head.
func _place_speakers() -> void:
	for id in _peers:
		var p: Dictionary = _peers[id]
		var who: Node3D = anchor_for.call(id) if anchor_for.is_valid() else null
		var p3 = p.p3
		if who == null or not spatial:
			if p3 != null and is_instance_valid(p3):
				(p3 as Node).queue_free()
			p.p3 = null
			p.g3 = null
			continue
		if p3 == null or not is_instance_valid(p3) or (p3 as Node).get_parent() != who:
			var s := AudioStreamPlayer3D.new()
			s.stream = _gen(int(p.rate))
			s.bus = _voice_bus()
			s.position = Vector3(0, 1.0, 0)
			s.unit_size = 2.6
			s.max_distance = HEAR_R
			s.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			s.attenuation_filter_cutoff_hz = 9000.0
			s.attenuation_filter_db = -8.0
			who.add_child(s)
			s.play()
			p.p3 = s
			p.g3 = s.get_stream_playback()

func _drop_peer(id: int) -> void:
	var p: Dictionary = _peers.get(id, {})
	for k in ["p2", "p3"]:
		var n = p.get(k)
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	_peers.erase(id)
	heard.erase(id)

func _prune() -> void:
	for id in _peers.keys():
		if not Net.players.has(id):
			_drop_peer(id)

func _voice_bus() -> String:
	var idx := AudioServer.get_bus_index("Voice")
	if idx < 0:
		idx = AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "Voice")
		AudioServer.set_bus_send(idx, "Master")
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(0.001, float(Game.settings.get("voice_vol", 1.0)))))
	return "Voice"

## Is this teammate talking right now (for the speaking marks)?
## How loud a player is talking right now (0 when silent): moves their character's mouth.
func level_of(id: int) -> float:
	if id == Net.me():
		return maxf(level, 0.3) if talking else 0.0
	if not is_speaking(id):
		return 0.0
	return maxf(float(peer_level.get(id, 0.0)), 0.2)

func is_speaking(id: int) -> bool:
	if id == Net.me():
		return talking
	return heard.has(id) and float(heard[id]) < 0.3

# --- mu-law (G.711), the old telephone trick: 8 bits a sample, plenty for speech -------------------

static func _lin_to_ulaw(x: float) -> int:
	var s := clampi(int(x * 32767.0), -32635, 32635)
	var sign := 0
	if s < 0:
		s = -s
		sign = 0x80
	s += 0x84
	var exp := 7
	var mask := 0x4000
	while exp > 0 and (s & mask) == 0:
		exp -= 1
		mask >>= 1
	var mant := (s >> (exp + 3)) & 0x0F
	return (~(sign | (exp << 4) | mant)) & 0xFF

static func _ulaw_to_lin(u: int) -> float:
	u = ~u & 0xFF
	var sign := u & 0x80
	var exp := (u >> 4) & 0x07
	var mant := u & 0x0F
	var s := ((mant << 3) + 0x84) << exp
	s -= 0x84
	return float(-s if sign != 0 else s) / 32768.0
