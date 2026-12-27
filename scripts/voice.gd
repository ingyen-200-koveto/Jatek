class_name Voice
extends Node
## Proximity voice chat: you hear the others from where they stand, so only those near you.
## With Steam, voice is recorded and compressed by Steam itself; without it (LAN or direct IP),
## the microphone is captured here, sent as 16 kHz mu-law, and played back the same way.
## Each voice plays from a 3D speaker on that picker's head while out on the meadow, and plainly
## (not placed) in the lobby and on the end screen. Every microphone is brought to the same loudness
## (Leveller), and the rain and the music step back a little while somebody near speaks.

const RATE := 16000
const FRAME := 640                    # 40 ms of voice per packet without Steam
const NEAR := 4.5                     # this near a voice is at its full loudness
const HEAR_R := 27.0                  # nobody further away than this can be heard
const OPEN_GATE := 0.0016             # open mic: at least this loud before it starts sending,
const OVER_ROOM := 2.8                # and so many times as loud as the room itself
const EARLY := 0.08                   # seconds a voice waits, so that packets coming unevenly leave no gaps
const CODEC_ULAW := 0
const CODEC_STEAM := 1

var mode := "open"                    # "open", "ptt" (hold V) or "off"
var talking := false                  # we are sending right now
var level := 0.0                      # how loudly we speak, 0..1, for the HUD and our own mouth
var over := 0.0                       # somebody near is speaking: 0..1 (the rain steps back, see main)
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
var _pos := 0.0                       # where the next sample is taken from what the microphone has given
var _last := 0.0
var _hang := 0.0
var _room := OPEN_GATE                # how loud the room is when nobody speaks
var _smooth := 0.0
var _before: Array = []               # the last moments before the gate opened: the first sound of a word
var _even := Leveller.new()           # our own voice
var _peers := {}                      # peer -> {"p3", "p2", "g3", "g2", "rate", "even", "say"}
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
			# without the rumble below a voice, and without what 16 kHz cannot carry
			var low := AudioEffectHighPassFilter.new()
			low.cutoff_hz = 95.0
			AudioServer.add_bus_effect(idx, low)
			var high := AudioEffectLowPassFilter.new()
			high.cutoff_hz = 7000.0
			high.db = AudioEffectFilter.FILTER_24DB
			AudioServer.add_bus_effect(idx, high)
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
	over = 0.0
	heard.clear()
	peer_level.clear()

func _process(dt: float) -> void:
	for id in heard.keys():
		heard[id] = float(heard[id]) + dt
	_mouths(dt)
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
	level = 0.7 if talking else move_toward(level, 0.0, 0.1)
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
		take(_cap.get_buffer(n), _src_rate)
	_pass_on(ptt)

func _pass_on(ptt: bool) -> void:
	while _acc.size() >= FRAME:
		var frame := _acc.slice(0, FRAME)
		_acc = _acc.slice(FRAME)
		talking = _gate(Leveller.loud(frame, 0, FRAME), float(FRAME) / RATE) if mode == "open" else ptt
		if talking:
			_before.push_back(frame)
			for f: PackedFloat32Array in _before:
				_send(f)
			_before.clear()
		else:
			level = move_toward(level, 0.0, 0.2)
			_before.push_back(frame)
			if _before.size() > (3 if mode == "open" else 0):
				_before.pop_front()
	if _acc.size() > FRAME * 8:
		_acc = PackedFloat32Array()

## What the microphone gave: to one channel and down to 16 kHz (what that cannot carry, the bus has taken off).
func take(buf: PackedVector2Array, rate: float) -> void:
	var n := buf.size()
	var step := rate / RATE
	while _pos < n - 1:
		if _pos < 0.0:
			_acc.append(lerpf(_last, (buf[0].x + buf[0].y) * 0.5, _pos + 1.0))
		else:
			var i := int(_pos)
			var s := buf[i].lerp(buf[i + 1], _pos - i)
			_acc.append((s.x + s.y) * 0.5)
		_pos += step
	_pos -= n
	_last = (buf[n - 1].x + buf[n - 1].y) * 0.5

## Is this somebody speaking, or only the room? Quiet microphones are quiet in both, so what counts is how
## far it stands out from the quietest moments.
func _gate(rms: float, secs: float) -> bool:
	_smooth = lerpf(_smooth, rms, 0.4)
	_room = clampf(_smooth if _smooth < _room else _room * (1.0 + 0.28 * secs), OPEN_GATE / OVER_ROOM, 0.05)
	_hang -= secs
	if rms > maxf(OPEN_GATE, _room * OVER_ROOM):
		_hang = 0.45                         # keep going through short pauses between words
	return _hang > 0.0

func _send(frame: PackedFloat32Array) -> void:
	frame = _even.run(frame, RATE)
	level = _even.says[_even.says.size() - 1]
	var out := PackedByteArray()
	out.resize(FRAME + 1)
	out[0] = CODEC_ULAW
	for i in FRAME:
		out[i + 1] = _lin_to_ulaw(frame[i])
	_out(out)

func _out(packet: PackedByteArray) -> void:
	Net.send_voice(packet)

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
	var p := _peer(from, rate)
	var says := PackedFloat32Array()
	if data[0] == CODEC_STEAM:
		pcm = (p.even as Leveller).run(pcm, rate)
		says = (p.even as Leveller).says
	else:
		says.push_back(Leveller.open(Leveller.loud(pcm, 0, pcm.size())))          # (evened out where it was spoken)
	rx_rms = Leveller.loud(pcm, 0, pcm.size())
	var third: bool = spatial and p.p3 != null
	var g: AudioStreamGeneratorPlayback = p.g3 if third else p.g2
	if g == null:
		return
	var room := g.get_frames_available()
	p.most = maxi(int(p.most), room)
	var wait := float(int(p.most) - room) / rate
	if wait < 0.004:
		# it has run dry: a moment of silence first, so that the next one may come a little late
		var hush := PackedVector2Array()
		hush.resize(mini(room, int(EARLY * rate)))
		g.push_buffer(hush)
		room -= hush.size()
		wait = EARLY
	var frames := PackedVector2Array()
	frames.resize(mini(room, pcm.size()))
	for i in frames.size():
		frames[i] = Vector2(pcm[i], pcm[i])
	g.push_buffer(frames)
	# the mouth moves when it is heard, not when it arrives
	var now := Time.get_ticks_msec() * 0.001
	for i in says.size():
		(p.say as Array).push_back([now + wait + i * Leveller.PIECE, says[i]])

## Everybody's mouth as open as what is just being heard of them; and is it somebody near?
func _mouths(dt: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	var most := 0.0
	for id in _peers:
		var p: Dictionary = _peers[id]
		var say: Array = p.say
		while not say.is_empty() and float(say[0][0]) <= now:
			p.open = float(say.pop_front()[1])
			p.till = now + Leveller.PIECE * 1.5
		if now > float(p.till):
			p.open = 0.0
		peer_level[id] = float(p.open)
		if is_speaking(id):
			most = maxf(most, float(p.near))
	over = move_toward(over, most, dt * (6.0 if most > over else 1.2))

func _peer(id: int, rate: int) -> Dictionary:
	var p: Dictionary = _peers.get(id, {})
	if p.is_empty() or int(p.rate) != rate:
		_drop_peer(id)
		p = {"rate": rate, "p3": null, "g3": null, "even": Leveller.new(), "say": [], "open": 0.0, "till": 0.0, "most": 0, "near": 1.0}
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
	g.buffer_length = 0.5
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
			p.near = 1.0
			continue
		if p3 == null or not is_instance_valid(p3) or (p3 as Node).get_parent() != who:
			var s := AudioStreamPlayer3D.new()
			s.stream = _gen(int(p.rate))
			s.bus = _voice_bus()
			s.position = Vector3(0, 1.0, 0)
			s.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED      # (see carries)
			s.panning_strength = 0.8
			who.add_child(s)
			s.play()
			p.p3 = s
			p.g3 = s.get_stream_playback()
			p3 = s
		var cam := get_viewport().get_camera_3d()
		p.near = carries((p3 as Node3D).global_position.distance_to(cam.global_position)) if cam else 1.0
		(p3 as AudioStreamPlayer3D).volume_db = linear_to_db(maxf(0.0001, float(p.near)))

## How much of a voice is left this far away: all of it to a few steps, then less and less, nothing at HEAR_R.
static func carries(d: float) -> float:
	return pow(1.0 - clampf((d - NEAR) / (HEAR_R - NEAR), 0.0, 1.0), 1.5)

func _drop_peer(id: int) -> void:
	var p: Dictionary = _peers.get(id, {})
	for k in ["p2", "p3"]:
		var n = p.get(k)
		if n != null and is_instance_valid(n):
			(n as Node).queue_free()
	_peers.erase(id)
	heard.erase(id)
	peer_level.erase(id)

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
		# turned up over 100 % it is made louder before the limiter, so that it never crackles
		AudioServer.add_bus_effect(idx, AudioEffectAmplify.new())
		var top := AudioEffectHardLimiter.new()
		top.ceiling_db = -0.5
		AudioServer.add_bus_effect(idx, top)
		Game.apply_audio()
	return "Voice"

## How loud a player is talking right now (0 when silent): moves their character's mouth.
func level_of(id: int) -> float:
	return level if id == Net.me() else float(peer_level.get(id, 0.0))

## Is this teammate talking right now (for the speaking marks)?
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
