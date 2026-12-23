class_name Director
extends Node
## Trailer shots, run with --trailer=<shot> (and Godot's --write-movie). Each shot stages pickers,
## snails, the hedgehog and a moving camera on the menu meadow, or drives a short first-person
## sequence in a real night, then quits by itself.

var m: Node            # main
var shot := ""
var t := 0.0
var length := 6.0
var started := false
var actors: Array = []
var _paths: Array = []         # per actor: [from, to, start_t, speed, anim, yaw_fixed or NAN]
var _cam: Array = []           # [from0, at0, from1, at1]
var _frame := 0
var _fp_list: Array = []             # the snails the first-person shot picks, in order

func setup(main: Node, name: String) -> void:
	m = main
	shot = name

func _process(dt: float) -> void:
	_frame += 1
	if not started:
		if shot == "fp":
			if m.mode == m.Mode.PLAY and _frame > 4:
				_start()
		elif m.mode == m.Mode.MENU and _frame >= 3:
			_start()
		return
	t += dt
	_move_actors()
	if not _cam.is_empty():
		var k := clampf(t / length, 0.0, 1.0) if not m._args.has("still") else float(m._args.get("still_k", "0"))
		k = k * k * (3.0 - 2.0 * k)
		m._cam_override = [(_cam[0] as Vector3).lerp(_cam[2], k), (_cam[1] as Vector3).lerp(_cam[3], k)]
	if shot == "fp":
		_fp_shot()
	if m.hog and shot == "hog":
		var was: int = m.hog.state
		m.hog.host_step(dt, _actor_positions())
		if m.hog.state != was:
			print("[director] t=%.2f hog state %d -> %d" % [t, was, m.hog.state])
	if t >= length and not m._args.has("still"):
		print("[director] done ", shot, " frames=", _frame)
		get_tree().quit()

func _start() -> void:
	started = true
	print("[director] start ", shot, " at frame ", _frame)
	if shot != "fp":
		m.ui.visible = false
		for r in m.lineup:
			(r as CharRig).visible = false
		m.night = {"info": {"seed": 3}}
	match shot:
		"dusk":
			_dusk()
		"lamps":
			_lamps()
		"hog":
			_hog_setup()
		"cart":
			_cart()
		"gear":
			_gear()
		"team":
			_team()
		"fp":
			length = 8.0

# --- helpers -------------------------------------------------------------------------------------

func _ground(p: Vector3) -> Vector3:
	p.y = m.world.ground_y(p.x, p.z)
	return p

func _actor(pos: Vector3, yaw: float, look: Dictionary, cont: int, tool: int, lamp := true, anim := "idle", pitch := -0.5, cart := false) -> RemotePlayer:
	var keep: Dictionary = Game.lv.duplicate()
	Game.lv.bucket = cont
	Game.lv.tool = tool
	var rp := RemotePlayer.new()
	m.add_child(rp)
	var l := CharRig.default_look()
	for k in look:
		l[k] = look[k]
	rp.setup(300 + actors.size(), "", l)
	rp.apply_state([_ground(pos), yaw, pitch, anim, lamp, anim == "inspect", 0.5, anim.begins_with("crouch")])
	if lamp:
		rp.rig.set_lamp(true, 3.0, 30.0, 16.0, actors.size() == 0)
		m._art_lamps.append(rp.rig.lamp)
	if cart:
		var c := Cart.new()
		m.add_child(c)
		c.setup(m.world)
		c.take(rp)
		c.set_load([[60, 1.4], [52, 1.2], [60, 1.4], [0, 0.0], [0, 0.0]])
		c.set_hung(0.5, 30)
	Game.lv = keep
	actors.append(rp)
	_paths.append(null)
	return rp

## Walks an actor from a to b, starting at time t0.
func _walk(i: int, a: Vector3, b: Vector3, t0: float, speed: float, anim := "walk") -> void:
	_paths[i] = [a, b, t0, speed, anim]

func _move_actors() -> void:
	for i in actors.size():
		var p = _paths[i]
		if p == null:
			continue
		var rp := actors[i] as RemotePlayer
		var a: Vector3 = p[0]
		var b: Vector3 = p[1]
		var dist := a.distance_to(b)
		var s := clampf((t - float(p[2])) * float(p[3]), 0.0, dist)
		var pos := _ground(a.lerp(b, s / maxf(dist, 0.001)))
		var dir := (b - a).normalized()
		var moving := s > 0.0 and s < dist
		rp.apply_state([pos, atan2(-dir.x, -dir.z), -0.55, String(p[4]) if moving else "idle", rp.lamp_on, false, 0.5, false])

func _actor_positions() -> Array:
	var out: Array = []
	for a in actors:
		out.append((a as Node3D).global_position)
	return out

func _snails(c: Vector3, n: int, r: float, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	m.field.rng.seed = seed_v
	for i in n:
		var d: Dictionary = m.field.make_snail()
		var a := rng.randf() * TAU
		var rr := sqrt(rng.randf()) * r
		d["pos"] = _ground(c + Vector3(cos(a) * rr, 0, sin(a) * rr))
		m.field.add(d)

func _sky(k: float, rain: float) -> void:
	m.world.set_time(k)
	m.world.set_rain(rain)

const LOOKS := [
	{"skin": "e9c3a0", "top": "pulcsi", "top_color": "2f6f8f", "hat": "sapka", "hat_color": "c0392b", "hair": "oldalt", "hair_color": "6b4a2b"},
	{"skin": "7a4a2e", "top": "esokabat", "top_color": "f2c230", "hat": "nincs", "hair": "copf", "hair_color": "1d1612"},
	{"skin": "c58b62", "top": "melleny", "top_color": "6c8f3a", "hat": "kalap", "hat_color": "3b2f2a", "hair": "kopasz", "fh": "bajusz"},
	{"skin": "f2d0b4", "top": "esokabat", "top_color": "d9542b", "hat": "eso", "hat_color": "f2c230", "hair": "konty", "hair_color": "b9442a", "acc": "szemuveg"},
]

# --- shots ---------------------------------------------------------------------------------------

## Dusk, the rain coming on: three pickers walk out from the van onto the meadow, towards the lens.
func _dusk() -> void:
	length = 6.5
	_sky(0.2, 0.4)
	m.buyer.set_night(0.75)
	for i in 3:
		var a := Vector3(3.8 + i * 1.0, 0, 20.6 + i * 0.7)
		var b := Vector3(1.2 + i * 1.35, 0, 15.4 + i * 0.35)
		_actor(a, 0.0, LOOKS[i], [0, 2, 3][i], [0, 1, 1][i], true, "walk")
		_walk(i, a, b, 0.15 + i * 0.3, 1.0)
	_snails(Vector3(2.6, 0, 14.6), 34, 3.2, 11)
	var gy: float = m.world.ground_y(2.4, 13.0)
	_cam = [Vector3(2.3, gy + 1.05, 12.4), Vector3(5.4, gy + 1.25, 21.5), Vector3(2.0, gy + 0.85, 11.3), Vector3(4.5, gy + 1.0, 19.0)]
	m.menu_cam.fov = 50.0
	_camera_lamp(0.9, 50.0)

## The key-art moment: three pickers in the rain with their lamps, a slow push in.
## Also used for the store's stills (--trailer=lamps --shot=...; add --tall for portrait capsules).
func _lamps() -> void:
	length = 6.0
	_sky(float(m._args.get("art_k", "0.52")), 0.55)
	var base := Vector3(1.6, 0, 13.6)
	_actor(base + Vector3(-1.75, 0, -0.9), PI + 0.55, LOOKS[0], 5, 3, true, "idle", -0.55)
	_actor(base + Vector3(0.25, 0, -1.55), PI - 0.15, LOOKS[1], 2, 2, true, "crouch", -0.9)
	_actor(base + Vector3(1.95, 0, -0.45), PI - 0.65, LOOKS[2], 3, 1, true, "inspect", -0.7)
	_snails(base + Vector3(0, 0, 0.4), 46, 3.2, 5)
	m._make_hog(base + Vector3(0.9, 0, 1.55))
	m.hog.rotation.y = 2.2
	m.hog.state = Hedgehog.S.SEEK
	var gy: float = m.world.ground_y(base.x, base.z)
	_cam = [base + Vector3(0.9, gy + 0.6, 4.6), base + Vector3(0.2, gy + 0.62, -0.6), base + Vector3(0.6, gy + 0.5, 3.3), base + Vector3(0.25, gy + 0.6, -0.6)]
	if m._args.has("tall"):
		_cam = [base + Vector3(0.5, gy + 0.8, 5.4), base + Vector3(0.25, gy + 0.75, -0.5), base + Vector3(0.5, gy + 0.8, 5.4), base + Vector3(0.25, gy + 0.75, -0.5)]
	m.menu_cam.fov = float(m._args.get("art_fov", "50"))
	_camera_lamp(1.3, 50.0)
	_rim_light()

## A cool moonlit edge on the pickers from behind, so they stand out from the dark wood.
func _rim_light() -> void:
	var d := DirectionalLight3D.new()
	d.light_color = Color(0.55, 0.66, 1.0)
	d.light_energy = 0.6
	d.light_specular = 0.12           # no white glare off the wet grass
	d.rotation = Vector3(-0.45, 0.0, 0.0)          # from behind them (-Z), towards the camera
	d.rotation.y = PI
	d.shadow_enabled = false
	m.add_child(d)

## The hedgehog finds a snail and eats it; then a picker comes too close and it rolls up.
func _hog_setup() -> void:
	length = 8.0
	_sky(0.6, 0.35)
	var c := Vector3(0.5, 0, 12.0)
	var d: Dictionary = m.field.make_snail()
	d["mm"] = 33.0
	d["pos"] = _ground(c + Vector3(-0.55, 0, 0.0))
	var sn: Snail = m.field.add(d)
	_snails(c + Vector3(-1.0, 0, -1.2), 10, 1.4, 8)
	m._make_hog(_ground(c + Vector3(0.6, 0, 0.1)))
	m.hog.rotation.y = PI / 2 - 0.1
	m.hog._snail_id = sn.id
	m.hog.state = Hedgehog.S.SEEK
	m.hog._t = 20.0
	# a picker strolls in from behind later on
	var a := c + Vector3(3.5, 0, -3.0)
	_actor(a, 0.0, LOOKS[3], 1, 0, true, "walk", -0.8)
	_walk(0, a, c + Vector3(0.5, 0, -0.55), 4.0, 1.1)
	length = 9.0
	var gy: float = m.world.ground_y(c.x, c.z)
	# the meal sits left of centre; the lens drifts right as the picker comes in
	_cam = [c + Vector3(-0.55, gy + 0.36, 1.45), c + Vector3(-0.35, gy + 0.1, 0.0), c + Vector3(-0.2, gy + 0.5, 1.85), c + Vector3(-0.05, gy + 0.2, -0.25)]
	m.menu_cam.fov = 45.0
	_camera_lamp(1.6, 44.0)

## The camera operator's own headlamp, so the dark meadow in front of the lens is lit.
func _camera_lamp(energy := 2.4, angle := 34.0) -> void:
	var l := SpotLight3D.new()
	l.light_color = Color(1.0, 0.95, 0.86)
	l.light_energy = energy
	l.spot_angle = angle
	l.spot_range = 14.0
	l.spot_attenuation = 0.85
	l.shadow_enabled = true
	l.position = Vector3(0.1, 0.25, 0.0)
	m.menu_cam.add_child(l)
	m._art_lamps.clear()
	m._art_lamps.append(l)

## A handcart rolling along behind its picker, the camera alongside.
func _cart() -> void:
	length = 6.0
	_sky(0.58, 0.45)
	var a := Vector3(-4.0, 0, 15.5)
	var b := Vector3(3.0, 0, 13.0)
	_actor(a, 0.0, LOOKS[0], 1, 1, true, "walk", -0.7, true)
	_walk(0, a, b, 0.0, 1.25)
	_snails(Vector3(-0.5, 0, 14.0), 25, 4.0, 13)
	_camera_lamp()
	var gy: float = m.world.ground_y(0.0, 14.0)
	# from the forest side over open meadow: there are bushes south of the path at x -5.7 and -2.5
	_cam = [Vector3(-5.2, gy + 1.0, 11.9), a.lerp(b, 0.1) + Vector3(0, gy + 0.6, 0), Vector3(1.2, gy + 1.05, 10.2), a.lerp(b, 0.85) + Vector3(0, gy + 0.6, 0)]
	m.menu_cam.fov = 48.0

## All the containers and the cart side by side at dusk, a slow pan along the line.
func _gear() -> void:
	length = 5.5
	m._gear_show("side")
	m.ui.visible = false
	var mid := Vector3(1.0 + 3.4, 0, 15.0)
	mid.y = m.world.ground_y(mid.x, mid.z)
	_cam = [mid + Vector3(-2.2, 1.4, 4.6), mid + Vector3(-1.6, 0.6, 0), mid + Vector3(2.0, 1.3, 4.4), mid + Vector3(1.8, 0.55, 0)]

## Four friends around a patch of snails, one waves to the camera.
func _team() -> void:
	length = 5.5
	_sky(0.66, 0.5)
	var c := Vector3(-2.0, 0, 11.5)
	# an open ring, so nobody stands with their back to the lens
	var spots := [Vector3(-1.35, 0, 0.1), Vector3(-0.55, 0, -1.15), Vector3(0.75, 0, -1.1), Vector3(1.45, 0, 0.15)]
	var anims := ["crouch", "inspect", "crouch", "idle"]
	for i in 4:
		var p: Vector3 = c + spots[i]
		var to_c := (c - p).normalized()
		_actor(p, atan2(-to_c.x, -to_c.z), LOOKS[i], [2, 3, 1, 4][i], [1, 2, 0, 3][i], true, anims[i], -0.9)
	_snails(c, 30, 1.6, 17)
	var gy: float = m.world.ground_y(c.x, c.z)
	_cam = [c + Vector3(0.4, gy + 1.5, 4.6), c + Vector3(0, gy + 0.4, 0), c + Vector3(0.1, gy + 1.1, 3.6), c + Vector3(0, gy + 0.45, 0)]
	m.menu_cam.fov = 50.0
	_camera_lamp(1.3, 48.0)
	get_tree().create_timer(2.0).timeout.connect(func(): (actors[3] as RemotePlayer).rig.play("wave", 0.2))

## First person: the headlamp comes on, then a few snails go from the grass to the palm to the bucket.
func _fp_shot() -> void:
	var p: Player = m.player
	if _frame == 12:
		p.set_lamp(true)
	if t > 0.4 and _fp_list.is_empty():
		# stand behind the nearest Roman snail, with the ones crawling close to it to pick next
		var best: Snail = null
		for s in m.field.snails.values():
			var sn := s as Snail
			if sn.species == Snail.Species.ROMAN and sn.mm >= 31.0 and (best == null or sn.position.distance_to(p.position) < best.position.distance_to(p.position)):
				best = sn
		if best:
			_fp_list = [best.id]
			var near: Array = []
			for s in m.field.snails.values():
				var sn := s as Snail
				var d := sn.position.distance_to(best.position)
				if sn != best and d < 0.9:
					near.append([d, sn.id])
			near.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
			for e in near.slice(0, 3):
				_fp_list.append(e[1])
			var back := Vector3(0.25, 0, 1.0).normalized()
			p.position = _ground(best.position + back * 1.05)
			p.yaw = atan2(back.x, back.z)
			p.pitch = -0.62
	if _fp_list.is_empty():
		return
	# picks at 2.0, 3.5, 5.0 and 6.5 s; in between, the view turns to the next one
	var k := clampi(int((t - 0.5) / 1.5), 0, _fp_list.size() - 1)
	var sn: Snail = m.field.get_snail(int(_fp_list[k]))
	if sn and not p.inspecting() and t > 1.0:
		var to: Vector3 = sn.global_position - p.camera.global_position
		var w := minf(1.0, get_process_delta_time() * 5.0)
		p.yaw = lerp_angle(p.yaw, atan2(-to.x, -to.z), w)
		p.pitch = lerpf(p.pitch, atan2(to.y, Vector2(to.x, to.z).length()) + 0.08, w)
	for i in _fp_list.size():
		if absf(t - (2.0 + 1.5 * i)) < 0.02:
			p.said.emit("pick", _fp_list[i])
