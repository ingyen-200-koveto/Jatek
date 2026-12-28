extends Node3D
## The little portraits of the ready-made pickers in the character editor (CharRig.READY), all on one sheet:
##   xvfb-run godot --path . -s tools/store/boot.gd -- --stage=res://tools/szedok.gd --out=assets/textures/szedok.png
const PX := 224                      # each one's side on the sheet
const COLS := 6

func _ready() -> void:
	var out := ""
	var only := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			only = int(a.trim_prefix("--only="))
	Game.no_save = true
	RenderingServer.global_shader_parameter_set("rain_amount", 0.0)
	var sv := SubViewport.new()
	sv.size = Vector2i(PX * 2, PX * 2)
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.78)
	env.ambient_light_energy = 0.50
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.22
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	sv.add_child(we)
	for q in [[-38.0, 32.0, Color(1.0, 0.88, 0.72), 1.35, true], [-12.0, -62.0, Color(0.72, 0.82, 1.0), 0.55, false], [-24.0, 196.0, Color(1.0, 0.72, 0.46), 1.4, false]]:
		var l := DirectionalLight3D.new()
		l.rotation = Vector3(deg_to_rad(q[0]), deg_to_rad(q[1]), 0)
		l.light_color = q[2]
		l.light_energy = q[3]
		l.shadow_enabled = q[4]
		l.directional_shadow_max_distance = 8.0
		sv.add_child(l)
	var cam := Camera3D.new()
	cam.fov = 22.6
	cam.near = 0.05
	sv.add_child(cam)
	cam.position = Vector3(0.0, 1.02, 2.85)
	cam.look_at(Vector3(0.0, 0.945, 0.0), Vector3.UP)
	cam.current = true
	var sheet := Image.create(PX * COLS, PX * ((CharRig.READY.size() + COLS - 1) / COLS), false, Image.FORMAT_RGBA8)
	for i in CharRig.READY.size():
		if only >= 0 and i != only:
			continue
		var r := CharRig.new()
		sv.add_child(r)
		r.build()
		r.set_look(CharRig.ready_look(i))
		r.equip(-1, 0)
		r.set_lamp(false, 2.2, 26.0, 16.0, false)
		r.headlamp.visible = false
		r.rotation.y = PI + (0.36 if i % 2 == 0 else -0.36)
		r.play("idle", 0.0)
		for k in 14:
			r._blink_t = 9.0              # (eyes open, please)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := sv.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		im.resize(PX, PX, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(im, Rect2i(0, 0, PX, PX), Vector2i(i % COLS * PX, i / COLS * PX))
		r.free()
	sheet.save_png(out)
	print("[stage] saved ", out)
	get_tree().quit()
