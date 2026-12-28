class_name FestCrowd
extends Node3D
## Snail Hollow on the night of the festival: on the benches and round them, and the mayor at the microphone.
## They wait, clap and wave when the golden snail comes into the square, and play their part in the end.

## Who, where (from the stage's place on the ground: +z is towards the benches), which way (0: to the
## stage), sitting or not.
const PLACES := [
	["polgi", Vector3(-0.98, 0.62, 0.66), PI, false],
	["vegh", Vector3(0.86, 0.392, 4.35), 0.0, true],
	["nep2", Vector3(1.46, 0.392, 4.35), 0.0, true],
	["nep1", Vector3(2.02, 0.392, 4.35), 0.0, true],
	["nep5", Vector3(-1.02, 0.392, 4.35), 0.0, true],
	["mester", Vector3(3.05, 0.0, 3.55), 0.42, false],
	["boltos", Vector3(-3.05, 0.0, 4.10), -0.62, false],
	["nep3", Vector3(-1.62, 0.392, 5.27), 0.0, true],
	["nep4", Vector3(1.10, 0.392, 5.27), 0.0, true],
	["nep6", Vector3(1.75, 0.392, 5.27), 0.0, true],
	["nep7", Vector3(-2.75, 0.0, 5.55), -0.42, false],
]
const NEAR := 22.0                   # so near the square they see it coming

var world: World
var fest: Node3D                     # FestNight
var at := Transform3D()              # the stage
var people := {}                     # who -> Villager
var music: AudioStreamPlayer3D
var _wait: Array = []
var _t := 0.0
var _beat := 0.0
var _say_t := 6.0
var _said := {}
var _seen := false                   # they have seen it coming
var film := false                    # the end is being played: nobody does anything of their own accord

func setup(w: World, f: Node3D, stage: Transform3D) -> void:
	world = w
	fest = f
	at = stage
	_wait = PLACES.duplicate()
	music = AudioStreamPlayer3D.new()
	music.stream = load("res://assets/music/fesztival.ogg")
	if music.stream is AudioStreamOggVorbis:
		(music.stream as AudioStreamOggVorbis).loop = true
	music.unit_size = 6.0
	music.max_distance = 90.0
	music.volume_db = -9.0
	music.bus = &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"
	music.position = at * Vector3(0, 1.4, -0.4)
	music.ready.connect(Game.swell.bind(music))
	add_child(music)

func _seat(q: Array) -> void:
	var v := Villager.make(String(q[0]))
	add_child(v)
	var p: Vector3 = at * (q[1] as Vector3)
	if (q[1] as Vector3).y < 0.1:
		p.y = world.ground_y(p.x, p.z)
	elif bool(q[3]):
		p.y = world.ground_y(p.x, p.z) + (q[1] as Vector3).y
	if bool(q[3]):
		v.seat(p, float(q[2]))
	else:
		v.stand(p, float(q[2]))
	v.speech.bare_voice = film
	people[String(q[0])] = v

func one(id: String) -> Villager:
	return people.get(id)

## Everybody at once (the end begins before all of them have come).
func hurry() -> void:
	while not _wait.is_empty():
		_seat(_wait.pop_front())

func applaud(secs: float) -> void:
	for id: String in people:
		if id != "polgi":
			(people[id] as Villager).clap(secs * randf_range(0.8, 1.1))

func cheer(key: String, n: int) -> void:
	var ids: Array = people.keys().filter(func(i: String) -> bool: return i.begins_with("nep"))
	ids.shuffle()
	for i in mini(n, ids.size()):
		var v: Villager = people[ids[i]]
		get_tree().create_timer(0.25 + 0.35 * i).timeout.connect(func() -> void:
			if is_instance_valid(v):
				v.say(Game.t("%s_%d" % [key, i % 3 + 1])))

func _line(kind: String, n: int) -> String:
	var i := int(_said.get(kind, randi() % n))
	_said[kind] = i + 1
	return Game.t("%s_%d" % [kind, i % n + 1])

func _process(dt: float) -> void:
	_t += dt
	if not _wait.is_empty() and Engine.get_process_frames() % 3 == 0:
		_seat(_wait.pop_front())
	_beat -= dt
	if _beat > 0.0:
		return
	_beat = 0.25
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var far := cam.global_position.distance_to(at.origin)
	for id: String in people:
		var v: Villager = people[id]
		v.rig.visible = far < 60.0
	if film or not fest.on:
		return
	# somebody brings it
	var p: Vector3 = fest.at
	var d := INF if p == Vector3.INF or fest.by == 0 else Vector2(p.x - at.origin.x, p.z - at.origin.z).length()
	if d < NEAR:
		if not _seen:
			_seen = true
			applaud(7.0)
			var polgi := one("polgi")
			if polgi:
				polgi.say(Game.t("polgi_come"))
				polgi.rig.play("wave", 0.2)
			cheer("nep_eljen", 3)
			_say_t = 14.0
			for id: String in people:
				if not (people[id] as Villager).rig.arms.sit and id != "polgi":
					(people[id] as Villager).rig.play("wave", 0.2)
	elif d > NEAR + 14.0:
		_seen = false
	# and while they wait
	_say_t -= 0.25
	if _say_t <= 0.0 and far < 15.0:
		_say_t = randf_range(9.0, 15.0)
		var who: String = ["polgi", "nep", "nep", "vegh", "mester", "boltos"][randi() % 6]
		if who == "nep":
			who = "nep%d" % (1 + randi() % 7)
		var v := one(who)
		if v:
			for id: String in people:
				(people[id] as Villager).speech.hush()
			v.say(_line("nep_var", 6) if who.begins_with("nep") else _line(who + "_fest", 2))
