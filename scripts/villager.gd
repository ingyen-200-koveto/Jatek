class_name Villager
extends Node3D
## Somebody who lives in Snail Hollow: a character in clothes of their own who stands somewhere, walks over
## to somewhere else, looks at whoever is near and talks to them (speech.gd).

## Who they are: voice (f a man's, n a woman's) and how high it is, gloves ("" bare hands), looks.
const WHO := {
	# the bailiff
	"vegh": {"voice": "f", "pitch": 1.17, "glove": "3a3634", "look": {"hat": "kalap", "top": "felolto", "bottom": "farmer", "feet": "felcipo", "hair": "oldalt",
		"acc": "szemuveg", "eyes": "nyugodt", "nose": "hosszu", "mouth": "szigoru", "brows": "szigoru", "fh": "bajusz",
		"skin": "f2d0b4", "hair_color": "1d1612", "hat_color": "232428", "top_color": "2f3238", "bottom_color": "26262b"}},
	# the master in the workshop
	"mester": {"voice": "f", "pitch": 0.84, "glove": "", "look": {"hat": "trucker", "top": "kopeny", "bottom": "farmer", "feet": "gumicsizma", "hair": "kopasz",
		"acc": "szemuveg", "eyes": "nyugodt", "nose": "krumpli", "mouth": "mosoly", "brows": "vastag", "fh": "bajusz",
		"skin": "e8b894", "hair_color": "e6e2d8", "hat_color": "9c2f26", "top_color": "3f5f94", "bottom_color": "4a4a4e", "feet_color": "2b2b30"}},
	# the mayor
	"polgi": {"voice": "n", "pitch": 0.96, "glove": "", "look": {"hat": "nincs", "top": "polgi", "bottom": "rovid", "feet": "szandal", "hair": "konty",
		"acc": "nincs", "eyes": "eber", "nose": "gomb", "mouth": "mosoly", "brows": "vekony", "fh": "nincs",
		"skin": "f0c9a8", "hair_color": "8c8c88", "top_color": "2f4f8f", "bottom_color": "2f3f2a", "feet_color": "8e2f4f"}},
	# who keeps the shop once it is open
	"boltos": {"voice": "n", "pitch": 1.10, "glove": "", "look": {"hat": "nincs", "top": "otthonka", "bottom": "rovid", "feet": "szandal", "hair": "konty",
		"acc": "szemuveg", "eyes": "nyugodt", "nose": "krumpli", "mouth": "mosoly", "brows": "vekony", "fh": "nincs",
		"skin": "f2d0b4", "hair_color": "6b4424", "top_color": "7a2f57", "bottom_color": "2f3f2a", "feet_color": "d8d2c2"}},
	# who comes to the festival: the beekeeper, his wife, the schoolteacher, the tractor driver, the girl
	# who came home from the city, the miller and the bell-ringer
	"nep1": {"voice": "f", "pitch": 0.90, "glove": "", "look": {"hat": "kalap", "top": "ing", "bottom": "kertesz", "feet": "gumicsizma", "hair": "kopasz",
		"acc": "nincs", "eyes": "nyugodt", "nose": "krumpli", "mouth": "mosoly", "brows": "vastag", "fh": "szakall",
		"skin": "e8b894", "hair_color": "e6e2d8", "hat_color": "b08a5a", "top_color": "d8d2c2", "bottom_color": "4d7a32", "feet_color": "2f3f2a"}},
	"nep2": {"voice": "n", "pitch": 0.88, "glove": "", "look": {"hat": "nincs", "top": "otthonka", "bottom": "rovid", "feet": "szandal", "hair": "konty",
		"acc": "nincs", "eyes": "almos", "nose": "gomb", "mouth": "mosoly", "brows": "vekony", "fh": "nincs",
		"skin": "f0c9a8", "hair_color": "e6e2d8", "top_color": "2f8f8a", "bottom_color": "2f3f2a", "feet_color": "6b4b2e"}},
	"nep3": {"voice": "n", "pitch": 1.02, "glove": "", "look": {"hat": "nincs", "top": "melleny", "bottom": "farmer", "feet": "cipo", "hair": "copf",
		"acc": "szemuveg", "eyes": "eber", "nose": "hosszu", "mouth": "vigyor", "brows": "vekony", "fh": "nincs",
		"skin": "d49a73", "hair_color": "3b2618", "top_color": "8e2f4f", "bottom_color": "3a4a66", "feet_color": "6b4b2e"}},
	"nep4": {"voice": "f", "pitch": 1.02, "glove": "", "look": {"hat": "baseball", "top": "kopeny", "bottom": "farmer", "feet": "cipo", "hair": "gondor",
		"acc": "nincs", "eyes": "nyugodt", "nose": "krumpli", "mouth": "vigyor", "brows": "vastag", "fh": "kecske",
		"skin": "f2d0b4", "hair_color": "b9442a", "hat_color": "4d7a32", "top_color": "8a3a20", "bottom_color": "3a3f4a", "feet_color": "2b2b30"}},
	"nep5": {"voice": "n", "pitch": 1.20, "glove": "", "look": {"hat": "sapka", "top": "pulcsi", "bottom": "farmer", "feet": "cipo", "hair": "copf",
		"acc": "sal", "eyes": "eber", "nose": "gomb", "mouth": "mosoly", "brows": "vastag", "fh": "nincs",
		"skin": "b97a52", "hair_color": "1d1612", "hat_color": "f2c230", "top_color": "e2672b", "bottom_color": "2b2b30", "feet_color": "d8d2c2"}},
	"nep6": {"voice": "f", "pitch": 0.80, "glove": "", "look": {"hat": "cowboy", "top": "triko", "bottom": "kertesz", "feet": "cipo", "hair": "kopasz",
		"acc": "nincs", "eyes": "almos", "nose": "krumpli", "mouth": "mosoly", "brows": "vastag", "fh": "bajusz",
		"skin": "f0c9a8", "hair_color": "6b4424", "hat_color": "c9a56a", "top_color": "c53a2f", "bottom_color": "b08a5a", "feet_color": "6b4b2e"}},
	"nep7": {"voice": "f", "pitch": 1.10, "glove": "", "look": {"hat": "nincs", "top": "felolto", "bottom": "farmer", "feet": "felcipo", "hair": "oldalt",
		"acc": "nincs", "eyes": "eber", "nose": "hosszu", "mouth": "vigyor", "brows": "vastag", "fh": "nincs",
		"skin": "8d5a3b", "hair_color": "1d1612", "top_color": "6a4a2c", "bottom_color": "33302c"}},
	# who else has a house in the valley: the pensioner before his television, the seamstress, the old lady
	# at her spinning wheel, the forester, the station-master and the fisherman
	"lako3": {"voice": "f", "pitch": 0.88, "glove": "", "look": {"hat": "nincs", "top": "melleny", "bottom": "farmer", "feet": "szandal", "hair": "oldalt",
		"acc": "szemuveg", "eyes": "almos", "nose": "krumpli", "mouth": "mosoly", "brows": "vastag", "fh": "nincs",
		"skin": "f2d0b4", "hair_color": "e6e2d8", "top_color": "5a6a48", "bottom_color": "6a5a48", "feet_color": "6b4b2e"}},
	"lako8": {"voice": "n", "pitch": 1.06, "glove": "", "look": {"hat": "nincs", "top": "ing", "bottom": "rovid", "feet": "cipo", "hair": "konty",
		"acc": "nincs", "eyes": "eber", "nose": "gomb", "mouth": "vigyor", "brows": "vekony", "fh": "nincs",
		"skin": "d49a73", "hair_color": "b9442a", "top_color": "e8c0b8", "bottom_color": "3a4a66", "feet_color": "8e2f4f"}},
	"lako9": {"voice": "n", "pitch": 0.82, "glove": "", "look": {"hat": "nincs", "top": "otthonka", "bottom": "rovid", "feet": "szandal", "hair": "konty",
		"acc": "szemuveg", "eyes": "nyugodt", "nose": "hosszu", "mouth": "mosoly", "brows": "vekony", "fh": "nincs",
		"skin": "e8b894", "hair_color": "e6e2d8", "top_color": "3a3f6a", "bottom_color": "2b2b30", "feet_color": "2b2b30"}},
	"lako10": {"voice": "f", "pitch": 0.94, "glove": "", "look": {"hat": "cowboy", "top": "felolto", "bottom": "farmer", "feet": "gumicsizma", "hair": "oldalt",
		"acc": "nincs", "eyes": "eber", "nose": "hosszu", "mouth": "mosoly", "brows": "vastag", "fh": "szakall",
		"skin": "f0c9a8", "hair_color": "3b2618", "hat_color": "7a5c38", "top_color": "4a5a34", "bottom_color": "4a4032", "feet_color": "2f3f2a"}},
	"bakter": {"voice": "f", "pitch": 1.06, "glove": "", "look": {"hat": "kalauz", "top": "felolto", "bottom": "farmer", "feet": "felcipo", "hair": "oldalt",
		"acc": "nincs", "eyes": "eber", "nose": "gomb", "mouth": "mosoly", "brows": "szigoru", "fh": "bajusz",
		"skin": "e8b894", "hair_color": "8c8c88", "hat_color": "26304a", "top_color": "26304a", "bottom_color": "26262b", "feet_color": "1d1a18"}},
	"halasz": {"voice": "f", "pitch": 0.86, "glove": "", "look": {"hat": "sapka", "top": "pulcsi", "bottom": "kertesz", "feet": "gumicsizma", "hair": "gondor",
		"acc": "nincs", "eyes": "nyugodt", "nose": "krumpli", "mouth": "vigyor", "brows": "vastag", "fh": "szakall",
		"skin": "c08860", "hair_color": "3b2618", "hat_color": "2f4a6a", "top_color": "d8d2c2", "bottom_color": "4a5a3a", "feet_color": "b8862a"}},
}
const PACE := 1.05                   # metres a second
const SEAT := -0.292                 # how far the feet are above the bench's top when somebody sits on it

var who := ""
var rig: CharRig
var speech: Speech
var ground := Callable()             # (x, z) -> how high the floor is there
var minds := true                    # turns towards whoever comes near
var heed: Node3D                     # somebody is talking with them: they turn to them, wherever they stand (talk.gd)
var _yaw := 0.0                      # the way they face when nobody is there
var _to := Vector3.INF               # where they are walking
var _to_yaw := 0.0

static func make(id: String) -> Villager:
	var v := Villager.new()
	v.who = id
	v.name = id
	var w: Dictionary = WHO[id]
	var r := CharRig.new()
	r.villager = true
	r.rests = true
	v.rig = r
	v.add_child(r)
	return v

func _ready() -> void:
	if speech:
		return
	var w: Dictionary = WHO[who]
	rig.build()
	rig.headlamp.visible = false
	var l := CharRig.default_look()
	l.merge(w.look, true)
	rig.set_look(l)
	for h in rig.arms.hands:
		if String(w.glove) != "":
			(h as FpHand).dye(Color(String(w.glove)))
		else:
			(h as FpHand).bare(Color(String(l.skin)).darkened(0.04))
	rig.play("idle", 0.0)
	# nobody breathes in step with anybody else
	rig.anim.seek(fposmod(float(hash(who) % 97) * 0.13, 2.0), true)
	speech = Speech.on(rig)

func say(words: String) -> void:
	if speech:
		speech.say(words)

## Sits on a bench here (at: the middle of its top), looking that way.
func seat(at: Vector3, yaw: float) -> void:
	stand(at + Vector3(0, SEAT, 0) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.07), yaw)
	rig.arms.sit = true
	minds = false

## Claps for so many seconds.
func clap(secs: float) -> void:
	rig.arms.clap = secs
	rig.arms.clap_pace = 3.1 + float(hash(who) % 100) * 0.013

## Stands here, looking that way.
func stand(at: Vector3, yaw: float) -> void:
	_to = Vector3.INF
	position = at
	_yaw = yaw
	rotation.y = yaw
	if rig.anim:
		rig.arms.reset()
		rig.play("idle", 0.0)

## Walks over there and turns that way.
func go(at: Vector3, yaw: float) -> void:
	if _to == Vector3.INF and position.distance_to(at) < 0.12:
		_yaw = yaw
		return
	_to = at
	_to_yaw = yaw

func walking() -> bool:
	return _to != Vector3.INF

func _process(dt: float) -> void:
	if rig.anim == null or not is_visible_in_tree():
		return
	if _to != Vector3.INF:
		var d := _to - position
		d.y = 0.0
		var far := d.length()
		if far < 0.03:
			_to = Vector3.INF
			_yaw = _to_yaw
			rig.play("idle", 0.25)
		else:
			var step := minf(far, PACE * dt * clampf(far / 0.35, 0.35, 1.0))
			position += d / far * step
			if ground.is_valid():
				position.y = lerpf(position.y, float(ground.call(position.x, position.z)), minf(1.0, dt * 9.0))
			rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), minf(1.0, dt * 6.0))
			rig.play("walk", 0.2, PACE / 1.25)
			return
	var want := _yaw
	var turn := 0.0
	var base := get_parent_node_3d().global_rotation.y if get_parent_node_3d() else 0.0
	var cam := get_viewport().get_camera_3d() if minds else null
	if is_instance_valid(heed):
		var to := heed.global_position - global_position
		var off := wrapf(atan2(-to.x, -to.z) - base - _yaw, -PI, PI)
		if rig.arms.sit:
			turn = clampf(off, -CharRig.TURN, CharRig.TURN)       # (they stay on their chair, only the head turns)
		else:
			want = _yaw + off
	elif cam:
		var to := cam.global_position - global_position
		var flat := Vector2(to.x, to.z)
		var near := flat.length()
		if near < 4.2 and near > 0.3 and absf(to.y - 1.1) < 1.4:
			# their eyes first, then the rest of them, but they do not turn their back on their work
			var off := wrapf(atan2(-to.x, -to.z) - base - _yaw, -PI, PI)
			want = _yaw + clampf(off, -1.25, 1.25)
	rotation.y = lerp_angle(rotation.y, want, minf(1.0, dt * (5.0 if heed else 3.0)))
	rig.turn = lerpf(rig.turn, turn, minf(1.0, dt * 5.0))
