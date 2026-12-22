class_name Speech
extends Label3D
## What somebody says: the words over their head, and a mumble to go with them. Every vowel of the line
## is a little syllable in the speaker's own voice (tools/sounds_voices.py), so what one hears has the
## rhythm of what one reads, in any language: words are leaned on at their beginning, as in Hungarian,
## the voice sinks towards the end of a sentence, and goes up at a question mark.

const VOWEL := {"a": "a", "á": "aa", "à": "aa", "â": "aa", "ä": "e", "ą": "a", "e": "e", "é": "ee", "è": "e", "ê": "e", "ë": "e", "ę": "e",
	"i": "i", "í": "i", "î": "i", "ï": "i", "y": "i", "o": "o", "ó": "o", "ô": "o", "ò": "o", "ö": "oe", "ő": "oe", "œ": "oe",
	"u": "u", "ú": "u", "ù": "u", "û": "ue", "ü": "ue", "ű": "ue"}
const STEP := 0.122                  # seconds from one syllable to the next

var rig: CharRig
var voice := "f"                     # f a man's, n a woman's
var pitch := 1.0
var bare_voice := false              # only the voice: the words are shown on the menu's card
var _score: Array = []               # [when, sound, pitch, dB]
var _at := 0
var _t := 0.0
var _left := 0.0
var _open := 0.0
var _mouths: Array[AudioStreamPlayer3D] = []
var _next := 0

static func on(r: CharRig, who_voice: String, who_pitch: float, up := 1.47) -> Speech:
	var s := Speech.new()
	s.rig = r
	s.voice = who_voice
	s.pitch = who_pitch
	s.font = load("res://assets/fonts/Nunito.ttf")
	s.font_size = 40
	s.pixel_size = 0.0021
	s.outline_size = 14
	s.outline_modulate = Color(0.08, 0.06, 0.05, 0.9)
	s.modulate = Color(1.0, 0.96, 0.88)
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.no_depth_test = true
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.width = 620
	s.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	s.position = Vector3(0, up, -0.1)
	s.visibility_range_end = 16.0
	s.visible = false
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 5.0
		p.max_distance = 30.0
		p.position = Vector3(0, 0.9 - up, -0.2)
		s.add_child(p)
		s._mouths.append(p)
	r.add_child(s)
	return s

func say(words: String) -> void:
	text = "„" + words + "”" if Game.settings.lang == "hu" else "\u201c" + words + "\u201d"
	_score = read(words)
	_t = 0.0
	_at = 0
	var last: float = _score[-1][0] if _score.size() > 0 else 0.0
	_left = maxf(last + 1.6, 2.4 + words.length() * 0.045)
	visible = not bare_voice

func hush() -> void:
	_score = []
	_left = 0.0
	visible = false

## How long the words stay up.
func lasts() -> float:
	return maxf(0.0, _left)

func talking() -> bool:
	return _at < _score.size()

## The line as syllables.
func read(words: String) -> Array:
	var out: Array = []
	var low := words.to_lower()
	var n := 0
	for ch in low:
		if VOWEL.has(ch) or ch.is_valid_int():
			n += 1
	var step := clampf(6.6 / maxf(1.0, n), 0.082, STEP)      # nobody holds a speech
	var at := 0.05
	var first := true                # at the beginning of a word
	var from := 0                    # where the sentence began in `out`
	var last_vowel := false
	for ch in low:
		if VOWEL.has(ch) or ch.is_valid_int():
			var v: String = VOWEL.get(ch, ["a", "e", "o", "i"][ch.unicode_at(0) % 4])
			if last_vowel and out.size() > 0:
				at -= step * 0.35            # two vowels side by side run together
			out.append([at, "hang_%s_%s%d" % [voice, v, 1 + (out.size() + ch.unicode_at(0)) % 2], pitch * (1.06 if first else 1.0) * randf_range(0.975, 1.03), 1.5 if first else 0.0])
			at += step * randf_range(0.92, 1.12)
			first = false
			last_vowel = true
			continue
		last_vowel = false
		match ch:
			" ":
				at += step * 0.22
				first = true
			",", ";", ":", "–":
				at += 0.15
			".", "!", "?", "…":
				if out.size() > from:
					_tune(out, from, ch)
					from = out.size()
				at += 0.26
	_tune(out, from, ".")
	return out

## The melody of one sentence.
func _tune(out: Array, from: int, end: String) -> void:
	var n := out.size() - from
	for i in n:
		var k := i / maxf(1.0, n - 1.0)
		var up := lerpf(1.07, 0.90, k)
		if end == "?" and i >= n - 2:
			up = 1.24 if i == n - 1 else 1.10
		elif end == "!":
			up *= 1.06
			out[from + i][3] = float(out[from + i][3]) + 1.5
		out[from + i][2] = float(out[from + i][2]) * up

func _process(dt: float) -> void:
	if _left <= 0.0 and _open <= 0.0:
		return
	_t += dt
	while _at < _score.size() and _t >= float(_score[_at][0]):
		var e: Array = _score[_at]
		_at += 1
		var p := _mouths[_next]
		_next = (_next + 1) % _mouths.size()
		p.stream = Game.sound(String(e[1]))
		if p.stream and p.is_inside_tree():
			p.pitch_scale = float(e[2])
			p.volume_db = float(e[3]) - 4.0
			p.play()
		_open = 0.13
	_open -= dt
	if rig:
		rig.talk = 0.8 if _open > 0.0 else 0.0
	_left -= dt
	modulate.a = clampf(_left / 0.6, 0.0, 1.0)
	outline_modulate.a = modulate.a * 0.9
	if _left <= 0.0:
		visible = false
