class_name ValleyHomes
extends Node3D
## The village's houses, inside and out: one can walk into every one of them, and in every one of them
## somebody lives. A house is a hollow shell (tools/blender/falu.py) whose rooms, furniture (butor.py) and
## people are only drawn while its door stands open or we are in it.
##
## Doors are opened with E (id "door:<house>"; the host says so, see main.gd); whoever lives there is
## spoken to with E (id "res:<house>", see errands.gd).

const FALU := Gear.FALU
const BUTOR := Gear.BUTOR
const VIDEK := Gear.VIDEK

## The houses: model (a the farmhouse, b the bungalow, both with a porch; c the old farmhouse, d the depot, e the
## fisherman's shack; m the mill), the colour of its boards, of the walls inside and of the furniture, who lives
## there, the colour of shutters and door, and of the roof.
const HOMES := {
	"haz1": ["a", Color(0.95, 0.94, 0.90), Color(0.90, 0.80, 0.58), Color(0.38, 0.52, 0.60), "nep1", Color(0.13, 0.24, 0.18), Color(0.33, 0.34, 0.36)],
	"haz2": ["b", Color(0.55, 0.62, 0.48), Color(0.86, 0.72, 0.62), Color(0.80, 0.68, 0.46), "nep5", Color(0.42, 0.16, 0.13), Color(0.40, 0.31, 0.25)],
	"haz3": ["c", Color(0.86, 0.85, 0.80), Color(0.70, 0.78, 0.68), Color(0.62, 0.56, 0.44), "lako3", Color(0.40, 0.47, 0.45), Color(0.62, 0.60, 0.57)],
	"haz4": ["a", Color(0.93, 0.84, 0.60), Color(0.88, 0.74, 0.70), Color(0.62, 0.30, 0.26), "boltos", Color(0.14, 0.19, 0.28), Color(0.30, 0.31, 0.33)],
	"haz5": ["b", Color(0.80, 0.66, 0.45), Color(0.72, 0.80, 0.80), Color(0.36, 0.48, 0.38), "nep3", Color(0.16, 0.29, 0.21), Color(0.28, 0.36, 0.30)],
	"haz6": ["c", Color(0.55, 0.22, 0.17), Color(0.88, 0.82, 0.68), Color(0.68, 0.54, 0.30), "nep7", Color(0.85, 0.80, 0.66), Color(0.58, 0.58, 0.57)],
	"haz7": ["c", Color(0.68, 0.80, 0.72), Color(0.78, 0.76, 0.70), Color(0.34, 0.46, 0.54), "nep4", Color(0.16, 0.34, 0.36), Color(0.62, 0.58, 0.54)],
	"haz8": ["a", Color(0.62, 0.72, 0.78), Color(0.90, 0.80, 0.80), Color(0.72, 0.48, 0.50), "lako8", Color(0.54, 0.16, 0.13), Color(0.38, 0.30, 0.25)],
	"haz9": ["b", Color(0.42, 0.52, 0.60), Color(0.94, 0.90, 0.80), Color(0.34, 0.54, 0.50), "lako9", Color(0.78, 0.56, 0.22), Color(0.31, 0.32, 0.34)],
	"haz10": ["c", Color(0.90, 0.72, 0.52), Color(0.74, 0.76, 0.62), Color(0.40, 0.46, 0.30), "lako10", Color(0.27, 0.36, 0.24), Color(0.56, 0.50, 0.46)],
	"allomas": ["d", Color(0.88, 0.72, 0.42), Color(0.80, 0.76, 0.60), Color(0.30, 0.42, 0.36), "bakter", Color(0.22, 0.34, 0.27), Color(0.42, 0.27, 0.22)],
	"halaszhaz": ["e", Color(1.0, 1.0, 1.0), Color(0.74, 0.82, 0.84), Color(0.32, 0.46, 0.56), "halasz", Color(0.20, 0.42, 0.56), Color(1.0, 1.0, 1.0)],
	"malom": ["m", Color(0.46, 0.15, 0.11), Color(0.90, 0.87, 0.80), Color(0.60, 0.48, 0.33), "nep6", Color(0.20, 0.27, 0.22), Color(1.0, 1.0, 1.0)],
}
const FLOOR_P := 0.24                    # how high the floor is behind a porch, and without one
const FLOOR_C := 0.20
const UP := 1.50                         # how much higher the mill is
const OPEN := 1.62                       # how far a door swings in
const WALL_H := 3.4

## Where things stand: [x, z, yaw] on the floor; w: against the wall of the store room, looking at -x.
const W := -PI / 2
const E := PI / 2
const SLOTS_P := {
	"agy": [-3.84, -2.46, 0.0], "falvedo": [-3.84, -2.46, 0.0], "szekreny": [-2.70, 0.62, W], "tulipanos": [-4.66, 0.02, E],
	"kepek_szoba": [-4.66, -0.68, E], "szonyeg_a": [-3.75, -0.80, 0.0],
	"fuggony_a": [[-4.66, -1.42, E], [-4.66, 0.06, E], [-3.55, 1.11, PI], [0.35, 1.11, PI]],
	"sparhelt": [1.62, -0.78, W], "fakosar": [1.40, -0.10, 0.4], "kredenc": [0.25, -2.46, 0.0], "mosdo": [-1.25, -2.46, 0.0],
	"asztal": [-0.42, -0.80, 0.0], "terito": [-0.42, -0.80, 0.0], "teriteken": [-0.42, -0.80, 0.0],
	"szek": [[-0.66, -0.28, PI + 0.12], [-0.16, -1.36, -0.15], [-1.22, -0.80, E - 0.1]],
	"fogas": [-0.78, 1.11, PI], "ora_ingas": [1.62, 0.46, W], "kepek_konyha": [-2.54, -1.72, E], "polc": [1.16, 1.11, PI], "lampa": [-0.42, -0.62, 0.0],
	"nep": [0.62, 0.02, 1.75], "szonyeg_b": [-1.55, 0.42, E],
}
const SLOTS_C := {
	"agy": [-3.80, -2.46, 0.0], "falvedo": [-3.80, -2.46, 0.0], "szekreny": [-2.60, -1.06, W], "tulipanos": [-4.66, 0.80, E],
	"kepek_szoba": [-4.66, 0.0, E], "szonyeg_a": [-3.70, 0.35, 0.0],
	"fuggony_a": [[-4.66, -0.80, E], [-4.66, 0.80, E], [-3.0, 2.46, PI], [1.75, 2.46, PI]],
	"sparhelt": [1.20, -2.46, 0.0], "fakosar": [1.84, -2.20, 0.4], "kredenc": [-0.15, -2.46, 0.0], "mosdo": [-1.28, -2.46, 0.0],
	"asztal": [0.45, -0.38, 0.0], "terito": [0.45, -0.38, 0.0], "teriteken": [0.45, -0.38, 0.0],
	"szek": [[0.18, 0.15, PI + 0.12], [0.72, -0.94, -0.15], [-0.36, -0.38, E - 0.1]],
	"fogas": [0.68, 2.46, PI], "ora_ingas": [2.95, 0.86, W], "kepek_konyha": [-2.51, -1.40, E], "polc": [2.95, -1.90, W], "lampa": [0.45, -0.30, 0.0],
	"nep": [1.62, 0.62, 1.0], "szonyeg_b": [-0.55, 1.62, E],
}
## What everybody has, and what each has besides (or has not, or has elsewhere).
const ALL := ["agy", "falvedo", "szekreny", "tulipanos", "kepek_szoba", "szonyeg_a", "szonyeg_b", "fuggony_a", "sparhelt", "fakosar", "kredenc", "mosdo", "asztal", "terito", "teriteken", "szek", "fogas", "ora_ingas", "kepek_konyha", "polc", "lampa"]
const OWN := {
	"haz1": {"mezes": [0.35, 1.11, PI], "polc": null, "fogas": [-0.86, 1.11, PI]},
	"haz2": {"festo": [0.42, 0.66, -2.3], "falvedo": null, "kep_plakat": [-3.84, -2.46, 0.0], "tulipanos": null, "terito": null, "fuggony": "b", "polc": null, "ora_ingas": null, "ora_kerek": [1.62, 0.46, W]},
	"haz3": {"teve": [1.75, 2.46, PI], "karosszek": [1.70, 1.12, 0.0], "fogas": [0.62, 2.46, PI], "kepek_konyha": null, "ora_ingas": null, "ora_kerek": [2.95, 0.80, W], "nep": [1.70, 1.12, PI, "ul"], "fuzer": [-2.51, -1.40, E]},
	"haz4": {"fuzer": [-2.54, 0.55, E], "pad_belso": [0.38, 1.11, PI], "fuggony": "b", "polc": null, "kepek_konyha": [-2.54, -1.72, E]},
	"haz5": {"konyvespolc": [1.62, 0.38, W], "iroasztal": [0.30, 1.11, PI], "kep_iskola": [-2.54, -1.72, E], "kepek_konyha": null, "ora_ingas": null, "polc": null, "fuggony": "b", "nep": [0.50, 0.10, 1.75]},
	"haz6": {"harangok": [2.95, -0.60, W], "polc": null, "pad_belso": [1.75, 2.46, PI]},
	"haz7": {"muhely": [1.88, 2.46, PI], "terito": null, "falvedo": null, "kep_plakat": [-3.80, -2.46, 0.0], "ora_ingas": null, "ora_kerek": [2.95, 0.80, W], "mosdo": [-1.28, -2.46, 0.0], "fuggony": "b", "fogas": [0.55, 2.46, PI]},
	"haz8": {"varrogep": [0.35, 1.11, PI], "nep": [0.80, 0.02, 1.75]},
	"haz9": {"kemence": [1.62, -0.98, W], "sparhelt": null, "fakosar": [1.38, 0.30, 0.4], "rokka": [0.38, 0.72, 0.5], "asztal": [-0.72, -0.80, 0.0], "terito": [-0.72, -0.80, 0.0], "teriteken": [-0.72, -0.80, 0.0], "lampa": [-0.72, -0.62, 0.0],
		"szek": [[-0.96, -0.28, PI + 0.12], [-0.46, -1.36, -0.15], [-1.52, -0.80, E - 0.1]], "kredenc": [-0.10, -2.46, 0.0], "polc": null, "fuzer": [-2.54, -1.72, E], "kepek_konyha": null, "ora_ingas": null, "nep": [0.28, -0.02, 1.75]},
	"haz10": {"vadasz": [2.95, -0.62, W], "polc": null, "falvedo": null, "fogas": null, "terito": null, "pad_belso": [1.75, 2.46, PI]},
	"allomas": {"allomasi": [2.95, -0.50, W], "polc": null, "falvedo": null, "terito": null, "ora_ingas": null, "tulipanos": null, "pad_belso": [1.75, 2.46, PI], "kep_plakat": [-3.80, -2.46, 0.0], "fuggony": "b"},
	"halaszhaz": {"halo": [2.95, -0.62, W], "polc": null, "ora_ingas": null, "terito": null, "fuggony": "b", "fuzer": [-2.51, -1.40, E], "kepek_konyha": null, "pad_belso": [1.75, 2.46, PI]},
	"malom": {"malomko": [2.95, -1.18, W], "lisztes": [1.62, 2.46, PI], "polc": null, "ora_ingas": null, "mosdo": null, "terito": null, "sparhelt": [0.42, -2.46, 0.0], "fakosar": [1.02, -2.20, 0.4], "kredenc": [-0.98, -2.46, 0.0],
		"asztal": [-0.62, -0.38, 0.0], "teriteken": [-0.62, -0.38, 0.0], "szek": [[-0.86, 0.15, PI + 0.12], [-0.36, -0.94, -0.15]], "lampa": [-0.62, -0.30, 0.0], "fogas": [0.55, 2.46, PI], "szonyeg_b": null, "nep": [0.72, 0.62, 1.0]},
}
## What one bumps into: [half width, depth, height], the back at the wall; r: round.
const SOLID := {
	"agy": [0.80, 0.80, 0.8], "szekreny": [0.44, 0.42, 1.5], "tulipanos": [0.44, 0.41, 0.5], "sparhelt": [0.44, 0.52, 1.0], "kredenc": [0.49, 0.40, 1.4],
	"mosdo": [0.21, 0.38, 1.0], "pad_belso": [0.60, 0.37, 0.7], "kemence": [0.56, 0.88, 1.8], "teve": [0.34, 0.38, 0.8], "konyvespolc": [0.41, 0.24, 1.4], "iroasztal": [0.50, 0.51, 0.9],
	"mezes": [0.62, 0.46, 0.9], "varrogep": [0.37, 0.40, 0.8], "muhely": [0.54, 0.46, 0.7], "allomasi": [0.50, 0.47, 0.9], "malomko": [0.72, 1.36, 1.4], "lisztes": [0.66, 0.50, 0.6],
}
const RAIL := 0.028                      # how far the boards round the rooms stand out: what is as high as they are keeps clear of them
const ROUND := {"szek": 0.17, "fakosar": 0.17, "rokka": 0.26, "festo": 0.30, "karosszek": 0.36}
const CURTAIN := {"p": [0.0, 0.0, 0.05, 0.05], "c": [0.04, 0.04, 0.04, 0.04]}      # how much higher each window is than the first of all

var t: ValleyThings
var w: WorldValley
var homes := {}                          # id -> what there is of it, see _one
var _look := 0.0
var _time := 0.0

func _init(things: ValleyThings) -> void:
	t = things
	w = things.w
	name = "Homes"

const FLAGS := ["haz2", "haz5", "haz8"]      # who has put out a flag

static func porch(kind: String) -> bool:
	return kind == "a" or kind == "b"

func build() -> void:
	for id: String in HOMES:
		_one(id)

## The part of the rooms somebody can walk in, in the house's own space.
static func inner(kind: String) -> AABB:
	if porch(kind):
		return AABB(Vector3(-4.9, -0.2, -2.7), Vector3(6.6, 2.5, 4.05))
	return AABB(Vector3(-4.9, -0.2, -2.7), Vector3(7.95, 2.5, 5.4))

func _one(id: String) -> void:
	var d: Array = HOMES[id]
	var kind: String = d[0]
	var xf := t.home(id)
	var p := porch(kind)
	var fy := FLOOR_P if p else FLOOR_C
	var lights := _shell(id, kind, xf, d)
	# the hollow walls: back, street gable, the store room for a block, the front on both sides of the door, the partition
	var front := 1.35 if p else 2.70
	var store := 1.62 if p else 2.95
	var dx := -1.75 if p else -0.55
	var deep := front + 2.70
	var zm := (front - 2.70) * 0.5
	w.solid_box(Vector2((xf * Vector3(0, 0, zm)).x, (xf * Vector3(0, 0, zm)).z), Vector2(4.95, deep * 0.5 + 0.03), xf.basis.get_euler().y)
	var wall := func(x0: float, x1: float, z0: float, z1: float) -> void:
		t.solid(xf, Vector3((x0 + x1) * 0.5, WALL_H * 0.5 - 0.2, (z0 + z1) * 0.5), Vector3(x1 - x0, WALL_H, z1 - z0), 0.0, false)
	wall.call(-4.92, 4.92, -2.74, -2.46)
	wall.call(-4.94, -4.66, -2.7, front)
	wall.call(store, 4.94, -2.7, front)
	wall.call(-4.92, dx - 0.38, front - 0.24, front + 0.02)
	wall.call(dx + 0.38, store + 0.1, front - 0.24, front + 0.02)
	var thin := Vector2(-2.70, -2.54) if p else Vector2(-2.60, -2.51)
	var way := Vector2(-0.98, -0.18) if p else Vector2(-0.42, 0.38)
	wall.call(thin.x, thin.y, -2.5, way.x)
	wall.call(thin.x, thin.y, way.y, front - 0.2)
	w.deck(xf, Vector2((store - 4.9) * 0.5, zm), Vector2((store + 4.9) * 0.5, deep * 0.5), fy, true)
	if id in FLAGS:
		t.porch_flag(xf, Vector3(2.45, 1.78, 2.665))
	# the door
	var hinge := Vector3(dx - 0.38 + 0.066, fy, front - 0.124)
	var leaf := t.put("haz_ajto", FALU, xf * Transform3D(Basis(), hinge), 70.0, false)
	ValleyThings.paint(leaf, d[5])
	var body := t.solid(xf, Vector3(dx, 1.1, front - 0.10), Vector3(0.80, 2.2, 0.16), 0.0, false)
	# what is only drawn when one can see it
	var room := Node3D.new()
	room.name = id
	room.transform = xf * Transform3D(Basis(), Vector3(0, fy, 0))
	room.visible = false
	add_child(room)
	var it := {"id": "door:" + id, "pos": xf * Vector3(dx, fy + 1.0, front - 0.05), "r": 0.7, "prompt": "use_door_open"}
	w.interactables.append(it)
	# walls, slopes and the door hide what is behind them
	var up := UP if kind == "m" else 0.0
	var top := 2.10 + up
	var deep_in := 1.23 if p else 2.60                       # (behind a porch the rooms are not as deep as the roof)
	var sheet := Blinds.new().roof(-5.0, 5.0, 2.95, 1.85 + up, 4.36 + up, INF, 4.80, -0.35, deep_in).gable(-4.80, 2.95, 1.85 + up, 4.36 + up, top, deep_in)
	# all but the windows of the rooms, whoever is inside looks out of them (hazak.py: opening)
	var win := func(from: float, mid: float, wide: float, sill: float, high: float) -> Array:
		return [mid - wide * 0.5 - from, mid + wide * 0.5 - from, sill, sill + high]
	var sill := 0.91 if p else 0.86
	sheet.pierced(Vector2(-4.80, -2.60), Vector2(-4.80, deep_in), -0.35, top, [win.call(-2.60, -1.42 if p else -0.80, 0.68, 0.84, 0.90), win.call(-2.60, 0.06 if p else 0.80, 0.68, 0.84, 0.90)])
	sheet.pierced(Vector2(-4.80, -2.60), Vector2(4.80, -2.60), -0.35, top, [win.call(-4.80, -2.2, 0.52, 0.96, 0.62)] + ([] if p else [win.call(-4.80, 2.6, 0.52, 0.96, 0.62)]))
	if p:
		sheet.wall(Vector2(4.80, -2.60), Vector2(4.80, -1.23), -0.35, top)
	sheet.pierced(Vector2(-4.80, front - 0.11), Vector2(dx - 0.42, front - 0.11), 0.1, top, [win.call(-4.80, -3.55 if p else -3.0, 0.68, sill - 0.02, 0.90)])
	sheet.pierced(Vector2(dx + 0.42, front - 0.11), Vector2(4.80, front - 0.11), 0.1, top, [win.call(dx + 0.42, 0.35 if p else 1.75, 0.68, sill - 0.02, 0.90)])
	sheet.wall(Vector2(dx - 0.42, front - 0.11), Vector2(dx + 0.42, front - 0.11), 2.12, 2.14 + up)
	sheet.put(t, xf)
	var shut := Blinds.new().wall(Vector2(dx - 0.42, front - 0.15), Vector2(dx + 0.42, front - 0.15), 0.1, 1.75).put(t, xf)
	homes[id] = {"kind": kind, "shut": shut, "xf": xf, "inv": xf.affine_inverse(), "leaf": leaf, "yaw": xf.basis.get_euler().y, "body": body, "room": room, "open": false, "k": 0.0, "it": it,
		"door": xf * Vector3(dx, fy, front - 0.1), "in": inner(kind), "furnished": false, "who": null, "lights": lights, "swing": null, "tv": null}

## The house from outside: walls, roof, panes, the porch, the light that falls out of its windows.
func _shell(id: String, kind: String, xf: Transform3D, d: Array) -> Array:
	var src := VIDEK if kind == "m" else FALU
	var stem := "malom" if kind == "m" else "haz_" + kind
	if kind == "m":
		t.put("malom_teto", src, xf, 0.0, false)
	else:
		t.put("haz_teto", src, xf, 0.0, false)
		var skin := t.put({"c": "haz_teto_bado", "e": "haz_nad"}.get(kind, "haz_teto_szin"), src, xf, 0.0, false)
		if kind != "e":
			ValleyThings.paint(skin, d[6])
		# a gutter along each side (the depot's front has the roof over its platform there)
		for back in 2:
			if back == 1 or kind != "d":
				t.put("haz_csatorna", src, xf * Transform3D(Basis(Vector3.UP, PI * back), Vector3.ZERO), 60.0, false)
	t.put(stem, src, xf, 0.0, false)
	var boards := t.put(stem + "_szin", src, xf, 0.0, false)
	if kind != "e":
		ValleyThings.paint(boards, d[1])
	ValleyThings.paint(t.put(stem + "_disz", src, xf, 110.0, false), d[5])
	var pane := t.put(stem + "_uveg", src, xf, 0.0, false)
	pane.set_instance_shader_parameter("lit", 1.0)
	var p := porch(kind)
	var up := UP if kind == "m" else 0.0
	t._shade(xf, -4.86, 4.86, 1.31 if p else 2.66, 2.1 + up, Vector2(0.30, 0.38), 1.86 + up, 4.5 + up)
	w.shelter(xf.origin, Vector3(10.4, 3.4 + up, 6.2), xf.basis.get_euler().y)
	var lights: Array = []
	if p:
		# the eaves' shadow over the porch
		t._shade(xf, -4.86, 4.86, 2.66, 0.2, Vector2(0.30, 0.38), 1.86, 4.5)
		# the porch: its floor, a step in front and one at the street end, its corner posts, the balustrades
		w.deck(xf, Vector2(0.0, 2.04), Vector2(4.9, 0.70), 0.245, true)
		w.deck(xf, Vector2(-1.22, 2.94), Vector2(0.58, 0.18), 0.125, true)
		w.deck(xf, Vector2(-5.10, 1.98), Vector2(0.18, 0.46), 0.125, true)
		for s: float in [-1.0, 1.0]:
			t.solid(xf, Vector3(s * 4.78, 1.2, 2.58), Vector3(0.26, 2.4, 0.30))
		t.solid(xf, Vector3(4.82, 0.7, 1.92), Vector3(0.16, 1.3, 1.18))
		t.solid(xf, Vector3(-3.66, 0.7, 2.60), Vector3(2.42, 1.3, 0.16))
		t.solid(xf, Vector3(2.40, 0.7, 2.60), Vector3(4.80, 1.3, 0.16))
		lights.append(t.glow(xf * Vector3(0.35, 1.35, 1.95), 0.35, 4.0))
		lights.append(t.glow(xf * Vector3(-5.6, 1.3, -0.7), 0.30, 3.6))
		# somebody waters these
		t.put("muskatli", FALU, xf * Transform3D(Basis(), Vector3(-2.62, 0.245, 1.53)), 34.0, false)
		t.put("pad", FALU, xf * Transform3D(Basis(), Vector3(1.55, 0.245, 1.62)), 50.0, false)
		t.put("tejeskanna", FALU, xf * Transform3D(Basis(Vector3.UP, 0.7), Vector3(3.85, 0.245, 1.62)), 50.0, false)
	else:
		w.deck(xf, Vector2(-0.55, 2.94), Vector2(0.55, 0.23), 0.18)
		lights.append(t.glow(xf * Vector3(1.75, 1.35, 3.35), 0.35, 4.0))
		lights.append(t.glow(xf * Vector3(-5.6, 1.3, -0.8), 0.30, 3.6))
	if kind == "d":
		# the roof over the platform on its four posts
		t._awning(xf, -4.95, 4.95, Vector2(3.0, 1.86), Vector2(5.15, 1.68))
		w.shelter(xf * Vector3(0, 0, 4.1), Vector3(9.9, 1.8, 2.2), xf.basis.get_euler().y)
		for x: float in [-4.55, -1.62, 1.62, 4.55]:
			t.post(xf, Vector3(x, 0, 4.83), 0.10, 1.8)
	if id == "haz3":
		t._tv = lights
	t._homes[id] = [pane, lights, t._smoke(xf * Vector3(1.15, ValleyThings.ROOF + up - 0.05, -0.42))]
	return lights

# --- what stands in it --------------------------------------------------------------------------------

## Everything that belongs in this house: name -> where, after what is its own has replaced what everybody has.
static func plan(id: String) -> Dictionary:
	var p := porch(HOMES[id][0])
	var slots: Dictionary = SLOTS_P if p else SLOTS_C
	var own: Dictionary = OWN.get(id, {})
	var out := {}
	for n: String in ALL:
		out[n] = slots[n]
	for n: String in own:
		if n in ["fuggony", "nep"]:
			continue
		if own[n] == null:
			out.erase(n)
		else:
			out[n] = own[n]
	return out

## Furnishes a house the first time somebody comes near it.
func _furnish(id: String) -> void:
	var h: Dictionary = homes[id]
	if h.furnished:
		return
	h.furnished = true
	var d: Array = HOMES[id]
	var room: Node3D = h.room
	var p := porch(h.kind)
	var fy := FLOOR_P if p else FLOOR_C
	var back := Transform3D(Basis(), Vector3(0, -fy, 0))      # the rooms are modelled in the house's own space
	for n: String in ["haz_bent_p", "haz_bent_p_szin"] if p else ["haz_bent_c", "haz_bent_c_szin"]:
		var m := _part(n, FALU, back, room)
		if n.ends_with("_szin"):
			ValleyThings.paint(m, d[2])
	var own: Dictionary = OWN.get(id, {})
	var all := plan(id)
	for n: String in all:
		var at: Array = all[n]
		if at[0] is Array:
			for i in at.size():
				_thing(id, n, at[i], i)
		else:
			_thing(id, n, at, 0)
	# the lamp over the table, the fire's glow
	var l: Array = all.lampa
	var lamp := _light(room, Vector3(l[0], 1.36, l[1]), 1.05, 4.6, ValleyThings.LAMP)
	lamp.omni_attenuation = 0.9
	_light(room, Vector3(-3.72, 1.30, -0.35), 0.40, 3.0, ValleyThings.ROOM)
	if all.has("sparhelt"):
		var s: Array = all.sparhelt
		_light(room, Vector3(s[0], 0.35, s[1]) + Basis(Vector3.UP, s[2]) * Vector3(-0.2, 0, 0.75), 0.30, 1.5, Color(1.0, 0.42, 0.14))
	elif all.has("kemence"):
		var s: Array = all.kemence
		_light(room, Vector3(s[0], 0.55, s[1]) + Basis(Vector3.UP, s[2]) * Vector3(0, 0, 1.05), 0.45, 1.9, Color(1.0, 0.42, 0.14))
	# and whoever lives here
	var q: Array = own.get("nep", (SLOTS_P if p else SLOTS_C).nep)
	var v := Villager.make(d[4])
	room.add_child(v)
	if q.size() > 3:
		v.armchair(Vector3(q[0], 0.0, q[1]), q[2])
	else:
		v.stand(Vector3(q[0], 0.0, q[1]), q[2])
		t.solid(room.global_transform, Vector3(q[0], 0.7, q[1]), Vector3(0.36, 1.4, 0.36), 0.0, false)
	h.who = v
	h.res = {"id": "res:" + id, "pos": room.global_transform * Vector3(q[0], 0.98, q[1]), "r": 0.8, "prompt": "use_talk", "arg": "who_" + String(d[4]), "off": true}
	w.interactables.append(h.res)

func _light(room: Node3D, at: Vector3, energy: float, reach: float, col: Color) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.light_color = col
	l.shadow_enabled = false
	room.add_child(l)
	return l

func _part(n: String, glb: String, at: Transform3D, room: Node3D) -> MeshInstance3D:
	var m := Gear.part(n, Vector3.ZERO, glb)
	m.transform = at
	Konnyu.no_shadow(m)
	room.add_child(m)
	return m

func _thing(id: String, n: String, at: Array, i: int) -> void:
	var h: Dictionary = homes[id]
	var d: Array = HOMES[id]
	var room: Node3D = h.room
	var x := Transform3D(Basis(Vector3.UP, at[2]), Vector3(at[0], 0, at[1]))
	if SOLID.has(n) and n != "malomko":
		x.origin += x.basis.z * RAIL
	var glb := VIDEK if n == "malomko" else BUTOR
	var part := n
	if n == "fuggony_a":
		# every window has its own height
		part = "fuggony_" + String((OWN.get(id, {}) as Dictionary).get("fuggony", "a"))
		x.origin.y = float((CURTAIN.p if porch(h.kind) else CURTAIN.c)[i])
	elif n == "lampa":
		part = "lampa_zomanc" if id in ["haz7", "allomas", "malom", "halaszhaz", "haz10"] else "lampa_szoknya"
		_part("lampa_korte", BUTOR, x, room)
	elif n == "ora_ingas":
		h.swing = _part("ora_inga", BUTOR, x * Transform3D(Basis(), Vector3(0, 1.24, 0.096)), room)
	elif n in ["sparhelt", "kemence"]:
		_part(n + "_parazs", BUTOR, x, room)
	elif n == "mezes":
		_part("mezes_uveg", BUTOR, x, room)
	elif n == "teve":
		_part("teve_kep", BUTOR, x, room)
		h.tv = _light(room, x * Vector3(-0.07, 0.62, 0.75), 0.5, 2.4, Color(0.62, 0.74, 1.0))
	var m := _part(part, glb, x, room)
	_dye(m, d[3])
	if SOLID.has(n):
		var s: Array = SOLID[n]
		t.solid(room.global_transform * x, Vector3(0, s[2] * 0.5, s[1] * 0.5), Vector3(s[0] * 2.0, s[2], s[1]), 0.0, false)
	elif n == "asztal":
		t.solid(room.global_transform * x, Vector3(0, 0.35, 0), Vector3(1.08, 0.7, 0.64), 0.0, false)
	elif ROUND.has(n):
		MeshLib.static_cyl(t, ROUND[n], 1.0, room.global_transform * x * Vector3(0, 0.5, 0))

static var _dyed := {}
## The painted wood of the furniture takes the colour of the house.
static func _dye(mi: MeshInstance3D, c: Color) -> void:
	var white := Gear.mat("deszka", true)
	for n in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(n) != white:
			continue
		var key := c.to_html()
		if not _dyed.has(key):
			var m := white.duplicate() as ShaderMaterial
			var a: Color = (m.get_shader_parameter("tint") as Color).srgb_to_linear()
			var l := c.srgb_to_linear()
			m.set_shader_parameter("tint", Color(a.r * l.r, a.g * l.g, a.b * l.b).linear_to_srgb())
			_dyed[key] = m
		mi.set_surface_override_material(n, _dyed[key])

# --- doors ---------------------------------------------------------------------------------------------

func is_open(id: String) -> bool:
	return homes.has(id) and bool(homes[id].open)

## Everybody's machine: the door of this house is open from now on, or shut.
func set_door(id: String, on: bool, loud := true) -> void:
	if not homes.has(id) or bool(homes[id].open) == on:
		return
	var h: Dictionary = homes[id]
	h.open = on
	h.it.prompt = "use_door_shut" if on else "use_door_open"
	if on:
		_furnish(id)
		h.body.process_mode = Node.PROCESS_MODE_DISABLED
	if loud:
		Game.play_at("gate", h.door + Vector3(0, 1, 0), self, -14.0, 1.5 if on else 1.7)

## Which doors stand open, for somebody who has just come.
func open_doors() -> Array:
	return homes.keys().filter(func(id): return homes[id].open)

## Doors nobody is near any more (host): they fall shut.
func forgotten(people: Array, away := 16.0) -> Array:
	return open_doors().filter(func(id):
		for p: Vector3 in people:
			if p.distance_to(homes[id].door) < away:
				return false
		return true)

## The house somebody is in ("": none).
func inside(p: Vector3) -> String:
	for id: String in homes:
		var h: Dictionary = homes[id]
		if absf(p.x - h.door.x) < 11.0 and absf(p.z - h.door.z) < 11.0 and (h["in"] as AABB).has_point(h.inv * p):
			return id
	return ""

func villager(id: String) -> Villager:
	return homes[id].who if homes.has(id) else null

## Whoever lives in this house is out just now (Nell stands in her shop by day).
func out(id: String) -> bool:
	return id == "haz4" and w.folk != null and w.folk.boltos != null and w.folk.boltos.visible

func _process(dt: float) -> void:
	_time += dt
	_look -= dt
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	var peek := _look <= 0.0
	if peek:
		_look = 0.15
	for id: String in homes:
		var h: Dictionary = homes[id]
		var to := 1.0 if h.open else 0.0
		if h.k != to:
			h.k = move_toward(h.k, to, dt * 1.7)
			(h.leaf as Node3D).rotation.y = h.yaw + OPEN * smoothstep(0.0, 1.0, h.k)
			(h.shut as Node3D).visible = h.k == 0.0
			if h.k == 0.0:
				_shut(h)
		elif to == 0.0 and h.body.process_mode == Node.PROCESS_MODE_DISABLED:
			_shut(h)
		if peek:
			var far := eye.distance_to(h.door)
			if far < 13.0 and not h.furnished:
				_furnish(id)
			var see: bool = h.furnished and ((h.k > 0.0 and far < 45.0) or (h["in"] as AABB).has_point(h.inv * eye))
			if h.room.visible != see:
				h.room.visible = see
			if h.has("res"):
				h.res["off"] = not see or out(id)
				(h.who as Villager).visible = not out(id)
		if h.room.visible:
			if h.swing:
				(h.swing as Node3D).rotation.z = 0.16 * sin(_time * 4.4)
			if h.tv:
				(h.tv as OmniLight3D).light_energy = 0.40 + 0.25 * ValleyThings._hash(floorf(_time * 3.0)) + 0.12 * ValleyThings._hash(floorf(_time * 11.0))

## It only gets solid once we are out of its way.
func _shut(h: Dictionary) -> void:
	for p: Vector3 in w.people:
		if Vector2(p.x - h.door.x, p.z - h.door.z).length() < 0.48:
			return
	h.body.process_mode = Node.PROCESS_MODE_INHERIT
