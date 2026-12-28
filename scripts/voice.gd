class_name Voice
extends Node
## Proximity voice chat: you hear the others from where they stand, so only those near you.
## With Steam, voice is recorded and compressed by Steam itself; without it (LAN or direct IP) the microphone is
## read here, sent as 16 kHz mu-law, 40 ms to a packet, and played back the same way.
##
## Sending. What the microphone gives is read straight from the sound card's own buffer. (The engine's "microphone
## stream" reads the same buffer, but by the clock of the loudspeakers: after some minutes the two are out of step,
## and from then on it crackles.) It is brought to one channel, to 16 kHz and to an even loudness (Leveller). Only
## while somebody speaks is anything sent, and a stretch of speech fades in and dies away.
##
## Hearing. Packets come unevenly, and some never. So each voice has a short queue which is emptied into the sound
## card in small even portions (_feed). What does not come is filled with the last sound dying away. Nothing starts
## or stops from one sample to the next: through headphones that is a crackle.
##
## Each voice plays from a 3D speaker on that picker's head while out on the meadow, and plainly (not placed) in the
## lobby and on the end screen. The rain and the music step back a little while somebody near speaks.

const RATE := 16000
const FRAME := 640                    # 40 ms of voice per packet without Steam
const EDGE := 160                     # so much on either side is looked at when the microphone is brought to 16 kHz
const NEAR := 4.5                     # this near a voice is at its full loudness
const HEAR_R := 27.0                  # nobody further away than this can be heard
const OPEN_GATE := 0.0016             # open mic: at least this loud before it starts sending,
const OVER_ROOM := 2.8                # and so many times as loud as the room itself
const HOLD_MIN := 0.07                # so many seconds of a voice are kept back, so that packets coming unevenly
const HOLD_MAX := 0.28                # leave no gaps: at the least, and when the line is bad
const SOFT := 96                      # samples (6 ms) over which anything begins or is joined
const DIES := 0.07                    # and seconds in which a sound that breaks off dies away
const CODEC_ULAW := 0
const CODEC_STEAM := 1
const FIRST := 1                      # a stretch of speech begins with this packet,
const LAST := 2                       # and ends with this one
const HEAD := 3                       # bytes before the sound: codec, number, FIRST/LAST
const OWN := 0                        # our own voice coming back, when the microphone is tried out
const TRIAL := 3.0                    # so many seconds of it

## One of the others, as heard here.
class Mate:
	var rate := RATE
	var plain: AudioStreamPlayer      # in the lobby
	var placed: AudioStreamPlayer3D   # on their head
	var plain_in: AudioStreamGeneratorPlayback
	var placed_in: AudioStreamGeneratorPlayback
	var most := 0                     # how much goes into either of the two
	var left := 0                     # how much lay in it when we last looked
	var queue := PackedFloat32Array() # come, but not yet handed on
	var tail := PackedFloat32Array()  # the last that was handed on
	var next := -1                    # the number the next packet should have
	var on := false                   # their voice is running
	var ended := false                # the last packet of a stretch has come
	var began := 0.0                  # when the queue began to fill
	var dry := -9.0                   # when it last broke off for want of packets
	var hold := HOLD_MIN + 0.01
	var even := Leveller.new()        # (Steam's sound comes as the microphone gave it)
	var loud := 0.0
	var say: Array = []               # [when it is heard, how far the mouth is open, until when]
	var open := 0.0
	var till := 0.0
	var near := 1.0

var mode := "open"                    # "open", "ptt" (hold V) or "off"
var talking := false                  # we are sending right now
var level := 0.0                      # how loudly we speak, 0..1, for the HUD and our own mouth
var over := 0.0                       # somebody near is speaking: 0..1 (the rain steps back, see main)
var heard := {}                       # peer -> seconds since their last voice packet
var peer_level := {}                  # peer -> how far their mouth is open, 0..1
var anchor_for: Callable              # peer -> Node3D to speak from (or null), given by main
var spatial := false                  # true while on the meadow
var trial := 0                        # trying the microphone out: 1 it listens, 2 it plays back what it heard
var trial_heard := 0.0                # the loudest of it, 0..1
var test_tone := false                # test runs: send a hummed tone instead of the microphone
var rx_packets := 0                   # test runs: what arrived
var rx_rms := 0.0
var gaps := 0                         # test runs: how often a voice had to be filled up
var _tone_t := 0.0
var _tone_due := 0.0

var _steam: Object
var _steam_rate := 24000
var _decomp_args := 3
var _live := false                    # a team session is on
var _mic := false                     # the microphone is open
var _mic_name := ""
var _again := 0.0                     # when it may be tried again, if it would not open
var _src_rate := 48000
var _raw := PackedVector2Array()      # what it has given and nobody has looked at yet
var _count := 0                       # so many samples have come
var _count_t := 0                     # since then
var _hang := 0.0
var _room := OPEN_GATE                # how loud the room is when nobody speaks
var _smooth := 0.0
var _before: Array = []               # the last moments before the gate opened: the first sound of a word
var _even := Leveller.new()           # our own voice
var _hum := [0.0, 0.0]                # the filter against rumble
var _number := 0
var _own: Array = []                  # our own packets, while trying out
var _own_t := 0.0
var _slow := 0.02                     # the longest frame of late
var _bite := 0.02                     # seconds of sound the sound card takes at one go, the most of late
var _last_t := 0
var _mates := {}                      # peer -> Mate
var _ulaw_dec := PackedFloat32Array()
var _ulaw_enc := PackedByteArray()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_tables()
	Net.voice.connect(_on_voice)
	Net.roster_changed.connect(_prune)

## Starts listening (called when a team session starts).
func start() -> void:
	mode = String(Game.settings.get("voice", "open"))
	_live = true
	if Net.steam and _steam == null:
		_steam = Net.steam
		if _steam.has_method("getVoiceOptimalSampleRate"):
			_steam_rate = int(_steam.call("getVoiceOptimalSampleRate"))
		_steam_rate = clampi(_steam_rate, 11025, 48000)
		for m in _steam.get_method_list():
			if m.name == "decompressVoice":
				_decomp_args = (m.args as Array).size()
		_steam.call("startVoiceRecording")

func stop() -> void:
	_live = false
	if _steam:
		_steam.call("stopVoiceRecording")
		_steam = null
	end_trial()
	_shut_mic()
	for id in _mates.keys():
		_drop_peer(id)
	talking = false
	level = 0.0
	over = 0.0
	heard.clear()
	peer_level.clear()

func _process(_dt: float) -> void:
	var ticks := Time.get_ticks_usec()
	var dt := clampf((ticks - _last_t) * 0.000001, 0.0, 0.5) if _last_t > 0 else 0.016      # (whatever time does in the game)
	_last_t = ticks
	_slow = maxf(dt, lerpf(_slow, dt, 0.05))
	for id in heard.keys():
		heard[id] = float(heard[id]) + dt
	_feed(dt)
	_mouths(dt)
	mode = String(Game.settings.get("voice", "open"))
	var said := _live and Net.is_online() and mode != "off"
	# The microphone is open only while it is needed. (A headset without a cable plays much worse while its
	# microphone is on.)
	if not test_tone:
		if trial == 1 or said and _steam == null:
			_open_mic()
		elif _mic:
			_shut_mic()
	if trial > 0:
		_try(dt)
	if said and _steam and trial != 1:
		_steam_send(Input.is_action_pressed("talk"))
	elif (said or trial == 1) and (_mic or test_tone):
		_mic_send(dt, Input.is_action_pressed("talk"))
	else:
		talking = false
		level = move_toward(level, 0.0, dt * 4.0)
	if said:
		_place_speakers()

# --- the microphone -----------------------------------------------------------------------------

## Those there are, the usual one first.
static func microphones() -> PackedStringArray:
	return AudioServer.get_input_device_list()

func _open_mic() -> void:
	var wants := String(Game.settings.get("mic", "Default"))
	if _mic and wants == _mic_name:
		return
	var now := Time.get_ticks_msec() * 0.001
	if not _mic and now < _again and wants == _mic_name:
		return
	_shut_mic()
	_mic_name = wants
	AudioServer.input_device = wants if microphones().has(wants) else "Default"
	_mic = AudioServer.set_input_device_active(true) == OK
	if not _mic:
		AudioServer.set_input_device_active(false)
	_again = now + 6.0
	_src_rate = int(AudioServer.get_input_mix_rate())
	_count = 0
	_count_t = 0

func _shut_mic() -> void:
	if _mic:
		AudioServer.set_input_device_active(false)
	_mic = false
	_raw.clear()
	_before.clear()
	_room = OPEN_GATE
	_smooth = 0.0
	_hang = 0.0
	talking = false

## What the microphone has given since the last frame.
func _new_sound() -> PackedVector2Array:
	var n := AudioServer.get_input_frames_available()
	return AudioServer.get_input_frames(n) if n > 0 else PackedVector2Array()

func _mic_send(dt: float, ptt: bool) -> void:
	if test_tone:
		_tone_due += dt
		while _tone_due > 0.04:
			_tone_due -= 0.04
			var hum := PackedFloat32Array()
			for i in FRAME:
				_tone_t += 1.0 / RATE
				hum.append(0.3 * sin(TAU * 220.0 * _tone_t) * (0.6 + 0.4 * sin(TAU * 3.0 * _tone_t)))
			_piece(hum, ptt)
		return
	var fresh := _new_sound()
	if not fresh.is_empty():
		_raw.append_array(fresh)
		_true_rate(fresh.size())
	var block := _src_rate / 25                      # 40 ms, whatever the microphone's rate
	var rim := block / 4
	# the game stood still for a while: what was said then is no longer news
	if _raw.size() > block * 12:
		_raw = _raw.slice(_raw.size() - block * 3)
	while _raw.size() >= block + 2 * rim:
		_piece(to_16k(_raw.slice(0, block + 2 * rim)), ptt)
		_raw = _raw.slice(block)

## One channel and 16 kHz: 40 ms of it, given with a quarter as much again on either side. Left and right are laid
## out one after the other in a picture one dot high, and the engine's own (good and very fast) shrinking of
## pictures does the work: it mixes the two and leaves out what 16 kHz cannot carry.
static func to_16k(sound: PackedVector2Array) -> PackedFloat32Array:
	var im := Image.create_from_data(sound.size() * 2, 1, false, Image.FORMAT_RF, sound.to_byte_array())
	im.resize(FRAME + 2 * EDGE, 1, Image.INTERPOLATE_LANCZOS)
	return im.get_data().to_float32_array().slice(EDGE, EDGE + FRAME)

## Some sound cards give another number of samples a second than they say, and then everybody would speak too high or
## too low: so they are counted.
func _true_rate(n: int) -> void:
	var ticks := Time.get_ticks_usec()
	if _count_t == 0:
		_count_t = ticks                             # (what had gathered before does not count)
		return
	_count += n
	var secs := (ticks - _count_t) * 0.000001
	if secs < 5.0:
		return
	var real := _count / secs
	_count = 0
	_count_t = ticks
	for r: int in [8000, 11025, 16000, 22050, 24000, 32000, 44100, 48000, 88200, 96000, 176400, 192000]:
		if absf(real / r - 1.0) < 0.02:
			_src_rate = r

## 40 ms of ourselves.
func _piece(sound: PackedFloat32Array, ptt: bool) -> void:
	_no_rumble(sound)
	var speaks := ptt
	if trial == 1:
		speaks = true
	elif mode == "open":
		speaks = _gate(Leveller.loud(sound, 0, sound.size()), float(sound.size()) / RATE)
	if speaks:
		_before.push_back(sound)
		for f: PackedFloat32Array in _before:
			var flags := 0
			if not talking:
				flags = FIRST
				_swell(f)
			talking = true
			_send(f, flags)
		_before.clear()
	elif talking:
		# the one after the last word dies away
		talking = false
		_send(sound, LAST)
		level = 0.0
	else:
		level = move_toward(level, 0.0, 0.2)
		_before.push_back(sound)
		if _before.size() > (2 if mode == "open" else 0):
			_before.pop_front()

## Without the rumble below a voice (95 Hz and less).
func _no_rumble(sound: PackedFloat32Array) -> void:
	var z1: float = _hum[0]
	var z2: float = _hum[1]
	for i in sound.size():
		var x := sound[i]
		var y := 0.97396 * x + z1
		z1 = -1.94792 * x + 1.94724 * y + z2
		z2 = 0.97396 * x - 0.94860 * y
		sound[i] = y
	_hum[0] = z1
	_hum[1] = z2

static func _swell(sound: PackedFloat32Array) -> void:
	for i in mini(SOFT, sound.size()):
		sound[i] *= float(i) / SOFT

static func _die(sound: PackedFloat32Array) -> void:
	var n := sound.size()
	for i in n:
		var k := 1.0 - float(i) / n
		sound[i] *= k * k

## Is this somebody speaking, or only the room? Quiet microphones are quiet in both, so what counts is how
## far it stands out from the quietest moments. While one of the others is speaking it has to stand out more:
## it may be them, out of our own loudspeakers.
func _gate(rms: float, secs: float) -> bool:
	_smooth = lerpf(_smooth, rms, 0.4)
	_room = clampf(_smooth if _smooth < _room else _room * (1.0 + 0.28 * secs), OPEN_GATE / OVER_ROOM, 0.05)
	_hang -= secs
	if rms > maxf(OPEN_GATE, _room * OVER_ROOM) * (1.0 + 0.8 * over):
		_hang = 0.45                         # keep going through short pauses between words
	return _hang > 0.0

func _send(sound: PackedFloat32Array, flags: int) -> void:
	# (never so loud that the room itself hisses)
	sound = _even.run(sound, RATE, clampf(0.03 / _room, 4.0, Leveller.MOST) if mode == "open" else Leveller.MOST)
	level = _even.says[_even.says.size() - 1]
	if flags & LAST:
		_die(sound)
	var out := PackedByteArray()
	out.resize(HEAD + sound.size())
	out[0] = CODEC_ULAW
	out[1] = _number
	out[2] = flags
	for i in sound.size():
		out[HEAD + i] = _ulaw_enc[clampi(int(sound[i] * 8192.0 + 8192.5), 0, 16383)]
	_number = (_number + 1) & 0xFF
	if trial == 1:
		trial_heard = maxf(trial_heard, level)
		_own.append(out)
	else:
		_out(out)

func _out(packet: PackedByteArray) -> void:
	Net.send_voice(packet)

func _steam_send(ptt: bool) -> void:
	var r = _steam.call("getVoice")
	if typeof(r) != TYPE_DICTIONARY:
		return
	var buf: PackedByteArray = r.get("buffer", PackedByteArray())
	var n := int(r.get("written", buf.size()))
	var was := talking
	talking = n > 0 and buf.size() > 0 and (mode == "open" or ptt)
	level = 0.7 if talking else move_toward(level, 0.0, 0.1)
	if talking or was:
		var out := PackedByteArray([CODEC_STEAM, _number, (0 if was else FIRST) if talking else LAST])
		_number = (_number + 1) & 0xFF
		if talking:
			out.append_array(buf.slice(0, n))
		_out(out)

# --- trying the microphone out (settings) -----------------------------------------------------------------

## Listens for three seconds, then plays back what the others would have heard.
func try_out() -> void:
	end_trial()
	trial = 1
	trial_heard = 0.0
	_own_t = 0.0

func end_trial() -> void:
	trial = 0
	_own.clear()
	_drop_peer(OWN)

func _try(dt: float) -> void:
	_own_t += dt
	if trial == 1:
		if _own_t > TRIAL:
			trial = 2
			_own_t = 0.0
			talking = false
	elif not _own.is_empty():
		while _own_t > 0.04 and not _own.is_empty():
			_own_t -= 0.04
			_hear(OWN, _own.pop_front())
	elif _own_t > 0.7:
		end_trial()

# --- hearing ------------------------------------------------------------------------------------

func _on_voice(from: int, data: PackedByteArray) -> void:
	if mode != "off" and from != Net.me():
		_hear(from, data)

func _hear(from: int, data: PackedByteArray) -> void:
	if data.size() < HEAD:
		return
	if data.size() == HEAD:
		# nothing but the end of a stretch
		if _mates.has(from):
			(_mates[from] as Mate).ended = true
			(_mates[from] as Mate).next = (data[1] + 1) & 0xFF
		return
	var pcm := PackedFloat32Array()
	var rate := RATE
	if data[0] == CODEC_ULAW:
		var n := data.size() - HEAD
		pcm.resize(n)
		for i in n:
			pcm[i] = _ulaw_dec[data[HEAD + i]]
	elif data[0] == CODEC_STEAM and Net.steam:
		var body := data.slice(HEAD)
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
	var size := pcm.size()
	if size < SOFT:
		return
	heard[from] = 0.0
	rx_packets += 1
	var p := _peer(from, rate)
	if data[0] == CODEC_STEAM:
		pcm = p.even.run(pcm, rate)
	rx_rms = Leveller.loud(pcm, 0, size)
	var now := Time.get_ticks_msec() * 0.001
	var waits := p.on or not p.queue.is_empty()
	if p.queue.is_empty():
		p.began = now
	if data[2] & FIRST == 0 and p.next >= 0:
		var lost := (data[1] - p.next) & 0xFF
		if lost == 0 and not p.on and now - p.dry < 0.6:
			p.hold = minf(p.hold + 0.04, HOLD_MAX)          # it came, but too late: from now on more is kept back
			p.dry = -9.0
		elif lost > 0 and lost <= 5 and waits:
			# gone on the way: the sound before it goes on in its place, and the new one comes in softly
			gaps += 1
			var known := p.tail.duplicate()
			known.append_array(p.queue)
			var fill := carry_on(known, lost * size + SOFT, rate)
			for i in SOFT:
				pcm[i] = lerpf(fill[lost * size + i], pcm[i], float(i) / SOFT)
			p.queue.append_array(fill.slice(0, lost * size))
	p.next = (data[1] + 1) & 0xFF
	p.queue.append_array(pcm)
	p.ended = data[2] & LAST != 0

## Hands each voice on to the sound card, always a little more than it plays until the next frame.
func _feed(dt: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	var least := clampf(maxf(minf(_slow * 1.25, 0.08), _bite) + 0.010, 0.028, 0.2)
	for id in _mates:
		var p: Mate = _mates[id]
		var g := p.placed_in if spatial and p.placed != null else p.plain_in
		if g == null:
			continue
		var enough := int((p.hold + least) * p.rate)
		if not p.on:
			# a stretch of speech begins when enough of it is here (or all there is of it)
			if p.queue.is_empty() or p.queue.size() < enough and not p.ended and now - p.began < p.hold + least + 0.04:
				continue
			p.on = true
			var first := p.queue
			_swell(first)
			p.queue = first
			p.left = 0
		var room := g.get_frames_available()
		p.most = maxi(p.most, room)
		var lies := p.most - room
		if p.left > 0:
			var bite := float(p.left - lies) / p.rate
			_bite = minf(maxf(bite * (1.0 if lies > 0 else 1.5), lerpf(_bite, bite, 0.01)), 0.2)
		p.left = lies
		if p.queue.size() > enough + int(0.10 * p.rate):
			_hurry(p)
		var want := mini(int((least + 0.03) * p.rate) - lies, room - 1)
		if want <= 0:
			continue
		var part := p.queue.slice(0, want)
		p.queue = p.queue.slice(part.size())
		if part.size() < want:
			if p.ended:
				p.on = false
			elif lies + part.size() < int(least * p.rate):
				# they are still speaking, but nothing has come: the last sound dies away
				var known := p.tail.duplicate()
				known.append_array(part)
				part.append_array(carry_on(known, mini(int(DIES * p.rate), room - 1 - part.size()), p.rate))
				gaps += 1
				p.on = false
				p.dry = now
		else:
			p.hold = maxf(HOLD_MIN, p.hold - dt * 0.004)
		if not part.is_empty():
			_push(p, g, part, now + float(lies) / p.rate)

func _push(p: Mate, g: AudioStreamGeneratorPlayback, part: PackedFloat32Array, at: float) -> void:
	var n := part.size()
	var out := PackedVector2Array()
	out.resize(n)
	var sum := 0.0
	for i in n:
		var v := part[i]
		out[i] = Vector2(v, v)
		sum += v * v
	g.push_buffer(out)
	p.left += n
	p.tail.append_array(part)
	var keep := p.rate / 20
	if p.tail.size() > keep:
		p.tail = p.tail.slice(p.tail.size() - keep)
	# the mouth moves when it is heard, not when it arrives
	p.loud = lerpf(p.loud, sum / n, 1.0 - exp(-n / (0.02 * p.rate)))
	p.say.push_back([at, Leveller.open(sqrt(p.loud)), at + float(n) / p.rate])

## They are further ahead than they need be (their sound card runs a little faster than ours, or a lot came at once):
## a few waves of their voice are left out, exactly as many as are alike.
func _hurry(p: Mate) -> void:
	var wave := lag(p.queue.slice(0, p.rate / 20), p.rate)
	var cut := wave * maxi(1, int(0.02 * p.rate) / wave)
	if p.queue.size() < cut + SOFT:
		return
	var begin := p.queue.slice(0, SOFT)
	for i in SOFT:
		begin[i] = lerpf(p.queue[i], p.queue[cut + i], float(i) / SOFT)
	begin.append_array(p.queue.slice(cut + SOFT))
	p.queue = begin

## How long one wave of this voice is, in samples: where it is most like itself.
static func lag(sound: PackedFloat32Array, rate: int) -> int:
	var n := sound.size()
	var from := rate / 380
	var to := mini(rate / 75, n / 2)
	var look := mini(rate / 90, n - to)
	if look < 32 or to <= from:
		return maxi(1, from)
	var best := from
	var top := -1.0
	var base := n - look
	for l in range(from, to, 2):
		var ab := 0.0
		var bb := 0.0001
		for i in range(0, look, 2):
			var a := sound[base + i]
			var b := sound[base + i - l]
			ab += a * b
			bb += b * b
		var like := ab / sqrt(bb)
		if like > top:
			top = like
			best = l
	return best

## How a sound that breaks off would go on: its last wave again and again, dying away.
static func carry_on(sound: PackedFloat32Array, n: int, rate: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(maxi(0, n))
	var have := sound.size()
	if have < 40 or n <= 0:
		return out
	var wave := mini(lag(sound, rate), have)
	var long := int(DIES * rate)
	for i in mini(n, long):
		out[i] = sound[have - wave + i % wave] * (1.0 - float(i) / long)
	return out

## Everybody's mouth as open as what is just being heard of them; and is it somebody near?
func _mouths(dt: float) -> void:
	var now := Time.get_ticks_msec() * 0.001
	var most := 0.0
	for id in _mates:
		var p: Mate = _mates[id]
		while not p.say.is_empty() and float(p.say[0][0]) <= now:
			var s: Array = p.say.pop_front()
			p.open = float(s[1])
			p.till = float(s[2]) + 0.02
		if now > p.till:
			p.open = 0.0
		peer_level[id] = p.open
		if is_speaking(id):
			most = maxf(most, p.near)
	over = move_toward(over, most, dt * (6.0 if most > over else 1.2))

func _peer(id: int, rate: int) -> Mate:
	var p: Mate = _mates.get(id)
	if p == null or p.rate != rate:
		_drop_peer(id)
		p = Mate.new()
		p.rate = rate
		p.plain = AudioStreamPlayer.new()
		p.plain.stream = _gen(rate)
		p.plain.bus = _voice_bus()
		add_child(p.plain)
		p.plain.play()
		p.plain_in = p.plain.get_stream_playback()
		p.most = p.plain_in.get_frames_available()
		_mates[id] = p
	return p

func _gen(rate: int) -> AudioStreamGenerator:
	var g := AudioStreamGenerator.new()
	g.mix_rate_mode = AudioStreamGenerator.MIX_RATE_CUSTOM
	g.mix_rate = rate
	g.buffer_length = 0.5
	return g

## Keeps every voice's 3D speaker on that picker's head.
func _place_speakers() -> void:
	for id in _mates:
		var p: Mate = _mates[id]
		var who: Node3D = anchor_for.call(id) if anchor_for.is_valid() else null
		if who == null or not spatial:
			if p.placed != null and is_instance_valid(p.placed):
				p.placed.queue_free()
			p.placed = null
			p.placed_in = null
			p.near = 1.0
			continue
		if p.placed == null or not is_instance_valid(p.placed) or p.placed.get_parent() != who:
			var s := AudioStreamPlayer3D.new()
			s.stream = _gen(p.rate)
			s.bus = _voice_bus()
			s.position = Vector3(0, 1.0, 0)
			s.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED      # (see carries)
			s.panning_strength = 0.8
			who.add_child(s)
			s.play()
			p.placed = s
			p.placed_in = s.get_stream_playback()
		var cam := get_viewport().get_camera_3d()
		p.near = carries(p.placed.global_position.distance_to(cam.global_position)) if cam else 1.0
		p.placed.volume_db = linear_to_db(maxf(0.0001, p.near))

## How much of a voice is left this far away: all of it to a few steps, then less and less, nothing at HEAR_R.
static func carries(d: float) -> float:
	return pow(1.0 - clampf((d - NEAR) / (HEAR_R - NEAR), 0.0, 1.0), 1.5)

func _drop_peer(id: int) -> void:
	var p: Mate = _mates.get(id)
	if p:
		if p.plain != null and is_instance_valid(p.plain):
			p.plain.queue_free()
		if p.placed != null and is_instance_valid(p.placed):
			p.placed.queue_free()
	_mates.erase(id)
	heard.erase(id)
	peer_level.erase(id)

func _prune() -> void:
	for id in _mates.keys():
		if id != OWN and not Net.players.has(id):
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

## What each of the 256 steps means, and the other way round: for a sample in 16384 parts, the nearest step.
func _tables() -> void:
	_ulaw_dec.resize(256)
	for u in 256:
		var v := ~u & 0xFF
		var s := (((v & 0x0F) << 3) + 0x84) << ((v >> 4) & 0x07)
		s -= 0x84
		_ulaw_dec[u] = float(-s if v & 0x80 else s) / 32768.0
	# in order from the lowest to the highest: 0 … 127, then 255 … 128
	var step := PackedInt32Array(range(0, 128))
	for u in range(255, 127, -1):
		step.append(u)
	_ulaw_enc.resize(16384)
	var at := 0
	for i in 16384:
		var x := (i - 8192) / 8192.0
		while at < 255 and absf(_ulaw_dec[step[at + 1]] - x) <= absf(_ulaw_dec[step[at]] - x):
			at += 1
		_ulaw_enc[i] = step[at]
