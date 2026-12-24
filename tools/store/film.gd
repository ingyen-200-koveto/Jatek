extends Node
## The trailer, played by the game itself, one shot in a run:
##   godot --path . --write-movie DIR/f.png --fixed-fps 30 -- --auto --solo --map=szel --trailer=szedes ...
## Everything in a shot is the real game: hands, HUD, snails, animals, weather. Only the keys are pressed
## from here, and the friends are puppets (they move the way network players do).
## One magenta frame stands right before the first one that counts (trailer.py cuts there).
## --film_pass=kep: the picture without the display; =hud: the display alone (--hud_bg=0|1: on black, on white),
## so that the slow picture is made once and the display in every language.
## --film_step=N: to try a shot out: draws only every Nth frame and saves those as DIR/NNN.png (--film_out=DIR).

const Pose := preload("res://tools/store/pose.gd")
const LOOKS := {
	"piros": {"skin": "e8b894", "top": "pulcsi", "top_color": "2f6f8f", "hat": "sapka", "hat_color": "c53a2f", "hair": "oldalt", "hair_color": "6b4424", "eyes": "eber", "mouth": "vigyor", "nose": "gomb"},
	"sarga": {"skin": "8d5a3b", "top": "esokabat", "top_color": "f2c230", "hat": "baseball", "hat_color": "e2672b", "hair": "copf", "hair_color": "1d1612", "eyes": "eber", "mouth": "vigyor", "brows": "vekony"},
	"bajusz": {"skin": "d49a73", "top": "melleny", "top_color": "6c8f3a", "hat": "kalap", "hat_color": "6b4b2e", "hair": "kopasz", "hair_color": "8c8c88", "fh": "bajusz", "eyes": "eber", "mouth": "vigyor"},
	"szemuveg": {"skin": "e6b48e", "top": "esokabat", "top_color": "d9542b", "hat": "eso", "hat_color": "f2c230", "hair": "konty", "hair_color": "b9442a", "acc": "szemuveg", "nose": "hosszu", "eyes": "eber", "mouth": "o", "brows": "vekony"},
}
const NAMES := {"piros": "Pista", "sarga": "Bandi", "bajusz": "Józsi", "szemuveg": "Juci"}

var m: Node                            # main.gd
var shot := ""
var t := -2.0                          # seconds into the shot; it runs up before 0
var long := 4.0
var lead := 0.40                       # how long before 0 the picture is switched on, to settle
var cam: Camera3D                      # null: through the player's eyes
var path: Array = []                   # of the camera: [t, from, to, fov]
var shake := 0.006
var tracks := {}                       # friend -> how it walks
var talkers := {}                      # friend -> [from, till]
var poses := {}                        # friend -> the two Pose modifiers of its rig (made when asked for)
var lights: Array = []                 # the crew's own lamps
var _started := false
var _n := 0
var _done := {}
var _yv := 0.0
var _pv := 0.0
var _flag: ColorRect
var _saved := 0
var p: Player

var _queue: Array = []

func setup(main: Node, name: String) -> void:
	m = main
	_queue = Array(name.split(","))       # (several one after the other: only for trying them out)
	shot = _queue.pop_front()
	process_priority = 100               # after everybody else has moved
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	seed(20261224)
	var cl := CanvasLayer.new()
	cl.layer = 127
	add_child(cl)
	_flag = ColorRect.new()
	_flag.color = Color(1, 0, 1)
	_flag.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flag.visible = false
	cl.add_child(_flag)
	get_tree().root.disable_3d = true
	if hud_only():
		RenderingServer.set_default_clear_color(Color.WHITE if String(m._args.get("hud_bg", "0")) == "1" else Color.BLACK)
	if m._args.has("film_step"):
		RenderingServer.render_loop_enabled = false

func hud_only() -> bool:
	return String(m._args.get("film_pass", "")) == "hud"

func at_base() -> bool:
	return m._args.has("roam")

func _process(dt: float) -> void:
	if not _started:
		if (m.mode == m.Mode.PLAY and m._frames > 4) or (at_base() and m.mode == m.Mode.LOBBY and m._roam):
			p = m.player
			_started = true
			seed(20261224)
			t = -2.0
			call("_set_" + shot)
			_step(dt)
		return
	t += dt
	_step(dt)
	var live := t >= -lead
	get_tree().root.disable_3d = not live or hud_only()
	if String(m._args.get("film_pass", "")) == "kep":
		m.ui.visible = false
	_flag.visible = t >= -dt * 1.5 and t < -dt * 0.5
	if _flag.visible:
		print("[film] ", shot, " begins after frame ", Engine.get_process_frames())
	if m._args.has("film_step"):
		var every := int(m._args.film_step)
		var k := int(round(t / dt))
		var shoot := t >= -0.001 and k % every == 0
		# (the two frames before one that is kept are drawn as well: fog and light need them)
		RenderingServer.render_loop_enabled = live and (k < 1 or posmod(-k, every) <= 2)
		if shoot:
			_flag.visible = false
			_save.call_deferred()
	if t >= long + 0.15:
		print("[film] ", shot, " done, ", _n, " frames")
		if _queue.is_empty():
			get_tree().quit()
		else:
			_clear()
	_n += 1

## Everything back as it was, for the next one.
func _clear() -> void:
	shot = _queue.pop_front()
	_started = false
	_saved = 0
	_n = 0
	_done.clear()
	_list.clear()
	tracks.clear()
	talkers.clear()
	path = []
	_yv = 0.0
	_pv = 0.0
	if cam:
		cam.queue_free()
		cam = null
	for l in lights:
		(l as Node).queue_free()
	lights.clear()
	poses.clear()
	for a in ["move_left", "move_right", "move_forward", "move_back", "sprint", "interact"]:
		Input.action_release(a)
	for i in LOOKS.size():
		Net.players.erase(101 + i)
	m._sync_remotes()
	m._clear_hog()
	m._clear_deer()
	m.cart_by = 0
	clear_snails()
	if p.slip_t >= 0.0:
		p.slip_t = -1.0
	p.set_lost(false)
	p.enabled = true
	p.show_hands(true)
	p.camera.make_current()
	m.ui.visible = true

func _save() -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.save_png("%s/%s_%03d.png" % [m._args.film_out, shot, _saved])
	_saved += 1

func _step(dt: float) -> void:
	for id: int in tracks:
		_walk_friend(id)
	if has_method("_go_" + shot):
		call("_go_" + shot, dt)
	if cam:
		_film(dt)
	for id: int in talkers:
		var q: Array = talkers[id]
		var rp: RemotePlayer = m.remotes.get(id)
		if rp:
			var on: bool = t >= float(q[0]) and t < float(q[1])
			rp.rig.talk = clampf(0.55 + 0.45 * sin(t * 17.0 + id) * sin(t * 6.3 + id * 2.0), 0.0, 1.0) if on else 0.0

## Does something once, when its time has come.
func at(when: float, id: String, what: Callable) -> void:
	if t >= when and not _done.has(id):
		_done[id] = true
		what.call()

# --- helpers ---------------------------------------------------------------------------------------

func _spot(q: String) -> Vector3:
	return Vector3(float(m._args.get("x", q.get_slice(",", 0))), 0, float(m._args.get("z", q.get_slice(",", 1))))

func _yaw(q: String) -> float:
	return deg_to_rad(float(m._args.get("yaw", q)))

func ground(q: Vector3, up := 0.0) -> Vector3:
	return Vector3(q.x, m.world.floor_y(q.x, q.z) + up, q.z)

func hour(k: float, rain := 0.3) -> void:
	m.night.info.rain = rain
	m.night.info["shower"] = false
	m.t = k * m.length
	m.rain = rain
	m.world.set_time(k)
	m.world.set_rain(rain)
	m._dark = true
	m._deer_at = -1.0
	m._hog_at = 1e9
	m._rush_at = -1.0

## Only the picture, no HUD; the lens is ours.
func bare() -> void:
	m.ui.visible = false
	cam = Camera3D.new()
	cam.near = 0.02
	cam.far = 900.0
	cam.cull_mask = 0xFFFFF & ~(FpView.LAYER | FpView.HELD_LAYER | PaperMap.LAYER)
	cam.attributes = m.world.cam_attr
	add_child(cam)
	cam.make_current()
	p.show_hands(false)
	p.enabled = false
	p.set_lamp(false)

## What everybody carries (steps of the upgrades), and the wagon if ca is 1.
func gear(bucket: int, tool: int, lamp := 1, coat := 0, ca := 0) -> void:
	Game.lv.bucket = bucket
	Game.lv.tool = tool
	Game.lv.lamp = lamp
	Game.lv.boots = 0
	Game.lv.coat = coat
	Game.lv.cart = ca
	p.refresh_gear()
	m._sync_cart()

## A lamp of the film crew's: from where, at what, how strong, its colour, how wide.
func light(from: Vector3, to: Vector3, power: float, col := Color(1.0, 0.86, 0.68), wide := 34.0, soft := 0.12, shadow := false) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = col
	l.light_energy = power
	l.spot_angle = wide
	l.spot_range = from.distance_to(to) * 2.4
	l.spot_attenuation = 0.8
	l.spot_angle_attenuation = 1.2
	l.light_size = soft
	l.light_volumetric_fog_energy = 0.0
	l.shadow_enabled = shadow
	add_child(l)
	l.look_at_from_position(from, to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT)
	lights.append(l)
	return l

## The body bent and the hands put somewhere, on top of what it is doing.
func pose(who: String) -> Array:
	if not poses.has(who):
		poses[who] = Pose.on((m.remotes[fid(who)] as RemotePlayer).rig)
	return poses[who]

func rig(who: String) -> CharRig:
	return (m.remotes[fid(who)] as RemotePlayer).rig

## 0 before a, 1 after b, softly in between.
func ease_in(a: float, b: float) -> float:
	return smoothstep(0.0, 1.0, clampf((t - a) / maxf(0.001, b - a), 0.0, 1.0))

func look_at_(who: String, x: float, y: float) -> void:
	var r := rig(who)
	r._gaze_to = Vector2(x, y)
	r._gaze_t = 9.0

func hud_quiet() -> void:
	# what was said before the shot began is not in it, and nobody gets a medal in the middle of it
	m._hint = ""
	m._hint_t = 0.0
	Game.awards_got = Game.AWARDS.map(func(a: Dictionary) -> String: return String(a.id))
	var news = m.ui.news
	news._intro.visible = false
	news._queue.clear()
	news._banner.modulate.a = 0.0
	for q: Dictionary in news._notes:
		(q.p as Control).queue_free()
	news._notes.clear()
	if Game.money < 1000:
		Game.money = 6850
	for k in ["hint_start", "hint_lamp", "hint_map", "hint_time", "hint_some", "hint_crouch", "hint_full", "hint_start_" + String(m._place)]:
		m._hints_seen[k] = true

func friend(who: String, pos: Vector3, yaw := 0.0, anim := "idle", pitch := -0.4, lamp := true, fill := 0.6) -> RemotePlayer:
	var id := 101 + LOOKS.keys().find(who)
	Net.players[id] = {"name": NAMES[who], "look": CharRig.sanitize(LOOKS[who])}
	m._sync_remotes()
	var rp: RemotePlayer = m.remotes[id]
	rp.rig.tag.visible = cam == null       # (names over their heads: only where there is a display as well)
	rp.refresh_gear()
	tracks[id] = {"pts": [pos], "yaw": yaw, "anim": anim, "still": anim, "pitch": pitch, "lamp": lamp, "fill": fill, "t0": 0.0, "speed": 1.0}
	return rp

func fid(who: String) -> int:
	return 101 + LOOKS.keys().find(who)

## Lets a friend walk along the points from t0 on; what it does when it gets there: `still`.
func walk(who: String, pts: Array, speed: float, t0 := -2.0, anim := "walk", still := "idle", end_yaw := INF) -> void:
	var tr: Dictionary = tracks[fid(who)]
	tr.pts = pts
	tr.speed = speed
	tr.t0 = t0
	tr.anim = anim
	tr.still = still
	tr.end_yaw = end_yaw

func _walk_friend(id: int) -> void:
	var tr: Dictionary = tracks[id]
	var rp: RemotePlayer = m.remotes.get(id)
	if rp == null or tr.has("free"):
		return
	var pts: Array = tr.pts
	var s := maxf(0.0, (t - float(tr.t0)) * float(tr.speed))
	var pos: Vector3 = pts[0]
	var yaw: float = tr.yaw
	var moving := false
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var l := Vector2(b.x - a.x, b.z - a.z).length()
		yaw = atan2(-(b.x - a.x), -(b.z - a.z))
		if s < l:
			pos = a.lerp(b, s / l)
			moving = t >= float(tr.t0)
			break
		s -= l
		pos = b
	if pts.size() > 1 and not moving and is_finite(float(tr.get("end_yaw", INF))) and t > float(tr.t0):
		yaw = float(tr.end_yaw)
	var anim := String(tr.anim) if moving else String(tr.still)
	rp.apply_state([ground(pos), yaw, float(tr.pitch), anim, bool(tr.lamp), 0, float(tr.fill), anim.begins_with("crouch")])

func snail(pos: Vector3, mm := 34.0, sp := 0, yaw := 0.0, sd := -1.0) -> Snail:
	var d: Dictionary = m.field.make_snail(ground(pos))
	d.mm = mm
	d.sp = sp
	d.yaw = yaw
	d.born = m.field.time - 60.0
	if sd >= 0.0:
		d.seed = sd
	return m.field.add(d)

func clear_snails() -> void:
	for id in m.field.snails.keys():
		m.field.remove(id)

## The lens: along the path, held by somebody and not by a machine.
func _film(_dt: float) -> void:
	var a: Array = path[0]
	var b: Array = path[0]
	for i in path.size():
		if float(path[i][0]) <= t:
			a = path[i]
			b = path[mini(i + 1, path.size() - 1)]
	var k := 0.0 if a[0] == b[0] else clampf((t - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
	if path.size() == 2:
		k = lerpf(k, smoothstep(0.0, 1.0, k), 0.6)
	var from: Vector3 = (a[1] as Vector3).lerp(b[1], k)
	var to: Vector3 = (a[2] as Vector3).lerp(b[2], k)
	to += Vector3(sin(t * 1.1 + 0.4) + 0.4 * sin(t * 2.9), sin(t * 1.37 + 1.0) + 0.3 * sin(t * 3.7), sin(t * 0.9)) * shake * from.distance_to(to)
	cam.global_transform = Transform3D(Basis(), from).looking_at(to)
	cam.fov = lerpf(a[3], b[3], k)
	m.world.follow(from)

## The eyes turn to it the way a hand on the mouse turns them: off quickly, there softly.
func eyes(to: Vector3, dt: float, quick := 0.16) -> void:
	var d := to - p.camera.global_position
	var y := atan2(-d.x, -d.z)
	var pi_ := atan2(d.y, Vector2(d.x, d.z).length())
	y = p.yaw + wrapf(y - p.yaw, -PI, PI)
	var a := _damp(p.yaw, y, _yv, quick, dt)
	p.yaw = a[0]
	_yv = a[1]
	a = _damp(p.pitch, pi_, _pv, quick, dt)
	p.pitch = a[0]
	_pv = a[1]

func _damp(x: float, to: float, v: float, smooth: float, dt: float) -> Array:
	var w := 2.0 / smooth
	var q := w * dt
	var e := 1.0 / (1.0 + q + 0.48 * q * q + 0.235 * q * q * q)
	var c := x - to
	var r := (v + w * c) * dt
	return [to + (c + r) * e, (v - w * r) * e]

## Keys: along the ground towards a point (INF: stands still).
func legs(to: Vector3, near := 0.9, run := false, k := 1.0) -> bool:
	var d := Vector3(to.x - p.position.x, 0, to.z - p.position.z) if to != Vector3.INF else Vector3.ZERO
	var there := d.length() < near
	var v := Vector3.ZERO if there else Basis(Vector3.UP, -p.yaw) * d.normalized() * clampf((d.length() - near) * 3.0 + 0.35, 0.0, k)
	for q in [["move_right", v.x], ["move_left", -v.x], ["move_back", v.z], ["move_forward", -v.z]]:
		if q[1] > 0.02:
			Input.action_press(q[0], q[1])
		else:
			Input.action_release(q[0])
	if run and not there:
		Input.action_press("sprint")
	else:
		Input.action_release("sprint")
	return there

## Picks what the hand can reach, as E does.
func grab() -> bool:
	if p.candidate and not p.view.busy() and p.pending_pick == 0:
		p._pick(p.candidate)
		return true
	return false

func into_bucket(n: int, mm := 32.0) -> void:
	var b: Array = []
	for i in n:
		b.append([mm + fmod(i * 3.7, 6.0) - 3.0, 0 if i % 4 else 1])
	m.buckets[Net.me()] = b
	p.set_bucket(b)

func me(pos: Vector3, yaw: float, pitch := -0.15) -> void:
	p.spawn_at(ground(pos), yaw)
	p.pitch = pitch
	p.enabled = true
	Net.players[Net.me()].look = CharRig.sanitize(LOOKS.szemuveg)
	Net.players[Net.me()].name = NAMES.szemuveg
	Game.settings.look = LOOKS.szemuveg.duplicate()
	p.refresh_look()

# --- the shots ---------------------------------------------------------------------------------------

## First person: one after the other into the bucket, friends with their lamps on both sides.
var _list: Array = []

func _set_szedes() -> void:
	long = 6.0
	hour(float(m._args.get("hour", "0.36")), 0.45)
	hud_quiet()
	clear_snails()
	var o := _spot("-62,-24")
	var way := _yaw("-90")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	me(o, way, -0.35)
	p.set_lamp(true)
	into_bucket(3)
	var q := [[1.55, 0.10, 38.0, 0], [2.6, -0.30, 33.0, 1], [3.5, 0.24, 41.0, 0], [4.6, -0.14, 36.0, 0], [5.6, 0.2, 35.0, 0]]
	for e in q:
		_list.append(snail(o + f * e[0] + r * e[1], e[2], e[3], way + 1.2, 7.3 + e[0]))
	for i in 9:
		snail(o + f * (2.0 + 0.9 * i) + r * (1.3 * (1 if i % 2 else -1) + 0.15 * i), 26.0 + 2 * i, i % 2, i * 1.3)
	friend("piros", o + f * 5.4 + r * -1.9, way + 2.3, "crouch", -0.9)
	friend("bajusz", o + f * 7.4 + r * 1.7, way + 2.9, "walk", -0.5)
	walk("bajusz", [o + f * 8.6 + r * 3.3, o + f * 7.0 + r * 0.6], 0.7, -1.0, "walk", "crouch")

func _go_szedes(dt: float) -> void:
	while not _list.is_empty() and (not is_instance_valid(_list[0]) or (_list[0] as Snail).state != Snail.State.CRAWL):
		_list.pop_front()
	if _list.is_empty() or t < -0.8:
		legs(Vector3.INF)
		if _list.is_empty():
			eyes(p.camera.global_position + Vector3(-sin(p.yaw), -0.12, -cos(p.yaw)), dt, 0.5)
		return
	var s := _list[0] as Snail
	var to := s.global_position + Vector3(0, 0.04, 0)
	eyes(to, dt, 0.13)
	legs(to, 0.95)
	if t > 0.25 and p.candidate == s:
		grab()

## The snail's own view: rain, a lamp in the dark, boots, and a big face that leans in.
func _set_szem() -> void:
	long = 4.2
	gear(0, 0)
	hour(0.40, 0.55)
	clear_snails()
	bare()
	var o := ground(_spot("52.6,-29.2"))
	var way := _yaw("-90")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	p.spawn_at(ground(o - f * 30.0), way)
	snail(o + f * 0.42 + r * 0.13, 44.0, 0, way + 0.7, 3.3)
	snail(o + f * 0.80 + r * -0.30, 32.0, 1, way - 2.2, 8.1)
	friend("bajusz", o + f * 4.6 + r * 0.5, way + PI, "idle", -0.35)
	walk("bajusz", [o + f * 4.7 + r * 0.30, o + f * 1.16 + r * 0.0], 1.75, -0.30, "walk", "crouch", way + PI)
	cam.near = 0.01
	path = [[0.0, ground(o, 0.085), ground(o + f * 1.3, 0.30), 60.0], [1.75, ground(o, 0.085), ground(o + f * 1.1, 0.62), 60.0], [2.6, ground(o + f * 0.02, 0.09), ground(o + f * 1.0, 0.70), 56.0],
		[4.2, ground(o + f * 0.06, 0.10), ground(o + f * 1.0, 0.70), 52.0]]
	light(ground(o + r * -1.1 - f * 0.2, 0.55), ground(o + f * 1.1, 0.85), 1.5, Color(1.0, 0.84, 0.62), 36.0)
	light(ground(o + r * 1.6 + f * 2.6, 1.9), ground(o + f * 1.1, 0.7), 2.6, Color(0.55, 0.68, 1.0), 40.0)
	light(ground(o + r * -0.5 - f * 0.1, 0.5), ground(o + f * 0.45 + r * 0.1, 0.03), 0.8, Color(0.72, 0.80, 1.0), 30.0)
	pose("bajusz")

func _go_szem(_dt: float) -> void:
	var tr: Dictionary = tracks[fid("bajusz")]
	tr.pitch = lerpf(-0.30, -0.95, ease_in(1.7, 2.3))
	var lean := ease_in(1.95, 2.7)
	(pose("bajusz")[0]).turn = {"spine": Vector3(0.42 * lean, 0, 0.05 * lean * sin(t * 2.0)), "head": Vector3(0.10 * lean, 0, 0.09 * ease_in(2.7, 3.2))}
	look_at_("bajusz", 0.0, -0.32 * ease_in(1.3, 1.9))
	rig("bajusz").mouth_force = 1.5 if t > 2.05 and t < 2.75 else -1.0
	var k := ease_in(3.15, 4.05)
	if k > 0.0:
		var b := rig("bajusz").global_basis
		var from := rig("bajusz").global_position + b * Vector3(0.30, 0.55, -0.30)
		var lens: Vector3 = path[3][1]
		var to: Vector3 = lens + ((path[3][2] as Vector3) - lens).normalized() * 0.17 + Vector3(0, -0.02, 0)
		(pose("bajusz")[1]).hand[1] = {"grab": from.lerp(to, k), "fingers": (to - from).normalized(), "back": Vector3(0, 1, 0), "pose": "reach"}

## Out through the gate, all four, with the handcart.
func _set_kapu() -> void:
	long = 4.0
	hour(0.16, 0.12)
	clear_snails()
	bare()
	p.spawn_at(ground(Vector3(-40, 0, -18)), 0.0)
	var g := Vector3(-6.3, 0, -10.0)
	var o := [["bajusz", Vector3(0.05, 0, 2.6), "2.2"], ["piros", Vector3(-0.75, 0, 1.0), "1"], ["sarga", Vector3(0.62, 0, 0.3), "1"], ["szemuveg", Vector3(0.72, 0, 3.4), "1"]]
	for q in o:
		var from: Vector3 = g + (q[1] as Vector3)
		friend(q[0], from + Vector3(0, 0, 1.6), 0.0, "walk", -0.05, true, 0.0)
		walk(q[0], [from + Vector3(0, 0, 1.6), g + Vector3(q[1].x * 0.9, 0, -7.4)], 1.18, -2.0)
	m._sync_cart()
	if m.cart:
		m.cart.stand(g + Vector3(0, 0, 5.2), 0.0)
		m.cart_by = fid("bajusz")
		m.cart.take(m.remotes[fid("bajusz")])
	path = [[0.0, ground(g + Vector3(0.9, 0, -5.4), 0.62), ground(g + Vector3(0.0, 0, 0.6), 0.80), 40.0], [4.2, ground(g + Vector3(1.3, 0, -8.0), 0.85), ground(g + Vector3(-0.1, 0, -2.6), 0.78), 42.0]]
	talkers = {fid("sarga"): [0.2, 1.9], fid("piros"): [1.7, 3.4], fid("szemuveg"): [2.9, 4.2]}

## Mud.
func _set_csuszas() -> void:
	long = 2.0
	hour(0.44, 0.5)
	clear_snails()
	bare()
	var o := _spot("53.4,-29.6")
	var way := _yaw("0")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	p.spawn_at(ground(o - f * 30.0), way)
	friend("piros", o - r * 2.7, way - PI / 2, "run", -0.1, true, 0.9)
	walk("piros", [o - r * 3.4, o + r * 0.1], 2.9, -0.62, "run", "idle")
	friend("sarga", o + f * 1.6 + r * 1.0, way + PI - 0.25, "idle", -0.15)
	path = [[0.0, ground(o - f * 2.5 + r * 0.3, 0.62), ground(o + r * -0.25, 0.60), 46.0], [2.4, ground(o - f * 2.2 + r * 0.35, 0.60), ground(o + r * 0.35, 0.46), 42.0]]

func _go_csuszas(_dt: float) -> void:
	var rp: RemotePlayer = m.remotes[fid("piros")]
	at(0.70, "slip", func() -> void:
		var q := rp.global_position
		var out: Array = []
		for i in 6:
			out.append([30.0 + 2.0 * i, i % 2])
		Net.to_all("snail_add", m.field.spill(out, q + Vector3(0.35, 0, 0)))
		rp.fall()
		rp.rig.mouth_force = 0.6
		tracks[fid("piros")]["fill"] = 0.0
		Game.play_at("slide", q, m, 0.0)
		Game.play_at("plop", q, m, 2.0))
	at(1.10, "laugh", func() -> void:
		talkers[fid("sarga")] = [1.10, 2.4])

## At Dezső's: the bucket onto the scale, money.
func _set_eladas() -> void:
	long = 4.0
	hour(0.62, 0.25)
	hud_quiet()
	Game.money = 12400
	var q: Vector3 = m.world.stall(float(m._args.get("x", "0.15")), float(m._args.get("z", "-1.75")))
	me(q, m.world.stall_yaw + PI + float(m._args.get("yaw", "0.0")), -0.05)
	p.set_lamp(true)
	into_bucket(46)
	friend("sarga", m.world.stall(1.15, -1.7), m.world.stall_yaw + PI + 0.35, "idle", -0.1, true, 0.8)

func _go_eladas(dt: float) -> void:
	legs(Vector3.INF)
	var face: Vector3 = m.buyer.global_position + Vector3(0, 1.0, 0)
	var scale_: Vector3 = m.world.scale_pos + Vector3(0, 0.9, 0)
	eyes(face if t < 0.35 or t > 2.4 else scale_, dt, 0.35)
	at(0.7, "sell", func() -> void: p.said.emit("sell", null))

## A whole patch with one pull of the rake.
func _set_gereblye() -> void:
	long = 3.34
	hour(0.5, 0.4)
	hud_quiet()
	clear_snails()
	var o := _spot("-62,-24")
	var way := _yaw("-90")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	me(o, way, -0.45)
	p.set_lamp(true)
	into_bucket(24)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for c in [[1.25, 0.05], [2.75, 0.2]]:
		for i in 11:
			var a := rng.randf() * TAU
			var d := 0.62 * sqrt(rng.randf())
			var s := snail(o + f * (c[0] + sin(a) * d) + r * (c[1] + cos(a) * d), rng.randf_range(29.0, 41.0), 0 if rng.randf() < 0.6 else 1, rng.randf() * TAU, rng.randf() * 9.0)
			if i == 0:
				_list.append(s)
	friend("piros", o + f * 6.2 + r * -2.0, way + 2.4, "crouch", -0.9)

func _go_gereblye(dt: float) -> void:
	_go_szedes(dt)

## The deer comes from behind.
func _set_szarvas() -> void:
	long = 3.34
	hour(0.46, 0.3)
	clear_snails()
	bare()
	var o := _spot("53.4,-29.6")
	var way := _yaw("20")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	p.spawn_at(ground(o - f * 40.0), way)
	friend("bajusz", o, way + PI - 0.75, "crouch", -0.7, true, 0.9)
	var b: Array = []
	for i in 30:
		b.append([32.0, 0])
	m.buckets[fid("bajusz")] = b
	for q in [[0.55, 0.45], [0.75, 0.15], [0.62, 0.75]]:
		snail(o - f * q[0] + r * q[1], 34.0, 0, q[0] * 7.0)
	m._make_deer(o + f * 2.6 - r * 0.8, true)
	m.deer.victim = fid("bajusz")
	m.deer._set_state(Deer.S.STALK, 50.0)
	path = [[0.0, ground(o - f * 2.75 + r * 0.35, 0.72), ground(o + f * 0.4 - r * 0.1, 0.74), 44.0], [3.0, ground(o - f * 2.55 + r * 0.45, 0.70), ground(o + f * 0.5 - r * 0.25, 0.78), 42.0]]

func _go_szarvas(_dt: float) -> void:
	if m.deer and m.deer.carry != 0:
		at(-9.0, "gone", func() -> void:
			print("[film] the deer has it at ", t)
			var rp: RemotePlayer = m.remotes[fid("bajusz")]
			rp.rig.mouth_force = 0.6
			var tr: Dictionary = tracks[fid("bajusz")]
			tr.still = "idle"
			tr.pitch = 0.05
			tr.yaw = float(tr.yaw) + 2.6)

## ... and off it goes with it: after it!
func _set_hajsza() -> void:
	long = 3.34
	hour(0.46, 0.3)
	hud_quiet()
	clear_snails()
	var o := _spot("50.0,-29.6")
	var way := _yaw("90")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	me(o, way, -0.1)
	p.set_lamp(true)
	into_bucket(30)
	m._make_deer(o + f * 1.6 + r * 0.3, true)
	m.deer.victim = Net.me()
	friend("sarga", o + f * 7.0 + r * -3.2, way + 2.2, "idle", -0.1)
	friend("piros", o + f * 9.0 + r * 3.0, way + 3.6, "crouch", -0.7)

func _go_hajsza(dt: float) -> void:
	at(-1.0, "snatch", func() -> void:
		m.deer.carry = Net.me()
		m._host_deer_event({"grab": Net.me()})
		m.deer._target = m.deer.position + Vector3(-sin(p.yaw), 0, -cos(p.yaw)) * 22.0
		m.deer._set_state(Deer.S.FLEE, 9.0))
	if m.deer:
		eyes(m.deer.global_position + Vector3(0, 0.75, 0), dt, 0.2)
		legs(m.deer.global_position, 1.0, true)

## Somebody else likes snails too.
func _set_suni() -> void:
	long = 1.67
	hour(0.5, 0.35)
	clear_snails()
	bare()
	var o := _spot("53.4,-29.6")
	var way := _yaw("30")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	p.spawn_at(ground(o - f * 40.0), way)
	_list = [snail(o + r * 0.02, 38.0, 0, way + 1.2, 2.2)]
	snail(o + f * 0.35 + r * 0.55, 31.0, 1, way - 1.0, 6.2)
	m._make_hog(o + f * 0.55 - r * 0.75)
	m.hog._snail_id = (_list[0] as Snail).id
	m.hog._set_state(Hedgehog.S.SEEK, 20.0)
	friend("sarga", o + f * 2.6 + r * 0.9, way + PI + 0.2, "idle", -0.55)
	path = [[0.0, ground(o - f * 0.62 + r * 0.42, 0.13), ground(o + f * 0.08 - r * 0.14, 0.09), 46.0], [2.4, ground(o - f * 0.52 + r * 0.36, 0.12), ground(o + f * 0.05 - r * 0.08, 0.10), 40.0]]

## The places, one after the other.
func _place(from: String, to: String, fov := 50.0, k := 0.42, rain := 0.25, secs := 1.67) -> void:
	long = secs
	hour(k, rain)
	bare()
	var a := String(m._args.get("from", from)).split_floats(",")
	var b := String(m._args.get("to", to)).split_floats(",")
	var c := Vector3(a[0], a[1], a[2])
	var d := Vector3(b[0], b[1], b[2])
	var side := (d - c).cross(Vector3.UP).normalized()
	fov = float(m._args.get("fov", fov))
	path = [[0.0, c - side * 0.22, d, fov], [secs, c + side * 0.22, d, fov * 0.965]]
	p.spawn_at(ground(c + Vector3(0, 0, 60)), 0.0)

func _set_erdo() -> void:
	_place("-16.0,0.9,-78.0", "-24.0,0.7,-86.0", 46.0, 0.40, 0.3)

func _set_nadas() -> void:
	_place("62.0,1.5,-42.0", "72.0,1.2,-52.0", 46.0, 0.34, 0.1)

func _set_kilato() -> void:
	_place("131.6,10.6,-128.6", "20.0,2.0,-40.0", 40.0, 0.30, 0.0)

func _set_pince() -> void:
	_place("0.0,1.0,2.0", "0.0,0.8,-6.0", 56.0, 0.5, 0.0)

## The village comes alive again, lamp by lamp.
func _set_falu() -> void:
	long = 5.0
	hour(0.40, 0.06)
	bare()
	p.spawn_at(ground(Vector3(-40, 0, -18)), 0.0)
	Game.village = []
	m.world.things.refresh()
	var c := String(m._args.get("from", "-9.2,1.7,-12.6")).split_floats(",")
	var d := String(m._args.get("to", "-12.6,2.9,-26.0")).split_floats(",")
	path = [[0.0, Vector3(c[0], c[1], c[2]), Vector3(d[0], d[1], d[2]), 58.0], [5.2, Vector3(c[0], c[1] + 0.5, c[2]) + (Vector3(d[0], 0, d[2]) - Vector3(c[0], 0, c[2])) * 0.12, Vector3(d[0], d[1] + 0.4, d[2]), 54.0]]

func _go_falu(_dt: float) -> void:
	var when := {"lampak": 0.83, "bolt": 1.67, "ora": 2.5, "szinpad": 3.33}   # on the beat (zene.py)
	for id: String in when:
		at(when[id], id, func() -> void:
			Game.village.append(id)
			m.world.things.refresh()
			if id == "szinpad":
				m.world.things.stage_lights(true, 0.8))

## In the shed: the rake comes down from the wall.
func _set_feszer() -> void:
	long = 3.34
	hud_quiet()
	Game.money = 31850
	Game.lv.tool = 2
	(m.world as WorldBase).shed.refresh() if (m.world as WorldBase).shed.has_method("refresh") else null
	Net.players[Net.me()].look = CharRig.sanitize(LOOKS.szemuveg)

func _shelf(k: int) -> Vector3:
	var sh: Shed = (m.world as WorldBase).shed
	return sh.to_global(sh._room(Shed.PLACES[k]).get_center())

func _go_feszer(dt: float) -> void:
	var want := 8                          # Shed.PLACES: the rake
	var from := 3
	if not _done.has("stand"):
		_done["stand"] = true
		var c := _shelf(want)
		var out := Shed._away(Shed.PLACES[want])
		p.spawn_at(Vector3(c.x + out.x * 1.55 + 0.55, 0, c.z + out.z * 1.55), atan2(out.x, out.z))
		p.pitch = 0.0
	eyes(_shelf(from) if t < 0.15 else _shelf(want), dt, 0.22)
	legs(_shelf(want) + Shed._away(Shed.PLACES[want]) * 1.2 if t > 0.1 else Vector3.INF, 0.06, false, 0.6)
	at(1.45, "buy", func() -> void: Input.action_press("interact"))
	at(1.60, "let", func() -> void: Input.action_release("interact"))

## The festival, as the game itself shows it: its own film, wound on to where we want it.
func _fest_from(at_: float, secs: float) -> void:
	long = secs
	m.running = false
	m._fest_how = "stage"
	m.fest.still()
	if m.cart:
		m.cart.visible = false
	var film := FestShow.new()
	film.world = m.world
	film.crowd = m.crowd
	film.buyer = m.buyer
	film.ui = m.ui
	film.player = p
	m.film = film
	m.add_child(film)
	p.set_lamp(false)
	p.show_hands(false)
	p.enabled = false
	p.rig.set_first_person(false)
	p.set_look_of_film() if p.has_method("set_look_of_film") else null
	var st: Transform3D = m.world.things.stage
	var i := 1
	for who: String in ["bajusz", "sarga", "piros"]:
		var q: Vector3 = st * (FestShow.STAND[i] as Vector3)
		friend(who, q, PI, "wave" if i != 2 else "idle", 0.0, false, 0.0)
		tracks[fid(who)]["free"] = true
		(m.remotes[fid(who)] as RemotePlayer).apply_state([q, PI, 0.0, "idle", false, 0, 0.0, false])
		i += 1
	film.start("stage", Net.me())
	m.ui.visible = false
	while film._t < at_ - 2.0:
		film.step(0.05)

func _set_dobogo() -> void:
	_fest_from(7.4, 1.67)

func _set_raketa() -> void:
	_fest_from(23.35, 3.34)

func _go_raketa(_dt: float) -> void:
	var i := 0
	for q: Array in [[-1.1, Vector3(3.0, 17.0, -19.0), 1], [-0.75, Vector3(-9.0, 19.5, -18.0), 3], [0.1, Vector3(8.5, 20.0, -20.0), 2], [0.75, Vector3(-4.5, 22.0, -21.0), 1], [1.25, Vector3(1.5, 18.0, -17.0), 0]]:
		at(q[0], "r%d" % i, func() -> void: m.film._rocket(q[1], q[2]))
		i += 1
	for who: String in ["bajusz", "sarga"]:
		at(-0.4 if who == "sarga" else 0.9, "w" + who, func() -> void: (m.remotes[fid(who)] as RemotePlayer).rig.play("wave", 0.15))

## The rare ones at home, each in its own tank.
func _set_gyujtemeny() -> void:
	long = 1.67
	bare()
	var a := String(m._args.get("from", "-6.4,1.62,-3.55")).split_floats(",")
	var b := String(m._args.get("to", "-9.6,1.18,-3.2")).split_floats(",")
	var c := Vector3(a[0], a[1], a[2])
	var d := Vector3(b[0], b[1], b[2])
	path = [[0.0, c, d + Vector3(0.12, 0, 0), float(m._args.get("fov", 34.0))], [1.67, c.lerp(d, 0.10), d - Vector3(0.12, 0, 0), float(m._args.get("fov", 34.0)) * 0.96]]

## How long a picture takes, and what of it (not a shot: --trailer=meres).
var _bench: Array = []
var _bench_i := -1
var _bench_n := 0
var _bench_t := 0

func _set_meres() -> void:
	_set_szedes()
	long = 9e9
	lead = 9e9
	_bench = [["alap", {}], ["ny 0.67", {"res_scale": 0.67}], ["ny 0.67 fu 0.5", {"grass": 0.5}], ["arny 1", {"shadows": 1}], ["kod ki", {"vfog": false}], ["ssao ki", {"ssao": false}], ["latas 0.6", {"view": 0.6}], ["ny 1.0", {"res_scale": 1.0}]]

func _go_meres(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if _bench_n == 0:
		_bench_i += 1
		if _bench_i >= _bench.size():
			get_tree().quit()
			return
		for k: String in _bench[_bench_i][1]:
			Game.settings[k] = _bench[_bench_i][1][k]
		Game.apply_graphics()
	elif _bench_n == 3:
		_bench_t = now
	elif _bench_n == 6:
		print("[film] meres %-16s %6.0f ms, %d draws, %d k tris" % [_bench[_bench_i][0], (now - _bench_t) / 3.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		_bench_n = -1
	_bench_n += 1
