class_name WarmUp
extends SubViewport
## Whatever the graphics card sees for the first time it has to get ready for, and for a whole land at once that
## stops the picture for seconds. So while the land is put together behind a card, look() draws this window on it now
## and then, too small to see anything in: what has been added since gets its turn with the card's driver there, on
## the engine's own threads, while the work goes on. When it stands, prepare() waits until the driver is done with all
## of it, and appear() lets it come into the real picture a few kinds of things at a time.

const EVERY := 110                     # ms at least between two looks
const PATIENCE := 9000                 # ms: whatever has not appeared by then comes at once
const WAIT := 120000                   # ms: the driver should be done by then; if not, the game goes on without
const STILL := 15000                   # ms: no job of the driver's takes as long as this

var _next := 0
var _cam: Camera3D

func _init() -> void:
	size = Vector2i(64, 36)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	gui_disable_input = true
	audio_listener_enable_3d = false
	_cam = Camera3D.new()
	_cam.position = Vector3(0, -300, 0)
	_cam.rotation.x = -PI / 2
	_cam.far = 0.2
	add_child(_cam)

func _ready() -> void:
	_cam.make_current()
	_cam.force_update_transform()          # (else it would stay in the middle of everything until the next frame)
	like(get_tree().root)

## The same kind of picture as the real one: the card gets ready for that and no other.
func like(vp: Viewport) -> void:
	msaa_3d = vp.msaa_3d
	use_taa = vp.use_taa
	screen_space_aa = vp.screen_space_aa
	positional_shadow_atlas_size = 256
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.ssao_enabled = bool(Game.settings.ssao)
	_cam.environment = e

func look() -> void:
	var now := Time.get_ticks_msec()
	if now >= _next:
		render_target_update_mode = SubViewport.UPDATE_ONCE
		_next = now + EVERY

## The rest of what stands by now is got ready. `on` is called every frame with how long it has been going on (s).
func prepare(on := Callable()) -> void:
	for i in 2:                            # (the first look says what kind of picture it will be, the second finds the rest)
		render_target_update_mode = SubViewport.UPDATE_ONCE
		await _picture()
		await _picture()
	Game.trace("asked the driver for %d" % _asked())
	# A job of our own goes to the end of the queue for every thread the engine has. A thread that gets to one of them
	# is done with what it did before: once every one of them has been there, all that was asked for is ready.
	var pool := int(ProjectSettings.get_setting("threading/worker_pool/max_threads", -1))
	if pool <= 0:
		pool = OS.get_processor_count()
	var t0 := Time.get_ticks_msec()
	var news := t0                         # when a thread was last seen for the first time
	var seen := {}
	var lock := Mutex.new()
	var marks: Array[int] = []
	while seen.size() < pool and Time.get_ticks_msec() - t0 < WAIT and Time.get_ticks_msec() - news < STILL:
		if marks.is_empty():
			for i in pool:
				marks.append(WorkerThreadPool.add_task(func() -> void:
					lock.lock()
					seen[OS.get_thread_caller_id()] = true
					lock.unlock()
					OS.delay_msec(2), true))
		var before := seen.size()
		await get_tree().process_frame
		if on.is_valid():
			on.call((Time.get_ticks_msec() - t0) / 1000.0)
		while not marks.is_empty() and WorkerThreadPool.is_task_completed(marks[0]):
			WorkerThreadPool.wait_for_task_completion(marks.pop_front())
		if seen.size() > before:
			news = Time.get_ticks_msec()
	Game.trace("the driver is done (%d of %d threads)" % [seen.size(), pool])

static func _asked() -> int:
	var n := 0
	for i in range(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION + 1):
		n += RenderingServer.get_rendering_info(i)
	return n

## What makes one thing different from another for the graphics card: its materials, the make-up of its mesh, and
## whether it is mirrored.
static func _kind(g: GeometryInstance3D) -> String:
	var over: Variant = g.material_override
	var mesh: Mesh
	var more := ""
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
	elif g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm:
			mesh = mm.mesh
			more = "m%d%d" % [int(mm.use_colors), int(mm.use_custom_data)]
	else:
		return "%s %s" % [g.get_class(), over.get_instance_id() if over else 0]
	if mesh == null:
		return ""
	var k := PackedStringArray([more, "-" if g.global_transform.basis.determinant() < 0.0 else "+", str(g.cast_shadow)])
	for s in mesh.get_surface_count():
		var mat: Material = over
		if mat == null and g is MeshInstance3D:
			mat = (g as MeshInstance3D).get_surface_override_material(s)
		if mat == null:
			mat = mesh.surface_get_material(s)
		k.append("%d:%d" % [mat.get_instance_id() if mat else 0, (mesh as ArrayMesh).surface_get_format(s) if mesh is ArrayMesh else 0])
	return " ".join(k)

## Lets everything under `top` that is to be seen appear bit by bit. The card on the screen goes on meanwhile.
## (By the layers, not by `visible`: that belongs to the game, which may hide something in the meantime.)
func appear(top: Node) -> void:
	var first := []                    # one of each kind: [thing, its layers]
	var rest := []                     # and all the others like them
	var seen := {}
	for g: GeometryInstance3D in top.find_children("*", "GeometryInstance3D", true, false):
		if g.layers == 0 or not g.is_visible_in_tree():
			continue
		var k := _kind(g)
		if k == "":
			continue
		(rest if seen.has(k) else first).append([g, g.layers])
		seen[k] = true
		g.layers = 0
	Game.trace("%d kinds of things, %d more like them" % [first.size(), rest.size()])
	get_tree().root.disable_3d = false
	var t0 := Time.get_ticks_msec()
	await _picture()
	await _picture()
	var lot := 4
	while not first.is_empty() and Time.get_ticks_msec() - t0 < PATIENCE:
		for i in mini(lot, first.size()):
			_show(first.pop_back())
		# what a picture with something new in it takes longer than the next one, which has nothing new
		var extra: float = await _picture() - await _picture()
		lot = clampi(lot * 2 if extra < 10.0 else (lot if extra < 30.0 else lot / 2), 2, 64)
	for a: Array in first + rest:
		_show(a)
	await _picture()
	await _picture()
	Game.trace("everything is there")

static func _show(a: Array) -> void:
	if is_instance_valid(a[0]):
		(a[0] as GeometryInstance3D).layers = a[1]

## One turn of the game, with its picture drawn. (Not the signal of the drawing itself: that never comes while the
## window is minimised, and a friend's game would wait for this one all the time.)
func _picture() -> float:
	var t := Time.get_ticks_usec()
	await get_tree().process_frame
	return (Time.get_ticks_usec() - t) / 1000.0
