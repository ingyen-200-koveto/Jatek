class_name Player
extends CharacterBody3D
## The local picker in first person: walking, careful steps, the headlamp, picking snails up into
## the team's container with the team's picking tool, and stepping on snails.

const EYE := 1.12
const EYE_CROUCH := 0.74
const SLIP_FEET := 1.6                 # down in the mud: from here on the feet are under us again, and we can turn
const SLIP_OWN := 2.1                  # and from here on we don't see ourselves any more: the hands come back with their gear
const TALK_ZOOM := 0.80                # talking with somebody we see a little less of the rest
const INSPECT_LIGHT := 0.4             # the held snail's own light (see setup)
const SPILL_LIGHT := 0.55              # what the headlamp spills on our hands and the bucket

var world: World
var field: SnailField
var enabled := true                    # false while a menu covers the screen
var camera: Camera3D
var lamp: SpotLight3D
var _insp_lamp: SpotLight3D
var _spill: SpotLight3D
var _near_lamp: SpotLight3D            # for whoever stands right before us, see _light_faces
var _near_wait := 0.0
var rig: CharRig
var yaw := 0.0
var pitch := -0.1
var crouching := false
var sprinting := false
var lamp_on := false
var loft := ""                         # up on the lookout or in the high seat (World.lofts): which
var hands_off := false                 # something else has the keys just now: a page held up to read
var talk_to: Node3D                    # whom we are talking with (talk.gd): we stand still and look at them
var _talk_k := 0.0                     # 0..1: how far we have turned to them, and our hands have gone down
var surface := "grass"
var adm_speed := 1.0                  # (the maker's menu)
var adm_sure := false
var moving := 0.0                      # 0..1 how fast we walk compared to full speed
var deep := 0.0                        # 0..1 how deep in mud we stand
var wade := 0.0                        # how deep in open water we stand (m)

# bucket, as the host keeps it: [[mm, species], ...]
var bucket: Array = []
var bucket_kg := 0.0

# looking and picking
var candidate: Snail
var held_id := 0                       # the golden snail, while we carry it: the only one that stays in the hand
var held := {}                         # and its data
var _again := 0.0                      # E pressed a moment too early: the next pick starts as soon as the hand is back
var _got: Array = []                   # what the host says we have picked, told once it has dropped in
var prompt := ""
var near_van := false
var cart: Cart                         # the team's handcart, while it is out
var cart_aim := ""                     # what E does with it: "take" the handle, "put" our bucket on, "get" an empty one, "full"
var load_here := 0.0                   # kg on the cart, when it stands by the van: that goes on the scale too
var use_target := {}                   # something in the world to use with E (a hatch…)
var fx := {}                           # mushroom effects on us: kind -> seconds left
var fx_len := {}                       # kind -> how long it lasts in all (for the HUD bar)
var pending_pick := 0
var bucket_lost := false               # a deer ran off with our container
var lost_at := Vector3.INF             # where it dropped it (INF while the deer still has it)
var fest: FestNight                    # the night of the festival (main.gd): the golden snail and who has it
var deal := 0.0                        # how long we have been holding the key to sell it to Earl
var deal_need := FestNight.DEAL
var _put_t := -1.0                     # >= 0 while our hand is on its way down with it
var _put_at := Vector3.ZERO
var _pending_t := 0.0
var rolling := -1.0                    # >= 0: the wire cage has been on the grass for so long
var _rolled := {}                      # the snails it has gone over: id -> true
var _roll_on := false                  # it was full: on with it once it is empty, if the key is still down

var paper: PaperMap                    # grandpa's map, when we take it out (M)
var view: FpView                       # our hands, the container and the tool as we see them
var own := OwnBody.new()               # and the rest of us, when we look down
var lean := Lean.new()                 # our eyes go down with the hands
var _insp_t := 0.0                     # how long we have had the snail in hand
var _step_n := 0                      # how many times a foot has come down (see _bob)
var _step_was := 0                    # which of its sounds was heard last
var _step_side := 1.0
var _bob := 0.0
var _eye := EYE
var _rise := 0.0                       # how far the eyes are still behind a step up (-) or down (+)
var _sens := 0.0022
var _wave_cd := 0.0
var jump := Jump.new()                 # off the ground (Space)
var _body: CollisionShape3D
var _perch := false                    # we stand on something we have jumped onto
var zap_t := -1.0                      # >= 0 while the electric fence has us jumping (seconds into it)
var _zap_v := Vector3.ZERO
var _zap_cd := 0.0
var slip_t := -1.0                     # >= 0 while we lie in the mud after slipping (seconds into it)
var _slip_cd := 0.0
var _slip_v := Vector3.ZERO
var _slip_look := Vector2.ZERO         # looking round from down there: the head turns, the body lies where it lies

signal said(kind: String, data: Variant)   # things the main script turns into messages and HUD notes

func setup(w: World, f: SnailField) -> void:
	world = w
	field = f
	collision_layer = 2
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.2
	cs.shape = cap
	cs.position = Vector3(0, 0.78, 0)       # floats a little: the feet follow the drawn ground instead
	add_child(cs)
	_body = cs
	floor_snap_length = 0.0
	rig = CharRig.new()
	add_child(rig)
	rig.build()
	rig.set_look(Game.settings.look)
	rig.set_first_person(true)
	own.setup(rig)
	own.dress()
	_own_layers()
	camera = Camera3D.new()
	camera.fov = float(Game.settings.fov)
	camera.near = 0.02
	camera.far = 900.0
	camera.position = Vector3(0, EYE, 0)
	camera.attributes = world.cam_attr
	add_child(camera)
	camera.current = true
	lamp = SpotLight3D.new()
	lamp.position = Vector3(0.06, 0.08, 0.02)
	lamp.rotation.x = -0.12
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.spot_attenuation = 0.85
	lamp.light_volumetric_fog_energy = 1.5
	lamp.shadow_enabled = true
	lamp.shadow_blur = 1.4
	lamp.shadow_caster_mask = 0xFFFFF & ~(2 | FpView.LAYER)
	lamp.light_energy = 0.0
	camera.add_child(lamp)
	# The snail held up to your face gets a softer light of its own: the headlamp a hand's breadth
	# away would bleach the shell white and wash out its bands.
	# so near, the full beam would burn our own arms out white: they have a gentler light of their own
	lamp.light_cull_mask = 0xFFFFF & ~(FpView.HELD_LAYER | FpView.LAYER)
	_insp_lamp = SpotLight3D.new()
	_insp_lamp.position = lamp.position
	_insp_lamp.rotation.x = -0.52
	_insp_lamp.light_color = lamp.light_color
	_insp_lamp.spot_angle = 45.0
	_insp_lamp.spot_range = 1.5
	_insp_lamp.spot_attenuation = 0.85
	_insp_lamp.light_cull_mask = FpView.HELD_LAYER
	_insp_lamp.light_energy = 0.0
	camera.add_child(_insp_lamp)
	# The beam is narrow and points ahead: what we carry only catches its spill.
	_spill = SpotLight3D.new()
	_spill.position = lamp.position
	_spill.rotation = Vector3(-0.55, 0.0, 0.0)
	_spill.light_color = lamp.light_color
	_spill.spot_angle = 68.0
	_spill.spot_angle_attenuation = 1.1
	_spill.spot_range = 1.6
	_spill.spot_attenuation = 0.15         # nearly as bright on the elbow as on the fingertips
	_spill.light_cull_mask = FpView.LAYER
	_spill.light_specular = 0.6
	_spill.light_energy = 0.0
	camera.add_child(_spill)
	_near_lamp = SpotLight3D.new()
	_near_lamp.position = lamp.position
	_near_lamp.rotation = lamp.rotation
	_near_lamp.light_color = lamp.light_color
	_near_lamp.spot_attenuation = 0.0      # as bright on the nearest of them as on the farthest
	_near_lamp.light_cull_mask = CharRig.NEAR_LAYER
	_near_lamp.light_volumetric_fog_energy = 0.0
	_near_lamp.light_energy = 0.0
	camera.add_child(_near_lamp)
	view = FpView.new()
	view.setup(self, camera)
	paper = PaperMap.new()
	camera.add_child(paper)
	paper.setup(self)
	lamp.light_cull_mask &= ~(PaperMap.LAYER | CharRig.NEAR_LAYER)
	lamp.shadow_caster_mask &= ~PaperMap.LAYER
	Game.settings_changed.connect(func(): camera.fov = float(Game.settings.fov))
	Game.graphics_changed.connect(_gfx)
	_gfx()

## Out of the world while a menu covers it: the title screen, the team's panel and the wardrobe are seen
## from outside, and nobody may come across our hands or bump into us there. spawn_at() brings us back.
func park() -> void:
	enabled = false
	if slip_t >= 0.0:
		_get_up()
	end_inspect()
	velocity = Vector3.ZERO
	position = Vector3(0, -50, 0)
	visible = false
	own.hide()
	set_process(false)

func spawn_at(p: Vector3, facing: float) -> void:
	if slip_t >= 0.0:
		_get_up()
	visible = true
	set_process(true)
	loft = ""
	_loft_doors()
	position = Vector3(p.x, world.floor_y(p.x, p.z), p.z)
	yaw = facing
	pitch = -0.1
	rotation.y = yaw
	velocity = Vector3.ZERO
	_rise = 0.0

## Up a ladder (World.lofts), or "" down again at its foot.
func climb(id: String) -> void:
	var l: Dictionary = world.lofts.get(id if id != "" else loft, {})
	if l.is_empty():
		return
	velocity = Vector3.ZERO
	_rise = 0.0
	if id == "":
		var f: Vector3 = l.foot
		spawn_at(f, float(l.yaw))
	else:
		var at: Transform3D = l.at
		loft = id
		_loft_doors()
		position = at * Vector3(0.0, 0.0, (l.half as Vector2).y)
		yaw = float(l.yaw)
		pitch = -0.05

## Down there one can only go up, and up here only down.
func _loft_doors() -> void:
	world.look_far(loft != "")
	for it: Dictionary in world.interactables:
		var id := String(it.id)
		if id.begins_with("up:"):
			it["off"] = loft != ""
		elif id.begins_with("down:"):
			it["off"] = id.get_slice(":", 1) != loft

func capacity() -> float:
	return Net.capacity(Net.me())

func is_full() -> bool:
	return bucket_kg >= capacity() - 0.02

## Pulling the handcart just now?
func pulling() -> bool:
	return cart != null and cart.puller == self

## Full, and no cart behind us with an empty bucket on it.
func no_room() -> bool:
	return is_full() and not (pulling() and cart.spare())

func set_bucket(arr: Array) -> void:
	bucket = arr
	bucket_kg = 0.0
	for b in arr:
		bucket_kg += Snail.weight_g(float(b[0]), int(b[1])) / 1000.0
	_update_fill()

## The deer took our container (or we got it back): empty-handed until then.
func set_lost(on: bool) -> void:
	bucket_lost = on
	if not on:
		lost_at = Vector3.INF
	if view:
		view.set_lost(on)

func set_lamp(on: bool) -> void:
	lamp_on = on
	var l := Game.beam()
	lamp.light_energy = l[0] if on else 0.0
	_insp_lamp.light_energy = INSPECT_LIGHT if on else 0.0
	_spill.light_energy = SPILL_LIGHT if on else 0.0
	lamp.spot_angle = l[1]
	lamp.spot_range = l[2]
	_near_lamp.spot_angle = l[1]
	_near_lamp.spot_range = l[2]
	_near_wait = 0.0
	_light_faces(0.0)

## So near, the beam would burn a face white, while the grass at their feet needs all of it. Whoever comes nearer
## than where the two are just as strong is taken out of the beam and gets a gentler light of their own from the
## same place, so nothing is seen of the change.
func _light_faces(dt: float) -> void:
	_near_wait -= dt
	if _near_wait > 0.0:
		return
	_near_wait = 0.1
	var near := CharRig.burns_at(lamp.light_energy, lamp.spot_attenuation) if lamp_on else 0.0
	var any := false
	for f: CharRig in get_tree().get_nodes_in_group("figure"):
		if f == rig:
			continue
		var yes := near > 0.0 and f.is_visible_in_tree() and lamp.global_position.distance_to(f.global_position + Vector3(0, 0.85, 0)) < near
		f.near_lamp(yes)
		any = any or yes
	_near_lamp.light_energy = CharRig.FACE_LIGHT if any else 0.0

# --- two of us together (pair.gd) -----------------------------------------------------------------

var mates := {}                        # the others: id -> {at, lost, second, pull, holds} (main.gd keeps it)
var mate := 0                          # whom we look at from near by
var mate_use := ""                     # what E does with them: take, back, give, up
var second := 0                        # whose bucket is in our right hand
var second_kg := 0.0
var pair_lock := ""                    # "hold": our hands are a step; "up": we stand on somebody's
var pair_eye := -1.0                   # how high our eyes are meanwhile
var pair_say := ""                     # what E does just then (a text's key)
var pair_near := true                  # up on a wall: we look back to where we came from, not to the other side
var pair_body: Climb.Body              # climbing: our own body (world), our eyes hang on its head ...
var pair_head := 1.0                   # ... so much (0..1)
var _pair_own := false
var _pair_k := 0.0                     # 0..1: how much they do
var perch_thing := ""                  # up on somebody's hands: something else than a snail lies on the wall (its id for E)
var ride_prompt := ""                  # aboard the boat or the handcar (pair_lock "row", "sit", "pump") or on a bicycle ("bike"): what it says

func _mate_look(from: Vector3, dir: Vector3) -> void:
	mate = 0
	mate_use = ""
	if not enabled or inspecting() or loft != "" or pair_lock != "" or is_down():
		return
	var way := Vector2(dir.x, dir.z)
	if way.length() < 0.05:
		return
	var best := 1.7
	for id: int in mates:
		var at: Vector3 = mates[id].at
		var to := Vector2(at.x - from.x, at.z - from.z)
		var d := to.length()
		var y := from.y + dir.y / way.length() * d - at.y
		if d > best or d < 0.1 or to.dot(way) <= 0.0 or absf(to.cross(way.normalized())) > 0.40 or y < -0.35 or y > 1.65:
			continue
		best = d
		mate = id
	if mate == 0:
		return
	var m: Dictionary = mates[mate]
	if bool(m.holds):
		mate_use = "up" if second == 0 else ""
	elif int(m.second) == Net.me():
		mate_use = "back"
	elif second == mate:
		mate_use = "give"
	elif second == 0 and not bool(m.lost) and not bool(m.pull) and view.visible:
		mate_use = "take"

## Something sits in our hand (only the golden snail does; the others go straight into the bucket).
func inspecting() -> bool:
	return held_id != 0

## The golden snail stays in the hand: no bucket is good enough for it.
func carrying() -> bool:
	return held_id != 0 and int(held.get("sp", 0)) == Snail.Species.GOLDEN

## A friend near enough has it: who (0: nobody).
func _can_grab() -> int:
	if fest == null or not fest.on or fest.by == 0 or fest.by == Net.me() or inspecting() or fest.at == Vector3.INF:
		return 0
	return fest.by if Vector2(fest.at.x - position.x, fest.at.z - position.z).length() < FestNight.GRAB else 0

# --- input -----------------------------------------------------------------------------------

func _unhandled_input(e: InputEvent) -> void:
	if not enabled or talk_to:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := _sens * float(Game.settings.sens)
		if slip_t >= 0.0 and slip_t < SLIP_FEET:
			_slip_look.x = clampf(_slip_look.x - e.relative.x * s, -0.75, 0.75)
			_slip_look.y = clampf(_slip_look.y - e.relative.y * s * (-1.0 if Game.settings.invert_y else 1.0), -0.5, 0.4)
			return
		yaw -= e.relative.x * s
		pitch = clampf(pitch - e.relative.y * s * (-1.0 if Game.settings.invert_y else 1.0), -1.4, 1.3)

func _process(dt: float) -> void:
	if world == null:
		return
	_pending_t -= dt
	if _pending_t <= 0.0:
		pending_pick = 0
	_wave_cd -= dt
	if rolling >= 0.0 and (not enabled or hands_off or talk_to or is_down() or zap_t >= 0.0 or bucket_lost or pair_lock != ""):
		_roll_on = false
		_end_roll()
	_face(dt)
	if enabled and talk_to == null:
		var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		yaw -= look.x * dt * 2.6 * float(Game.settings.sens)
		pitch = clampf(pitch - look.y * dt * 2.0 * float(Game.settings.sens) * (-1.0 if Game.settings.invert_y else 1.0), -1.4, 1.3)
		_actions()
	rotation.y = yaw
	_walk(dt)
	# eye height: crouching, a soft bob while walking
	_eye = move_toward(_eye, pair_eye if pair_lock != "" and pair_eye > 0.0 else (EYE_CROUCH if crouching else EYE) - 0.05 * deep, dt * 2.2)
	if not jump.up():
		_bob += dt * moving * (11.0 if sprinting else 8.0) * (0.7 if crouching else 1.0)
	var bk := 1.0 if Game.settings.bob else 0.0
	camera.position = Vector3(sin(_bob * 0.5) * 0.012 * moving * bk, _eye + _rise + absf(sin(_bob)) * 0.028 * moving * bk, 0)
	camera.rotation = Vector3(pitch, 0, sin(_bob * 0.5) * 0.004 * moving * bk)
	if jump.busy():
		var j := jump.eyes()
		camera.position.y += j.x
		camera.rotation.x += j.y
	if slip_t >= 0.0:
		_go_down(dt)
	_pair_k = move_toward(_pair_k, 1.0 if pair_body else 0.0, dt * 5.0)
	if pair_body:
		_by_body()
	if zap_t >= 0.0:
		_jump(dt)
	_update_look()
	_bend(dt)
	_hold(dt)
	if paper.wanted and (sprinting or inspecting() or slip_t >= 0.0 or not enabled):
		paper.open(false)
	view.stow = maxf(maxf(maxf(clampf(paper.k * 3.0, 0.0, 1.0), _talk_k), maxf(view.pair.both(), view.ride.both())), 1.0 - smoothstep(Fall.FREE - 0.12, Fall.LEN - 0.02, slip_t) if slip_t > 0.6 else 0.0)
	view.fling = smoothstep(0.02, 0.17, slip_t) if slip_t >= 0.0 and slip_t < 0.7 else 0.0
	view.update(dt)
	paper.update(dt)
	_update_rig()
	_light_faces(dt)
	own.follow(self, dt)
	for k in fx.keys():
		fx[k] = float(fx[k]) - dt
		if float(fx[k]) <= 0.0:
			fx.erase(k)
			fx_len.erase(k)
			Game.play("plop", -12.0, 0.7)

## Down to what the hands do down there. (What we aim at has been found before that, from where our eyes were.)
func _bend(dt: float) -> void:
	if slip_t >= 0.0 or zap_t >= 0.0 or pair_body or pair_lock != "" or jump.up():
		lean.reset()
		rig.arms.dip = 0.0
		return
	var want := view.leaning() * (1.0 if Game.settings.bob else Lean.CALM)
	want.y *= clampf((_eye - 0.42) / (EYE - 0.42), 0.0, 1.0)      # (already crouching)
	lean.step(dt, want)
	lean.take(camera, camera.rotation.x, 0.0, _head_room)
	rig.arms.dip = minf(0.19, lean.at.y * 0.62)

## How much of the way (in our own space) our head can go before it is at a wall: 0..1.
func _head_room(way: Vector3) -> float:
	var l := way.length()
	if l < 0.01:
		return 1.0
	var o := camera.global_position
	var q := PhysicsRayQueryParameters3D.create(o, o + global_basis * way * ((l + 0.14) / l), 1)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return 1.0 if hit.is_empty() else clampf((o.distance_to(hit.position) - 0.14) / l, 0.0, 1.0)

## We turn to whoever we are talking with, our hands go down and we lean a little nearer; then back again.
func _face(dt: float) -> void:
	if talk_to and not is_instance_valid(talk_to):
		talk_to = null
	if talk_to == null and _talk_k <= 0.0:
		return
	_talk_k = move_toward(_talk_k, 1.0 if talk_to else 0.0, dt * 3.0)
	camera.fov = float(Game.settings.fov) * lerpf(1.0, TALK_ZOOM, smoothstep(0.0, 1.0, _talk_k))
	if talk_to:
		# (their face a little over the middle: the words are at the bottom)
		var d := talk_to.global_transform * Vector3(0, 0.84, 0) - camera.global_position
		var k := 1.0 - exp(-dt * 7.0)
		yaw = lerp_angle(yaw, atan2(-d.x, -d.z), k)
		pitch = lerpf(pitch, atan2(d.y, Vector2(d.x, d.z).length()), k)

## The electric fence round the marsh: a snap, a jump back, and the headlamp needs a moment too.
func zap(away: Vector3) -> void:
	zap_t = 0.0
	_zap_cd = 2.5
	_zap_v = away * 3.6
	said.emit("zap", position - away * 0.28 + Vector3(0, 0.80, 0))

func _jump(dt: float) -> void:
	zap_t += dt
	var k := exp(-zap_t * 6.5)
	camera.rotation.x += 0.13 * k * sin(minf(zap_t * 20.0, PI)) + 0.022 * k * sin(zap_t * 83.0)
	camera.rotation.z += 0.040 * k * sin(zap_t * 71.0)
	camera.position.y += 0.05 * k * sin(minf(zap_t * 11.0, PI))
	lamp.visible = zap_t > 0.75 or fmod(zap_t * 11.3, 1.0) > 0.42
	if zap_t > 0.9:
		zap_t = -1.0
		lamp.visible = true

## Down in the mud: a few snails fly out of the container (main sends them to the host).
func slip() -> void:
	if slip_t >= 0.0:
		return
	slip_t = 0.0
	_slip_cd = 6.5
	_slip_v = Vector3(velocity.x, 0, velocity.z) * 1.1
	_slip_look = Vector2.ZERO
	sprinting = false
	if carrying():
		# out of our hand and into the grass
		_put_at = position + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.8
		_let_it_down()
	# for once we see ourselves: the boots go up in front of us, the arms and what is in them fly past
	rig.equip(Gear.container_tier() if view.visible else -1, Gear.tool_tier() if view.visible else 0)
	rig.arms.gone = bucket_lost
	if rig.container:
		rig.container.visible = not bucket_lost and not pulling()
	rig.set_fill(clampf(bucket_kg / capacity(), 0.0, 1.0))
	rig.arms.at_once()
	_own_seen(true)
	rig.fall.begin(randi() % 2)
	# (they land where we shall be by the time the bucket has swung over)
	said.emit("slip", position + _slip_v * 0.35)

## Our head goes where the falling body takes it (fall.gd); a neck keeps the look steadier than that.
func _go_down(dt: float) -> void:
	var was := slip_t
	slip_t += dt
	var f := rig.fall
	f.move(slip_t)
	if slip_t >= Fall.LEN:
		_get_up()
		return
	f.work_out(slip_t)
	if slip_t > 1.15:
		_slip_look *= exp(-dt * 5.0)
	if was < SLIP_OWN and slip_t >= SLIP_OWN:
		_own_seen(false)
	var k := smoothstep(0.0, 0.16, slip_t) * (1.0 - smoothstep(Fall.LEN - 0.42, Fall.LEN, slip_t))
	var way := f.head.basis.get_euler()
	var look := Basis(Vector3.UP, way.y * 0.35 * cos(way.x) + _slip_look.x) * Basis(Vector3.RIGHT, f.sight() + _slip_look.y) * Basis(Vector3.BACK, _tilt(f) * 0.4)
	camera.position = camera.position.lerp(f.eyes(), k)
	camera.basis = Basis(camera.basis.get_rotation_quaternion().slerp(look.get_rotation_quaternion(), k))

## Climbing, we see it from where our own head is (climb.gd).
func _by_body() -> void:
	var k := smoothstep(0.0, 1.0, _pair_k) * pair_head
	camera.position = camera.position.lerp(global_transform.affine_inverse() * (pair_body.eyes() + pair_body.back), k)
	camera.rotation.z += asin(clampf(pair_body.head.basis.x.y, -0.6, 0.6)) * 0.45 * k

## Both hands are needed: what we carry hangs on our own figure, where it is put down from or taken along.
func pair_dress(on: bool) -> void:
	rig.equip(Gear.container_tier() if on and view.visible else -1, Gear.tool_tier() if on and view.visible else 0)
	if not on:
		return
	rig.arms.gone = bucket_lost
	if rig.container:
		rig.container.visible = not bucket_lost
	rig.set_fill(clampf(bucket_kg / capacity(), 0.0, 1.0))
	rig.arms.at_once()
	_own_seen(false)

## Whether we see our own legs meanwhile. (The hands are FpPair's.)
func pair_own(on: bool) -> void:
	if on != _pair_own:
		_pair_own = on
		rig.show_legs(on)
		_own_layers(FpView.LAYER if on else 2)

## How far the head hangs over to one side.
func _tilt(f: Fall) -> float:
	return clampf(f.head.basis.x.y, -0.6, 0.6)

func _get_up() -> void:
	slip_t = -1.0
	_slip_look = Vector2.ZERO
	rig.fall.stop()
	rig.equip(-1, 0)
	_own_seen(false)

## Our own clothes and boots, and what is in our hands, seen by ourselves too.
func _own_seen(on: bool) -> void:
	rig.show_own(on)
	_own_layers(FpView.LAYER if on else 2)

## A mushroom took effect (eating another of the same kind adds to the time left).
func add_fx(k: String, secs: float) -> void:
	var left := minf(float(fx.get(k, 0.0)) + secs, secs * 2.0)
	fx[k] = left
	fx_len[k] = maxf(left, float(fx_len.get(k, 0.0)))

## Puts down a head of lettuce ("lay") or waters the grass ("pour") in front of us.
func tend(what: String) -> void:
	if what == "lay":
		rig.play("pick", 0.1)
	else:
		rig.pour()
	view.garden.start(what)

## The map can come out while nothing else keeps our hands busy.
func can_read() -> bool:
	return world.has_paper and pair_lock == "" and second == 0 and not inspecting() and slip_t < 0.0 and pending_pick == 0

func _actions() -> void:
	if is_down() or hands_off:
		return
	if Input.is_action_just_pressed("lamp"):
		set_lamp(not lamp_on)
		Game.play("switch", -6.0)
	if Input.is_action_just_pressed("jump") and pair_lock == "":
		jump.ask()
	if Input.is_action_just_pressed("wave") and _wave_cd <= 0.0 and not inspecting():
		_wave_cd = 1.6
		rig.play("wave", 0.15)
		said.emit("wave", null)
	if Input.is_action_just_pressed("cart") and cart and pair_lock == "":
		if pulling():
			said.emit("cart_let", null)
		elif cart.puller == null and cart.gap(position) < Cart.USE_R and loft == "":
			said.emit("cart_take", null)
	if Input.is_action_just_pressed("map") and (paper.wanted or can_read()) and not view.garden.busy():
		paper.key()
	if not inspecting() and pending_pick == 0 and not paper.wanted and not view.busy() and pair_lock == "":
		if Input.is_action_just_pressed("bait"):
			said.emit("tend", "bait")
		elif Input.is_action_just_pressed("water"):
			said.emit("tend", "water")
	if pair_lock != "":
		_pair_actions()
		return
	if inspecting():
		_carry_actions()
		return
	if rolling >= 0.0:
		_roll(get_process_delta_time())
		return
	if _roll_on and not view.busy():
		_roll_on = false
		if Input.is_action_pressed("interact"):
			_start_roll()
			return
	_again -= get_process_delta_time()
	if _again > 0.0 and candidate and not view.busy() and pending_pick == 0:
		_again = 0.0
		_pick(candidate)
		return
	if Input.is_action_just_pressed("interact") and not view.garden.busy():
		if _can_grab() != 0 and pending_pick == 0:
			pending_pick = -1
			_pending_t = 0.6
			said.emit("fest_grab", null)
			return
		if paper.wanted and use_target.is_empty() and not near_van:
			paper.open(false)              # both hands are full: the map goes away first
			return
		if mate_use != "":
			if not view.busy() and _wave_cd <= 0.0:
				_wave_cd = 0.5
				said.emit("mate_" + mate_use, mate)
			return
		if second != 0 and not near_van and use_target.is_empty() and cart_aim == "":
			if not view.busy():
				said.emit("second_down", null)
			return
		if near_van:
			if bucket_lost:
				if _wave_cd <= 0.0:
					_wave_cd = 1.0
					said.emit("spare", null)
			elif bucket.size() > 0 or load_here > 0.0 or (second != 0 and second_kg > 0.0):
				said.emit("sell", null)
			elif _wave_cd <= 0.0:
				_wave_cd = 2.5
				said.emit("empty_van", null)
			return
		if cart_aim != "":
			if cart_aim == "full":
				said.emit("note_full", null)
			else:
				said.emit("cart_" + cart_aim, null)
			return
		if not candidate and not use_target.is_empty():
			var id := String(use_target.id)
			if id.begins_with("up:") or id.begins_with("down:"):
				said.emit("climb", id.get_slice(":", 1) if id.begins_with("up:") else "")
			elif not bool(use_target.get("off", false)):
				said.emit("use", use_target.id)
			return
		if candidate and candidate.species == Snail.Species.GOLDEN:
			if pending_pick == 0:
				pending_pick = candidate.id
				_pending_t = 1.5
				rig.play("pick", 0.1)
				paper.open(false)
				view.carry.reach(candidate.global_position)
				said.emit("pick", candidate.id)
			return
		if candidate and bucket_lost:
			said.emit("no_bucket", null)
			return
		if candidate:
			if view.busy() or pending_pick != 0:
				_again = 0.45
			else:
				_pick(candidate)
		elif Gear.rolls() and loft == "" and not bucket_lost:
			_start_roll()

## In the boat or on the handcar (rides.gd), or on a bicycle (bikes.gd).
func riding() -> bool:
	return pair_lock in ["row", "sit", "pump", "bike"]

## With our hands under somebody's boot, or up on the wall ourselves.
func _pair_actions() -> void:
	var go := Input.is_action_just_pressed("interact")
	if riding():
		if go:
			said.emit("ride_off", null)
		return
	if pair_lock == "hold":
		if go or Input.is_action_just_pressed("move_forward") or Input.is_action_just_pressed("move_back") or Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right"):
			said.emit("bak_off", null)
		return
	if go and perch_thing != "":
		if not view.busy() and pending_pick == 0 and _wave_cd <= 0.0:
			_wave_cd = 0.6
			said.emit("bak_grab", -1)
			said.emit("use", perch_thing)
	elif go and candidate:
		if not view.busy() and pending_pick == 0:
			pending_pick = candidate.id
			_pending_t = 1.5
			view.pick(candidate)
			said.emit("bak_grab", candidate.id)
			said.emit("pick", candidate.id)
	elif pair_say == "":
		return                             # (still on the way up, or down)
	elif go or Input.is_action_just_pressed("move_forward") or Input.is_action_just_pressed("crouch"):
		said.emit("bak_down", pair_near)
	elif Input.is_action_just_pressed("move_back"):
		said.emit("bak_down", not pair_near or pair_say == "prompt_bak_down")

## One press and the snail is on its way into the bucket. The host only says afterwards whether somebody
## else was quicker (pick_failed).
func _pick(c: Snail) -> void:
	if not Snail.is_rare(c.species) and not _fits(c):
		said.emit("note_full", null)
		return
	if Gear.rolls():
		_start_roll()
		return
	pending_pick = c.id
	_pending_t = 1.5
	paper.open(false)
	rig.play("pick", 0.1)
	if Gear.sweeps():
		view.sweep(c.global_position, _within_sweep(c))
		Game.play("slide", -7.0, 0.7)
		said.emit("rake", c.id)
	else:
		view.pick(c)
		said.emit("pick", c.id)

## The wire cage goes down onto the grass, and over whatever there is for as long as the key is held.
func _start_roll() -> void:
	if view.busy() or pending_pick != 0:
		return
	if no_room():
		said.emit("note_full", null)
		return
	rolling = 0.0
	_rolled = {}
	paper.open(false)
	view.roll(true)
	Game.play("slide", -9.0, 0.8)

func _roll(dt: float) -> void:
	rolling += dt
	rig.play("pick")                       # (what the others see)
	var full := false
	var at := view.rolls_at()
	if at != Vector3.INF:
		for x in field.snails.values():
			var s := x as Snail
			if s.state != Snail.State.CRAWL or s.perch >= 0 or s.species == Snail.Species.GOLDEN or _rolled.has(s.id):
				continue
			if Vector2(s.position.x - at.x, s.position.z - at.z).length() > Gear.ROLL_R:
				continue
			if not Snail.is_rare(s.species) and not _fits(s):
				full = true
				continue
			_rolled[s.id] = true
			view.roll_in(s)
			Game.play("pick", -7.0, randf_range(0.95, 1.15))
			said.emit("pick", s.id)
			if view.cage_full():
				break
	var held := Input.is_action_pressed("interact")
	if full:
		said.emit("note_full", null)
	if full or view.cage_full() or (not held and rolling > 0.5):
		_roll_on = held and not full
		_end_roll()

func _end_roll() -> void:
	rolling = -1.0
	view.roll(false)

func _fits(c: Snail) -> bool:
	return bucket_kg + c.weight() / 1000.0 <= capacity() + 0.001 or (pulling() and cart.spare())

## The host has given us these: [[millimetres, species], ...]. They count when they have dropped in.
func got(list: Array) -> void:
	pending_pick = 0
	_got.append_array(list)
	if not view.busy():
		landed()

## Something has dropped into the bucket (fp_view.gd).
func landed() -> void:
	if not _got.is_empty():
		var list := _got
		_got = []
		said.emit("in", list)

## With the golden snail in the hand: up onto the podium, into Earl's suitcase (that takes holding the
## key, long enough to think about it, or for the others to come running), or down into the grass.
func _carry_actions() -> void:
	if fest == null or _put_t >= 0.0:
		return
	var pressed := Input.is_action_just_pressed("interact")
	var selling := false
	if fest.at_podium(position):
		if pressed:
			said.emit("fest_stage", null)
	elif fest.at_van(position):
		if Input.is_action_pressed("interact") and (deal > 0.0 or pressed):
			selling = true
			if deal <= 0.0:
				said.emit("fest_deal", true)
			var was := deal
			deal += get_process_delta_time()
			if deal >= deal_need and was < deal_need:
				said.emit("fest_sold", null)
	elif pressed:
		_put_at = position + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.62
		_put_at.y = world.floor_y(_put_at.x, _put_at.z)
		_put_t = 0.0
		view.carry.put(_put_at)
		rig.play("pick", 0.1)
	if deal > 0.0 and not selling:
		deal = 0.0
		said.emit("fest_deal", false)

func _let_it_down() -> void:
	_put_t = -1.0
	said.emit("drop", {"id": held_id, "pos": _put_at, "yaw": randf() * TAU})
	Game.play("slide", -8.0, 1.2)
	end_inspect()

## The snails the scoop or the rake will bring along: the nearest ones that still fit (the host
## counts them the same way). Only what is shown; rare ones go into a box of their own.
func _within_sweep(c: Snail) -> Array:
	var near: Array = []
	for x in field.snails.values():
		var s := x as Snail
		if s.state != Snail.State.CRAWL or s.perch >= 0 or s.species == Snail.Species.GOLDEN:
			continue
		var d := Vector2(s.position.x - c.position.x, s.position.z - c.position.z).length()
		if d <= Gear.sweep_r():
			near.append([d, s])
	near.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var kg := bucket_kg
	var most := capacity() * (2.0 if pulling() and cart.spare() else 1.0)
	var out: Array = []
	for n in near:
		var s := n[1] as Snail
		if not Snail.is_rare(s.species):
			kg += s.weight() / 1000.0
			if kg > most + 0.001:
				break
		out.append(s)
		if out.size() >= 12:
			break
	return out

# --- moving ----------------------------------------------------------------------------------

## Every drawn frame, not every physics tick: a fast screen shows more of the first than there are of the
## second, and walking would come out in little jerks.
func _walk(dt: float) -> void:
	if pair_lock != "":
		# (main.gd puts us where we stand)
		jump.stop()
		_perch = false
		velocity = Vector3.ZERO
		moving = 0.0
		sprinting = false
		crouching = false
		_rise = move_toward(_rise, 0.0, dt * 2.0)
		return
	var input := Vector2.ZERO
	var free := enabled and talk_to == null
	# a snail in the palm does not stop you: walk on while it goes into the bucket
	if free and not is_down():
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	crouching = free and Input.is_action_pressed("crouch")
	deep = world.deep_mud(position.x, position.z) if loft == "" else 0.0
	# nobody runs through deep mud: every step sucks at the boots
	sprinting = free and Input.is_action_pressed("sprint") and not crouching and input.y < -0.3 and deep < 0.4 and rolling < 0.0
	# (a strong back does not feel the weight)
	var strong := Game.skill_lv("strong") / float(Game.SKILL_MAX)
	var speed: float = Game.SPEED[Game.gear_lv("boots")] * lerpf(float(Gear.container().speed), 1.0, strong)
	speed *= (1.0 + Game.FAST_K * Game.skill_lv("fast")) * adm_speed
	if Game.kit.has("tea"):
		speed *= Village.TEA_K             # warm to the toes
	if sprinting:
		speed *= 1.55
	if crouching:
		speed *= 0.42
	if paper.wanted:
		speed *= 0.8                       # with your nose in the map
	if rolling >= 0.0:
		speed *= 0.88                      # pushing the cage along
	if pulling():
		speed *= lerpf(Gear.pull_k(cart.full()), 1.0, strong * 0.6)
	surface = world.surface(position.x, position.z) if loft == "" else "wood"
	if deep > 0.02:
		var hold := Game.mud_slow(true)
		# the pull comes and goes with each step
		hold *= 0.85 + 0.3 * absf(sin(_bob * 0.5))
		speed *= lerpf(Game.mud_slow(), hold, deep)
	elif surface == "mud":
		speed *= Game.mud_slow()
	elif surface == "dirt":
		speed *= lerpf(1.0, Game.mud_slow(), 0.2)
	wade = world.water_depth(position.x, position.z) if loft == "" and world.floor_y(position.x, position.z) <= world.ground_y(position.x, position.z) + 0.01 else 0.0
	if wade > 0.03:
		speed *= lerpf(0.85, 0.5, clampf(wade / 0.4, 0.0, 1.0))
	var dir := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y)
	var want := dir * speed
	var acc := 14.0 if input.length() > 0.05 else 10.0
	if jump.up():
		acc = 5.0 if input.length() > 0.05 else 1.5        # nothing to push against up there
	velocity.x = move_toward(velocity.x, want.x, acc * dt)
	velocity.z = move_toward(velocity.z, want.z, acc * dt)
	_slip_cd -= dt
	_zap_cd -= dt
	if zap_t >= 0.0 and zap_t < 0.3:
		# thrown back from the wire
		_zap_v = _zap_v.move_toward(Vector3.ZERO, dt * 11.0)
		velocity.x = _zap_v.x
		velocity.z = _zap_v.z
	if is_down():
		# still sliding on along the mud for a moment
		_slip_v = _slip_v.move_toward(Vector3.ZERO, dt * 3.5)
		velocity.x = _slip_v.x
		velocity.z = _slip_v.z
	elif sprinting and not jump.up() and moving > 0.8 and (surface == "mud" or deep > 0.08) and _slip_cd <= 0.0 and not fx.has("feather") and not Game.kit.has("talp") and not adm_sure:
		# running on mud: now and then the boots go out from under you (better boots grip better)
		var rate: float = Game.SLIPS[Game.gear_lv("boots")]
		if randf() < rate * dt:
			slip()
	velocity.y = 0.0
	var before := position
	if is_down():
		jump.stop()
	if jump.step(dt, free and not hands_off and not is_down() and zap_t < 0.0 and not view.busy(), _spring(), moving):
		_push_off()
	_body.position.y = 0.78 + Jump.TUCK * jump.tuck()
	move_and_slide()
	var gy := 0.0
	if loft != "":
		# a floor up a ladder: its rail keeps us on it
		var l: Dictionary = world.lofts[loft]
		var at: Transform3D = l.at
		var q := at.affine_inverse() * position
		var h: Vector2 = l.half
		position = at * Vector3(clampf(q.x, -h.x, h.x), 0.0, clampf(q.z, -h.y, h.y))
		gy = at.origin.y
	else:
		gy = world.floor_y(position.x, position.z)
	var foot := gy - 0.07 * deep           # boots sink in
	if jump.up():
		_fly(dt, before.y, foot)
	else:
		if _perch:
			# on top of something: until we walk off its edge
			var on := _top(before.y)
			if on > foot + 0.04:
				foot = on
			else:
				_perch = false
				if before.y - foot > 0.2:
					jump.drop()
					foot = before.y
		position.y = foot
		# a stair or the edge of the planks is taken by the legs: the eyes follow evenly
		var up := position.y - before.y
		if absf(up) > 0.05:
			_rise = clampf(_rise - up, -1.2, 1.2)
	_rise = move_toward(_rise, 0.0, dt * (0.5 + 5.0 * absf(_rise)))
	if _zap_cd <= 0.0 and loft == "" and enabled:
		var away := world.live_wire(position)
		if away != Vector3.ZERO:
			zap(away)
	var moved := Vector2(position.x - before.x, position.z - before.z).length()
	moving = clampf(moved / dt / 3.5, 0.0, 1.4)
	_steps()

# --- off the ground (jump.gd) -------------------------------------------------------------------------

## How much of a jump there is in us here: mud holds the boots, water the legs, and there is the wagon behind us.
func _spring() -> float:
	var k := 1.0 - 0.45 * deep
	k *= 1.0 - 0.45 * clampf(wade / 0.4, 0.0, 1.0)
	return maxf(k * (0.72 if pulling() else 1.0), 0.6)      # (so much of one that it is seen to be one)

func _push_off() -> void:
	_perch = false
	Game.play(_step_sound(_underfoot()), -7.0, randf_range(1.08, 1.18))

## Up there, and down again onto whatever comes first (was: how high we were, foot: where the ground is).
func _fly(dt: float, was: float, foot: float) -> void:
	position.y = was + jump.rise(dt)
	if jump.v > 0.0 and _roof():
		jump.v = 0.0
	if jump.v > 0.0:
		position.y = maxf(position.y, foot)
		return
	var on := maxf(foot, _top(position.y))
	if position.y > on:
		return
	_rise = clampf(_rise + position.y - on, -1.2, 1.2) if on - position.y > 0.05 else _rise
	position.y = on
	_perch = on > foot + 0.04
	jump.land()
	# both boots, one just after the other
	var kind := _underfoot()
	var vol := lerpf(-3.0, 4.0, clampf(jump.hard, 0.0, 1.0)) - 3.0 * Game.skill_lv("quiet") - (9.0 if fx.has("feather") else 0.0)
	Game.play(_step_sound(kind), vol, randf_range(0.80, 0.86))
	get_tree().create_timer(lerpf(0.035, 0.075, jump.run)).timeout.connect(func() -> void: Game.play(_step_sound(kind), vol - 3.0, randf_range(0.86, 0.94)))
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * 0.12
	for s: float in [-1.0, 1.0]:
		said.emit("step", [position + side * s, surface, false])
	if not _perch and loft == "" and not fx.has("feather"):
		_scare(1.4)
		for s: float in [-1.0, 1.0]:
			_tread(position + side * s, 0.17)

## The top of something solid under our boots (-INF: only the ground, see World.floor_y). The toes or the heels on
## its edge are enough.
func _top(y: float) -> float:
	if loft != "":
		return -INF
	var on := -INF
	var way := Vector3(velocity.x, 0, velocity.z)
	way = way.normalized() * 0.2 if way.length() > 0.3 else Vector3.ZERO
	var space := get_world_3d().direct_space_state
	for at: Vector3 in ([Vector3.ZERO, way, -way] if way != Vector3.ZERO else [Vector3.ZERO]):
		var q := PhysicsRayQueryParameters3D.create(Vector3(position.x + at.x, y + Jump.REACH, position.z + at.z), Vector3(position.x + at.x, y - 0.5, position.z + at.z), 1)
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit.normal as Vector3).y >= 0.8 and not (hit.collider as Node).is_in_group("ground"):
			on = maxf(on, (hit.position as Vector3).y)
	return on

## Is there something right above our head?
func _roof() -> bool:
	var q := PhysicsRayQueryParameters3D.create(position + Vector3(0, 1.0, 0), position + Vector3(0, 1.36, 0), 1)
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## What the boots stand on, as the sounds know it (see STEPS).
func _underfoot() -> String:
	if _perch:
		return "wood"
	if wade > 0.03:
		return "wade"
	if surface == "mud" or deep > 0.2:
		return "mud"
	if surface == "wood" or world.floor_y(position.x, position.z) > world.ground_y(position.x, position.z) + 0.05:
		return "road" if surface == "road" else "wood"
	if surface == "road" or surface == "dirt":
		return "road"
	return "leaf" if surface == "leaves" else "grass"

## A foot comes down whenever the eyes are at their lowest: what we hear is the walk we see.
func _steps() -> void:
	var n := int(floor(_bob / PI))
	if n == _step_n:
		return
	_step_n = n
	if moving < 0.08:
		return
	_step_side = 1.0 if n % 2 == 0 else -1.0
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var foot := position + fwd * 0.12 + side * 0.11 * _step_side
	var vol := -9.0 if crouching else (1.0 if sprinting else -2.5)
	var kind := _underfoot()
	var pitch := randf_range(0.95, 1.05)
	vol += randf_range(-1.5, 1.0)
	if deep > 0.2:
		# a deep, slow squelch
		vol += 2.0 * deep
		pitch *= 1.0 - 0.2 * deep
	if fx.has("feather"):
		vol -= 9.0      # light as a feather
	vol -= 3.0 * Game.skill_lv("quiet")
	Game.play(_step_sound(kind), vol, pitch)
	said.emit("step", [foot, surface, crouching])
	if crouching or fx.has("feather") or loft != "" or _perch:
		return
	_scare(1.8 if sprinting else 0.7)
	_tread(foot, 0.24 if sprinting else 0.17)

## The snails round here draw their horns in.
func _scare(r: float) -> void:
	field.scare_near(position, r * (Village.QUIET_K if Village.perk(Snail.Species.GLASS) else 1.0) * (1.0 - Game.QUIET_K * Game.skill_lv("quiet")), 1.0)

## And those under the boot ...
func _tread(foot: Vector3, r: float) -> void:
	for s in field.under_foot(foot, r):
		var sn := s as Snail
		sn.state = Snail.State.GONE
		sn.visible = false
		Game.play("crunch", -2.0, randf_range(0.9, 1.1))
		world.splat(sn.position, randf() * TAU)
		said.emit("squash", sn.id)

const STEPS := {"grass": 6, "mud": 5, "road": 6, "wood": 6, "leaf": 6, "wade": 4}

## One of the steps on this ground, never the same one twice running.
func _step_sound(kind: String) -> String:
	var n: int = STEPS[kind]
	var k := randi() % (n - 1) + 1
	if k >= _step_was:
		k = k % n + 1
	_step_was = k
	return "step_%s%d" % [kind, k]

# --- looking at things -----------------------------------------------------------------------

func _update_look() -> void:
	near_van = Vector2(position.x - world.scale_pos.x, position.z - world.scale_pos.z).length() < 2.6
	if talk_to:
		if candidate and is_instance_valid(candidate):
			candidate.set_highlight(0.0)
		candidate = null
		use_target = {}
		cart_aim = ""
		mate_use = ""
		prompt = ""
		return
	var from := camera.global_position
	var dir := -camera.global_basis.z
	var c: Snail = null
	if not inspecting() and enabled:
		c = field.pick_candidate(from, dir, Gear.reach())
	if c != candidate:
		if candidate and is_instance_valid(candidate):
			candidate.set_highlight(0.0)
		candidate = c
	if candidate:
		candidate.set_highlight(0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008))
	use_target = world.interactable(from, dir) if enabled and not inspecting() else {}
	cart_aim = ""
	if cart and enabled and not inspecting() and loft == "":
		var a := cart.aimed(from, dir)
		if String(a[0]) != "" and (candidate == null or float(a[1]) < candidate.global_position.distance_to(from)):
			cart_aim = _cart_use(String(a[0]))
			if cart_aim != "" and candidate:
				candidate.set_highlight(0.0)
				candidate = null
	_mate_look(from, dir)
	if second != 0 and candidate:
		candidate.set_highlight(0.0)
		candidate = null                   # (both hands are full)
	if mate_use == "take" and (candidate or not use_target.is_empty() or near_van or cart_aim != ""):
		mate_use = ""
	if riding():
		if candidate:
			candidate.set_highlight(0.0)
			candidate = null
		prompt = ride_prompt
	elif pair_lock == "hold":
		prompt = Game.t(pair_say) if pair_say != "" else ""
	elif pair_lock == "up":
		prompt = Game.t("use_thing") % Game.t("th_t_harang") if perch_thing != "" else (Game.t("prompt_pick") if candidate else (Game.t(pair_say) if pair_say != "" else ""))
	elif mate_use != "":
		prompt = Game.t("prompt_mate_" + mate_use)
		if prompt.contains("%s"):
			prompt = prompt % Net.player_name(mate)
	elif second != 0 and not near_van and use_target.is_empty() and cart_aim == "":
		prompt = Game.t("prompt_mate_down") % Net.player_name(second)
	elif carrying():
		if fest == null:
			prompt = ""
		elif fest.at_podium(position):
			prompt = Game.t("fest_put")
		elif fest.at_van(position):
			prompt = Game.t("fest_sell") % Game.fmt_money(Village.OFFER)
		else:
			prompt = Game.t("fest_down")
	elif _can_grab() != 0:
		prompt = Game.t("fest_grab") % Net.player_name(fest.by)
	elif near_van and bucket_lost:
		prompt = Game.t("prompt_spare")
	elif near_van:
		var all := bucket_kg + load_here + (second_kg if second != 0 else 0.0)
		prompt = Game.t("prompt_sell") % Game.fmt_kg(all) if all > 0.0 else Game.t("use_talk") % Game.t("who_dezso")
	elif cart_aim != "":
		prompt = Game.t("prompt_cart_" + cart_aim)
		if cart_aim == "put":
			prompt = prompt % cart.full()
	elif candidate and candidate.species == Snail.Species.GOLDEN:
		prompt = Game.t("fest_pick")
	elif bucket_lost and (candidate or lost_at == Vector3.INF):
		prompt = Game.t("prompt_lost")
	elif candidate:
		prompt = Game.t("prompt_full") if no_room() and not Snail.is_rare(candidate.species) else Game.t(String(Gear.tool().get("prompt", "prompt_pick")))
	elif not use_target.is_empty():
		prompt = Game.t(String(use_target.prompt)) if String(use_target.prompt) != "" else ""
		if use_target.has("arg"):
			prompt = prompt % Game.t(String(use_target.arg))
	else:
		prompt = ""

## What E does with the part of the handcart we look at (see cart_aim).
func _cart_use(part: String) -> String:
	var free := cart.puller == null
	if bucket_lost:
		return "get" if cart.spare() else ("take" if free else "")
	if part == "bed" and bucket.size() > 0:
		return "put" if cart.spare() else "full"
	return "take" if free else ""

# --- the snail in hand (what it looks like is in fp_view.gd) --------------------------------------

## Hands and container in view, or empty-handed (walking about the base).
func show_hands(on: bool) -> void:
	if view:
		view.visible = on
		refresh_gear()

## The tools in hand, and what the team has bought to wear: it goes on for the picking, at the base
## it hangs in the shed.
func refresh_gear() -> void:
	if view:
		view.refresh_gear()
		_update_fill()
		rig.wear(Game.gear_all() if view.visible else {})
		own.dress()
		_own_layers()

## Our own body and the things in our hands never throw shadows from our own headlamp.
func _own_layers(which := 2) -> void:
	for m: GeometryInstance3D in rig.find_children("*", "GeometryInstance3D", true, false):
		if not rig.unseen(m) and not own.has(m):
			m.layers = which
	own.again()

## The wagon behind us has moved: our hand goes along with its grip (null: we have let go of it).
func hold_cart(c: Cart) -> void:
	var g: Node3D = c.grip if c and c.held else null
	rig.arms.pull = g
	rig.arms.stoop.cart = c
	rig.arms.stoop.pace = Vector2(velocity.x, velocity.z).length()
	rig.arms.hooked = c != null
	view.set_pulling(c != null)
	view.hold_cart(g)

func is_down() -> bool:
	return slip_t >= 0.0 and slip_t < Fall.FREE

## (Seen from outside: see RemotePlayer.)
func lets_go() -> bool:
	return rig.arms.stoop.lets_go()

func refresh_look() -> void:
	rig.set_look(Game.settings.look)
	own.dress()
	_own_layers()
	view.refresh_look()
	paper.refresh_look()
	_update_fill()

func _update_fill() -> void:
	if view:
		view.set_fill(clampf(bucket_kg / capacity(), 0.0, 1.0), bucket.size())

## The golden snail in our hand, or on its way down into the grass.
func _hold(dt: float) -> void:
	if not inspecting():
		return
	_insp_t += dt
	if _put_t >= 0.0:
		_put_t += dt
		if _put_t >= FpCarry.DOWN:
			_let_it_down()

## The host gave us the golden snail: hold it up close.
func begin_inspect(d: Dictionary) -> void:
	held_id = int(d.id)
	held = d
	_insp_t = 0.0
	deal = 0.0
	_put_t = -1.0
	pending_pick = 0
	candidate = null
	view.take(d)
	rig.play("inspect", 0.2)

## The host said no: someone else was quicker.
func pick_failed(id := 0) -> void:
	if _rolled.has(id):
		_rolled.erase(id)
		view.roll_out(id, field)
		return
	pending_pick = 0
	view.failed(field)
	view.carry.give_up()

func end_inspect() -> void:
	held_id = 0
	held = {}
	deal = 0.0
	_put_t = -1.0
	view.let_go()
	rig.play("idle", 0.25)

func _update_rig() -> void:
	if pair_lock != "":
		return                             # (pair.gd moves it)
	if slip_t < 0.0:
		jump.dress(rig)
	if jump.up():
		return
	if slip_t >= 0.0 and is_down():
		rig.play("idle", 0.2)
		return
	if inspecting():
		if moving > 0.1:
			rig.play("inspect_walk", 0.2, clampf(moving, 0.6, 1.3))
		else:
			rig.play("inspect", 0.2)
		return
	var a := "idle"
	if crouching:
		a = "crouch_walk" if moving > 0.1 else "crouch"
	elif moving > 0.1:
		a = "run" if sprinting else "walk"
	rig.play(a, 0.2, clampf(moving, 0.6, 1.3) if a != "idle" and a != "crouch" else 1.0)

## What other players need to draw us.
func net_state() -> Array:
	return [position, yaw, pitch, rig.current_anim(), lamp_on, 2 if carrying() else int(inspecting()), clampf(bucket_kg / capacity(), 0.0, 1.0), crouching, paper.wanted] + jump.news()

## Graphics settings for the player's own light: no headlamp shadows when shadows are off, and
## the far end of the view a little nearer when the view distance is turned down.
func _gfx() -> void:
	var q := clampi(int(Game.settings.shadows), 0, 4)
	lamp.shadow_enabled = q >= 1
	# the finer filters also reach further: keep the edge of a shadow equally soft in all of them
	lamp.shadow_blur = [1.4, 1.4, 1.4, 0.95, 0.7][q]
	camera.far = lerpf(350.0, 900.0, clampf((float(Game.settings.view) - 0.6) / 0.4, 0.0, 1.0))
