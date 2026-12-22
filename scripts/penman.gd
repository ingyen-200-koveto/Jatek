class_name Penman
## Written by tools/lettering.py: the felt-tip figures in assets/textures/iras.png.
## Sizes are in units of a figure's height; each glyph: its cell's column and row, how far it takes the pen.
const CELLS := Vector2(7, 2)
const CELL := Vector2(1.0000, 1.5385)
const LEFT := 0.1346
const DOWN := 0.3462
const GLYPHS := {
	"0": Vector3(0, 0, 0.887),
	"1": Vector3(1, 0, 0.590),
	"2": Vector3(2, 0, 0.910),
	"3": Vector3(3, 0, 0.866),
	"4": Vector3(4, 0, 0.950),
	"5": Vector3(5, 0, 0.872),
	"6": Vector3(6, 0, 0.840),
	"7": Vector3(0, 1, 0.910),
	"8": Vector3(1, 1, 0.813),
	"9": Vector3(2, 1, 0.820),
	"F": Vector3(3, 1, 0.930),
	"t": Vector3(4, 1, 0.770),
	".": Vector3(5, 1, 0.290),
	",": Vector3(6, 1, 0.310),
}

## The text as a mesh in the xy plane, its first baseline at the origin and centred on it, a figure
## size metres high; a space before "Ft" starts a new line.
static func write(text: String, size: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.0
	var k := 0
	for line in text.replace(" Ft", "\nFt").split("\n"):
		var wide := 0.0
		for ch in line:
			wide += _step(ch)
		var x := -wide * 0.5
		for ch in line:
			if GLYPHS.has(ch):
				var g: Vector3 = GLYPHS[ch]
				# no two figures sit quite level
				var up := 0.035 * sin(k * 2.7 + x * 3.0)
				var a := Vector2(x - LEFT, y + up - DOWN) * size
				var b := a + CELL * size
				var u0 := Vector2(g.x, g.y) / CELLS
				var u1 := Vector2(g.x + 1.0, g.y + 1.0) / CELLS
				for q in [[a.x, a.y, u0.x, u1.y], [a.x, b.y, u0.x, u0.y], [b.x, b.y, u1.x, u0.y], [a.x, a.y, u0.x, u1.y], [b.x, b.y, u1.x, u0.y], [b.x, a.y, u1.x, u1.y]]:
					st.set_normal(Vector3(0, 0, 1))
					st.set_uv(Vector2(q[2], q[3]))
					st.add_vertex(Vector3(q[0], q[1], 0))
			x += _step(ch)
			k += 1
		y -= 1.42
	return st.commit()

## How wide the widest line is, in figure heights.
static func width(text: String) -> float:
	var out := 0.0
	for line in text.replace(" Ft", "
Ft").split("
"):
		var w := 0.0
		for ch in line:
			w += _step(ch)
		out = maxf(out, w)
	return out

static func _step(ch: String) -> float:
	return (GLYPHS[ch] as Vector3).z if GLYPHS.has(ch) else 0.30
