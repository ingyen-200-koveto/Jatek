extends Node3D
# a night-time first-person stage: the game's own tonemapping and light, no world to build
var args := {}
var env: Environment
var cam: Camera3D
var lamp: SpotLight3D
var frames := 0
var shot_at := 12

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		args[p[0]] = p[1] if p.size() > 1 else "1"
	shot_at = int(args.get("at", "12"))
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.028, 0.05)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	env.adjustment_contrast = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	cam = Camera3D.new()
	cam.fov = float(args.get("fov", "75"))
	cam.near = 0.02
	cam.position = Vector3(0, 1.12, 0)
	cam.rotation.x = float(args.get("pitch", "-0.45"))
	add_child(cam)
	cam.current = true
	lamp = SpotLight3D.new()
	lamp.position = Vector3(0.06, 0.08, 0.02)
	lamp.rotation.x = -0.12
	lamp.light_color = Color(1.0, 0.95, 0.86)
	lamp.spot_attenuation = 0.85
	lamp.shadow_enabled = true
	lamp.shadow_blur = 1.4
	lamp.spot_angle = 30.0
	lamp.spot_range = 15.0
	lamp.light_energy = 2.8
	cam.add_child(lamp)
	if String(args.get("light", "night")) == "dusk":
		env.ambient_light_color = Color(0.6, 0.5, 0.52)
		env.ambient_light_energy = 0.6
		env.background_color = Color(0.6, 0.4, 0.3)
		var sun := DirectionalLight3D.new()
		sun.rotation = Vector3(deg_to_rad(-9), deg_to_rad(-78), 0)
		sun.light_color = Color(1.0, 0.62, 0.34)
		sun.light_energy = 2.0
		add_child(sun)
	elif String(args.get("light", "night")) == "studio":
		env.ambient_light_color = Color(0.7, 0.75, 0.85)
		env.ambient_light_energy = 0.55
		env.background_color = Color(0.2, 0.22, 0.24)
		lamp.light_energy = 0.0
		var key := DirectionalLight3D.new()
		key.rotation = Vector3(deg_to_rad(-48), deg_to_rad(35), 0)
		key.light_energy = 1.6
		key.shadow_enabled = true
		add_child(key)
		var rim := DirectionalLight3D.new()
		rim.rotation = Vector3(deg_to_rad(-20), deg_to_rad(200), 0)
		rim.light_color = Color(0.7, 0.8, 1.0)
		rim.light_energy = 0.7
		add_child(rim)
	else:
		env.ambient_light_color = Color(0.13, 0.16, 0.29)
		env.ambient_light_energy = 0.34
		env.tonemap_exposure = 1.32
		var moon := DirectionalLight3D.new()
		moon.light_color = Color(0.55, 0.65, 1.0)
		moon.light_energy = 0.13
		moon.rotation = Vector3(deg_to_rad(-40), deg_to_rad(150), 0)
		add_child(moon)
	RenderingServer.global_shader_parameter_set("rain_amount", float(args.get("rain", "0.95")))
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.13, 0.16, 0.06)
	gm.roughness = 0.9
	g.material_override = gm
	add_child(g)
	stage()

func stage() -> void:
	pass

func step(_dt: float) -> void:
	pass

func _process(dt: float) -> void:
	frames += 1
	step(dt)
	if frames == shot_at:
		var img := get_viewport().get_texture().get_image()
		img.save_png(String(args.get("out", "user://stage.png")))
		print("[stage] saved ", args.get("out", ""), " fps-time ", Time.get_ticks_msec())
		get_tree().quit()
