class_name ValleyWorks
extends Node3D
## What Snail Hollow mends last. The water tower at the end of Main Street: once it holds water again, the
## sprinklers it feeds run all over the open land on every dry night, and the snails come out as if it rained.
## And W-SLOW, 88.8 FM, the radio station by the road into town: it reads out what snails are worth and what
## the night will bring, on Earl's radio and from the horn on its own wall. Its announcer takes his time.
## The models are those of tools/blender/torony.py and radio.py; where the sprinklers stand, tools/volgy.py says.

const TOWER := Gear.TORONY
const RADIO := Gear.RADIO
const TANK := 8.10                       # how high the middle of the tank is
const LAMP_AT := Vector2(3.08, 7.24)     # the lamps that shine on it: how far from the middle, how high
const LAMP_TURN := 0.42                  # and how far to the side of the words
const DJ := Vector3(0.775, 0.862, 1.50)  # beside the microphone on the desk
const RECORD := Vector3(1.295, 0.946, 1.40)
const HORN := Vector3(2.85, 2.42, 2.12)
const KNOCKS := 3.2                      # how often a sprinkler's arm knocks in a second (tools/sounds_works.py)
const STEP := 0.112                      # and how far its head turns each time
const HEAD := 0.378                      # how high the head sits on its spike
const JET := 6.4                         # how far the water flies
const NEAR := 62.0                       # sprinklers further away are not drawn
const HEARD := 3                         # so many of them are heard at once

var t: ValleyThings
var w: WorldValley
var _new := {"viztorony": [], "radio": []}         # what there is of each once it has been mended
var _old := {"viztorony": [], "radio": []}         # and until then
var _body := {}                          # what only the old one stands in the way with
var _walls: MeshInstance3D
var _trim: MeshInstance3D
var _panes: MeshInstance3D
var _record: Node3D
var _dj: Node3D
var _air: Speech                         # what the horn says
var _music: AudioStreamPlayer3D
var _jets: Array = []                    # [stand, head, water, its own turn] of every sprinkler
var _posts: StaticBody3D
var _runs := false
var _sounds: Array[AudioStreamPlayer3D] = []
var _t := 0.0

func _init(things: ValleyThings) -> void:
	t = things
	w = things.w
	name = "Works"

func build() -> void:
	_tower()
	_station()
	_sprinklers()

func _has(id: String) -> bool:
	return Game.village.has(id)

## Something that is only there once `id` has been mended, or only until then.
func _one(id: String, new: bool, n: Node3D) -> Node3D:
	((_new if new else _old)[id] as Array).append(n)
	return n

# --- the water tower ----------------------------------------------------------------------------------

func _tower() -> void:
	var xf := t.home("viztorony")
	t.put("viztorony", TOWER, xf)
	_one("viztorony", true, t.put("viztorony_uj", TOWER, xf))
	_one("viztorony", true, t.put("viztorony_lampak", TOWER, xf, 0.0, false))
	_one("viztorony", false, t.put("viztorony_regi", TOWER, xf))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			t.solid(xf, Vector3(sx * 2.05, 0.1, sz * 2.05), Vector3(0.80, 0.60, 0.80))
			t.solid(xf, Vector3(sx * 1.92, 1.6, sz * 1.92), Vector3(0.34, 3.2, 0.34), 0.0, false)
	t.post(xf, Vector3.ZERO, 0.55, 0.35)
	t.post(xf, Vector3.ZERO, 0.20, 3.0)
	t.solid(xf, Vector3(0, 1.6, -2.32), Vector3(0.62, 3.2, 0.46))
	# the lamps on the railing: two for the words on either side
	for front: float in [0.0, PI]:
		var l := t.glow(xf * (Basis(Vector3.UP, front) * Vector3(0, 7.9, 4.3)), 4.2, 5.4, Color(1.0, 0.93, 0.80), 120.0)
		l.omni_attenuation = 0.7
		l.light_specular = 0.15
		_one("viztorony", true, l)

# --- the radio station ---------------------------------------------------------------------------------

func _station() -> void:
	var xf := t.home("radio")
	t.put("radio", RADIO, xf)
	t.put("radio_teto", RADIO, xf, 0.0, false)
	_walls = t.put("radio_szin", RADIO, xf, 0.0, false)
	_trim = t.put("radio_disz", RADIO, xf, 90.0, false)
	_panes = t.put("radio_ablak", RADIO, xf, 0.0, false)
	t._shade(xf, -2.75, 2.75, 2.0, 2.78, Vector2(0.24, 0.30), 2.66, 4.02)
	_one("radio", true, t.put("radio_uj", RADIO, xf))
	_one("radio", true, t.put("radio_uveg", RADIO, xf, 60.0, false))
	_one("radio", true, t.put("radio_lampak", RADIO, xf, 0.0, false))
	_one("radio", true, t.put("radio_jelzo", RADIO, xf, 0.0, false))
	_record = _one("radio", true, t.put("radio_lemez", RADIO, xf * Transform3D(Basis(), RECORD), 30.0, false))
	_one("radio", false, t.put("radio_regi", RADIO, xf))
	# he sits at the microphone and thinks about what to say next
	_dj = Snail.make_model(208.0, Snail.Species.ROMAN, 0.31)
	_dj.transform = xf * Transform3D(Basis(Vector3.UP, PI / 2 + 0.34), DJ) * Transform3D(Basis().scaled(_dj.scale), Vector3.ZERO)
	add_child(_dj)
	for m: MeshInstance3D in _dj.find_children("*", "MeshInstance3D", true, false):
		Konnyu.no_shadow(m)
		t.far(m, 34.0)
	_one("radio", true, _dj)
	_one("radio", true, t.glow(xf * Vector3(0.46, 1.86, 1.42), 0.85, 2.6, Color(1.0, 0.86, 0.62), 60.0))
	_one("radio", true, t.glow(xf * Vector3(0.70, 1.55, 3.0), 0.55, 3.6, ValleyThings.ROOM, 45.0))
	_one("radio", true, t.glow(xf * Vector3(0.0, 4.75, 2.6), 1.5, 4.0, ValleyThings.LAMP, 70.0))
	t.solid(xf, Vector3(0, 1.5, 0), Vector3(5.62, 3.4, 4.12))
	t.solid(xf, Vector3(-4.35, 0.35, -0.55), Vector3(1.90, 0.9, 1.90))
	t.solid(xf, Vector3(-4.35, 2.4, -0.55), Vector3(1.10, 4.0, 1.10), 0.0, false)
	# half of the mast lies in the grass until somebody puts it up again
	_body["radio"] = t.solid(xf, Vector3(-5.2, 0.25, 4.6), Vector3(0.62, 0.8, 7.4), -0.19)
	w.shelter(xf.origin, Vector3(5.5, 2.9, 4.0), xf.basis.get_euler().y)
	Blinds.new().roof(-2.85, 2.85, 2.1, 2.62, 3.84, -2.70, 2.70, -0.3, 1.96).wall(Vector2(-2.70, -1.96), Vector2(2.70, -1.96), -0.3, 2.7).put(self, xf)
	_music = AudioStreamPlayer3D.new()
	_music.unit_size = 3.0
	_music.max_distance = 34.0
	_music.volume_db = -11.0
	_music.bus = "Music"
	_music.position = xf * HORN
	add_child(_music)
	_air = _voice(self, xf * (HORN + Vector3(0, 0.34, 0.10)))

## Words that come out of a loudspeaker.
static func _voice(parent: Node3D, at: Vector3) -> Speech:
	var s := Speech.new()
	s.colour = Color(1.0, 0.86, 0.52)
	s.edge = Color(0.10, 0.05, 0.02, 0.85)
	s.tall = 0.084
	s.small = 20.0
	s.large = 28.0
	s.wide = 540.0
	s.stand = true
	s.gone = 16.0
	s.position = at
	s.visible = false
	parent.add_child(s)
	return s

## The station's horn joins in with what is on the air. False: it is still broken.
func on_air(words: String) -> bool:
	if not _has("radio"):
		return false
	Game.play_at("radio_szignal", _music.global_position, self, -4.0)
	get_tree().create_timer(2.0).timeout.connect(func():
		if is_instance_valid(self):
			_air.say(words))
	return true

## The music between two announcements (the festival has a band of its own).
func play(on: bool) -> void:
	if not on or not _has("radio"):
		_music.stop()
		_air.hush()
	elif not _music.playing:
		var s: Resource = load("res://assets/music/radio.ogg")
		if s is AudioStreamOggVorbis:
			s.loop = true
		_music.stream = s
		Game.swell(_music)

# --- the sprinklers ------------------------------------------------------------------------------------

func _sprinklers() -> void:
	var water := _jet_mesh()
	_posts = StaticBody3D.new()
	add_child(_posts)
	var pin := CylinderShape3D.new()
	pin.radius = 0.05
	pin.height = 0.5
	for i in (w.J.jets as Array).size():
		var q: Array = w.J.jets[i]
		var h := ValleyThings._hash(i * 5.3)
		var xf := t.spot(q[0], q[1], h * TAU)
		var stand := t.put("locsolo", TOWER, xf, 40.0, false)
		var head := Node3D.new()
		head.transform = xf * Transform3D(Basis(), Vector3(0, HEAD, 0))
		add_child(head)
		var top := Gear.part("locsolo_fej", Vector3.ZERO, TOWER)
		t.far(top, 40.0)
		Konnyu.no_shadow(top)
		head.add_child(top)
		var jet := MeshInstance3D.new()
		jet.mesh = water
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jet.position = Vector3(0.06, 0.03, 0)
		t.far(jet, NEAR)
		head.add_child(jet)
		_jets.append([stand, head, xf.basis.get_euler().y, h])
		var c := CollisionShape3D.new()
		c.shape = pin
		c.position = xf.origin + Vector3(0, 0.2, 0)
		_posts.add_child(c)
	for i in HEARD:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 2.4
		p.max_distance = 30.0
		p.volume_db = -7.0
		p.pitch_scale = [1.0, 0.94, 1.05][i % 3]
		add_child(p)
		_sounds.append(p)
	_run(false)

## The water in the air: three ribbons round the same arc, a finger wide where they leave the nozzle and as wide as
## an arm is long where they come down. It hangs back a little, for the head has turned on since.
func _jet_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 26
	var spin := STEP * KNOCKS
	var at := func(s: float) -> Vector3:
		var x := JET * s
		var a := spin * 1.05 * s
		return Vector3(x * cos(a), 0.5 * x - 0.0905 * x * x, x * sin(a))
	for r in 3:
		var turn := PI * r / 3.0 + 0.3
		for i in n:
			var pts: Array = []
			for k in 2:
				var s := float(i + k) / n
				var p: Vector3 = at.call(s)
				var along: Vector3 = ((at.call(minf(s + 0.01, 1.01)) as Vector3) - (at.call(s - 0.01) as Vector3)).normalized()
				var side := along.cross(Vector3.UP).normalized()
				var up := side.cross(along)
				var wide := 0.010 + 0.30 * pow(s, 1.35)
				var d := (side * cos(turn) + up * sin(turn)) * wide
				pts.append([p - d, Vector2(0.0, s), along.cross(d).normalized()])
				pts.append([p + d, Vector2(1.0, s), along.cross(d).normalized()])
			for q: int in [0, 1, 3, 0, 3, 2]:
				st.set_uv(pts[q][1])
				st.set_uv2(Vector2(r, 0.0))
				st.set_normal(pts[q][2])
				st.add_vertex(pts[q][0])
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/locsolo.gdshader")
	m.set_shader_parameter("knocks", KNOCKS)
	st.set_material(m)
	return st.commit()

## Tonight it is dry, and there is water in the tower.
func dry() -> bool:
	return _has("viztorony") and w._rain < Village.WATER_MIN - 0.03 and w.outdoors

func _run(on: bool) -> void:
	_runs = on
	for q: Array in _jets:
		(q[0] as Node3D).visible = _has("viztorony")
		(q[1] as Node3D).visible = _has("viztorony")
		((q[1] as Node3D).get_child(1) as Node3D).visible = on
	_posts.process_mode = Node.PROCESS_MODE_INHERIT if _has("viztorony") else Node.PROCESS_MODE_DISABLED
	if not on:
		for p in _sounds:
			p.stop()

# --- how things stand ------------------------------------------------------------------------------------

func refresh() -> void:
	for id: String in _new:
		var on := _has(id)
		for n: Node3D in _new[id]:
			n.visible = on
		for n: Node3D in _old[id]:
			n.visible = not on
		if _body.has(id):
			(_body[id] as StaticBody3D).process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	var tuned := _has("radio")
	ValleyThings.paint(_walls, Color(0.88, 0.87, 0.82) if tuned else Color(0.60, 0.57, 0.50))
	ValleyThings.paint(_trim, Color(0.62, 0.12, 0.09) if tuned else Color(0.40, 0.32, 0.26))
	_panes.set_instance_shader_parameter("lit", 0.9 if tuned else 0.0)
	w.damp_min = Village.WATER_MIN if _has("viztorony") else 0.0
	_run(dry())

## What can be seen of them from far away: [where, colour, size].
func far_lights() -> Array:
	var out: Array = []
	if _has("viztorony"):
		var xf := t.home("viztorony")
		for a: float in [LAMP_TURN, -LAMP_TURN, PI + LAMP_TURN, PI - LAMP_TURN]:
			out.append([xf * Vector3(sin(a) * LAMP_AT.x, LAMP_AT.y, cos(a) * LAMP_AT.x), Color(1.0, 0.93, 0.78), 0.8])
		out.append([xf * Vector3(0, 10.75, 0), Color(1.0, 0.10, 0.05), 0.9])
	if _has("radio"):
		var xf := t.home("radio")
		out.append([xf * Vector3(0.7, 1.4, 2.1), ValleyThings.ROOM, 0.8])
		for y: float in [7.4, 14.6]:
			out.append([xf * Vector3(-4.35, y, -0.55), Color(1.0, 0.10, 0.05), 0.9])
	return out

func _process(dt: float) -> void:
	_t += dt
	if w.below:
		return
	if dry() != _runs:
		_run(not _runs)
	if _record.is_visible_in_tree():
		_record.rotate_object_local(Vector3.UP, -dt * TAU * 33.3 / 60.0)
	if _runs:
		_sprinkle()

## Knock, a little further, knock: the heads near us turn, and the nearest are heard.
func _sprinkle() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var close: Array = []
	for i in _jets.size():
		var q: Array = _jets[i]
		var head: Node3D = q[1]
		var d := head.position.distance_squared_to(eye)
		if d > NEAR * NEAR:
			continue
		var u := _t * KNOCKS + float(q[3]) * 7.0
		head.rotation.y = float(q[2]) - STEP * (floorf(u) + smoothstep(0.0, 0.22, fposmod(u, 1.0)))
		if d < 900.0:
			close.append([d, i])
	close.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for k in _sounds.size():
		var p := _sounds[k]
		if k >= close.size():
			p.stop()
			continue
		var at: Vector3 = (_jets[close[k][1]][1] as Node3D).position
		if not p.playing or p.position.distance_squared_to(at) > 0.01:
			p.position = at
			if not p.playing:
				p.stream = Game.sound("locsolo_loop")
				Game.swell(p, fposmod(_t, 4.0))
