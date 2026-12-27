class_name Speech
extends OverHead
## What somebody says: the words over their head, while their mouth moves in the rhythm of what one
## reads, a syllable for every vowel of the line, with a breath at the commas and the full stops. The
## people here are quiet: no babble goes with the words.

const VOWELS := "aáàâäąeéèêëęiíîïyoóôòöőœuúùûüű"
const STEP := 0.150                  # seconds from one syllable to the next

var rig: CharRig
var bare_voice := false              # the words are written elsewhere (the menu's card, talk_box.gd): only the mouth moves here
var own_mouth := true                # it moves the mouth itself (a picker's is moved by main.gd: they have a voice of their own)
var _score := PackedFloat32Array()   # when the mouth opens
var _at := 0
var _t := 0.0
var _left := 0.0
var _open := 0.0

static func on(r: CharRig, up := 1.47) -> Speech:
	var s := Speech.new()
	s.rig = r
	s.colour = Color(1.0, 0.95, 0.84)
	s.edge = Color(0.08, 0.05, 0.04, 0.85)
	s.tall = 0.084
	s.small = 21.0
	s.large = 29.0
	s.wide = 520.0
	s.stand = true
	s.gone = 16.0
	s.position = Vector3(0, up, -0.1)
	s.visible = false
	r.add_child(s)
	return s

func say(words: String) -> void:
	text = quoted(words)
	_score = read(words)
	_t = 0.0
	_at = 0
	var last := _score[-1] if _score.size() > 0 else 0.0
	_left = maxf(last + 1.6, 2.4 + words.length() * 0.045)
	visible = not bare_voice

static func quoted(words: String) -> String:
	return "„" + words + "”" if Game.settings.lang == "hu" else "\u201c" + words + "\u201d"

## How far the mouth is open just now.
func mouth() -> float:
	return 0.8 if _open > 0.0 else 0.0

func hush() -> void:
	_score.clear()
	_at = 0
	_left = 0.0
	visible = false

## How long the words stay up.
func lasts() -> float:
	return maxf(0.0, _left)

func talking() -> bool:
	return _at < _score.size()

## The line as syllables: when each of them comes.
func read(words: String) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var low := words.to_lower()
	var n := 0
	for ch in low:
		if ch in VOWELS or ch.is_valid_int():
			n += 1
	var step := clampf(6.6 / maxf(1.0, n), 0.095, STEP)      # nobody holds a speech
	var at := 0.05
	var last_vowel := false
	for ch in low:
		if ch in VOWELS or ch.is_valid_int():
			if last_vowel:
				continue                     # two vowels side by side are one opening of the mouth
			out.append(at)
			at += step * randf_range(0.85, 1.2)
			last_vowel = true
			continue
		last_vowel = false
		match ch:
			" ":
				at += step * 0.2
			",", ";", ":", "–":
				at += 0.18
			".", "!", "?", "…":
				at += 0.32
	return out

func _process(dt: float) -> void:
	if _left <= 0.0 and _open <= 0.0:
		return
	_t += dt
	while _at < _score.size() and _t >= _score[_at]:
		_at += 1
		_open = 0.10
	_open -= dt
	if rig and own_mouth:
		rig.talk = mouth()
	_left -= dt
	if visible:
		write(clampf(_left / 0.6, 0.0, 1.0) * smoothstep(16.0, 13.0, maxf(0.0, away())))
	if _left <= 0.0:
		visible = false
