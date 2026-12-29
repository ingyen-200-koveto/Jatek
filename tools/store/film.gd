extends Node
## The trailer, played by the game itself, one shot in a run:
##   godot --path . --write-movie DIR/f.png --fixed-fps 30 -- --auto --solo --map=szel --trailer=szedes ...
## Everything in a shot is the real game: hands, HUD, snails, animals, weather. Only the keys are pressed
## from here, and the friends are puppets (they move the way network players do).
## One magenta frame stands right before the first one that counts (trailer.py cuts there).
## --film_pass=kep: the picture without the display; =hud: the display alone (--hud_bg=0|1: on black, on white),
## so that the slow picture is made once and the display in every language.
## --film_step=N: to try a shot out: draws only every Nth frame and saves those as DIR/NNN.png (--film_out=DIR).
## --trailer=szedes@2.2+4.1,eladas@1.9: with moments (seconds) behind the name only those are drawn and saved: the
## pictures for the store page.

const Pose := preload("res://tools/store/pose.gd")
const LOOKS := {
	"piros": {"skin": "e8b894", "top": "pulcsi", "top_color": "2f6f8f", "hat": "sapka", "hat_color": "c53a2f", "hair": "oldalt", "hair_color": "6b4424", "eyes": "eber", "mouth": "vigyor", "nose": "gomb"},
	"sarga": {"skin": "8d5a3b", "top": "esokabat", "top_color": "f2c230", "hat": "trucker", "hat_color": "e2672b", "hair": "copf", "hair_color": "1d1612", "eyes": "eber", "mouth": "vigyor", "brows": "vekony"},
	"bajusz": {"skin": "d49a73", "top": "ing", "top_color": "4d7a32", "bottom": "kertesz", "bottom_color": "3d6fb6", "hat": "cowboy", "hat_color": "b08a5a", "hair": "kopasz", "hair_color": "8c8c88", "fh": "bajusz", "eyes": "eber", "mouth": "vigyor"},
	"szemuveg": {"skin": "e6b48e", "top": "esokabat", "top_color": "d9542b", "hat": "eso", "hat_color": "f2c230", "hair": "konty", "hair_color": "b9442a", "acc": "szemuveg", "nose": "hosszu", "eyes": "eber", "mouth": "mosoly", "brows": "vekony"},
	"kalap": {"skin": "b97a52", "top": "pulcsi", "top_color": "8e2f4f", "bottom": "rovid", "bottom_color": "b08a5a", "hat": "kalap", "hat_color": "e0bd6c", "hair": "gondor", "hair_color": "3b2618", "nose": "gomb", "eyes": "eber", "mouth": "vigyor", "brows": "vekony", "feet": "gumicsizma", "feet_color": "2f8f8a"},
}
const NAMES := {"piros": "Cody", "sarga": "Sadie", "bajusz": "Hank", "szemuveg": "Betsy", "kalap": "June"}

var m: Node                            # main.gd
var shot := ""
var t := -2.0                          # seconds into the shot; it runs up before 0
var long := 4.0
var lead := 0.20                       # how long before 0 the picture is switched on, to settle
var cam: Camera3D                      # null: through the player's eyes
var path: Array = []                   # of the camera: [t, from, to, fov]
var shake := 0.006
var tracks := {}                       # friend -> how it walks
var talkers := {}                      # friend -> [from, till]
var dim := 1.0                         # the crew's headlamps in this shot, against what they are in the game
var poses := {}                        # friend -> the two Pose modifiers of its rig (made when asked for)
var lights: Array = []                 # the crew's own lamps
var paw: FpHand                        # the hand that reaches into the lens
var _started := false
var _n := 0
var _done := {}
var _yv := 0.0
var _pv := 0.0
var _flag: ColorRect
var _saved := 0
var p: Player

var _queue: Array = []
var _moments: Array = []               # the frames wanted of this shot (none: every film_step-th)
var _village: Array = []               # what has been mended, as it was when the film began

func setup(main: Node, name: String) -> void:
	m = main
	_queue = Array(name.split(","))       # (several one after the other: only for trying them out)
	_next()
	process_priority = 100               # after everybody else has moved
	process_mode = Node.PROCESS_MODE_ALWAYS

func _next() -> void:
	var q: PackedStringArray = String(_queue.pop_front()).split("@")
	shot = q[0]
	_moments = Array(q[1].split("+")).map(func(x: String) -> int: return int(round(float(x) * 30.0))) if q.size() > 1 else []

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
	if m._args.has("sharp"):                       # (a test: how much the enlarged picture is sharpened, 0 the most)
		get_tree().root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		get_tree().root.fsr_sharpness = float(m._args.sharp)
	if m._args.has("film_ido"):
		RenderingServer.frame_post_draw.connect(func() -> void:
			print("[film] drawn at %.1f s, frame %d, t %.2f, 3d %s" % [Time.get_ticks_msec() / 1000.0, Engine.get_process_frames(), t, not get_tree().root.disable_3d]))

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
			if _village.is_empty():
				_village = Game.village.duplicate()
			mended(_village)
			call("_set_" + shot)
			long = _num("long", long)
			_step(dt)
		return
	t += dt
	_step(dt)
	var live := t >= -lead and t < long + 0.1
	get_tree().root.disable_3d = not live or hud_only()
	if String(m._args.get("film_pass", "")) == "kep":
		m.ui.visible = false
	_flag.visible = t >= -dt * 1.5 and t < -dt * 0.5
	if _flag.visible:
		print("[film] ", shot, " begins after frame ", Engine.get_process_frames(), " at ", Time.get_ticks_msec() / 1000.0, " s")
	if m._args.has("film_step"):
		var every := int(m._args.film_step)
		var k := int(round(t / dt))
		var shoot := (t >= -0.001 and k % every == 0) if _moments.is_empty() else k in _moments
		# (with volumetric fog the frames before one that is kept have to be drawn as well: --film_warm=2)
		var warm := int(m._args.get("film_warm", "0"))
		var near_ := posmod(-k, every) <= warm if _moments.is_empty() else _moments.any(func(q: int) -> bool: return q >= k and q - k <= maxi(warm, 1))
		var draw: bool = live and (k > -3 and k < 1 and _moments.is_empty() or near_)
		RenderingServer.render_loop_enabled = draw
		get_tree().root.disable_3d = not draw or hud_only()          # (now and then it draws one all the same)
		if shoot and live:
			_flag.visible = false
			_save.call_deferred()
	if t >= long + 0.15 or (not _moments.is_empty() and _n > 70 and int(round(t / dt)) > int(_moments.max())):
		print("[film] ", shot, " done, ", _n, " frames")
		if NanGuard.live:
			print("[film] mended pixels so far [broken, glaring, where, below black]: ", NanGuard.live.tally())
		if _queue.is_empty():
			set_process(false)
			await Game._settle()
			get_tree().quit()
		else:
			_clear()
	_n += 1

## So much of the town has been mended.
func mended(what: Array) -> void:
	if Game.village != what and m.world is WorldValley:
		Game.village = what.duplicate()
		m.world.things.refresh()

## Everything back as it was, for the next one.
func _clear() -> void:
	_next()
	_started = false
	_saved = 0
	_n = 0
	_done.clear()
	_list.clear()
	tracks.clear()
	talkers.clear()
	dim = 1.0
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
	m.bikes.clear()
	m.birds.clear()
	m.cart_by = 0
	m.running = true
	clear_snails()
	p.paper.open(false)
	if p.slip_t >= 0.0:
		p.slip_t = -1.0
	p.set_lost(false)
	p.enabled = true
	p.show_hands(not at_base())            # (at home they are in their pockets)
	p.camera.make_current()
	m.ui.visible = true

func _save() -> void:
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	im.save_png("%s/%s_%03d.png" % [m._args.film_out, shot, _saved])
	_saved += 1
	print("[film] %s %d at %.1f s" % [shot, _saved - 1, Time.get_ticks_msec() / 1000.0])

func _step(dt: float) -> void:
	m._hint = ""                           # (no advice at the lower edge, and W-SLOW has nothing to say)
	m._hint_t = 0.0
	m._on_air = null
	if m.world is WorldValley:
		(m.world as WorldValley).things.works._air.hush()
	if m.buyer and m.buyer._news:
		m.buyer._news.hush()
	for id: int in tracks:
		_walk_friend(id)
	if not _moments.is_empty():
		for rp in m.remotes.values():                         # nobody blinks into a picture
			(rp as RemotePlayer).rig._blink_t = 9.0
			(rp as RemotePlayer).rig._blink_age = 9.0
	if cam or shot in ["dobogo", "raketa"]:
		for rp in m.remotes.values():
			(rp as RemotePlayer).rig.tag.visible = false      # names only where there is a display as well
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
	m.birds.clear()
	m.birds.at = 1e9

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

## The film crew moves out of the way what stands before the lens: every tree, bush or thing whose foot is so near to a place.
func set_aside(where: Vector3, r: float, says := "") -> void:
	for n: Node in m.world.find_children("*", "GeometryInstance3D", true, false):
		var mi := n as MultiMeshInstance3D
		if mi != null and mi.multimesh != null and mi.multimesh.instance_count > 0 and not String(mi.get_meta("kind", "")).begins_with("cover"):
			var x := mi.global_transform
			for i in mi.multimesh.instance_count:
				var q := mi.multimesh.get_instance_transform(i)
				var d := x * q.origin - where
				if Vector2(d.x, d.z).length() < r and String(mi.get_meta("kind", "")).left(4) in ["bush", "tree", "snag"]:
					print("[film] aside: ", mi.get_meta("kind"), " ", i, " at ", x * q.origin)
					mi.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), q.origin))
		elif mi == null and says != "":
			var g := n as GeometryInstance3D
			var d := g.global_position - where
			if Vector2(d.x, d.z).length() < r and (String(g.name) + ("" if not g is MeshInstance3D or (g as MeshInstance3D).mesh == null else (g as MeshInstance3D).mesh.resource_name)).contains(says):
				print("[film] aside: ", g.name, " at ", g.global_position)
				g.visible = false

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

## What the picture is lit by at night besides everybody's own lamps: a warm one from the side of the lens (whoever
## holds it has a headlamp too), and the moon from behind.
func night_light(from: Vector3, at_: Vector3, warm := 1.4, moon := 2.4) -> void:
	var f := Vector3(at_.x - from.x, 0, at_.z - from.z).normalized()
	var r := Vector3(-f.z, 0, f.x)
	light(from + Vector3(0, 0.75, 0) - r * 0.7, at_, warm, Color(1.0, 0.85, 0.64), 38.0)
	light(at_ + f * 3.2 + r * 2.2 + Vector3(0, 2.8, 0), at_, moon, Color(0.52, 0.66, 1.0), 42.0)
	light(at_ + f * 3.0 - r * 2.6 + Vector3(0, 2.4, 0), at_, moon * 0.55, Color(0.52, 0.66, 1.0), 42.0)

## The body bent and the hands put somewhere, on top of what it is doing.
func pose(who: String) -> Array:
	if not poses.has(who):
		poses[who] = Pose.on((m.remotes[fid(who)] as RemotePlayer).rig)
	return poses[who]

func rig(who: String) -> CharRig:
	return (m.remotes[fid(who)] as RemotePlayer).rig

## Another mouth on the same face.
func mouth(who: String, kind: String) -> void:
	var r := rig(who)
	r.look.mouth = kind
	for n: String in r.meshes:
		if n.begins_with("mouth_"):
			(r.meshes[n] as MeshInstance3D).visible = n == "mouth_" + kind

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
	Game.xp = 0
	if Game.money < 1000:
		Game.money = 6850
	for k in ["hint_start", "hint_lamp", "hint_map", "hint_time", "hint_some", "hint_crouch", "hint_full", "hint_start_" + String(m._place)]:
		m._hints_seen[k] = true

func friend(who: String, pos: Vector3, yaw := 0.0, anim := "idle", pitch := -0.4, lamp := true, fill := 0.6) -> RemotePlayer:
	var id := 101 + LOOKS.keys().find(who)
	Net.players[id] = {"name": NAMES[who], "look": CharRig.sanitize(LOOKS[who])}
	if at_base():                          # (at home only those are out in the yard who walk about)
		if not m.remotes.has(id):
			var walker := RemotePlayer.new()
			walker.process_mode = Node.PROCESS_MODE_PAUSABLE
			walker.home = true
			m.add_child(walker)
			walker.setup(id, NAMES[who], Net.players[id].look)
			walker.position = pos
			m.remotes[id] = walker
		m._roamers[id] = 1e12
	else:
		m._sync_remotes()
	var rp: RemotePlayer = m.remotes[id]
	rp.rig.tag.visible = cam == null and not hud_only()    # (names over their heads: only where there is a display as well)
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
	rp.apply_state([ground(pos), yaw, float(tr.pitch), anim, bool(tr.lamp), int(tr.get("hold", 0)), float(tr.fill), anim.begins_with("crouch")])
	if dim != 1.0 and bool(tr.lamp):
		rp.rig.lamp.light_energy = float(Game.beam()[0]) * 0.8 * dim

func snail(pos: Vector3, mm := 34.0, sp := 0, yaw := 0.0, sd := -1.0) -> Snail:
	var d: Dictionary = m.field.make_snail(ground(pos))
	d.mm = mm
	d.sp = sp
	d.yaw = yaw
	d.born = m.field.time - 60.0
	if sd >= 0.0:
		d.seed = sd
	return m.field.add(d)

## A snail right before the lens: a shell made of far more pieces, and a body that is round between the points it has.
func fine(s: Snail) -> Snail:
	var shape := Snail.shape_of(s.species)
	s.shell.mesh = MeshLib.shell_mesh(560, 72, shape)
	s.body.mesh = _round_body(shape)
	return s

var _bodies := {}

func _round_body(shape: String) -> ArrayMesh:
	if _bodies.has(shape):
		return _bodies[shape]
	const N := 4                                   # every edge becomes so many
	var a: Array = MeshLib.body_mesh(shape).surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	if a[Mesh.ARRAY_INDEX] != null:
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var v2 := PackedVector3Array()
		var c2 := PackedColorArray()
		for i in ix:
			v2.append(v[i])
			c2.append(c[i])
		v = v2
		c = c2
	# one normal for all that meet in a point
	var sum := {}
	for i in range(0, v.size(), 3):
		var n := (v[i] - v[i + 2]).cross(v[i] - v[i + 1])
		for j in 3:
			var at_ := Vector3i((v[i + j] * 20000.0).round())
			sum[at_] = (sum.get(at_, Vector3.ZERO) as Vector3) + n
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pc := PackedColorArray()
	var pu := PackedVector2Array()
	var pi := PackedInt32Array()
	for i in range(0, v.size(), 3):
		var n: Array[Vector3] = []
		for j in 3:
			n.append((sum[Vector3i((v[i + j] * 20000.0).round())] as Vector3).normalized())
		var first := pv.size()
		for x in N + 1:
			for y in N + 1 - x:
				var b := Vector3(float(N - x - y), float(x), float(y)) / N
				var p0 := v[i] * b.x + v[i + 1] * b.y + v[i + 2] * b.z
				var out := Vector3.ZERO
				for j in 3:
					out += (p0 - n[j] * (p0 - v[i + j]).dot(n[j])) * b[j]
				pv.append(p0.lerp(out, 0.75))
				var m2 := n[0] * b.x + n[1] * b.y + n[2] * b.z
				pn.append(m2.normalized() if m2.length() > 0.001 else Vector3.UP)
				pc.append(c[i] * b.x + c[i + 1] * b.y + c[i + 2] * b.z)
				pu.append(Vector2.ZERO)
		# (the points of column x begin after the columns before it, each one shorter than the last)
		for x in N:
			var c0 := first + x * (N + 1) - x * (x - 1) / 2
			var c1 := c0 + N + 1 - x
			for y in N - x:
				pi.append_array([c0 + y, c1 + y, c0 + y + 1])
				if y < N - x - 1:
					pi.append_array([c1 + y, c1 + y + 1, c0 + y + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_NORMAL] = pn
	arr[Mesh.ARRAY_COLOR] = pc
	arr[Mesh.ARRAY_TEX_UV] = pu
	arr[Mesh.ARRAY_INDEX] = pi
	var done := ArrayMesh.new()
	done.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_bodies[shape] = done
	return done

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
	gear(1, 1)
	hour(float(m._args.get("hour", "0.32")), 0.45)
	hud_quiet()
	clear_snails()
	var o := _spot("-66,-24")
	var way := _yaw("-90")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	me(o, way, -0.30)
	p.set_lamp(true)
	into_bucket(3)
	var q := [[2.15, 0.12, 39.0, 0], [3.1, -0.34, 34.0, 1], [4.05, 0.30, 39.5, 0], [5.1, -0.22, 38.0, 0], [6.1, 0.25, 36.0, 0],
		[7.1, -0.30, 39.0, 0], [8.2, 0.05, 35.0, 1], [9.2, -0.30, 38.5, 0], [10.2, 0.1, 37.0, 0],
		[11.2, -0.28, 39.0, 0], [12.2, 0.2, 38.0, 0], [13.2, -0.2, 39.5, 0], [14.2, 0.15, 36.0, 1]]
	for e in q:
		_list.append(snail(o + f * e[0] + r * e[1], e[2], e[3], way + 1.2, 7.3 + e[0]))
	for i in 14:
		snail(o + f * (2.0 + 0.9 * i) + r * (1.3 * (1 if i % 2 else -1) + 0.12 * i), 26.0 + 0.9 * i, i % 2, i * 1.3)
	friend("piros", o + f * 4.6 + r * -2.1, way + 2.5, "crouch", -0.75)
	friend("bajusz", o + f * 7.4 + r * 1.7, way + 2.9, "walk", -0.4)
	walk("bajusz", [o + f * 9.4 + r * 3.6, o + f * 7.6 + r * 1.5], 0.7, -1.0, "walk", "crouch")
	friend("sarga", o + f * 10.5 + r * -1.4, way + 1.2, "walk", -0.4)
	walk("sarga", [o + f * 11.5 + r * -0.2, o + f * 9.5 + r * -5.0], 0.6, -2.0, "walk", "idle")

func _go_szedes(dt: float) -> void:
	while not _list.is_empty() and (not is_instance_valid(_list[0]) or (_list[0] as Snail).state != Snail.State.CRAWL):
		_list.pop_front()
	if _list.is_empty() or t < -0.8:
		legs(Vector3.INF)
		if _list.is_empty():
			eyes(p.camera.global_position + Vector3(-sin(p.yaw), -0.12, -cos(p.yaw)), dt, 0.5)
		return
	var s := _list[0] as Snail
	var to := s.global_position + Vector3(0, 0.17, 0)
	eyes(to, dt, 0.13)
	legs(to, 2.05)
	# (another one may lie closer to the middle of the view: that will do as well)
	if t > 0.25 and p.candidate and p.candidate.global_position.distance_to(s.global_position) < 0.8:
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
	paw = null
	tracks[fid("bajusz")]["goal"] = tracks[fid("bajusz")].pts[1]
	tracks[fid("bajusz")]["nearer"] = f * -0.34

func _go_szem(_dt: float) -> void:
	var tr: Dictionary = tracks[fid("bajusz")]
	tr.pitch = lerpf(-0.30, -0.95, ease_in(1.7, 2.3))
	var lean := ease_in(1.95, 2.7)
	(pose("bajusz")[0]).turn = {"spine": Vector3(0.42 * lean, 0, 0.05 * lean * sin(t * 2.0)), "head": Vector3(0.10 * lean, 0, 0.09 * ease_in(2.7, 3.2))}
	look_at_("bajusz", 0.0, -0.32 * ease_in(1.3, 1.9))
	rig("bajusz").mouth_force = 1.5 if t > 2.05 and t < 2.75 else -1.0
	# he bends down and his hand comes for us: a hand of its own, for his arm is too short for that
	var r := rig("bajusz")
	var b := r.global_basis.orthonormalized()
	var down := ease_in(3.0, 4.0)
	(pose("bajusz")[0]).turn.spine.x += 0.30 * down
	tr.pts[1] = (tr.goal as Vector3) + (tr.nearer as Vector3) * down
	var k := clampf((t - 3.02) / 1.08, 0.0, 1.0)
	k = k * k * (2.2 - 1.2 * k)
	if k > 0.0:
		if paw == null:
			paw = FpHand.make(false, r.look)
			for g: VisualInstance3D in paw.find_children("*", "VisualInstance3D", true, false):
				g.layers = 1
			add_child(paw)
			lights.append(paw)
			paw.pose("rest", true)
			paw.quick = 6.0
		(r.arms.hands[1] as FpHand).visible = false
		(pose("bajusz")[1]).gone = ["forearm.R"]
		var shut := ease_in(3.92, 4.16)            # in the end it is all glove
		var shoulder := r.global_position + b * Vector3(0.27, 0.66, -0.12)
		var lens := cam.global_position
		var ahead := -cam.global_basis.z
		var to := lens + ahead * lerpf(0.085, 0.040, shut) + cam.global_basis.y * lerpf(-0.012, 0.004, shut)
		var from := shoulder + b * Vector3(0.10, -0.20, -0.16)
		var at_ := from.lerp(to, k) + Vector3(0, 0.05 * sin(k * PI), 0) - cam.global_basis.x * 0.06 * sin(k * PI)
		var way := (lens - shoulder).normalized().slerp(-ahead, 0.35 * k).normalized()
		var tf := ArmRig._facing(way, Vector3(0, 1, 0).lerp(cam.global_basis.y, k), Vector3.ZERO)
		tf.basis = tf.basis.scaled(Vector3.ONE * (1.0 + 0.5 * shut))
		tf.origin = at_ - tf.basis * Pose.FROM_WRIST
		paw.global_transform = tf
		paw.pose("reach" if k < 0.86 else "pinch")
		paw.aim(shoulder.lerp(at_, 0.35))
		(pose("bajusz")[1]).hand[1] = {"grab": at_, "fingers": way, "back": Vector3(0, 1, 0), "pose": "reach"}

## Out through the gate, all five, with the handcart.
func _set_kapu() -> void:
	long = 4.0
	dim = _num("dim", 0.55)
	gear(1, 1, 1, 0, 1)
	hour(0.16, 0.12)
	clear_snails()
	bare()
	p.spawn_at(ground(Vector3(-40, 0, -18)), 0.0)
	var g := Vector3(-6.3, 0, -10.0)
	var o := [["bajusz", Vector3(-0.55, 0, 2.5), -1.35], ["piros", Vector3(0.05, 0, 4.0), -0.15], ["sarga", Vector3(0.55, 0, 1.9), 0.95], ["szemuveg", Vector3(0.62, 0, 3.3), 2.15], ["kalap", Vector3(-0.35, 0, 1.2), -2.6]]
	for q in o:
		var from: Vector3 = g + (q[1] as Vector3)
		friend(q[0], from, 0.0, "walk", -0.05, true, 0.0)
		walk(q[0], [from, g + Vector3(q[1].x, 0, -0.35), g + Vector3(q[2], 0, -3.4 if q[0] != "kalap" else -3.0), g + Vector3(q[2], 0, -9.0)], 1.18 if q[0] != "kalap" else 1.07, -2.0)
	m._sync_cart()
	if m.cart:
		m.cart.stand(g + Vector3(-0.55, 0, 4.1), 0.0)
		m.cart_by = fid("bajusz")
		m.cart.take(m.remotes[fid("bajusz")])
	path = [[0.0, ground(g + Vector3(0.9, 0, -5.4), 0.62), ground(g + Vector3(0.0, 0, 0.6), 0.80), 40.0], [4.2, ground(g + Vector3(1.3, 0, -8.0), 0.85), ground(g + Vector3(-0.1, 0, -2.6), 0.78), 45.0]]
	talkers = {fid("sarga"): [0.2, 1.9], fid("piros"): [1.7, 3.4], fid("kalap"): [2.3, 3.6], fid("szemuveg"): [2.9, 4.2]}

## Mud.
func _set_csuszas() -> void:
	long = 3.9
	gear(1, 0)
	hour(0.40, 0.45)
	clear_snails()
	bare()
	var o := _spot("-50.0,-23.0")
	var way := _yaw("-68")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	p.spawn_at(ground(o - f * 30.0), way)
	# he comes running with a full bucket; his seat hits the mud at SLIP + Fall.SEAT: that is where the music comes in
	friend("piros", o - r * 5.0, way - PI / 2, "run", -0.1, true, 0.9)
	walk("piros", [o - r * 5.0, o + r * 9.0], RUN, SLIP - (5.0 - GOES_AT) / RUN, "run", "run")
	friend("sarga", o + f * 1.35 + r * 1.35, way + PI - 0.75, "idle", -0.05)
	path = [[0.0, ground(o - f * 2.75 + r * 0.10, 0.70), ground(o - r * 0.62, 0.64), 47.0], [SLIP - 0.25, ground(o - f * 2.70 + r * 0.12, 0.68), ground(o - r * 0.40, 0.62), 46.0],
		[SLIP + 0.42, ground(o - f * 2.62 + r * 0.15, 0.64), ground(o + r * 0.02, 0.40), 44.0], [SLIP + 1.0, ground(o - f * 2.58 + r * 0.16, 0.62), ground(o + r * 0.10, 0.34), 43.0],
		[4.2, ground(o - f * 2.45 + r * 0.18, 0.62), ground(o + r * 0.14, 0.42), 42.0]]
	night_light(path[0][1], ground(o, 0.6))

const RUN := 3.0                       # how fast he comes (m/s)
const GOES_AT := 0.95                  # and where his boots go: so far before the middle of the picture
const SLIP := 1.50

func _go_csuszas(_dt: float) -> void:
	var id := fid("piros")
	var rp: RemotePlayer = m.remotes[id]
	at(SLIP, "slip", func() -> void:
		var out: Array = []
		for i in 7:
			out.append([30.0 + 2.0 * i, i % 2])
		_from = rp.global_position
		tracks[id]["free"] = true
		var way := -rp.global_basis.z
		Net.to_all("snail_add", m.field.spill(out, ground(_from + way * 0.6), 0.22))
		rp.rig.fall.begin(0)
		tracks[id]["fill"] = 0.25)
	if _done.has("slip"):
		# on along the mud, slower and slower (Player: _slip_v)
		var s := minf(t - SLIP, RUN / 3.5)
		var way := _way(id)
		rp.global_position = ground(_from + way * (RUN * s - 1.75 * s * s))
		rp.apply_state([rp.global_position, atan2(-way.x, -way.z), 0.0, "idle", true, 0, float(tracks[id].fill), false])
	# she sees it, and then she laughs
	at(SLIP + 0.45, "gasp", func() -> void:
		mouth("sarga", "o"))
	at(SLIP + 1.05, "laugh", func() -> void:
		mouth("sarga", "vigyor")
		talkers[fid("sarga")] = [SLIP + 1.05, 3.8])

var _from := Vector3.ZERO

func _way(id: int) -> Vector3:
	var pts: Array = tracks[id].pts
	return Vector3(pts[1].x - pts[0].x, 0, pts[1].z - pts[0].z).normalized()

## At Dezső's: the bucket onto the scale, money.
func _set_eladas() -> void:
	long = 4.0
	gear(1, 1)
	hour(0.62, 0.25)
	hud_quiet()
	Game.money = 12400
	var q: Vector3 = m.world.stall(float(m._args.get("x", "0.10")), -3.35)
	_till = m.world.stall(float(m._args.get("x", "0.10")), float(m._args.get("z", "-1.80")))
	me(q, m.world.stall_yaw + PI + float(m._args.get("yaw", "0.0")), -0.05)
	p.set_lamp(true)
	into_bucket(46)
	var hers: Vector3 = m.world.stall(1.42, -0.50)
	var to_us := _till - hers
	friend("sarga", hers, atan2(-to_us.x, -to_us.z) + 0.25, "idle", 0.0, true, 0.8)
	talkers = {fid("sarga"): [0.1, 1.2]}

var _till := Vector3.ZERO

func _go_eladas(dt: float) -> void:
	legs(_till if t > -0.55 else Vector3.INF, 0.08, false, 0.75)
	# (the man behind his counter, and for a moment his scale)
	var face: Vector3 = m.world.stall(0.05, 0.6) + Vector3(0, 1.22, 0)
	var scale_: Vector3 = m.world.scale_pos + Vector3(0, 1.12, 0)
	eyes(face if t < 1.05 or t > 2.3 else face.lerp(scale_, 0.6), dt, 0.35)
	at(1.15, "sell", func() -> void: p.said.emit("sell", null))
	at(2.45, "hooray", func() -> void: tracks[fid("sarga")]["still"] = "wave")
	if m._args.has("film_pass") and m.buyer._speech:
		m.buyer.bare(true)                 # (what he says would be there in one language only)

## A whole patch with one pull of the rake.
func _set_gereblye() -> void:
	long = 3.34
	gear(int(_num("bucket", 3)), 4)          # (the sack, held by its neck)
	hour(_num("hour", 0.41), 0.4)
	hud_quiet()
	clear_snails()
	var o := _spot("-62,-24")
	var way := _yaw("-90")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	me(o, way, -0.32)
	p.set_lamp(true)
	into_bucket(24)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_heaps.clear()
	_heap = 0
	_heap_t = 0.0
	for c in [[2.2, 0.05], [3.9, 0.2], [5.7, -0.25]]:
		_heaps.append(ground(o + f * c[0] + r * c[1], 0.12))
		for i in 11:
			var a := rng.randf() * TAU
			var d := 0.62 * sqrt(rng.randf())
			snail(o + f * (c[0] + sin(a) * d) + r * (c[1] + cos(a) * d), rng.randf_range(29.0, 39.5), 0 if rng.randf() < 0.6 else 1, rng.randf() * TAU, rng.randf() * 9.0)
	friend("piros", o + f * 6.2 + r * -2.2, way + 2.6, "crouch", -0.7)
	friend("sarga", o + f * 8.5 + r * 2.4, way + 2.9, "idle", -0.3)

var _heaps: Array = []
var _heap := 0
var _heap_t := 0.0

func _go_gereblye(dt: float) -> void:
	var c: Vector3 = _heaps[mini(_heap, _heaps.size() - 1)]
	if _heap_t > 0.0:                      # the last pull is still going on
		_heap_t -= dt
		if _heap_t <= 0.0:
			_heap += 1
	eyes(c, dt, 0.14)
	legs(c, 2.1)
	if t > 0.12 and _heap_t <= 0.0 and _heap < _heaps.size() and p.candidate and p.candidate.global_position.distance_to(c) < 0.8:
		if grab():
			_heap_t = 0.62

## The deer's own film: where it stands, how it holds its neck, how fast it goes. Main moves it no more.
func deer_at(pos: Vector3, yaw: float, speed: float, neck: float, head: float, look := 0.0, shine := 0.0) -> void:
	var d: Deer = m.deer
	d.position = ground(pos)
	d.rotation.y = yaw
	d._speed = speed
	d._neck_x = neck
	d._head_x = head
	d._head_y = look
	d.animate(0.0)
	d._shine = shine
	d._eyes.set_shader_parameter("shine", shine)

## He has found a fine one and looks at nothing else. Behind him...
var _deer_from := Vector3.ZERO
var _deer_to := Vector3.ZERO
var _deer_way := 0.0
var _lens_way := 0.0

func _set_szarvas() -> void:
	long = 3.34
	gear(1, 0)
	hour(0.345, 0.3)
	clear_snails()
	bare()
	m.running = false
	var o := _spot("-93.0,-33.0")
	var way := _yaw("16")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	p.spawn_at(ground(o - f * 40.0), way)
	var his := o - r * 0.42
	friend("bajusz", his, way + PI - 0.30, "inspect", -0.25, true, 0.9)
	tracks[fid("bajusz")]["hold"] = 1
	for q in [[0.55, 0.45], [0.75, 0.15], [0.62, 0.75]]:
		snail(o - f * q[0] + r * q[1], 34.0, 0, q[0] * 7.0)
	m._make_deer(o + f * 2.6 + r * 2.4, true)
	m.deer._set_state(Deer.S.STALK, 50.0)
	var come := (r * -0.92 + f * -0.39).normalized()
	var hand := his + Basis(Vector3.UP, way + PI - 0.30) * Vector3(-0.335, 0, -0.12)
	_deer_to = hand - come * 0.76
	_deer_from = _deer_to - come * 1.55
	_deer_way = atan2(-come.x, -come.z)
	_lens_way = way + PI
	path = [[0.0, ground(o - f * 2.75 + r * 0.10, 0.66), ground(o + r * 0.22, 0.66), 42.0], [3.34, ground(o - f * 2.60 + r * 0.05, 0.62), ground(o + r * 0.12, 0.66), 41.0]]
	night_light(path[0][1], ground(o + f * 0.2 + r * 0.2, 0.7), 0.75, 1.9)
	light(ground(o - f * 2.0 + r * 2.5, 1.5), ground(o + r * 1.15 + f * 0.1, 0.60), 1.5, Color(1.0, 0.87, 0.70), 27.0)      # (the thief)
	mouth("bajusz", "vigyor")
	pose("bajusz")
	talkers = {fid("bajusz"): [0.1, 1.5]}

func _go_szarvas(dt: float) -> void:
	if m.deer == null:
		return
	const GRAB := 2.333                    # on the beat (trailer.py: 14 frames each)
	var d: Deer = m.deer
	if t < GRAB:
		# in on tiptoe, down with the neck, a look at us, and its teeth round the handle
		var k := ease_in(-0.7, 1.25)
		var v := (ease_in(-0.7, 1.25) - smoothstep(0.0, 1.0, clampf((t - dt + 0.7) / 1.95, 0.0, 1.0))) * 1.55 / maxf(dt, 0.001)
		var low := ease_in(0.95, 1.6)
		var us := ease_in(1.55, 1.75) * (1.0 - ease_in(2.05, 2.25))
		deer_at(_deer_from.lerp(_deer_to, k), _deer_way, v, lerpf(-0.25, -1.15, low) + 0.25 * us, lerpf(0.15, 0.5, low) + 0.2 * us, 0.85 * us, lerpf(0.9, 0.1, ease_in(0.2, 1.2)))
	else:
		at(GRAB, "grab", func() -> void:
			d.carry = fid("bajusz")
			d._set_state(Deer.S.FLEE, 9.0)
			tracks[fid("bajusz")]["fill"] = 0.0
			(m.remotes[fid("bajusz")] as RemotePlayer).set_lost(true)
			Game.play_at("clink", d.global_position, m, 2.0, 0.8))
		# up with its head, round, and past the lens with it
		var s := t - GRAB
		var turn := ease_in(GRAB, GRAB + 0.34)
		var gone_ := 2.6 * s * s / 0.6 if s < 0.6 else 2.6 * 0.6 + 5.2 * (s - 0.6)
		var speed := minf(5.2, 8.7 * s)
		var y := lerpf(_deer_way, _deer_way + wrapf(_lens_way + 0.06 - _deer_way, -PI, PI), turn)
		var out := Vector3(-sin(_lens_way + 0.06), 0, -cos(_lens_way + 0.06))
		deer_at(_deer_to + out * gone_, y, speed, lerpf(-1.15, -0.25, ease_in(GRAB, GRAB + 0.2)), lerpf(0.5, 0.1, turn))
	var up := ease_in(GRAB, GRAB + 0.12) * (1.0 - 0.6 * ease_in(GRAB + 0.12, GRAB + 0.4))
	var see := ease_in(GRAB + 0.12, GRAB + 0.4)
	(pose("bajusz")[0]).turn = {"spine": Vector3(0.05 * up, 0.12 * up, 0.16 * up), "head": Vector3(0.05 * see, 0.62 * see, 0.0)}
	look_at_("bajusz", 0.5 * see, -0.1 * see)
	at(GRAB + 0.12, "oh", func() -> void: mouth("bajusz", "o"))
	rig("bajusz").mouth_force = 1.6 * ease_in(GRAB + 0.12, GRAB + 0.25) if t > GRAB + 0.1 else -1.0

## ... and off it goes with it: after it!
var _ahead := Vector3.ZERO

## Where it is u seconds into its run: from side to side, as they do with somebody behind them.
func _bounds(u: float) -> Vector3:
	var side := Vector3(-_ahead.z, 0, _ahead.x)
	var q := _deer_from
	var n := maxi(1, ceili(u / 0.02))
	for i in n:
		var a := 0.98 * sin(2.35 * (i + 0.5) * u / n + 0.9)
		q += (_ahead * cos(a) + side * sin(a)) * 5.25 * u / n
	return q

func _set_hajsza() -> void:
	long = 3.34
	gear(1, 1)
	hour(_num("hour", 0.35), 0.25)
	hud_quiet()
	clear_snails()
	m.running = false                      # (the deer goes where the film wants)
	var o := _spot("-90.0,-30.0")
	var way := _yaw("80")                 # (52 before the old field wall stood there)
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	me(o, way, -0.1)
	p.set_lamp(true)
	into_bucket(30)
	_ahead = f
	_deer_from = o + f * 1.5 - r * 0.6
	m._make_deer(_deer_from, true)
	m.deer.victim = Net.me()
	friend("sarga", o + f * 11.0 + r * 0.7, way + PI + 0.2, "idle", -0.05)
	walk("sarga", [o + f * 11.0 + r * 0.7, o + f * 11.8 + r * 2.9], 3.0, 0.75, "run", "idle", way + PI + 0.9)
	friend("piros", o + f * 15.0 + r * -2.6, way + 3.6, "crouch", -0.7)
	talkers = {fid("sarga"): [0.6, 3.3]}

func _go_hajsza(dt: float) -> void:
	at(-1.0, "snatch", func() -> void:
		m.deer.carry = Net.me()
		m.deer._set_state(Deer.S.FLEE, 99.0)
		m._host_deer_event({"grab": Net.me()}))
	if m.deer == null:
		return
	var u := maxf(0.0, t + 0.45)
	var q := _bounds(u)
	var v := (_bounds(u + 0.02) - q) / 0.02 if t > -0.45 else Vector3.ZERO
	deer_at(q, atan2(-_ahead.x, -_ahead.z) if v == Vector3.ZERO else atan2(-v.x, -v.z), v.length(), -0.30, 0.1)
	eyes(q + Vector3(0, 0.62, 0), dt, 0.2)
	legs(q if t > -0.35 else Vector3.INF, 1.0, true)
	for i in 4:                            # it loses one at every other leap
		at(0.35 + 0.75 * i, "lost%d" % i, func() -> void: Net.to_all("snail_add", m.field.spill([[31.0 + i, i % 2]], q)))

## Somebody else likes snails too.
func _set_suni() -> void:
	long = 1.67
	gear(1, 1)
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
	path = [[0.0, ground(o - f * 0.62 + r * 0.42, 0.13), ground(o + f * 0.08 - r * 0.14, 0.09), 46.0], [2.4, ground(o - f * 0.52 + r * 0.36, 0.12), ground(o + f * 0.05 - r * 0.08, 0.10), 40.0]]
	night_light(path[0][1], ground(o + f * 0.1, 0.1), 0.9, 1.8)

## The places, one after the other.
func _place(from: String, to: String, fov := 50.0, k := 0.42, rain := 0.25, secs := 1.9, sharp := false) -> void:
	long = secs
	hour(float(m._args.get("hour", k)), rain)
	clear_snails()
	bare()
	if sharp and cam.attributes is CameraAttributesPractical:      # (from far off everything is to be seen)
		cam.attributes = cam.attributes.duplicate()
		(cam.attributes as CameraAttributesPractical).dof_blur_far_enabled = false
	var a := String(m._args.get("from", from)).split_floats(",")
	var b := String(m._args.get("to", to)).split_floats(",")
	var c := Vector3(a[0], a[1], a[2])
	var d := Vector3(b[0], b[1], b[2])
	var side := (d - c).cross(Vector3.UP).normalized()
	fov = float(m._args.get("fov", fov))
	path = [[0.0, c - side * 0.22, d, fov], [secs, c + side * 0.22, d, fov * 0.965]]
	p.spawn_at(ground(c + Vector3(0, 0, 60)), 0.0)

## A line of them on their way, lamps on.
func _file(who: Array, pts: Array, gap: float, speed := 1.1, pitch := -0.30) -> void:
	var a: Vector3 = pts[0]
	var b: Vector3 = pts[pts.size() - 1]
	var back := (a - pts[1] as Vector3).normalized()
	for i in who.size():
		var from: Vector3 = a + back * gap * i
		friend(who[i], from, 0.0, "walk", pitch, true, 0.6)
		walk(who[i], [from] + pts.slice(1, -1) + [b + (b - pts[pts.size() - 2] as Vector3).normalized() * 6.0], speed, -2.0)

## On the wood road, under the old beeches and past the pile of logs.
func _set_erdo() -> void:
	long = 1.9
	dim = _num("dim", 0.4)
	gear(1, 1)
	hour(_num("hour", 0.235), 0.05)
	clear_snails()
	bare()
	var a := Vector3(-44.4, 0, -86.0)
	var b := Vector3(-52.6, 0, -91.6)
	var side := (b - a).cross(Vector3.UP).normalized()
	path = [[0.0, ground(a - side * 0.22, _num("h", 0.74)), ground(b, _num("ah", 0.98)), _num("fov", 46.0)], [1.9, ground(a + side * 0.22, _num("h", 0.74)), ground(b, _num("ah", 0.98)), _num("fov", 46.0) - 1.5]]
	p.spawn_at(ground(a + Vector3(0, 0, 60)), 0.0)
	_file(["bajusz", "kalap", "piros"], [Vector3(-50.7, 0, -89.5), Vector3(-49.1, 0, -87.9), Vector3(-46.6, 0, -86.2)], 1.35, 1.1, -0.12)
	talkers = {fid("kalap"): [0.0, 2.0]}
	light(ground(Vector3(-59.0, 0, -92.5), 5.5), ground(Vector3(-49.5, 0, -88.6), 0.8), 4.0, Color(0.56, 0.68, 1.0), 40.0).light_specular = 0.12
	light(ground(Vector3(-45.4, 0, -82.6), 2.6), ground(Vector3(-49.2, 0, -88.2), 0.8), _num("front", 1.0), Color(1.0, 0.82, 0.60), 40.0)

## Along the boardwalk through the reeds.
func _set_nadas() -> void:
	gear(1, 1)
	_place("70.6,0.10,-44.0", "77.3,-0.06,-45.85", 35.0, 0.315, 0.05)
	_file(["bajusz", "sarga", "szemuveg"], [Vector3(79.4, 0, -47.05), Vector3(77.3, 0, -45.75), Vector3(74.6, 0, -44.1)], 1.35, 1.0, -0.20)
	talkers = {fid("sarga"): [0.0, 2.0]}
	light(Vector3(82.6, 3.0, -43.6), Vector3(77.4, 0.1, -45.8), 3.4, Color(0.56, 0.68, 1.0), 42.0)
	light(Vector3(70.4, 1.2, -43.0), Vector3(77.2, 0.0, -45.7), 1.1, Color(1.0, 0.84, 0.64), 34.0)

## The meadow at dusk: over to Dezső's van.
func _set_ret() -> void:
	gear(1, 1)
	mended(_village.filter(func(id: String) -> bool: return id != "radio"))      # (its mast would stand right before the steeple)
	_place("-97.0,1.55,-27.2", "-84.8,1.40,-22.9", 46.0, 0.215, 0.0, 1.9, true)
	_file(["sarga", "piros", "bajusz"], [Vector3(-91.6, 0, -23.3), Vector3(-86.8, 0, -24.7)], 1.25, 1.1, -0.05)
	talkers = {fid("piros"): [0.0, 2.0]}
	light(Vector3(-97.4, 3.0, -25.4), Vector3(-89.4, 0.7, -23.8), 0.9, Color(1.0, 0.80, 0.58), 36.0)

## Down in the bootleggers' cellar: the still nobody was to find.
func _set_pince() -> void:
	gear(1, 1)
	var u := WorldValley.UNDER
	_place("5.90,0.66,-13.35", "9.20,0.88,-11.50", 50.0, 0.5, 0.0)
	for q: Array in path:
		q[1] += u
		q[2] += u
	p.spawn_at(ground(u + Vector3(0.0, 0, 10.4)), 0.0)          # (he waits at the foot of the steps)
	# one on either side of the kettle, and what they are after on the floor before it
	friend("bajusz", u + Vector3(8.38, 0, -10.78), 0.95, "idle", -0.12, true, 0.6)
	friend("sarga", u + Vector3(8.80, 0, -13.75), PI - 0.45, "walk", -0.10, true, 0.6)
	walk("sarga", [u + Vector3(9.00, 0, -14.60), u + Vector3(8.72, 0, -13.30)], 0.8, -1.0, "walk", "idle", PI + 0.45)
	talkers = {fid("sarga"): [0.0, 2.0]}
	for q: Array in [[7.65, -12.62, 0.6], [7.73, -11.92, 2.4], [7.13, -12.49, -0.8]]:
		snail(u + Vector3(q[0], 0, q[1]), 40.0, Snail.Species.GLASS, q[2])
	light(u + Vector3(6.2, 1.75, -14.3), u + Vector3(8.8, 0.8, -11.7), 0.9, Color(1.0, 0.84, 0.64), 44.0)

## The village comes alive again, lamp by lamp, and the five who did it stand and watch.
func _set_falu() -> void:
	long = 5.0
	hour(float(m._args.get("hour", "0.30")), 0.05)
	bare()
	cam.attributes = cam.attributes.duplicate()                  # (all of it sharp: it is a view)
	(cam.attributes as CameraAttributesPractical).dof_blur_far_enabled = false
	gear(1, 0)
	p.spawn_at(ground(Vector3(-40, 0, -18)), 0.0)
	mended([])
	set_aside(Vector3(-12.52, 0, -17.47), 0.5)          # (a hazel stands right where they do)
	var c := String(m._args.get("from", "-14.6,1.95,-13.0")).split_floats(",")
	var d := String(m._args.get("to", "-6.6,4.75,-26.0")).split_floats(",")
	var fov := float(m._args.get("fov", 66.0))
	path = [[0.0, Vector3(c[0], c[1], c[2]), Vector3(d[0], d[1], d[2]), fov], [5.0, Vector3(c[0], c[1] + 0.12, c[2]) + (Vector3(d[0], 0, d[2]) - Vector3(c[0], 0, c[2])).normalized() * 0.6, Vector3(d[0], d[1] - 0.12, d[2]), fov - 1.0]]
	var i := 0
	for who: String in ["sarga", "bajusz", "kalap", "piros", "szemuveg"]:
		var side: float = [-2.0, -1.05, -0.05, 0.90, 1.85][i]
		var deep: float = [4.9, 5.25, 5.0, 5.3, 4.85][i]
		var q := Vector3(-14.6, 0, -13.0) + Vector3(0.524, 0, -0.852) * deep + Vector3(0.852, 0, 0.524) * side
		friend(who, q, -0.50 + [-0.14, 0.10, -0.06, 0.12, 0.18][i], "idle", 0.10, false, 0.3)
		i += 1
	light(ground(Vector3(-16.6, 0, -14.2), 2.4), ground(Vector3(-12.0, 0, -17.2), 0.8), 0.7, Color(0.62, 0.72, 1.0), 44.0)

func _go_falu(_dt: float) -> void:
	var when := {"lampak": 0.933, "bolt": 1.867, "ora": 2.80, "szinpad": 3.267}   # on the beat (2, 4, 6 and 7)
	for id: String in when:
		at(when[id], id, func() -> void:
			Game.village.append(id)
			m.world.things.refresh()
			if id == "szinpad":
				m.world.things.stage_lights(true, 0.8))
	# they look at each other, and at the last one their arms go up
	for q in [["bajusz", 1.9, 0.55], ["piros", 2.1, 0.55]]:
		var k: float = ease_in(q[1], q[1] + 0.3) * (1.0 - ease_in(q[1] + 0.9, q[1] + 1.2))
		(pose(q[0])[0]).turn = {"head": Vector3(0, (-1.0 if q[0] == "bajusz" else 1.0) * float(q[2]) * k, 0)}
	for q in [["sarga", 3.36], ["bajusz", 3.62], ["kalap", 3.42], ["szemuveg", 3.50]]:
		at(q[1], "up" + String(q[0]), func() -> void: tracks[fid(q[0])]["still"] = "wave")

## In the shed: the rake comes down from the wall.
func _set_feszer() -> void:
	long = 3.34
	hud_quiet()
	Game.money = 31850
	Game.lv.tool = 3
	(m.world as WorldBase).shed.refresh() if (m.world as WorldBase).shed.has_method("refresh") else null
	Net.players[Net.me()].look = CharRig.sanitize(LOOKS.szemuveg)

func _shelf(k: int) -> Vector3:
	var sh: Shed = (m.world as WorldBase).shed
	return sh.to_global(sh._room(Shed.PLACES[k]).get_center())

const RAKE := 12                       # its place in the shed (Shed.PLACES)

func _go_feszer(dt: float) -> void:
	var sh: Shed = (m.world as WorldBase).shed
	var out := Shed._away(Shed.PLACES[RAKE])
	var rake := _shelf(RAKE)
	var him := sh.to_global((Folk.BENCH.shed_tool[0] as Vector3) + Vector3(0, 1.08, 0))
	var all := sh.to_global(Vector3(-0.35, 1.15, -1.5))
	var stop := Vector3(rake.x - 0.22, 0, rake.z) + out * 1.62
	if not _done.has("stand"):
		_done["stand"] = true
		m.folk().look("shed_tool")                     # he comes over
		var from := sh.to_global(Vector3(0.1, 0, 2.55))
		p.spawn_at(Vector3(from.x, 0, from.z), atan2(from.x - all.x, from.z - all.z))
		p.pitch = 0.0
	eyes(all if t < 0.45 else rake if t < 2.35 else him, dt, 0.26)
	legs(stop if t > 0.0 else Vector3.INF, 0.06, true, 1.0)
	at(1.75, "buy", func() -> void: m._shop_buy(RAKE))
	if m._args.has("film_pass"):
		m.folk().mester.speech.visible = false         # (his words would be there in one language only)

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
	for who: String in ["bajusz", "sarga", "piros", "kalap"]:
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
	m.film._attr.dof_blur_far_enabled = false           # (the rockets are far off, and they are to be seen)
	var i := 0
	for q: Array in [[-1.1, Vector3(3.0, 17.0, -19.0), 1], [-0.75, Vector3(-9.0, 19.5, -18.0), 3], [0.1, Vector3(8.5, 20.0, -20.0), 2], [0.75, Vector3(-4.5, 22.0, -21.0), 1], [1.25, Vector3(1.5, 18.0, -17.0), 0]]:
		at(q[0], "r%d" % i, func() -> void: m.film._rocket(q[1], q[2]))
		i += 1
	for who: String in ["bajusz", "sarga"]:
		at(-0.4 if who == "sarga" else 0.9, "w" + who, func() -> void: (m.remotes[fid(who)] as RemotePlayer).rig.play("wave", 0.15))

## The rare ones at home, in their tanks: along the counter of the caravan.
func _collection() -> void:
	Game.tanks = 3
	Game.aquarium = true
	Game.collection = []
	for i in 12:
		var sp: int = [Snail.Species.ALBINO, Snail.Species.LEFTY, Snail.Species.GLASS][(i * 2 + i / 4) % 3]
		var r: Array = Snail.RARE[sp]
		Game.collection.append([sp, lerpf(float(r[3]), float(r[4]), fmod(i * 0.37, 1.0)), 1.3 + i * 2.7])
	for i in 5:
		var sp: int = [Snail.Species.POND, Snail.Species.RAMSHORN][i % 2]
		var r: Array = Snail.RARE[sp]
		Game.collection.append([sp, (float(r[3]) + float(r[4])) * 0.5, 4.1 + i * 3.3])
	(m.world as WorldBase).refresh_home()

func _set_gyujtemeny() -> void:
	long = 1.9
	bare()
	_collection()
	var a := String(m._args.get("from", "-9.22,1.62,-4.75")).split_floats(",")
	var b := String(m._args.get("to", "-8.5,1.44,-3.95")).split_floats(",")
	var c := ground(Vector3(a[0], 0, a[2]), 0.0) + Vector3(0, a[1], 0)
	var d := ground(Vector3(b[0], 0, b[2]), 0.0) + Vector3(0, b[1], 0)
	c.y = m.world.ground_y(a[0], a[2]) + a[1]
	d.y = m.world.ground_y(b[0], b[2]) + b[1]
	var on := Vector3(0, 0, 1.05)
	var fov := float(m._args.get("fov", 44.0))
	path = [[0.0, c, d, fov], [1.9, c + on, d + on, fov]]

# --- what has come into the valley since: the leg up, each other's buckets, the handcar, the boat, who lives there,
# and what only a storm and the fog bring out ---------------------------------------------------------------

var _on := -1                          # the wall somebody is helped up
var _rel := Transform3D()              # the snail in the hand that took it

## A leg up, to the one that sits on top of the castle's wall.
func _set_bak() -> void:
	long = 4.2
	gear(1, 1)
	hour(_num("hour", 0.14), 0.0)
	clear_snails()
	bare()
	_on = m.world.things.places.bell_wall
	var w: Transform3D = m.world.walls[_on].x
	var yaw := w.basis.get_euler().y
	p.spawn_at(ground(w * Vector3(-5.0, 0, 16.0)), yaw)
	friend("bajusz", w * Climb.HOLD_AT, yaw + PI / 2, "idle", 0.0, false, 0.5)
	friend("piros", w * Vector3(-0.35, 0, 1.20), yaw - 0.3, "idle", 0.0, false, 0.0)
	var d: Dictionary = m.field.make_snail(w.origin)
	d.merge({"pos": w * SnailField.ON_WALL, "perch": _on, "sp": Snail.Species.ALBINO, "mm": 46.0, "yaw": yaw + 0.7, "seed": 4.2, "born": m.field.time - 60.0}, true)
	_list = [m.field.add(d), null]
	# first from this side of it, then (on the beat) from the other one: his face comes up over the edge
	var q: Array = []
	for k: Array in [["a", "0.05,1.00,3.10"], ["b", "0.34,0.78,0.20"], ["c", "-0.70,1.46,3.05"], ["d", "0.26,1.32,0.10"], ["e", "1.72,2.02,-2.50"], ["f", "0.20,1.90,-0.20"], ["g", "1.50,2.02,-2.30"], ["h", "0.18,2.00,-0.22"]]:
		var v := String(m._args.get(k[0], k[1])).split_floats(",")
		q.append(w * Vector3(v[0], v[1], v[2]))
	var over := 5.0 * 14.0 / 30.0
	path = [[0.0, q[0], q[1], _num("fov", 46.0)], [1.1, q[0].lerp(q[2], 0.25), q[1].lerp(q[3], 0.2), _num("fov", 46.0)], [over - 0.001, q[2], q[3], _num("fov", 46.0) - 1.0], [over, q[4], q[5], _num("fov2", 42.0)], [4.2, q[6], q[7], _num("fov2", 42.0) - 2.0]]
	light(w * Vector3(-3.0, 2.2, 3.2), w * Vector3(0.3, 1.0, 0.2), _num("lamp", 1.5), Color(1.0, 0.84, 0.64), 40.0)
	light(w * Vector3(2.6, 2.7, -2.6), w * Vector3(0.1, 1.9, -0.3), _num("lamp2", 0.9), Color(1.0, 0.86, 0.68), 34.0)

const STEP_UP := 0.06                  # his boot goes into the other's hands (climb.gd: t is 0)

func _go_bak(_dt: float) -> void:
	var under := fid("bajusz")
	var over := fid("piros")
	var w: Transform3D = m.world.walls[_on].x
	at(-1.9, "hands", func() -> void: m.pairs._bak(under, _on))
	at(STEP_UP - 0.30, "up", func() -> void:
		m.pairs._up(over, _on, under)
		m.pairs.ups[over].walk = 0.30
		m.pairs.ups[over].t = -0.30)
	at(STEP_UP + Climb.UP + 0.10, "reach", func() -> void:
		m.pairs.ups[over].grab = (_list[0] as Snail).global_position
		m.pairs.ups[over].gt = 0.0)
	# from then on it is in his fingers
	var hand := rig("piros").arms.hands[1] as Node3D
	at(STEP_UP + Climb.UP + 0.42, "got", func() -> void:
		_rel = hand.global_transform.affine_inverse() * (_list[0] as Snail).global_transform
		Game.play_at("pick", hand.global_position, m, 0.0, 1.05))
	# over the shoulder, and into what hangs there
	at(STEP_UP + Climb.UP + 0.10 + 0.60, "in", func() -> void:
		(_list[0] as Snail).visible = false
		Game.play_at("plop", hand.global_position, m, 2.0, 1.1))
	if _done.has("got") and not _done.has("in") and is_instance_valid(_list[0]):
		(_list[0] as Snail).global_transform = hand.global_transform * _rel
		(_list[0] as Snail).scare(1.0)
	if t > STEP_UP + Climb.FREE:
		tracks[under].pts = [w * Climb.HOLD_AT]
	talkers = {under: [2.4, 4.2]}

## Out of somebody's hand goes a full bucket.
func _set_elvesz() -> void:
	long = 1.87
	gear(1, 1)
	hour(_num("hour", 0.15), 0.0)
	clear_snails()
	bare()
	var o := _spot("-62.0,-24.0")
	var way := _yaw("-70")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	p.spawn_at(ground(o - f * 30.0), way)
	friend("sarga", o + r * 0.30, way + PI + 0.35, "idle", -0.05, false, 0.9)
	friend("piros", o + r * 1.62 + f * 0.15, way + PI / 2 + 0.25, "idle", -0.15, false, 0.7)
	_from = o
	path = [[0.0, ground(o - f * 2.65 + r * 0.55, 0.92), ground(o + r * 0.72, 0.74), 42.0], [1.9, ground(o - f * 2.45 + r * 0.50, 0.90), ground(o + r * 0.62, 0.76), 41.0]]
	light(ground(o - f * 2.6 - r * 0.6, 1.9), ground(o + r * 0.6, 0.8), _num("lamp", 0.9), Color(1.0, 0.84, 0.64), 40.0)
	talkers = {fid("piros"): [1.0, 1.9]}
	pose("sarga")

func _go_elvesz(_dt: float) -> void:
	const TAKES := 0.02
	at(TAKES, "take", func() -> void: m.pairs._taken(fid("piros"), fid("sarga"), 0.9, 40))
	at(TAKES + 0.40, "oh", func() -> void: mouth("sarga", "o"))
	at(TAKES + Pair.TAKE - 0.02, "off", func() -> void:            # and off he goes with both
		var here: Vector3 = tracks[fid("piros")].pts[0]
		var way := _yaw("-70")
		var f := Vector3(-sin(way), 0, -cos(way))
		var r := Vector3(cos(way), 0, -sin(way))
		walk("piros", [here, here + r * 1.2 + f * 0.35, here + r * 7.0 + f * 0.9], 2.9, t, "run", "idle"))
	var see := ease_in(TAKES + 0.42, TAKES + 0.75)
	(pose("sarga")[0]).turn = {"head": Vector3(0.0, -0.55 * see, 0.0), "spine": Vector3(-0.08 * see, -0.12 * see, 0.0)}
	rig("sarga").mouth_force = 1.5 * see if t > TAKES + 0.4 else -1.0
	look_at_("sarga", -0.4 * see, 0.0)

## Two at the handcar's beam, and one who lets herself be taken along.
func _set_hajtany() -> void:
	long = 2.34
	gear(1, 1)
	hour(_num("hour", 0.116), 0.0)
	clear_snails()
	bare()
	var x: Transform3D = m.rides.places().along(_num("s", 96.0))
	p.spawn_at(ground(x.origin + Vector3(0, 0, 40)), 0.0)
	for who: String in ["bajusz", "piros", "sarga"]:
		friend(who, x.origin + Vector3(0, 0, 3), 0.0, "idle", 0.0, false, 0.6)
	talkers = {fid("sarga"): [0.3, 2.3]}
	path = [[0.0, x.origin + Vector3(0, 2, 6), x.origin, 46.0]]
	_list = [light(Vector3.ZERO, Vector3.ONE, _num("lamp", 0.9), Color(1.0, 0.84, 0.64), 42.0)]

func _go_hajtany(_dt: float) -> void:
	var q: Rides = m.rides
	at(-1.98, "aboard", func() -> void:
		q._setup()
		q.s = _num("s", 96.0) - 2.0 * _num("v", 4.4)
		q.way = 1
		q.fast = _num("v", 4.4)
		for i in 3:
			q._board("car", [0, 1, 3][i], fid(["bajusz", "piros", "sarga"][i])))      # (she looks at us)
	if not _done.has("aboard"):
		return
	for i in 2:
		if q._up(i):
			q._pushed(int(q.who.car[i]))
	q.fast = _num("v", 4.4)
	# the lens runs along beside it, and falls back a little
	var c: Transform3D = q.places().car.global_transform
	c.basis = Basis(Vector3.UP, c.basis.get_euler().y)
	var a := String(m._args.get("from", "3.05,1.30,-1.9")).split_floats(",")
	var b := String(m._args.get("to", "0.05,1.02,-0.05")).split_floats(",")
	var k := ease_in(-0.4, 2.4)
	path = [[0.0, c * (Vector3(a[0], a[1], a[2]) + Vector3(0.1, 0.06, 0.9) * k), c * Vector3(b[0], b[1], b[2]), _num("fov", 46.0)]]
	var l := _list[0] as SpotLight3D
	l.look_at_from_position(c * Vector3(3.6, 2.4, -2.2), c * Vector3(0, 1.0, 0), Vector3.UP)
	l.spot_range = 11.0

## Out on the lake, one at the oars and four who know better.
func _set_csonak() -> void:
	long = 1.87
	gear(1, 1)
	hour(_num("hour", 0.12), 0.0)
	clear_snails()
	bare()
	var at_ := _spot("-84,96")
	p.spawn_at(ground(Vector3(-58, 0, 80)), 0.0)
	for who: String in CREW:
		friend(who, Vector3(-58, 0, 82), 0.0, "idle", 0.0, false, 0.5)
	talkers = {fid("piros"): [0.0, 1.0], fid("sarga"): [0.8, 1.9]}
	path = [[0.0, at_ + Vector3(3, 1, 3), at_, 46.0]]
	_list = [at_, _yaw("120"), light(Vector3.ZERO, Vector3.ONE, _num("lamp", 0.9), Color(1.0, 0.84, 0.64), 42.0)]

func _go_csonak(_dt: float) -> void:
	var q: Rides = m.rides
	at(-1.98, "aboard", func() -> void:
		q._setup()
		var way := float(_list[1])
		var o: Vector3 = _list[0]
		q.yaw = way
		q.at = Vector2(o.x, o.z) - Vector2(-sin(way), -cos(way)) * 2.0
		q.v = 1.0
		q.stroke = _num("stroke", 0.75)
		for i in 5:
			q._board("boat", i, fid(CREW[i])))
	if not _done.has("aboard"):
		return
	q.pull = [1.0, 1.0]
	var c: Transform3D = q.places().boat.global_transform
	c.basis = Basis(Vector3.UP, c.basis.get_euler().y)
	c.origin.y = float(m.world.J.lake.y)
	var a := String(m._args.get("from", "2.9,0.95,-2.9")).split_floats(",")
	var b := String(m._args.get("to", "0,0.62,0.25")).split_floats(",")
	var k := ease_in(-0.3, 2.0)
	path = [[0.0, c * (Vector3(a[0], a[1], a[2]) + Vector3(0.15, 0.05, 0.5) * k), c * Vector3(b[0], b[1], b[2]), _num("fov", 43.0)]]
	var l := _list[2] as SpotLight3D
	l.look_at_from_position(c * Vector3(3.4, 2.2, -3.4), c * Vector3(0, 0.7, 0.2), Vector3.UP)
	l.spot_range = 11.0

const CREW := ["bajusz", "piros", "sarga", "szemuveg", "kalap"]

## On their bicycles, all five, out to the meadow while there is some light left. The lens rides ahead of them.
var _road: Array = []

## A spot on the road, s metres along it and so far to the right: [where, which way it goes there].
func _on_road(s: float, side := 0.0) -> Array:
	var at_ := func(u: float) -> Vector3:
		var q := Vector3.ZERO
		for k in 7:                            # (the road's corners rounded off)
			var x := clampf(u + (k - 3) * 0.8, 0.0, _road.size() - 1.001)
			var i := int(x)
			q += Vector3(_road[i][0], 0, _road[i][1]).lerp(Vector3(_road[i + 1][0], 0, _road[i + 1][1]), x - i)
		return q / 7.0
	var a: Vector3 = at_.call(s)
	var d: Vector3 = (at_.call(s + 0.6) - at_.call(s - 0.6)).normalized()
	return [a + Vector3(-d.z, 0, d.x) * side, atan2(-d.x, -d.z)]

func _set_bicikli() -> void:
	long = 3.4
	gear(1, 1)
	hour(_num("hour", 0.115), 0.0)
	clear_snails()
	bare()
	_road = m.world.J.roads[String(m._args.get("road", "ret"))]
	p.spawn_at(ground(Vector3(-58, 0, 60)), 0.0)
	# who, how far behind the first one, how far to the right, how he wanders
	_list = [["piros", 0.0, -0.55, 0.0], ["sarga", 1.9, 0.20, 1.9], ["bajusz", 2.7, -1.05, 3.1], ["kalap", 4.6, 0.90, 4.4], ["szemuveg", 5.6, -0.10, 5.6]]
	for q: Array in _list:
		friend(q[0], ground(_on_road(_num("s", 27.0))[0]), 0.0, "idle", 0.0, false, 0.6)
	m.bikes.least = 5
	talkers = {fid("sarga"): [0.2, 1.6], fid("bajusz"): [1.5, 3.2]}
	path = [[0.0, Vector3(0, 1, 0), Vector3(1, 1, 0), 46.0]]
	lights.clear()
	light(Vector3.ZERO, Vector3.ONE, _num("lamp", 0.7), Color(1.0, 0.84, 0.64), 44.0)

func _go_bicikli(_dt: float) -> void:
	var q: Bikes = m.bikes
	var v := _num("v", 4.4)
	var s0 := _num("s", 27.0)
	at(-1.98, "aboard", func() -> void:
		q._setup()
		for i in 5:
			_get_on(i, fid(_list[i][0])))
	if not _done.has("aboard"):
		return
	for i in 5:
		var w: Array = _list[i]
		var yaw := _pedal(i, s0 + v * t - float(w[1]), float(w[2]), float(w[3]), v)
		# they look about, and at each other
		tracks[fid(w[0])].yaw = yaw + [-0.25, 0.55, 0.10, -0.60, 0.15][i] * ease_in(0.3 + 0.3 * i, 0.8 + 0.3 * i)
	# the lens, backwards ahead of them and drawing aside
	var k := ease_in(-0.4, 3.4)
	var c := _on_road(s0 + v * t + lerpf(_num("near", 3.3), _num("near2", 1.6), k), lerpf(_num("side", 0.55), _num("side2", 2.3), k))
	var e := _on_road(s0 + v * t - lerpf(_num("aim", 1.4), _num("aim2", 1.9), k), lerpf(0.0, -0.1, k))
	path = [[0.0, ground(c[0], lerpf(_num("h", 0.62), _num("h2", 0.95), k)), ground(e[0], _num("ah", 0.80)), _num("fov", 50.0)]]
	var l := lights[0] as SpotLight3D
	l.look_at_from_position(ground(c[0], 2.0), ground(e[0], 0.8), Vector3.UP)
	l.spot_range = 13.0

## Somebody is on the bicycle already, the bucket in its basket.
func _get_on(i: int, id: int) -> void:
	var q: Bikes = m.bikes
	q._mount(i, id, -1)
	var o := q.list[i]
	o.near = o.walk
	o.t = Bikes.ON
	o.k = 1.0
	o.foot = 0.0
	o.crank = 1.3 * i
	q._load(o)

## And rides along the road, s metres along it, so far to the right of its middle; which way that is.
func _pedal(i: int, s: float, side: float, k: float, v: float) -> float:
	var q: Bikes = m.bikes
	var o := q.list[i]
	var sway := func(u: float) -> float: return side + 0.16 * sin(u * 0.9 + k)
	var a: Vector3 = _on_road(s, sway.call(s))[0]
	var d1: Vector3 = (_on_road(s + 0.4, sway.call(s + 0.4))[0] as Vector3) - a
	var d0: Vector3 = a - (_on_road(s - 0.4, sway.call(s - 0.4))[0] as Vector3)
	var yaw := atan2(-(d0.x + d1.x), -(d0.z + d1.z))
	var bend := angle_difference(atan2(-d0.x, -d0.z), atan2(-d1.x, -d1.z)) / 0.4
	if not _done.has("put%d" % i) or o.who == Net.me():
		_done["put%d" % i] = true
		q._put(o, Vector2(a.x, a.z), yaw)
	if o.who != Net.me():
		o.net = [Vector2(a.x, a.z), yaw]
		tracks[o.who].pts = [ground(a)]
	o.v = v
	o.steer = atan(Bike.BASE * bend)
	o.drive = 0.95 if i % 2 else 0.8
	return yaw

## The birds of the night like snails too: one rocks up to it, has a good look with either eye, and off it goes with it.
func _set_madar() -> void:
	long = 2.84
	gear(1, 1)
	hour(_num("hour", 0.36), 0.25)
	clear_snails()
	bare()
	m.running = false                      # (the bird does what the film wants)
	var u := _on_mud("-50.0,-23.0", "-68")
	var o: Vector3 = u[0]
	var f: Vector3 = u[1]
	var r: Vector3 = u[2]
	var way: float = u[3]
	var s := fine(snail(o, _num("mm", 38.0), 0, way + 0.5, 2.2))
	s.speed = 0.001
	# it stands to the right of it, turned a little to the lens
	var from := (r * 0.92 + f * _num("deep", 0.38)).normalized()
	var stand := ground(o + from * Bird.REACH)
	_list = [s, stand, _heading(-from), ground(stand + (from + f * 0.35).normalized() * 0.42), f, r]
	path = [[0.0, ground(o - f * 0.86 + r * 0.10, _num("h", 0.17)), ground(o + r * 0.13, 0.125), _num("fov", 36.0)], [2.84, ground(o - f * 0.74 + r * 0.06, _num("h", 0.17) - 0.01), ground(o + r * 0.12, 0.135), _num("fov", 36.0) - 1.0]]
	_macro(0.0, 1.05, 0.10)
	light(ground(o - f * 0.9 - r * 0.7, 0.75), ground(o + r * 0.12, 0.08), _num("front", 1.7), Color(1.0, 0.86, 0.66), 28.0, 0.06, true)
	light(ground(o + f * 1.5 + r * 0.8, 0.9), ground(o + r * 0.1, 0.10), 3.2, Color(0.56, 0.70, 1.0), 30.0).light_specular = 0.12
	light(ground(o + f * 1.2 - r * 1.2, 0.7), ground(o + r * 0.1, 0.10), 1.3, Color(1.0, 0.78, 0.52), 30.0).light_specular = 0.20

func _go_madar(_dt: float) -> void:
	const FIRST := 0.467 - Bird.LOOKS - 0.40 * Bird.PECK      # its bill comes down on the first beat, and on the second
	const OFF := 2.333
	var s := _list[0] as Snail if is_instance_valid(_list[0]) else null
	var stand: Vector3 = _list[1]
	var yaw: float = _list[2]
	var from: Vector3 = _list[3]
	if not m.birds.list.is_empty() and m.birds.list[0] and (m.birds.list[0] as Bird).prey:      # (now it is in its bill)
		if s:
			m.field.remove(s.id)
		((m.birds.list[0] as Bird).prey.find_child("Shell", true, false) as MeshInstance3D).mesh = MeshLib.shell_mesh(560, 72)
	at(-1.95, "walks", func() -> void: m.birds._obey(0, ["walk", from, yaw, stand, from.distance_to(stand) / 1.35], 0.0))
	at(FIRST, "pecks", func() -> void:
		var size := s.mm * Snail.VIS_K / 1000.0
		var to := (s.position - stand) * Vector3(1, 0, 1)
		m.birds._obey(0, ["peck", stand, yaw, s.position + Vector3(0, size * 0.70, 0) - to.normalized() * size * 0.10, 2, s.id, [s.mm, s.species, s.seed_v, s.yaw]], t - FIRST))
	at(OFF, "off", func() -> void:
		var b := m.birds.list[0] as Bird
		var out: Vector3 = b.position + (_list[4] as Vector3) * 9.0 - (_list[5] as Vector3) * 16.0 + Vector3(0, 9.0, 0)
		m.birds._obey(0, ["out", b.position, b.rotation.y, out, 2.2, b.prey_of], 0.0))

## Somebody lives in every house, and has something to ask of us.
func _set_lako() -> void:
	long = 2.4
	gear(1, 1)
	hour(_num("hour", 0.26), 0.2)
	clear_snails()
	bare()
	var id := String(m._args.get("house", "haz9"))
	var x: Transform3D = m.world.things.home(id)
	var hs: ValleyHomes = m.world.things.homes
	hs.set_door(id, true, false)
	p.spawn_at(ground(x * Vector3(-1.75, 0, 9.0)), x.basis.get_euler().y)
	var a := String(m._args.get("from", "-0.26,1.33,1.07")).split_floats(",")
	var b := String(m._args.get("to", "-0.36,0.98,0.0")).split_floats(",")
	var g := String(m._args.get("guest", "-1.06,0.10")).split_floats(",")
	var c := x * Vector3(a[0], a[1], a[2])
	var e := x * Vector3(b[0], b[1], b[2])
	var side := x.basis.x.normalized()
	var fov := _num("fov", 60.0)
	path = [[0.0, c - side * 0.06, e, fov], [2.4, c + side * 0.06, e + side * 0.03, fov - 2.0]]
	friend("sarga", x * Vector3(g[0], 0, g[1]), 0.0, "idle", 0.0, false, 0.5)
	tracks[fid("sarga")]["free"] = true
	pose("sarga")
	mouth("sarga", "mosoly")
	cam.near = 0.05
	_macro(0.0, 1.9, 0.05)
	light(x * Vector3(-0.5, 1.75, 1.0), x * Vector3(-0.2, 1.0, 0.0), _num("lamp", 0.5), Color(1.0, 0.82, 0.60), 60.0)
	_list = [null, x, id, x * Vector3(g[0], 0, g[1])]

func _go_lako(_dt: float) -> void:
	var v: Villager = m.world.things.homes.villager(_list[2])
	if v == null:
		return
	v.minds = false
	var at_ := Vector3(_list[3].x, v.global_position.y, _list[3].z)
	var d := at_ - v.global_position
	(m.remotes[fid("sarga")] as RemotePlayer).apply_state([at_, atan2(d.x, d.z), 0.0, "idle", false, 0, 0.5, false])
	# she looks from her guest to us and back
	var l := cam.global_position - v.global_position
	v.rotation.y = lerp_angle(atan2(-d.x, -d.z), atan2(-l.x, -l.z), _num("us", 0.55)) - v.get_parent_node_3d().global_rotation.y
	at(-1.0, "coats", func() -> void: set_aside(_list[1] * Vector3(-0.78, 0, 1.11), 0.35, "fogas"))      # (the room is furnished once somebody is near)
	at(-0.25, "say", func() -> void:
		v.speech.bare_voice = true                      # (what she says would be there in one language only)
		v.say(Game.t("er_%s_ask" % String(_list[2]))))
	var nod := 0.10 * maxf(0.0, sin((t - 0.7) * 9.0)) * ease_in(0.7, 0.8) * (1.0 - ease_in(1.6, 1.8))
	(pose("sarga")[0]).turn = {"head": Vector3(nod, 0, 0.06)}

## What only comes out in a thunderstorm: a green light in the wet grass. Lightning.
func _sky_snail(sky: String, sp: int, mm: float) -> void:
	long = 1.87
	gear(1, 0)
	hour(_num("hour", 0.40), 0.85 if sky == "storm" else 0.0)
	m.night.info["sky"] = sky
	m.night.info["sky_at"] = m.t / m.length - 0.2
	m.night.info["sky_to"] = m.t / m.length + 0.4
	m._sky_told = true
	clear_snails()
	bare()

func _set_vihar() -> void:
	_sky_snail("storm", Snail.Species.GLOW, 46.0)
	var u := _on_mud("-50.0,-23.0", "-68")
	var o: Vector3 = u[0]
	var f: Vector3 = u[1]
	var r: Vector3 = u[2]
	_list = [fine(snail(o, 47.0, Snail.Species.GLOW, 0.0, 3.3)), o, _heading(r * 0.86 - f * 0.50)]
	friend("piros", o + f * 5.0 + r * 1.0, _heading(-f), "run", -0.1, true, 0.4)
	walk("piros", [o + f * 6.8 + r * 1.9, o + f * 2.2 + r * 0.75], 2.2, -0.3, "run", "idle")
	friend("sarga", o + f * 6.0 - r * 1.2, _heading(-f), "run", -0.1, true, 0.4)
	walk("sarga", [o + f * 8.0 - r * 2.0, o + f * 2.9 - r * 0.9], 2.2, -0.1, "run", "idle")
	path = [[0.0, ground(o - f * 0.50 + r * 0.05, 0.062), ground(o + r * 0.01, 0.050), 38.0], [1.9, ground(o - f * 0.42 + r * 0.02, 0.060), ground(o + r * 0.02, 0.052), 37.0]]
	_macro(0.0, 0.62, 0.10)
	light(ground(o - f * 0.55 - r * 0.60, 0.42), ground(o, 0.03), 0.35, Color(0.70, 0.85, 1.0), 28.0, 0.05, true)

func _go_vihar(_dt: float) -> void:
	_creep(_list[0], _list[1], _list[2], 0.026, 0.9)
	at(0.90, "flash", func() -> void: m.world.lightning())      # (on the beat)
	at(1.02, "thunder", func() -> void: Game.play("thunder", 2.0, 0.9))

## And what only the fog brings: one can see through it.
func _set_kod() -> void:
	_sky_snail("fog", Snail.Species.GHOST, 46.0)
	long = 1.4
	var u := _on_mud("-50.0,-23.0", "-40")
	var o: Vector3 = u[0]
	var f: Vector3 = u[1]
	var r: Vector3 = u[2]
	_list = [fine(snail(o, 47.0, Snail.Species.GHOST, 0.0, 3.3)), o, _heading(r * -0.80 - f * 0.55)]
	friend("bajusz", o + f * 4.4 - r * 0.9, _heading(-f), "walk", -0.12, true, 0.4)
	walk("bajusz", [o + f * 5.4 - r * 1.3, o + f * 2.4 - r * 0.6], 0.9, -1.0)
	path = [[0.0, ground(o - f * 0.50 - r * 0.05, 0.062), ground(o - r * 0.01, 0.050), 38.0], [1.5, ground(o - f * 0.43 - r * 0.02, 0.060), ground(o - r * 0.02, 0.052), 37.0]]
	_macro(0.0, 0.70, 0.09)
	light(ground(o + f * 0.75 + r * 0.45, 0.38), ground(o, 0.04), 1.6, Color(0.62, 0.76, 1.0), 30.0, 0.05)

func _go_kod(_dt: float) -> void:
	_creep(_list[0], _list[1], _list[2], 0.024, 0.7)

# --- the told trailer (narrated): what it needs besides ------------------------------------------------

## A lens for small things: sharp only between these two.
func _macro(near_d: float, far_d: float, amount := 0.10) -> void:
	var a: CameraAttributesPractical = m.world.cam_attr.duplicate()
	a.dof_blur_near_enabled = near_d > 0.0
	a.dof_blur_near_distance = maxf(near_d, 0.01)
	a.dof_blur_near_transition = maxf(near_d * 0.6, 0.01)
	a.dof_blur_far_enabled = true
	a.dof_blur_far_distance = far_d
	a.dof_blur_far_transition = far_d * 2.2
	a.dof_blur_amount = amount
	cam.attributes = a
	cam.near = 0.01

func _num(key: String, k: float) -> float:
	return float(m._args.get(key, k))

## A snail that goes where the film wants: at `at_` when t is t0, that way, so fast.
func _creep(s: Snail, at_: Vector3, way: float, v: float, t0: float) -> void:
	var q := at_ + Vector3(-sin(way), 0, -cos(way)) * v * (t - t0)
	q.y = m.world.ground_y(q.x, q.z)
	s.yaw = way
	s.position = q
	var n: Vector3 = m.world.ground_normal(q.x, q.z)
	var b := Basis(Vector3.UP, way)
	var axis := Vector3.UP.cross(n)
	if axis.length() > 0.001:
		b = Basis(axis.normalized(), Vector3.UP.angle_to(n)) * b
	s.basis = b.scaled(Vector3.ONE * s.mm * Snail.VIS_K / 1000.0)

func _heading(d: Vector3) -> float:
	return atan2(-d.x, -d.z)

## Where the close-ups are taken: the wet mud in the village's meadow. [middle, away from the lens, to its right]
func _on_mud(where: String, yaw := "-68") -> Array:
	var o := ground(_spot(where))
	var way := _yaw(yaw)
	var f := Vector3(-sin(way), 0, -cos(way))
	p.spawn_at(ground(o - f * 30.0), way)
	return [o, f, Vector3(cos(way), 0, -sin(way)), way]

## Light for something small: a lamp from the front, the moon and somebody's window from behind.
func _small_light(o: Vector3, f: Vector3, r: Vector3, front := 1.5, moon := 3.4, warm := 1.6, wide := 28.0) -> Array:
	return [light(ground(o - f * 0.55 - r * 0.60, 0.42), ground(o, 0.03), front, Color(1.0, 0.86, 0.66), wide, 0.05, true),
		light(ground(o + f * 0.75 + r * 0.45, 0.38), ground(o, 0.04), moon, Color(0.56, 0.70, 1.0), wide + 2.0, 0.05),
		light(ground(o + f * 0.55 - r * 0.75, 0.30), ground(o, 0.04), warm, Color(1.0, 0.72, 0.42), wide + 2.0, 0.05)]

## The one it is all about, so near that it fills the picture. Far behind it the lamps are coming.
func _set_csiga() -> void:
	long = 4.0
	gear(1, 0)
	hour(_num("hour", 0.36), 0.5)
	clear_snails()
	bare()
	var q := _on_mud("-50.0,-23.0")
	var o: Vector3 = q[0]
	var f: Vector3 = q[1]
	var r: Vector3 = q[2]
	var way: float = q[3]
	_list = [snail(o, 47.0, 0, way, 3.3), o, _heading(r * 0.86 - f * 0.50)]
	friend("bajusz", o + f * 9.0 - r * 1.2, way + PI, "walk", -0.12, true, 0.0)
	walk("bajusz", [o + f * 9.6 - r * 1.9, o + f * 3.0 - r * 0.95], 0.85, -2.0)
	friend("sarga", o + f * 10.0 + r * 1.4, way + PI, "walk", -0.12, true, 0.0)
	walk("sarga", [o + f * 10.8 + r * 2.2, o + f * 3.0 + r * 1.55], 0.85, -2.0)
	path = [[0.0, ground(o - f * 0.50 + r * 0.05, 0.060), ground(o + r * 0.01, 0.046), 34.0], [2.0, ground(o - f * 0.44 + r * 0.03, 0.058), ground(o + r * 0.02, 0.046), 33.5], [4.0, ground(o - f * 0.38 + r * 0.01, 0.056), ground(o + r * 0.035, 0.046), 33.0]]
	_macro(0.0, 0.54, 0.12)
	_small_light(o, f, r)

func _go_csiga(_dt: float) -> void:
	_creep(_list[0], _list[1], _list[2], 0.026, 2.0)

## Face to face with it; a lamp comes on, and it draws in its eyes.
func _set_csigab() -> void:
	long = 2.84
	gear(1, 0)
	hour(_num("hour", 0.36), 0.5)
	clear_snails()
	bare()
	var q := _on_mud("-50.0,-23.0", "-40")
	var o: Vector3 = q[0]
	var f: Vector3 = q[1]
	var r: Vector3 = q[2]
	_list = [snail(o, 47.0, 0, 0.0, 3.3), o, _heading(r * 0.26 - f * 0.96), null]
	path = [[0.0, ground(o - f * 0.45 + r * 0.03, 0.048), ground(o - f * 0.06 + r * 0.01, 0.054), 34.0], [1.5, ground(o - f * 0.42 + r * 0.03, 0.048), ground(o - f * 0.07 + r * 0.01, 0.054), 33.0], [3.0, ground(o - f * 0.39 + r * 0.02, 0.048), ground(o - f * 0.08 + r * 0.01, 0.052), 32.0]]
	_macro(0.0, 0.56, 0.12)
	_small_light(o, f, r, 0.55, 3.0, 1.0)
	_list[3] = light(ground(o - f * 1.2 + r * 0.55, 1.1), ground(o, 0.05), 0.0, Color(1.0, 0.95, 0.84), 24.0, 0.05, true)

func _go_csigab(_dt: float) -> void:
	_creep(_list[0], _list[1], _list[2], 0.022 if t < 1.6 else 0.0, 1.0)
	if t >= 1.6:
		_creep(_list[0], (_list[1] as Vector3) + Vector3(-sin(_list[2]), 0, -cos(_list[2])) * 0.022 * 0.6, _list[2], 0.0, 0.0)
	(_list[3] as SpotLight3D).light_energy = 3.6 * (ease_in(1.10, 1.22) - 0.5 * ease_in(1.22, 1.30) + 0.5 * ease_in(1.34, 1.42))      # (it flickers once)
	if t > 1.55:
		(_list[0] as Snail).scare(1.0)

## What it sees next: one after the other they bend over it, the last one upside down.
var _heads: Array = []

func _set_fejek() -> void:
	long = 3.4
	gear(0, 0)
	hour(_num("hour", 0.33), 0.45)
	clear_snails()
	bare()
	var u := _on_mud("-50.0,-23.0")
	var o: Vector3 = u[0]
	var f: Vector3 = u[1]
	var r: Vector3 = u[2]
	path = [[0.0, ground(o, 0.09), ground(o + f * 0.62, 0.97), 74.0], [1.7, ground(o + f * 0.01, 0.10), ground(o + f * 0.60, 0.99), 71.0], [3.4, ground(o + f * 0.02, 0.11), ground(o + f * 0.57, 1.0), 68.0]]
	cam.near = 0.02
	# who, from where (its place seen from the lens), when, how far he bends, to the side
	_heads = [["bajusz", f * 0.98, 0.0, 0.62, 0.0], ["sarga", f * 0.72 + r * 0.74, 0.5, 0.66, 0.10], ["piros", f * 0.72 - r * 0.74, 1.0, 0.66, -0.10], ["szemuveg", f * -0.44 + r * 0.06, 1.5, 1.22, 0.0]]
	for q: Array in _heads:
		var d := q[1] as Vector3
		friend(q[0], o + d * 2.1, atan2(d.x, d.z), "idle", -0.75, true, 0.0)
		pose(q[0])
	mouth("bajusz", "vigyor")
	mouth("sarga", "o")
	light(ground(o - f * 0.15 - r * 0.25, 0.16), ground(o + f * 0.6, 0.95), 1.25, Color(1.0, 0.85, 0.64), 62.0)
	light(ground(o + f * 2.4 + r * 1.6, 2.5), ground(o + f * 0.6, 0.95), 3.0, Color(0.55, 0.68, 1.0), 40.0)
	light(ground(o + f * 2.0 - r * 2.0, 2.4), ground(o + f * 0.6, 0.95), 2.0, Color(0.55, 0.68, 1.0), 40.0)

func _go_fejek(_dt: float) -> void:
	for i in _heads.size():
		var q: Array = _heads[i]
		var d := q[1] as Vector3
		var x := clampf((t - float(q[2]) + 0.10) / 0.30, 0.0, 1.0)
		var k := 1.0 + 2.2 * pow(x - 1.0, 3.0) + 1.2 * pow(x - 1.0, 2.0)        # a little too far, and back
		var o: Vector3 = path[0][1]
		tracks[fid(q[0])].pts = [Vector3(o.x, 0, o.z) + d * lerpf(2.0, 1.0, k)]
		(m.remotes[fid(q[0])] as RemotePlayer).visible = x > 0.0
		var nod := 0.05 * sin((t + i * 0.7) * 2.6)
		(pose(q[0])[0]).turn = {"spine": Vector3(float(q[3]) * k, 0, float(q[4]) * k), "head": Vector3(0.12 * k + nod, 0.06 * sin(t * 1.9 + i), 0.05 * sin(t * 1.3 + i * 2.0))}
		look_at_(q[0], 0.0, _num("gaze", 0.5))

## Home with a full load, at a run.
func _set_futas() -> void:
	long = 2.6
	gear(3, 1, 1, 0, 1)
	_repaired()
	hour(_num("hour", 0.20), 0.12)
	clear_snails()
	bare()
	var a := _spot("-17.0,-14.6")
	var way := _yaw("-90")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	p.spawn_at(ground(a - f * 30.0), way)
	var v := _num("v", 3.0)
	var on := f * v
	for q: Array in [["bajusz", 0.0, 0.55], ["piros", -0.95, -0.95], ["sarga", 1.45, -0.25], ["szemuveg", -3.1, 0.35]]:
		var from: Vector3 = a + f * float(q[1]) + r * float(q[2])
		friend(q[0], from - on * 2.0, way, "run", 0.0, true, 0.0 if q[0] == "bajusz" else 0.7)
		walk(q[0], [from - on * 2.0, from + on * 6.0], v, -2.0, "run", "idle")
	m._sync_cart()
	if m.cart:
		m.cart.stand(ground(a - on * 2.0 - f * 1.2 + r * 0.55), way)
		m.cart_by = fid("bajusz")
		m.cart.take(m.remotes[fid("bajusz")])
		m.cart.set_load([[34, 0.95], [30, 0.90], [36, 1.05], [26, 0.80], [31, 0.92]])
	var far_ := _num("far", 3.1)
	var up := _num("h", 0.72)
	path = []
	for i in 4:
		var u := i * 0.9
		path.append([u, ground(a + on * u + f * (3.7 - 0.35 * i) + r * far_, 0.0) + Vector3(0, up, 0), ground(a + on * u - f * 0.55 - r * 0.1, 0.70), _num("fov", 42.0)])
	talkers = {fid("piros"): [0.0, 2.6], fid("sarga"): [0.6, 2.2]}

func _go_sun(_dt: float) -> void:
	var hog: Hedgehog = m.hog
	if hog == null:
		return
	if hog.state == Hedgehog.S.SEEK and Vector2(hog.position.x - _list[0].position.x, hog.position.z - _list[0].position.z).length() < _num("stop", 0.36):
		hog._set_state(Hedgehog.S.EAT, 20.0)
		_list[1] = t
		print("[film] nose to nose at %.2f s" % t)
	if t > float(_list[1]) + 0.12:
		(_list[0] as Snail).scare(1.0)
	_creep(_list[0], _list[2], _list[3], 0.0, 0.0)      # (it does not turn away)

## The rare ones, one after the other.
func _set_ritka() -> void:
	long = 2.7
	gear(1, 0)
	hour(_num("hour", 0.36), 0.3)
	clear_snails()
	bare()
	var u := _on_mud("-50.0,-23.0", "-40")
	var o: Vector3 = u[0]
	var f: Vector3 = u[1]
	var r: Vector3 = u[2]
	_list = []
	path = []
	var i := 0
	for q: Array in [[Snail.Species.LEFTY, 47.0, 0.80, -1.0], [Snail.Species.ALBINO, 47.0, 0.62, 1.0], [Snail.Species.GLASS, 46.0, 0.85, 1.0]]:
		var c := ground(o + r * 0.62 * (i - 1) + f * 0.10 * (i % 2))
		var side := float(q[3])
		var d := (r * float(q[2]) * side - f * 0.6).normalized()
		_list.append([snail(c, float(q[1]), int(q[0]), 0.0, 2.0 + i * 1.7), c, _heading(d), _small_light(c, f, r, 1.3, 3.6, 2.0, 22.0)])
		var g := r * 0.05 * side
		path.append([0.9 * i + (0.0001 if i else 0.0), ground(c - f * 0.43 - g, 0.054), ground(c + d * 0.03, 0.045), 33.0])
		path.append([0.9 * (i + 1), ground(c - f * 0.38 + g, 0.052), ground(c + d * 0.03, 0.045), 32.0])
		i += 1
	_macro(0.0, 0.53, 0.12)

func _go_ritka(_dt: float) -> void:
	for i in 3:
		var q: Array = _list[i]
		_creep(q[0], q[1], q[2], 0.022, 0.9 * i + 0.4)
		for l: SpotLight3D in q[3]:
			l.visible = i == clampi(int(t / 0.9), 0, 2)

## One more rare one by itself: the ramshorn, scarlet with a flat coil on its back.
func _set_ritkac() -> void:
	long = 0.95
	gear(1, 0)
	hour(_num("hour", 0.36), 0.3)
	clear_snails()
	bare()
	var u := _on_mud("-50.0,-23.0", "-40")
	var o: Vector3 = u[0]
	var f: Vector3 = u[1]
	var r: Vector3 = u[2]
	var d := (r * _num("turn", 0.85) - f * 0.6).normalized()
	_list = [snail(o, _num("big", 44.0), int(_num("rare", Snail.Species.RAMSHORN)), 0.0, 5.4), o, _heading(d)]
	_small_light(o, f, r, 1.3, 3.6, 2.0, 22.0)
	path = [[0.0, ground(o - f * 0.43 - r * 0.05, 0.054), ground(o + d * 0.03, 0.045), 33.0], [0.9, ground(o - f * 0.38 + r * 0.05, 0.052), ground(o + d * 0.03, 0.045), 32.0]]
	_macro(0.0, 0.53, 0.12)

func _go_ritkac(_dt: float) -> void:
	_creep(_list[0], _list[1], _list[2], 0.022, 0.4)

## Somewhere in the dark, the golden one: a lamp's beam passes over it.
func _set_arany() -> void:
	long = 2.05
	gear(1, 0)
	hour(_num("hour", 0.40), 0.2)
	clear_snails()
	bare()
	var u := _on_mud("-50.0,-23.0", "-100")
	var o: Vector3 = u[0]
	var f: Vector3 = u[1]
	var r: Vector3 = u[2]
	_list = [fine(snail(o, 49.0, Snail.Species.GOLDEN, 0.0, 5.1)), o, _heading(r * 0.84 - f * 0.54), null, o, f, r]
	path = [[0.0, ground(o - f * 0.50 + r * 0.05, 0.058), ground(o + r * 0.02, 0.047), 34.0], [1.5, ground(o - f * 0.43 + r * 0.03, 0.056), ground(o + r * 0.02, 0.047), 33.0], [3.0, ground(o - f * 0.36, 0.054), ground(o + r * 0.02, 0.047), 32.0]]
	_macro(0.0, 0.56, 0.12)
	light(ground(o + f * 0.75 + r * 0.45, 0.38), ground(o, 0.04), 2.4, Color(0.56, 0.70, 1.0), 30.0, 0.05)
	light(ground(o + f * 0.55 - r * 0.75, 0.30), ground(o, 0.04), 1.8, Color(1.0, 0.70, 0.36), 30.0, 0.05)
	_list[3] = light(ground(o - f * 0.75 - r * 0.7, 0.55), ground(o, 0.05), 2.6, Color(1.0, 0.90, 0.70), 17.0, 0.05, true)

func _go_arany(_dt: float) -> void:
	_creep(_list[0], _list[1], _list[2], 0.022, 1.5)
	var l: SpotLight3D = _list[3]
	var o: Vector3 = _list[4]
	l.look_at(ground(o - (_list[6] as Vector3) * lerpf(0.95, 0.0, ease_in(0.05, 1.0)), 0.05), Vector3.UP)

## The hedgehog at supper, face to face.
func _set_sun() -> void:
	long = 2.6
	gear(1, 1)
	hour(_num("hour", 0.36), 0.25)
	clear_snails()
	bare()
	var u := _on_mud("-50.6,-22.4", "-68")
	var o: Vector3 = u[0]
	var f: Vector3 = u[1]
	var r: Vector3 = u[2]
	# the snail looks to the right: that is where somebody comes in, and stops right before it
	var from := (r * 0.95 + f * _num("deep", 0.22)).normalized()
	var s := fine(snail(o, _num("mm", 34.0), 0, _heading((r - f * 0.42).normalized()), 2.2))
	s.speed = 0.001
	_list = [s, 1e9, o, s.yaw]
	m._make_hog(o + from * (_num("stop", 0.36) + 0.4 * (1.9 + _num("meet", 1.0))))
	m.hog.rotation.y = _heading(-from)
	m.hog._snail_id = s.id
	m.hog._set_state(Hedgehog.S.SEEK, 20.0)
	var mid := _num("mid", 0.21)
	path = [[0.0, ground(o - f * 0.74 + r * (mid + 0.05), _num("h", 0.15)), ground(o + r * mid, 0.095), _num("fov", 38.0)], [2.6, ground(o - f * 0.64 + r * (mid + 0.01), _num("h", 0.15) - 0.01), ground(o + r * mid, 0.095), _num("fov", 38.0) - 1.0]]
	_macro(0.0, 1.05, 0.10)
	light(ground(o - f * 0.9 - r * 0.5, 0.75), ground(o + r * mid, 0.08), 1.7, Color(1.0, 0.86, 0.66), 30.0, 0.06, true)
	light(ground(o + f * 1.5 + r * 0.9, 0.9), ground(o + r * mid, 0.10), 3.2, Color(0.56, 0.70, 1.0), 32.0).light_specular = 0.12
	light(ground(o + f * 1.2 - r * 1.2, 0.7), ground(o + r * mid, 0.10), 1.6, Color(1.0, 0.74, 0.44), 32.0).light_specular = 0.20

## The kit, one thing at a time. The bucket drops into the picture and its handle clatters after it.
func _set_vodor() -> void:
	long = 1.48
	gear(1, 0)
	hour(_num("hour", 0.30), 0.3)
	clear_snails()
	bare()
	var u := _on_mud("-50.0,-23.0")
	var o: Vector3 = u[0]
	var f: Vector3 = u[1]
	var r: Vector3 = u[2]
	var b := Gear.container_model(1, true)
	add_child(b)
	lights.append(b)                                             # (goes when the lamps go)
	Gear.set_fill(b, 0.72, 40)
	b.rotation.y = _num("turn", 0.35) + atan2(f.x, f.z)
	_list = [b, ground(o), false]
	b.position = _list[1] + Vector3(0, 1.2, 0)
	path = [[0.0, ground(o - f * 0.98 + r * 0.10, 0.27), ground(o, 0.165), 36.0], [1.5, ground(o - f * 0.86 + r * 0.05, 0.25), ground(o, 0.165), 35.0]]
	_macro(0.0, 1.5, 0.10)
	light(ground(o - f * 0.9 - r * 0.8, 0.9), ground(o, 0.15), 2.0, Color(1.0, 0.88, 0.70), 32.0, 0.06, true)
	light(ground(o + f * 1.3 + r * 0.9, 1.0), ground(o, 0.15), 4.2, Color(0.56, 0.70, 1.0), 30.0)
	light(ground(o + f * 1.1 - r * 1.2, 0.7), ground(o, 0.15), 2.4, Color(1.0, 0.74, 0.44), 30.0)

func _go_vodor(_dt: float) -> void:
	const HIT := 0.17
	var b: Node3D = _list[0]
	var o: Vector3 = _list[1]
	var s := t - HIT
	if s < 0.0:
		b.position = o + Vector3(0, 0.5 * 9.8 * 3.0 * s * s + 2.4 * -s, 0)
		b.scale = Vector3(0.96, 1.06, 0.96)
		return
	at(HIT, "clank", func() -> void:
		Game.play_at("clink", o, m, 6.0, 0.62)
		Game.play_at("step_mud2", o, m, 6.0, 0.7))
	var hop := 0.040 * sin(PI * s / 0.16) if s < 0.16 else 0.010 * sin(PI * (s - 0.16) / 0.09) if s < 0.25 else 0.0
	var sq := exp(-s * 13.0) * cos(s * 46.0)
	b.position = o + Vector3(0, hop - 0.006, 0)
	b.scale = Vector3(1.0 + 0.055 * sq, 1.0 - 0.10 * sq, 1.0 + 0.055 * sq)
	b.rotation.z = 0.07 * sin(s * 26.0) * exp(-s * 8.0)
	# the handle: up, over, and on the rim with a bounce
	var h := clampf((s - 0.10) / 0.24, 0.0, 1.0)
	var back := 0.16 * sin(PI * clampf((s - 0.34) / 0.14, 0.0, 1.0))
	if b.has_meta("handle"):
		(b.get_meta("handle") as Node3D).rotation.x = 1.62 * h * h - back
	at(HIT + 0.34, "ring", func() -> void: Game.play_at("clink", o, m, 0.0, 1.25))

## The headlamp: a click in the dark, and there is a face under it.
func _set_lampa() -> void:
	long = 1.38
	gear(1, 0)
	hour(_num("hour", 0.33), 0.3)
	clear_snails()
	bare()
	var u := _on_mud("-50.0,-23.0")
	var o: Vector3 = u[0]
	var f: Vector3 = u[1]
	var r: Vector3 = u[2]
	var way: float = u[3]
	friend("piros", o, way + PI + 0.10, "idle", -0.10, false, 0.0)
	mouth("piros", "vigyor")
	pose("piros")
	var h := _num("h", 1.02)
	path = [[0.0, ground(o - f * _num("far", 0.95) + r * 0.06, h), ground(o, h), 40.0], [1.5, ground(o - f * (_num("far", 0.95) - 0.12) + r * 0.03, h), ground(o, h), 39.0]]
	_macro(0.0, 1.6, 0.10)
	light(ground(o + f * 1.6 + r * 1.2, 1.9), ground(o, 0.95), 3.6, Color(0.55, 0.68, 1.0), 38.0)
	light(ground(o + f * 1.5 - r * 1.4, 1.7), ground(o, 0.95), 2.6, Color(0.55, 0.68, 1.0), 38.0)
	_list = [light(ground(o - f * 0.75 - r * 0.45, 1.25), ground(o, 0.98), 0.0, Color(1.0, 0.86, 0.66), 48.0)]

func _go_lampa(_dt: float) -> void:
	const ON := 0.40
	var id := fid("piros")
	var on := t >= ON and not (t > ON + 0.07 and t < ON + 0.13)
	if tracks[id]["lamp"] != on:
		tracks[id]["lamp"] = on
		Game.play_at("switch", (m.remotes[id] as RemotePlayer).global_position + Vector3(0, 1, 0), m, 8.0, 0.95)
	(_list[0] as SpotLight3D).light_energy = 1.35 if on else 0.0
	(pose("piros")[0]).turn = {"spine": Vector3(0.10 + 0.05 * ease_in(0.1, 0.5), 0, 0), "head": Vector3(-0.04 - 0.10 * ease_in(ON, ON + 0.2), 0.05 * sin(t * 3.0), 0.10 * ease_in(ON + 0.1, ON + 0.35))}
	look_at_("piros", 0.0, 0.0)

# --- stills for the store page: the game with its display, one picture of each -----------------------

const ALL := ["lampak", "ora", "bolt", "szinpad"]

func _stand(pos: Vector3, to: Vector3, k: float, rain: float, pitch := -0.08) -> Array:
	long = 0.2
	if not at_base():
		hour(k, rain)
		hud_quiet()
		clear_snails()
	if m._args.has("from"):
		var a := String(m._args.from).split_floats(",")
		pos = Vector3(a[0], 0, a[1])
	if m._args.has("to"):
		var b := String(m._args.to).split_floats(",")
		to = Vector3(b[0], 0, b[1])
	var f := Vector3(to.x - pos.x, 0, to.z - pos.z).normalized()
	me(pos, atan2(-f.x, -f.z), float(m._args.get("pitch", pitch)))
	return [ground(pos), f, Vector3(-f.z, 0, f.x), atan2(-f.x, -f.z)]

func _repaired() -> void:
	Game.village = ALL.duplicate()
	m.world.things.refresh()

## Home through the village with the wagon, everything lit that they have mended.
func _set_k_szeker() -> void:
	gear(3, 1, 1, 0, 1)
	_repaired()
	var q := _stand(Vector3(-13.7, 0, -19.2), Vector3(-10.9, 0, -32.4), 0.28, 0.10, 0.11)
	var o: Vector3 = q[0]
	var f: Vector3 = q[1]
	var r: Vector3 = q[2]
	var w: float = q[3]
	p.set_lamp(true)
	into_bucket(18)
	# he crosses in front of us, so that what he pulls can be seen
	friend("bajusz", o + f * 3.6, w + PI, "walk", -0.05)
	walk("bajusz", [o + f * 6.6 + r * -3.3, o + f * 5.6 + r * -2.2, o + f * 3.4 + r * 0.55, o + f * 1.0 + r * 3.2], 1.1, -3.2)
	friend("piros", o + f * 5.4 + r * 1.0, w + PI, "walk", -0.05)
	walk("piros", [o + f * 7.4 + r * 0.6, o + f * 1.0 + r * 1.4], 1.0, -2.0)
	friend("sarga", o + f * 3.9 + r * -2.75, w + PI - 0.5, "walk", 0.0)
	walk("sarga", [o + f * 5.6 + r * -4.2, o + f * 1.0 + r * -2.3], 1.0, -2.0)
	m._sync_cart()
	if m.cart:
		m.cart.stand(o + f * 7.6 + r * -4.3, w + PI - 0.75)
		m.cart_by = fid("bajusz")
		m.cart.take(m.remotes[fid("bajusz")])
		m.cart.set_load([[34, 0.95], [30, 0.90], [36, 1.05], [26, 0.80], [31, 0.92]])
	talkers = {fid("piros"): [-2.0, 2.0]}

## On the boardwalk.
func _set_k_nadas() -> void:
	gear(2, 1)
	var q := _stand(Vector3(70.6, 0, -42.1), Vector3(80.0, 0, -46.2), 0.27, 0.0, -0.10)
	p.set_lamp(true)
	into_bucket(20)
	friend("sarga", Vector3(74.0, 0, -43.38), q[3] + PI + 0.10, "idle", -0.1)
	friend("bajusz", Vector3(77.3, 0, -45.75), q[3], "walk", -0.4)
	walk("bajusz", [Vector3(77.3, 0, -45.75), Vector3(82.4, 0, -48.93)], 0.9, -1.0, "walk")
	talkers = {fid("sarga"): [-2.0, 2.0]}

## Over the bridge into the old wood.
func _set_k_erdo() -> void:
	gear(1, 2)
	var q := _stand(Vector3(-12.1, 0, -61.9), Vector3(-12.0, 0, -72.0), 0.25, 0.05, -0.06)
	var o: Vector3 = q[0]
	var f: Vector3 = q[1]
	var r: Vector3 = q[2]
	p.set_lamp(true)
	into_bucket(14)
	for i in 8:
		snail(o + f * (2.3 + 0.36 * i) + r * (0.8 * sin(i * 2.4)), 30.0 + 1.1 * i, i % 2, i * 1.7)
	friend("bajusz", o + f * 4.2 + r * -0.75, q[3] + PI - 0.55, "crouch", -0.75)
	friend("piros", o + f * 6.3 + r * 0.30, q[3] + PI + 0.15, "idle", -0.1)
	friend("sarga", o + f * 10.5 + r * -0.5, q[3] + 0.2, "walk", -0.3)
	talkers = {fid("piros"): [-2.0, 2.0]}

## The valley from the vineyard at sunset.
func _set_k_szolo() -> void:
	gear(2, 1)
	var q := _stand(Vector3(139.6, 0, -113.6), Vector3(30.0, 0, -50.0), 0.21, 0.0, -0.07)
	var o: Vector3 = q[0]
	var f: Vector3 = q[1]
	var r: Vector3 = q[2]
	into_bucket(8)
	friend("sarga", o + f * 3.4 + r * 1.0, q[3] + 0.25, "idle", 0.02, false)
	friend("bajusz", o + f * 4.6 + r * 2.2, q[3] + PI - 0.9, "idle", -0.05, false)

## Grandad's map in the hand, on the road through the village.
func _set_k_terkep() -> void:
	gear(2, 2)
	Game.maps = ["szel", "erdo", "mocsar", "pince"]
	var q := _stand(Vector3(-37.0, 0, -12.6), Vector3(-30.0, 0, -13.2), 0.15, 0.05, -0.33)
	var o: Vector3 = q[0]
	var f: Vector3 = q[1]
	var r: Vector3 = q[2]
	into_bucket(10)
	friend("piros", o + f * 2.7 + r * 1.30, q[3] + PI + 0.15, "idle", -0.05, false)
	friend("bajusz", o + f * 4.2 + r * -1.4, q[3] + PI - 0.3, "idle", -0.05, false)
	talkers = {fid("piros"): [-2.0, 2.0]}
	at(-9.0, "map", func() -> void: p.paper.open(true))

## The yard at home with everybody in it (--roam).
func _set_k_bazis() -> void:
	var q := _stand(Vector3(2.7, 0, -1.2), Vector3(-3.6, 0, -6.2), 0.0, 0.0, 0.03)
	var o: Vector3 = q[0]
	var f: Vector3 = q[1]
	var r: Vector3 = q[2]
	friend("sarga", o + f * 3.0 + r * -0.12, q[3] + PI + 0.05, "idle", 0.0, false, 0.0)
	friend("bajusz", o + f * 6.0 + r * -3.6, q[3] + PI - 1.0, "idle", 0.0, false, 0.0)
	friend("piros", o + f * 6.2 + r * -2.45, q[3] + PI + 1.1, "idle", 0.0, false, 0.0)
	talkers = {fid("piros"): [-2.0, 2.0]}

func _go_k_bazis(_dt: float) -> void:
	at(-0.55, "hello", func() -> void: tracks[fid("sarga")]["still"] = "wave")

## In the caravan: the counter with the tanks, the couch behind.
func _set_k_kocsi() -> void:
	_collection()
	_stand(Vector3(-9.55, 0, -5.35), Vector3(-8.72, 0, -2.4), 0.0, 0.0, -0.12)

## And the other way: the stove and the kitchen.
func _set_k_kocsi2() -> void:
	_collection()
	var q := _stand(Vector3(-9.22, 0, -2.92), Vector3(-9.10, 0, -5.8), 0.0, 0.0, -0.13)
	friend("sarga", Vector3(-9.18, 0, -5.15), q[3] + PI + 0.12, "idle", 0.0, false, 0.0)

## The shed with everything that can be had.
func _set_k_feszer() -> void:
	var q := _stand(Vector3(0.1, 0, -4.85), Vector3(0.2, 0, -8.0), 0.0, 0.0, 0.0)
	long = 4.6
	var o: Vector3 = q[0]
	var f: Vector3 = q[1]
	var r: Vector3 = q[2]
	friend("sarga", o + f * 2.7 + r * 0.75, q[3] + PI - 0.35, "idle", 0.05, false, 0.0)
	m.folk().look("shed_tool")                         # (the keeper comes over: picture it at 3 s)

## Down in the bootleggers' cellar, before their still.
func _set_k_pince() -> void:
	gear(2, 2)
	var u := WorldValley.UNDER
	var a := String(m._args.get("under", "5.7,-13.7,9.0,-11.6")).split_floats(",")
	_stand(u + Vector3(a[0], 0, a[1]), u + Vector3(a[2], 0, a[3]), 0.5, 0.0, -0.10)
	p.set_lamp(true)
	into_bucket(12)
	friend("bajusz", u + Vector3(8.38, 0, -10.78), 0.95, "idle", -0.12, true, 0.6)
	friend("sarga", u + Vector3(8.72, 0, -13.30), 1.90, "idle", -0.10, true, 0.6)
	talkers = {fid("sarga"): [-2.0, 2.0]}
	for q: Array in [[7.65, -12.62, 0.6], [7.73, -11.92, 2.4], [7.13, -12.49, -0.8], [6.75, -13.35, 1.9]]:
		snail(u + Vector3(q[0], 0, q[1]), 40.0, Snail.Species.GLASS, q[2])

## The first picture of all: picking in the last light, the others near by with a face to see.
func _set_k_szedes() -> void:
	_set_szedes()
	long = 4.2
	hour(_num("khour", 0.21), 0.2)
	hud_quiet()
	var o := _spot("-66,-24")
	var way := _yaw("-90")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	friend("bajusz", o + f * 5.5 + r * 1.05, way + PI - 0.30, "crouch", -0.30)
	friend("sarga", o + f * 6.9 + r * -1.35, way + PI + 0.35, "idle", -0.30)
	friend("piros", o + f * 10.5 + r * 1.2, way + 2.2, "crouch", -0.6)
	talkers = {fid("bajusz"): [2.4, 4.2], fid("sarga"): [2.4, 4.2]}

func _go_k_szedes(dt: float) -> void:
	_go_szedes(dt)

## The deer is off with the bucket: earlier in the evening, and those it runs past turn after it.
func _set_k_hajsza() -> void:
	_set_hajsza()
	hour(_num("khour", 0.17), 0.2)
	hud_quiet()
	var o := _spot("-90.0,-30.0")
	var way := _yaw("80")
	var f := _ahead
	var r := Vector3(cos(way), 0, -sin(way))
	friend("sarga", o + f * 6.4 + r * 3.85, way + PI - 0.95, "idle", -0.02)
	friend("piros", o + f * 9.6 + r * -0.7, way + PI + 0.45, "idle", -0.05)
	walk("piros", [o + f * 9.6 + r * -0.7, o + f * 8.3 + r * 0.75], 2.4, 0.15, "run", "idle", way + PI + 0.6)
	talkers = {fid("sarga"): [0.0, 3.3], fid("piros"): [0.0, 3.3]}

func _go_k_hajsza(dt: float) -> void:
	_go_hajsza(dt)

## The rake at work, a little earlier in the evening too.
func _set_k_gereblye() -> void:
	_set_gereblye()
	hour(_num("khour", 0.24), 0.3)
	hud_quiet()
	var o := _spot("-62,-24")
	var way := _yaw("-90")
	var f := Vector3(-sin(way), 0, -cos(way))
	var r := Vector3(cos(way), 0, -sin(way))
	friend("piros", o + f * 5.6 + r * -1.75, way + PI + 0.45, "crouch", -0.35)
	friend("sarga", o + f * 6.8 + r * 1.55, way + PI - 0.35, "idle", -0.25)

func _go_k_gereblye(dt: float) -> void:
	_go_gereblye(dt)

## Out to the meadow on the bicycles, in the last light, the bucket in the basket before us.
func _set_k_bicikli() -> void:
	gear(1, 1)
	_road = m.world.J.roads[String(m._args.get("road", "ret"))]
	var a := _on_road(_num("s", 40.0))
	_stand(a[0], (a[0] as Vector3) + Vector3(-sin(a[1]), 0, -cos(a[1])), _num("hour", 0.112), 0.0)
	into_bucket(14)
	# who, how far ahead of us, how far to the right, how he wanders, which way he looks
	_list = [["", 0.0, 0.35, 0.4, 0.0], ["piros", 2.05, -0.95, 0.0, -1.05], ["sarga", 3.1, 1.25, 1.9, 0.85], ["bajusz", 5.0, -0.25, 3.1, 0.0], ["kalap", 7.2, 0.75, 4.4, 0.0]]
	for q: Array in _list.slice(1):
		friend(q[0], ground(a[0]), 0.0, "idle", 0.0, false, 0.6)
	m.bikes.least = 5
	talkers = {fid("piros"): [-1.0, 1.0], fid("sarga"): [-1.0, 1.0]}

func _go_k_bicikli(_dt: float) -> void:
	var v := _num("v", 4.6)
	at(-1.98, "aboard", func() -> void:
		m.bikes._setup()
		for i in 5:
			_get_on(i, Net.me() if i == 0 else fid(_list[i][0])))
	if not _done.has("aboard"):
		return
	for i in 5:
		var w: Array = _list[i]
		var yaw := _pedal(i, _num("s", 40.0) + v * t + float(w[1]), float(w[2]), float(w[3]), v)
		if i > 0:
			tracks[fid(w[0])].yaw = yaw + float(w[4])
		else:
			m.bikes._was_yaw = yaw
			p.yaw = yaw + _num("look", 0.0)
			p.pitch = _num("pitch", -0.13)

## On the lake, in the bow and looking back at who rows and who does not.
func _set_k_csonak() -> void:
	gear(1, 1)
	var at_ := _spot("-76,93")
	_stand(Vector3(-62.9, 0, 88.9), at_, _num("hour", 0.115), 0.0)
	into_bucket(12)
	for who: String in ["bajusz", "piros", "sarga"]:
		friend(who, Vector3(-60, 0, 86), 0.0, "idle", 0.0, false, 0.5)
	talkers = {fid("piros"): [-1.0, 1.0]}
	_list = [at_, _yaw("95")]

func _go_k_csonak(_dt: float) -> void:
	var q: Rides = m.rides
	var way: float = _list[1]
	at(-1.98, "aboard", func() -> void:
		q._setup()
		var o: Vector3 = _list[0]
		q.yaw = way
		q.at = Vector2(o.x, o.z) - Vector2(-sin(way), -cos(way)) * 2.0
		q.v = 1.0
		q.stroke = _num("stroke", 0.75)
		for i in 3:
			q._board("boat", i, fid(["bajusz", "piros", "sarga"][i]))
		q._board("boat", int(_num("seat", 3.0)), Net.me()))
	if not _done.has("aboard"):
		return
	for who: String in ["piros", "sarga"]:              # (they sit behind him: their names would be over his head)
		(m.remotes[fid(who)] as RemotePlayer).rig.tag.visible = false
	q.pull = [1.0, 1.0]
	p.yaw = q._node("boat").global_basis.get_euler().y + PI + _num("look", 0.09)
	p.pitch = _num("pitch", -0.23)

## The handcar on the old railway: he pushes his end down, we push ours.
func _set_k_hajtany() -> void:
	gear(1, 1)
	var x: Transform3D = m.rides.places().along(_num("s", 96.0))
	_stand(x.origin + Vector3(0, 0, 4), x.origin, _num("hour", 0.115), 0.0)
	into_bucket(12)
	for who: String in ["bajusz", "sarga", "piros"]:
		friend(who, x.origin + Vector3(0, 0, 3), 0.0, "idle", 0.0, false, 0.6)
	talkers = {fid("sarga"): [-1.0, 1.0]}

func _go_k_hajtany(_dt: float) -> void:
	var q: Rides = m.rides
	at(-1.98, "aboard", func() -> void:
		q._setup()
		q.way = 1 if _num("way", 1.0) > 0.0 else -1
		q.s = _num("s", 96.0) - 2.0 * q.way * _num("v", 4.4)
		q.fast = _num("v", 4.4)
		q._board("car", int(_num("seat", 0.0)), Net.me())
		q._board("car", 1 - int(_num("seat", 0.0)), fid("bajusz"))
		q._board("car", 3, fid("sarga"))
		q._board("car", 4, fid("piros")))
	if not _done.has("aboard"):
		return
	for i in 2:
		if q._up(i):
			q._pushed(int(q.who.car[i]))
	q.fast = _num("v", 4.4)
	p.yaw = q._seat("car", int(_num("seat", 0.0))).basis.get_euler().y + _num("look", 0.0)
	p.pitch = _num("pitch", -0.12)

## The birds of the night in our lamp, one with a snail in its bill.
func _set_k_madar() -> void:
	gear(1, 1)
	var at_ := _spot("-52,-22.5")
	var way := _yaw("-70")
	var q := _stand(at_, at_ + Vector3(-sin(way), 0, -cos(way)), _num("hour", 0.33), 0.25, -0.26)
	var o: Vector3 = q[0]
	var f: Vector3 = q[1]
	var r: Vector3 = q[2]
	p.set_lamp(true)
	into_bucket(9)
	m.running = false                      # (the birds do what the film wants)
	for i in 9:
		snail(o + f * (1.9 + 0.42 * i) + r * (0.95 * sin(i * 2.3)), 30.0 + 1.1 * i, i % 2, i * 1.7)
	friend("piros", o + f * 6.2 + r * -1.7, q[3] + PI + 0.35, "crouch", -0.3)
	friend("sarga", o + f * 7.4 + r * 1.9, q[3] + PI - 0.30, "idle", -0.15)
	_list = [o, f, r, fine(snail(o + f * 2.45 + r * -0.10, 37.0, 0, q[3] + 0.4, 2.2))]

func _go_k_madar(_dt: float) -> void:
	var o: Vector3 = _list[0]
	var f: Vector3 = _list[1]
	var r: Vector3 = _list[2]
	var s := _list[3] as Snail if is_instance_valid(_list[3]) else null
	if not m.birds.list.is_empty() and m.birds.list[0] and (m.birds.list[0] as Bird).prey:      # (now it is in its bill)
		if s:
			m.field.remove(s.id)
		((m.birds.list[0] as Bird).prey.find_child("Shell", true, false) as MeshInstance3D).mesh = MeshLib.shell_mesh(560, 72)
	const PECKS := -1.75
	var there := o + f * 2.45 + r * -0.10
	var from := (r * 0.85 + f * 0.5).normalized()
	at(PECKS, "pecks", func() -> void:
		s.speed = 0.0
		var size := s.mm * Snail.VIS_K / 1000.0
		m.birds._obey(0, ["peck", ground(there + from * Bird.REACH), _heading(-from), s.position + Vector3(0, size * 0.70, 0) + from * size * 0.10, 1, s.id, [s.mm, s.species, s.seed_v, s.yaw]], 0.0))
	at(-1.6, "walks", func() -> void:
		var a := o + f * 3.7 + r * 0.95
		m.birds._obey(1, ["walk", ground(a - f * 0.3 + r * 0.9), _heading(-r), ground(a - r * 0.35), 0.45], 0.0))
	at(-1.5, "stands", func() -> void:
		var b := ground(o + f * 3.4 - r * 0.95)
		m.birds._obey(2, ["stand", b, _heading(-f + r * 0.5), _heading(-f + r * 0.9), 6.0, false], 0.0))

## A word with somebody at home: what they ask, and what we can answer.
func _set_k_beszel() -> void:
	gear(1, 1)
	t = -5.0
	var id := String(m._args.get("house", "haz9"))
	var x: Transform3D = m.world.things.home(id)
	_stand(x * Vector3(-1.75, 0, 9.0), x * Vector3(0, 0, 0), _num("hour", 0.26), 0.2)
	into_bucket(14)
	var hs: ValleyHomes = m.world.things.homes
	hs.set_door(id, true, false)
	_list = [id, x]
	friend("piros", x * Vector3(-1.75, 0, 9.0), 0.0, "idle", 0.0, false, 0.5)
	tracks[fid("piros")]["free"] = true

func _go_k_beszel(_dt: float) -> void:
	var id: String = _list[0]
	at(-4.6, "in", func() -> void:
		var hs: ValleyHomes = m.world.things.homes
		hs._furnish(id)
		hs.homes[id].res["off"] = false
		var v := hs.villager(id)
		var o := String(m._args.get("me", "0.15,-1.15")).split_floats(",")
		var q: Vector3 = v.global_transform * Vector3(o[0], 0, o[1])
		p.spawn_at(Vector3(q.x, v.global_position.y, q.z), atan2(q.x - v.global_position.x, q.z - v.global_position.z))
		var g := String(m._args.get("guest", "-0.92,0.02")).split_floats(",")
		var a: Vector3 = v.global_transform * Vector3(g[0], 0, g[1])
		_list.append(Vector3(a.x, v.global_position.y, a.z))
		_list.append(v))
	if _list.size() < 4:
		return
	var v: Villager = _list[3]
	var d := (_list[2] as Vector3) - v.global_position
	(m.remotes[fid("piros")] as RemotePlayer).apply_state([_list[2], atan2(d.x, d.z) + _num("turn", 0.0), 0.0, "idle", false, 0, 0.5, false])
	at(-4.2, "talks", func() -> void:
		p.set_lamp(true)
		m.talk.open("res:" + id))
	at(-0.35, "all", func() -> void: m.talk.box._shown = 1e4)

## The night of the festival: the golden snail in the hand, the stage ahead (--fest=kut).
func _set_k_unnep() -> void:
	gear(3, 1)
	_repaired()
	m.world.things.stage_lights(true, 0.8)
	var q := _stand(Vector3(0.6, 0, -13.2), Vector3(2.75, 0, -21.5), 0.30, 0.0, 0.10)
	var o: Vector3 = q[0]
	var f: Vector3 = q[1]
	var r: Vector3 = q[2]
	p.set_lamp(false)
	friend("sarga", o + f * 2.5 + r * -1.35, q[3] + PI - 0.45, "wave", 0.05, false, 0.0)
	friend("piros", o + f * 3.0 + r * 1.85, q[3] + PI + 0.50, "wave", 0.05, false, 0.0)

func _go_k_unnep(_dt: float) -> void:
	at(-1.6, "gold", func() -> void:
		var g: Snail = m.fest.snail()
		if g == null:
			g = snail(p.position + Vector3(0, 0, 1.0), 48.0, Snail.Species.GOLDEN, 0.4)
		m._on_msg("held", 1, [g.id, Net.me()]))
	if t > -1.4 and not _done.has("quiet"):
		_done["quiet"] = true
		hud_quiet()

## Looking for places (not a shot): one picture of each of --views="x,y,z,tx,ty,tz,fov,hour;..." (heights above the
## ground there), with --film_step=3 --film_warm=1.
var _views: Array = []

func _set_nezo() -> void:
	bare()
	for q in String(m._args.get("views", "")).split(";", false):
		_views.append(q.split_floats(","))
	long = (_views.size() - 1) * 0.1 - 0.05
	if not at_base():
		p.spawn_at(ground(Vector3(-40, 0, -18)), 0.0)
		Game.village = ALL.duplicate() if m._args.has("fixed") else []
		if "things" in m.world:
			m.world.things.refresh()
		clear_snails()
	if m._args.has("crew"):                # (a lamp beside the lens)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.86, 0.68)
		l.light_energy = 1.1
		l.omni_range = 9.0
		add_child(l)
		lights.append(l)
	if m._args.has("sharp"):
		cam.attributes = cam.attributes.duplicate()
		(cam.attributes as CameraAttributesPractical).dof_blur_far_enabled = false

func _go_nezo(_dt: float) -> void:
	var v: PackedFloat64Array = _views[clampi(ceili(roundf(t * 30.0) / 3.0), 0, _views.size() - 1)]
	if not at_base():
		hour(v[7], 0.1)
	if not lights.is_empty():
		(lights[0] as Node3D).position = ground(Vector3(v[0], 0, v[2]), v[1] + 0.4)
	path = [[0.0, ground(Vector3(v[0], 0, v[2]), v[1]), ground(Vector3(v[3], 0, v[5]), v[4]), v[6]], [9.0, ground(Vector3(v[0], 0, v[2]), v[1]), ground(Vector3(v[3], 0, v[5]), v[4]), v[6]]]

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
