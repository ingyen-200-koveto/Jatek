class_name NightAid
extends Node3D
## What home and the village are good for out there at night: a head of lettuce put down as a lure, a
## shower from the watering can, a rare one for the hedgehog to find, the bell telling the time, the
## cowbell on a stolen bucket. The host decides; what it decides comes to everyone as a message and
## looks and sounds the same on every machine.

const BAIT_SECS := 45.0            # how long a head of lettuce lasts
const BAIT_R := 8.0                # snails smell it from this far
const MAX_BAITS := 12
const CANS := 2                    # full cans of rainwater for each picker, each night
const REACH := 2.6                 # nobody lays anything down farther from themselves

var world: World
var field: SnailField
var rng := RandomNumberGenerator.new()
var baits: Array = []              # {"id", "p", "end", "node", "nibble"}
var poured := {}                   # host: picker -> cans emptied tonight
var cans := CANS                   # what is left in ours
var _coming: Array = []            # host: snails still to come up: [when, middle, rmin, rmax]
var _next := 1
var _quarter := -1                 # quarters of the night the bell has told
var _peal := false
var _clank_t := 0.0
var _friend_at := -1.0             # host: when there will be something for the hedgehog to find
var _wet: Array = []               # the ground still wet from a can: [mark, seconds since it was poured]

func setup(w: World, f: SnailField) -> void:
	world = w
	field = f

func clear() -> void:
	for b in baits:
		if is_instance_valid(b.node):
			(b.node as Node).queue_free()
	baits.clear()
	poured.clear()
	cans = CANS
	_coming.clear()
	for m in _wet:
		if is_instance_valid(m[0]):
			(m[0] as Node).queue_free()
	_wet.clear()
	_next = 1
	_quarter = -1
	_peal = false
	_friend_at = -1.0

# --- lettuce -----------------------------------------------------------------------------------------

## Host: somebody wants to put a head of lettuce down at p. What everyone has to be told, or nothing.
func host_bait(p: Vector3, who_at: Vector3, t: float) -> Dictionary:
	if Game.lettuce <= 0 or baits.size() >= MAX_BAITS or Vector2(p.x - who_at.x, p.z - who_at.z).length() > REACH:
		return {}
	Game.lettuce -= 1
	var id := _next
	_next += 1
	# the ones asleep in the ground nearby smell it too
	for i in rng.randi_range(4, 6):
		_coming.append([t + 1.5 + 1.7 * i + rng.randf(), p, 1.2, 2.8])
	return {"id": id, "x": snappedf(p.x, 0.001), "z": snappedf(p.z, 0.001), "t": snappedf(t, 0.01), "left": Game.lettuce}

## Everyone: there it lies.
func lay(d: Dictionary, quiet := false) -> void:
	var p := Vector3(float(d.x), 0, float(d.z))
	p.y = world.floor_y(p.x, p.z)
	var id := int(d.id)
	var n := Gear.part(["salata_a", "salata_b", "salata_c"][id % 3], Vector3.ZERO, Gear.GARDEN)
	n.rotation = Vector3(0.10 * sin(id * 2.1), id * 2.4, 0.10 * cos(id * 1.3))
	add_child(n)
	n.global_position = p
	baits.append({"id": id, "p": p, "end": float(d.t) + BAIT_SECS, "node": n, "nibble": randf_range(4.0, 7.0)})
	_next = maxi(_next, id + 1)
	if not quiet:
		Game.play_at("salata", p + Vector3(0, 0.1, 0), self, -3.0, randf_range(0.93, 1.08))

## Somebody who joins later sees the ones that are lying about.
func snapshot() -> Array:
	var out: Array = []
	for b in baits:
		out.append({"id": b.id, "x": (b.p as Vector3).x, "z": (b.p as Vector3).z, "t": float(b.end) - BAIT_SECS})
	return out

func load_list(a: Variant) -> void:
	if typeof(a) == TYPE_ARRAY:
		for d in a:
			if typeof(d) == TYPE_DICTIONARY and d.has("id") and d.has("x") and d.has("z") and d.has("t"):
				lay(d, true)

## The deer had it.
func eaten(id: int) -> void:
	for b in baits:
		if int(b.id) == id:
			Game.play_at("hog_munch", (b.p as Vector3) + Vector3(0, 0.2, 0), self, 2.0, 0.62)
			(b.node as Node).queue_free()
			baits.erase(b)
			return

## Where snails and other animals are drawn to.
func points() -> Array:
	var out: Array = []
	for b in baits:
		out.append(b.p)
	return out

# --- the watering can --------------------------------------------------------------------------------

## Host: a shower at p. True if they still had water.
func host_water(from: int, p: Vector3, who_at: Vector3, t: float) -> bool:
	if not Game.garden.has("barrel") or int(poured.get(from, 0)) >= CANS or Vector2(p.x - who_at.x, p.z - who_at.z).length() > REACH:
		return false
	poured[from] = int(poured.get(from, 0)) + 1
	for i in rng.randi_range(5, 7):
		_coming.append([t + 1.3 + 0.45 * i + rng.randf() * 0.3, p, 0.25, 1.5])
	return true

const WET_IN := 1.6                # the ground darkens while the water runs, and dries slowly
const WET_SECS := 48.0

## Everyone: the ground under the shower, dark and shining for a while.
func wet(p: Vector3) -> void:
	var d := Decal.new()
	d.texture_albedo = _wet_tex()
	d.texture_orm = _wet_orm()
	d.albedo_mix = 0.62            # the soil shows through; the shine is the water's
	d.size = Vector3(2.5, 1.4, 2.5)
	d.upper_fade = 0.6
	d.lower_fade = 0.2
	d.cull_mask = 1
	d.modulate.a = 0.0
	d.rotation.y = randf() * TAU
	d.distance_fade_enabled = true
	d.distance_fade_begin = 22.0
	d.distance_fade_length = 8.0
	add_child(d)
	d.global_position = Vector3(p.x, world.ground_y(p.x, p.z) + 0.1, p.z)
	_wet.append([d, 0.0])

func _dry(dt: float) -> void:
	for m in _wet.duplicate():
		m[1] += dt
		var s: float = m[1]
		if s >= WET_SECS:
			(m[0] as Node).queue_free()
			_wet.erase(m)
			continue
		(m[0] as Decal).modulate.a = smoothstep(0.0, WET_IN, s) * (1.0 - smoothstep(WET_SECS * 0.45, WET_SECS, s))

static var _wet_col: ImageTexture
static var _wet_shine: ImageTexture

## Soaked in the middle, broken up towards the edge, with single drops around it.
static func _wet_tex() -> ImageTexture:
	if _wet_col == null:
		var im := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
		var n := FastNoiseLite.new()
		n.seed = 21
		n.frequency = 0.045
		n.fractal_octaves = 3
		var drops := FastNoiseLite.new()
		drops.seed = 5
		drops.noise_type = FastNoiseLite.TYPE_CELLULAR
		drops.frequency = 0.16
		for y in 128:
			for x in 128:
				var r := Vector2(x - 63.5, y - 63.5).length() / 63.5
				var body := smoothstep(0.86, 0.34, r + 0.42 * n.get_noise_2d(x, y))
				var spot := smoothstep(0.80, 0.94, -drops.get_noise_2d(x, y)) * smoothstep(1.0, 0.62, r)
				im.set_pixel(x, y, Color(0.045, 0.034, 0.024, clampf(maxf(body, spot * 0.8), 0.0, 1.0)))
		im.generate_mipmaps()
		_wet_col = ImageTexture.create_from_image(im)
	return _wet_col

static func _wet_orm() -> ImageTexture:
	if _wet_shine == null:
		var im := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
		var n := FastNoiseLite.new()
		n.seed = 9
		n.frequency = 0.09
		for y in 64:
			for x in 64:
				im.set_pixel(x, y, Color(1.0, clampf(0.24 + 0.30 * n.get_noise_2d(x, y), 0.10, 0.5), 0.0, 1.0))
		im.generate_mipmaps()
		_wet_shine = ImageTexture.create_from_image(im)
	return _wet_shine

# --- every frame --------------------------------------------------------------------------------------

## Everyone. Returns (host) the snails that come up now, for everybody's "snail_add".
func step(dt: float, t: float, host: bool) -> Array:
	_dry(dt)
	for b in baits.duplicate():
		var left := float(b.end) - t
		var n := b.node as Node3D
		if left <= 0.0:
			n.queue_free()
			baits.erase(b)
			continue
		# eaten from the outside in, down to a stub
		var k := clampf(left / BAIT_SECS, 0.0, 1.0)
		n.scale = Vector3.ONE * lerpf(0.42, 1.0, sqrt(k)) * smoothstep(0.0, 1.5, left)
		b.nibble -= dt
		if b.nibble <= 0.0:
			b.nibble = randf_range(3.5, 7.0)
			if field.count_near(b.p, 0.6) > 0:
				Game.play_at("ragcsal", (b.p as Vector3) + Vector3(0, 0.1, 0), self, -12.0, randf_range(0.9, 1.15))
	var out: Array = []
	if not host:
		return out
	for c in _coming.duplicate():
		if t < float(c[0]):
			continue
		_coming.erase(c)
		if field.snails.size() + out.size() >= SnailField.MAX_SNAILS:
			continue
		var d := field.make_snail(world.snail_spot_near(rng, c[1], float(c[2]), float(c[3])))
		d["up"] = true
		out.append(d)
	return out

## Host: once the hedgehog that is a friend is about, there is a rare one somewhere for it to find.
func host_find(t: float, hog: Hedgehog) -> Array:
	if hog == null or not hog.friend:
		return []
	if _friend_at < 0.0:
		_friend_at = t + 12.0
	if t < _friend_at:
		return []
	_friend_at = t + 200.0
	var d := field.make_rare(world.snail_spot_near(rng, hog.position, 14.0, 24.0))
	return [] if d.is_empty() else [d]

# --- the bell ----------------------------------------------------------------------------------------

## The church clock, once it is mended: a stroke for each quarter of the night that is left, and a
## quick peal when it is time to be off to the van. True the first time it is heard.
func bell(k: float, left: float, things: ValleyThings) -> bool:
	if things == null or not Village.has("ora"):
		return false
	var q := int(clampf(k, 0.0, 0.999) * 4.0)
	var first := false
	if _quarter < 0:
		_quarter = q
	elif q > _quarter:
		first = _quarter == 0
		_quarter = q
		things.ring(4 - q, 2.6)
	if left < 60.0 and not _peal:
		_peal = true
		things.ring(8, 0.72)
	return first

# --- the cowbell -------------------------------------------------------------------------------------

## The bucket the deer runs about with clanks at every other leap, to be heard from far away.
func clank(dt: float, deer: Deer) -> void:
	if deer == null or deer.carry == 0 or not Game.kit.has("kolomp"):
		return
	_clank_t -= dt
	if _clank_t > 0.0:
		return
	_clank_t = randf_range(0.42, 0.75)
	far_sound("kolomp%d" % randi_range(1, 3), deer.global_position + Vector3(0, 0.9, 0), self, 4.0, 14.0, 160.0, randf_range(0.94, 1.06))

## A sound that carries: unit is how far away it is still as loud as it was made, reach where it ends.
static func far_sound(n: String, at: Vector3, parent: Node, vol: float, unit: float, reach: float, pitch := 1.0) -> void:
	var s: AudioStream = Game.sound(n)
	if s == null or parent == null or not parent.is_inside_tree():
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = vol
	p.pitch_scale = pitch
	p.unit_size = unit
	p.max_distance = reach
	p.attenuation_filter_cutoff_hz = 3200.0
	p.attenuation_filter_db = -14.0
	parent.add_child(p)
	p.global_position = at
	p.finished.connect(p.queue_free)
	p.play()
