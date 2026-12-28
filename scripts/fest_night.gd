class_name FestNight
extends Node3D
## The night of the Snail Festival (Village.fest_ready). The golden snail, the only one there is, is out
## in the valley by one of the places where grandpa hid his pages, at the end of a fresh shining track. It
## goes into no bucket: somebody has to carry it in the hand to the stage in the village, where everybody
## is waiting. And next to the stage stands Earl with a suitcase full of money.
##
## The snail is one of the field's, so finding it, picking it up, putting it down and joining late work as
## they do with any other. Here is what only this one has: the place it is at, its light and its chime,
## who may take it from whom, how long midnight waits for it, and the two ways the night can end.

## Where the pages were, out in the open. It comes back to these places.
const HAUNTS := {"kut": Vector2(-135.6, -35.8), "rom": Vector2(2.4, -88.6), "les": Vector2(139.6, -73.8), "kilato": Vector2(131.6, -128.6)}
const VAN_AT := "falu"               # where Earl parks that night (WorldValley.set_place)
const LOOKED := 13.0                 # so near to a haunt one would have seen it
const GRAB := 1.9                    # from this near a friend can take it out of our hand
const GRAB_WAIT := 3.0               # and then nobody can for a while
const OVERTIME := 100.0              # how long the bell-ringer waits with midnight while somebody is carrying it
const DEAL := 3.0                    # how long one has to hold the key to sell it, alone
const DEAL_TEAM := 5.0               # and with friends about, who may want to do something about it
const PODIUM_R := 1.45

signal said(kind: String, data: Variant)    # what has to be told: found, empty, near, taken …

var world: World
var field: SnailField
var on := false
var plan := {}
var known := false                   # somebody has had it in the hand: from then on everybody knows where it is
var by := 0                          # who carries it (0: it is on the ground)
var at := Vector3.INF                # where it is
var looked := {}                     # haunts we have been to, and it was not there
var over := 0.0                      # host: seconds midnight has waited already
var dealing := 0                     # who is just selling it
var deal_t := 0.0
var _grab_t := 0.0
var _near := false                   # somebody has come within hearing of it
var _id := 0
var _aura: Node3D
var _light: OmniLight3D
var _bell: AudioStreamPlayer3D
var _t := 0.0
var _where_of := Callable()          # peer -> where the snail in their hand is

func setup(w: World, f: SnailField, where_of: Callable) -> void:
	world = w
	field = f
	_where_of = where_of

# --- the plan (host) -----------------------------------------------------------------------------------

## Where it is tonight, and the track that leads there. The same seed gives the same night.
static func make_plan(w: World, seed_v: int, where := "") -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v + 1987
	var ids: Array = HAUNTS.keys()
	for i in range(ids.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var q: Variant = ids[i]
		ids[i] = ids[j]
		ids[j] = q
	if ids.has(where):
		ids.erase(where)
		ids.push_front(where)
	for id: String in ids:
		var c: Vector2 = HAUNTS[id]
		for n in 90:
			var p := c + Vector2.from_angle(r.randf() * TAU) * r.randf_range(4.5, 9.0 + 0.06 * n)
			if not dry(w, p):
				continue
			var way := _track(w, p, r)
			if way.size() < 16:
				continue
			var d := (way[-1] - way[-2]).normalized()
			return {"where": id, "x": snappedf(p.x, 0.001), "z": snappedf(p.y, 0.001), "yaw": snappedf(atan2(-d.x, -d.y), 0.001),
				"mm": snappedf(r.randf_range(43.0, 46.0), 0.1), "seed": snappedf(r.randf() * 90.0, 0.001), "way": way}
	return {}

## Ground it would stay on, and where anybody can walk up to it.
static func dry(w: World, p: Vector2) -> bool:
	return w.snail_ok(p.x, p.y) and w.water_depth(p.x, p.y) <= 0.0 and w.deep_mud(p.x, p.y) < 0.12 \
		and w.floor_y(p.x, p.y) < w.ground_y(p.x, p.y) + 0.03

## From the snail back towards the village: that is where everybody comes from. The last point is the snail's.
static func _track(w: World, from: Vector2, r: RandomNumberGenerator) -> PackedVector2Array:
	var back := PackedVector2Array([from])
	var p := from
	var home := (Vector2(-2.0, -18.0) - from).angle()
	var a := home + r.randf_range(-1.0, 1.0)
	var want := r.randi_range(27, 35)
	while back.size() < want:
		a = lerp_angle(a, home, 0.10) + r.randfn(0.0, 0.34)
		var ok := false
		for k in 9:
			var b := a + 0.42 * ceilf(k * 0.5) * (1.0 if k % 2 == 0 else -1.0)
			var q := p + Vector2.from_angle(b)
			if dry(w, q) and dry(w, p.lerp(q, 0.5)):
				# not over its own track again
				var crossed := false
				for i in back.size() - 2:
					if back[i].distance_squared_to(q) < 0.8:
						crossed = true
						break
				if crossed:
					continue
				a = b
				p = q
				ok = true
				break
		if not ok:
			break
		back.append(p)
	back.reverse()
	return back

## The snail itself, for the field.
static func make_snail(f: SnailField, d: Dictionary, w: World) -> Dictionary:
	var p := Vector3(float(d.x), 0, float(d.z))
	p.y = w.ground_y(p.x, p.z)
	var s := f.make_snail(p)
	s["pos"] = p
	s["sp"] = Snail.Species.GOLDEN
	s["mm"] = float(d.mm)
	s["seed"] = float(d.seed)
	s["yaw"] = float(d.yaw)
	s["speed"] = 0.0035                # it is in no hurry: it has got where it was going
	return s

# --- everyone ------------------------------------------------------------------------------------------

func start(d: Dictionary) -> void:
	stop()
	if d.is_empty():
		return
	on = true
	plan = d
	_id = 0
	var t := GoldTrail.new()
	add_child(t)
	t.lay(world, d.way, 1.0, int(float(d.seed) * 10.0))
	_make_aura()

## It is decided: nothing shines or chimes out here any more (the film has a snail of its own).
func still() -> void:
	if _aura:
		_aura.queue_free()
		_aura = null

func stop() -> void:
	on = false
	plan = {}
	known = false
	by = 0
	at = Vector3.INF
	looked = {}
	over = 0.0
	dealing = 0
	deal_t = 0.0
	_grab_t = 0.0
	_near = false
	_id = 0
	_aura = null
	for c in get_children():
		c.queue_free()

func snail() -> Snail:
	if _id != 0:
		var s := field.get_snail(_id)
		if s:
			return s
		_id = 0
	for x in field.snails.values():
		if (x as Snail).species == Snail.Species.GOLDEN:
			_id = (x as Snail).id
			return x
	return null

## Its own soft light on the grass, sparks hanging round it, and the chime.
func _make_aura() -> void:
	_aura = Node3D.new()
	add_child(_aura)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.34, 0)
	_light.light_color = Color(1.0, 0.70, 0.30)
	_light.light_energy = 0.0
	_light.omni_range = 3.4
	_light.omni_attenuation = 1.2
	_light.shadow_enabled = false
	_light.light_volumetric_fog_energy = 1.6
	_light.light_cull_mask = 0xFFFFF & ~(FpView.LAYER | FpView.HELD_LAYER | PaperMap.LAYER)
	_aura.add_child(_light)
	_aura.add_child(sparks(34, 0.10, 0.62, 5.0))
	_bell = AudioStreamPlayer3D.new()
	_bell.stream = Game.sound("arany_loop")
	_bell.unit_size = 7.0
	_bell.max_distance = 46.0
	_bell.volume_db = -5.0
	_aura.add_child(_bell)
	_aura.visible = false

## Sparks in the air round something golden, between r0 and r1 from its middle.
static func sparks(n: int, r0: float, r1: float, power: float, small := 1.0) -> MultiMeshInstance3D:
	var r := RandomNumberGenerator.new()
	r.seed = n
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = n
	for i in n:
		var d := Vector3(r.randfn(), absf(r.randfn()) * 0.8, r.randfn()).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(), d * lerpf(r0, r1, pow(r.randf(), 1.4))))
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf_range(0.8, 2.8), (0.010 + 0.020 * pow(r.randf(), 2.0)) * small, r.randf() * 0.5))
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/csillog.gdshader")
	m.set_shader_parameter("power", power)
	m.set_shader_parameter("awake", 0.85)
	out.material_override = m
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.extra_cull_margin = 1.0
	return out

## Every frame of the night. pickers: peer -> where they are; me: this machine's own.
func step(dt: float, pickers: Dictionary, me: int) -> void:
	if not on:
		return
	_t += dt
	_grab_t -= dt
	var s := snail()
	if s == null or s.state == Snail.State.GONE:
		at = Vector3.INF
		if _aura:
			_aura.visible = false
			_bell.stop()
		return
	var was := by
	by = s.holder if s.state == Snail.State.HELD else 0
	if by != was:
		_grab_t = GRAB_WAIT
		if dealing != 0 and dealing != by:
			dealing = 0
			deal_t = 0.0
	var p: Vector3 = s.global_position
	if by != 0:
		known = true
		p = _where_of.call(by)
	at = p
	_shine(dt, p, me)
	if known:
		return
	# still looking for it
	for h: String in HAUNTS:
		if looked.has(h) or h == String(plan.where):
			continue
		for id in pickers:
			var q: Vector3 = pickers[id]
			if Vector2(q.x, q.z).distance_to(HAUNTS[h]) < LOOKED:
				looked[h] = true
				said.emit("empty", [h, id])
				break
	if not _near and pickers.has(me) and (pickers[me] as Vector3).distance_to(p) < 34.0:
		_near = true
		said.emit("near", null)

func _shine(dt: float, p: Vector3, me: int) -> void:
	if _aura == null:
		return
	if not _aura.visible:
		_aura.visible = true
		_aura.global_position = p
	# in the hand it is close to the eye: the light there is FpCarry's, this one falls on the grass
	_aura.global_position = _aura.global_position.lerp(p, minf(1.0, dt * 18.0))
	_aura.get_child(1).visible = by != me
	var pulse := 0.86 + 0.14 * sin(_t * 1.7) * sin(_t * 0.61 + 1.0)
	_light.light_energy = move_toward(_light.light_energy, (0.75 if by == 0 else 0.6) * pulse, dt)
	if _bell.stream and not _bell.playing:
		Game.swell(_bell)
	_bell.volume_db = move_toward(_bell.volume_db, -15.0 if by == me else -5.0, dt * 12.0)

## Which haunts are still worth looking at (for the map).
func open_haunts() -> Array:
	if not on or known:
		return []
	return HAUNTS.keys().filter(func(h: String) -> bool: return not looked.has(h))

## The stage's podium, where it belongs (INF: there is none).
func podium() -> Vector3:
	var v := world as WorldValley
	if not on or v == null or v.things == null or not Village.has("szinpad"):
		return Vector3.INF
	return v.things.stage * ValleyThings.PODIUM

## Is somebody at p up on the stage, in front of the podium?
func at_podium(p: Vector3) -> bool:
	var q := podium()
	return q != Vector3.INF and Vector2(p.x - q.x, p.z - q.z).length() < PODIUM_R and absf(p.y - q.y) < 0.45

func at_van(p: Vector3) -> bool:
	return Vector2(p.x - world.scale_pos.x, p.z - world.scale_pos.z).length() < 2.6

# --- the host decides -------------------------------------------------------------------------------------

## May `who` standing at p take it out of the carrier's hand?
func may_grab(who: int, p: Vector3) -> bool:
	return on and by != 0 and by != who and _grab_t <= 0.0 and at != Vector3.INF and Vector2(p.x - at.x, p.z - at.z).length() < GRAB + 0.9

## Does midnight have to wait? (the bell-ringer has seen them coming)
func holds_midnight(dt: float) -> bool:
	if not on or by == 0 or over >= OVERTIME:
		return false
	if over == 0.0:
		said.emit("waits", null)
	over += dt
	return true

## Where it can be put down near p: on the ground, in the dry, where it does not fall off or drown.
func put(p: Vector3) -> Vector3:
	var best := Vector2(p.x, p.z)
	if not dry(world, best):
		var found := false
		for i in range(1, 60):
			var q := Vector2(p.x, p.z) + Vector2.from_angle(i * 2.4) * (0.16 * i)
			if dry(world, q):
				best = q
				found = true
				break
		if not found:
			best = Vector2(float(plan.x), float(plan.z))
	return Vector3(best.x, world.ground_y(best.x, best.y), best.y)
