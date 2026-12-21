extends Object
class_name TrashModels

# 12 grounded, cohesive low-poly scrapyard models with baked UVs & vertex colors.
# Every model's base sits strictly at Y = 0.0 for zero floating on the 3D terrain!

const KIND_NAMES: Array[String] = [
	"Alter Umzugskarton",
	"Schwerer Müllsack",
	"Abgefahrener Autoreifen",
	"Kaputte Waschmaschine",
	"Kaputter Toaster",
	"Steinalter Röhrenmonitor",
	"Klebrige Tastatur",
	"Leerer Pizzakarton (2014)",
	"Verrostetes Ölfass",
	"Holz-Transportkiste",
	"Alte Mikrowelle",
	"Zerdrückte Energy-Dose",
]

const KIND_METALLIC: Array[float] = [0.02, 0.08, 0.12, 0.30, 0.62, 0.14, 0.10, 0.02, 0.55, 0.04, 0.42, 0.68]
const KIND_ROUGHNESS: Array[float] = [0.88, 0.60, 0.85, 0.52, 0.36, 0.68, 0.72, 0.90, 0.58, 0.86, 0.44, 0.32]
const KIND_CENTER_Y: Array[float] = [0.25, 0.26, 0.14, 0.40, 0.18, 0.33, 0.06, 0.06, 0.42, 0.32, 0.19, 0.18]
const KIND_HIT_RADIUS: Array[float] = [0.42, 0.36, 0.36, 0.46, 0.24, 0.38, 0.28, 0.32, 0.38, 0.42, 0.34, 0.19]

static func build_all_meshes() -> Array[ArrayMesh]:
	return [
		_build_cardboard_box(),
		_build_trash_bag(),
		_build_tire(),
		_build_washer(),
		_build_toaster(),
		_build_crt(),
		_build_keyboard(),
		_build_pizza(),
		_build_oil_drum(),
		_build_wooden_crate(),
		_build_microwave(),
		_build_energy_can(),
	]

static func _append_primitive(st: SurfaceTool, mesh: PrimitiveMesh, xform: Transform3D, col: Color) -> void:
	var arrays: Array = mesh.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var norm_basis: Basis = xform.basis.inverse().transposed()

	if indices.size() > 0:
		for i in range(indices.size()):
			var vi: int = indices[i]
			st.set_color(col)
			if uvs.size() > vi:
				st.set_uv(uvs[vi])
			if norms.size() > vi:
				st.set_normal((norm_basis * norms[vi]).normalized())
			st.add_vertex(xform * verts[vi])
	else:
		for i in range(verts.size()):
			st.set_color(col)
			if uvs.size() > i:
				st.set_uv(uvs[i])
			if norms.size() > i:
				st.set_normal((norm_basis * norms[i]).normalized())
			st.add_vertex(xform * verts[i])

static func _finish(st: SurfaceTool) -> ArrayMesh:
	st.index()
	st.generate_tangents()
	return st.commit()

# 0: Cardboard Box with tape & shipping label
static func _build_cardboard_box() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kraft := Color(0.66, 0.48, 0.28)
	var tape := Color(0.46, 0.34, 0.20)
	var label := Color(0.86, 0.82, 0.74)

	var body := BoxMesh.new()
	body.size = Vector3(0.76, 0.50, 0.62)
	_append_primitive(st, body, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.0)), kraft)
	var top_tape := BoxMesh.new()
	top_tape.size = Vector3(0.78, 0.02, 0.11)
	_append_primitive(st, top_tape, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.505, 0.0)), tape)
	var sticker := BoxMesh.new()
	sticker.size = Vector3(0.24, 0.16, 0.015)
	_append_primitive(st, sticker, Transform3D(Basis.IDENTITY, Vector3(0.16, 0.30, 0.315)), label)
	return _finish(st)

# 1: Heavy Tied Garbage Bag
static func _build_trash_bag() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bag_col := Color(0.16, 0.18, 0.22)
	var tie_col := Color(0.80, 0.24, 0.18)

	var sack := SphereMesh.new()
	sack.radius = 0.38
	sack.height = 0.58
	sack.radial_segments = 10
	sack.rings = 6
	_append_primitive(st, sack, Transform3D(Basis.from_scale(Vector3(1.12, 0.85, 1.0)), Vector3(0.0, 0.24, 0.0)), bag_col)
	var tie := CylinderMesh.new()
	tie.top_radius = 0.10
	tie.bottom_radius = 0.13
	tie.height = 0.06
	tie.radial_segments = 8
	_append_primitive(st, tie, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.49, 0.0)), tie_col)
	var knot := CylinderMesh.new()
	knot.top_radius = 0.15
	knot.bottom_radius = 0.07
	knot.height = 0.14
	knot.radial_segments = 7
	_append_primitive(st, knot, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.56, 0.0)), bag_col)
	return _finish(st)

# 2: Worn Tire with rusty rim
static func _build_tire() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rubber := Color(0.13, 0.13, 0.15)
	var rim := Color(0.38, 0.28, 0.22)
	var outer := CylinderMesh.new()
	outer.top_radius = 0.40
	outer.bottom_radius = 0.40
	outer.height = 0.24
	outer.radial_segments = 12
	_append_primitive(st, outer, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.12, 0.0)), rubber)
	var inner := CylinderMesh.new()
	inner.top_radius = 0.22
	inner.bottom_radius = 0.22
	inner.height = 0.26
	inner.radial_segments = 10
	_append_primitive(st, inner, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.12, 0.0)), rim)
	return _finish(st)

# 3: Old Washing Machine (Lost Bitcoin signature prop!)
static func _build_washer() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var enamel := Color(0.74, 0.73, 0.69)
	var panel := Color(0.56, 0.58, 0.62)
	var glass := Color(0.12, 0.19, 0.26)
	var ring := Color(0.84, 0.84, 0.82)
	var knob := Color(0.88, 0.36, 0.14)

	var body := BoxMesh.new()
	body.size = Vector3(0.72, 0.82, 0.66)
	_append_primitive(st, body, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.41, 0.0)), enamel)
	var top_bar := BoxMesh.new()
	top_bar.size = Vector3(0.68, 0.14, 0.05)
	_append_primitive(st, top_bar, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.72, 0.33)), panel)
	var dial := CylinderMesh.new()
	dial.top_radius = 0.04
	dial.bottom_radius = 0.04
	dial.height = 0.04
	dial.radial_segments = 8
	_append_primitive(st, dial, Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0)), Vector3(0.20, 0.72, 0.36)), knob)
	var door_ring := CylinderMesh.new()
	door_ring.top_radius = 0.23
	door_ring.bottom_radius = 0.23
	door_ring.height = 0.05
	door_ring.radial_segments = 12
	_append_primitive(st, door_ring, Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0)), Vector3(0.0, 0.37, 0.34)), ring)
	var door_glass := CylinderMesh.new()
	door_glass.top_radius = 0.17
	door_glass.bottom_radius = 0.17
	door_glass.height = 0.06
	door_glass.radial_segments = 12
	_append_primitive(st, door_glass, Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0.0, 0.0)), Vector3(0.0, 0.37, 0.35)), glass)
	return _finish(st)

# 4: Broken Toaster
static func _build_toaster() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steel := Color(0.68, 0.72, 0.76)
	var dark := Color(0.14, 0.15, 0.17)
	var lever := Color(0.82, 0.24, 0.18)

	var foot := BoxMesh.new()
	foot.size = Vector3(0.46, 0.05, 0.32)
	_append_primitive(st, foot, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.025, 0.0)), dark)
	var body := BoxMesh.new()
	body.size = Vector3(0.42, 0.30, 0.28)
	_append_primitive(st, body, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.20, 0.0)), steel)
	var slot := BoxMesh.new()
	slot.size = Vector3(0.32, 0.025, 0.05)
	_append_primitive(st, slot, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.355, -0.06)), dark)
	_append_primitive(st, slot, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.355, 0.06)), dark)
	var knob := BoxMesh.new()
	knob.size = Vector3(0.06, 0.04, 0.09)
	_append_primitive(st, knob, Transform3D(Basis.IDENTITY, Vector3(0.23, 0.22, 0.0)), lever)
	return _finish(st)

# 5: Retro 90s CRT Monitor
static func _build_crt() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var beige := Color(0.74, 0.70, 0.60)
	var beige_d := Color(0.58, 0.54, 0.45)
	var glass := Color(0.11, 0.16, 0.21)

	var stand := BoxMesh.new()
	stand.size = Vector3(0.38, 0.09, 0.34)
	_append_primitive(st, stand, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.045, 0.0)), beige_d)
	var front := BoxMesh.new()
	front.size = Vector3(0.62, 0.52, 0.32)
	_append_primitive(st, front, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.35, 0.08)), beige)
	var rear := BoxMesh.new()
	rear.size = Vector3(0.42, 0.36, 0.28)
	_append_primitive(st, rear, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.35, -0.18)), beige_d)
	var screen := BoxMesh.new()
	screen.size = Vector3(0.48, 0.36, 0.04)
	_append_primitive(st, screen, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.37, 0.24)), glass)
	return _finish(st)

# 6: Sticky Keyboard
static func _build_keyboard() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var casing := Color(0.76, 0.74, 0.67)
	var keys := Color(0.24, 0.28, 0.34)
	var esc := Color(0.82, 0.24, 0.18)

	var slab := BoxMesh.new()
	slab.size = Vector3(0.66, 0.06, 0.28)
	_append_primitive(st, slab, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.03, 0.0)), casing)
	var keybed := BoxMesh.new()
	keybed.size = Vector3(0.44, 0.035, 0.19)
	_append_primitive(st, keybed, Transform3D(Basis.IDENTITY, Vector3(-0.07, 0.07, 0.01)), keys)
	var num := BoxMesh.new()
	num.size = Vector3(0.13, 0.035, 0.19)
	_append_primitive(st, num, Transform3D(Basis.IDENTITY, Vector3(0.23, 0.07, 0.01)), keys)
	var ek := BoxMesh.new()
	ek.size = Vector3(0.05, 0.04, 0.04)
	_append_primitive(st, ek, Transform3D(Basis.IDENTITY, Vector3(-0.27, 0.075, -0.07)), esc)
	return _finish(st)

# 7: Empty Pizza Box 2014
static func _build_pizza() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box_c := Color(0.70, 0.50, 0.26)
	var grease := Color(0.44, 0.26, 0.11)
	var red_ink := Color(0.74, 0.20, 0.16)

	var box := BoxMesh.new()
	box.size = Vector3(0.58, 0.08, 0.58)
	_append_primitive(st, box, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, 0.0)), box_c)
	var stain := CylinderMesh.new()
	stain.top_radius = 0.18
	stain.bottom_radius = 0.18
	stain.height = 0.015
	stain.radial_segments = 10
	_append_primitive(st, stain, Transform3D(Basis.IDENTITY, Vector3(0.04, 0.082, -0.03)), grease)
	var logo := BoxMesh.new()
	logo.size = Vector3(0.32, 0.012, 0.07)
	_append_primitive(st, logo, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.082, 0.17)), red_ink)
	return _finish(st)

# 8: Rusted Industrial Oil Drum with ribbed hoops
static func _build_oil_drum() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var drum_c := Color(0.64, 0.26, 0.16)
	var band_c := Color(0.84, 0.64, 0.18)
	var cap_c := Color(0.30, 0.24, 0.20)

	var body := CylinderMesh.new()
	body.top_radius = 0.30
	body.bottom_radius = 0.30
	body.height = 0.84
	body.radial_segments = 12
	_append_primitive(st, body, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 0.0)), drum_c)
	var hoop := CylinderMesh.new()
	hoop.top_radius = 0.32
	hoop.bottom_radius = 0.32
	hoop.height = 0.05
	hoop.radial_segments = 12
	for hy in [0.24, 0.60]:
		_append_primitive(st, hoop, Transform3D(Basis.IDENTITY, Vector3(0.0, hy, 0.0)), band_c)
	var rim := CylinderMesh.new()
	rim.top_radius = 0.315
	rim.bottom_radius = 0.315
	rim.height = 0.04
	rim.radial_segments = 12
	_append_primitive(st, rim, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.84, 0.0)), cap_c)
	return _finish(st)

# 9: Slatted Wooden Shipping Crate
static func _build_wooden_crate() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood_in := Color(0.46, 0.31, 0.17)
	var wood_trim := Color(0.64, 0.45, 0.24)

	var core := BoxMesh.new()
	core.size = Vector3(0.68, 0.62, 0.68)
	_append_primitive(st, core, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.31, 0.0)), wood_in)
	var post := BoxMesh.new()
	post.size = Vector3(0.09, 0.66, 0.09)
	for sx in [-0.32, 0.32]:
		for sz in [-0.32, 0.32]:
			_append_primitive(st, post, Transform3D(Basis.IDENTITY, Vector3(sx, 0.33, sz)), wood_trim)
	var rail := BoxMesh.new()
	rail.size = Vector3(0.74, 0.08, 0.74)
	_append_primitive(st, rail, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.05, 0.0)), wood_trim)
	_append_primitive(st, rail, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.61, 0.0)), wood_trim)
	return _finish(st)

# 10: Old Microwave Oven with dark door window & keypad
static func _build_microwave() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shell := Color(0.76, 0.76, 0.74)
	var window := Color(0.10, 0.12, 0.15)
	var keypad := Color(0.24, 0.27, 0.30)
	var led := Color(0.22, 0.88, 0.42)

	var body := BoxMesh.new()
	body.size = Vector3(0.66, 0.38, 0.44)
	_append_primitive(st, body, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.19, 0.0)), shell)
	var win := BoxMesh.new()
	win.size = Vector3(0.40, 0.26, 0.03)
	_append_primitive(st, win, Transform3D(Basis.IDENTITY, Vector3(-0.08, 0.19, 0.22)), window)
	var pad := BoxMesh.new()
	pad.size = Vector3(0.14, 0.28, 0.03)
	_append_primitive(st, pad, Transform3D(Basis.IDENTITY, Vector3(0.23, 0.19, 0.22)), keypad)
	var clk := BoxMesh.new()
	clk.size = Vector3(0.10, 0.04, 0.04)
	_append_primitive(st, clk, Transform3D(Basis.IDENTITY, Vector3(0.23, 0.28, 0.225)), led)
	return _finish(st)

# 11: Crushed Energy Can
static func _build_energy_can() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red := Color(0.84, 0.20, 0.18)
	var gold := Color(0.96, 0.78, 0.16)
	var silver := Color(0.82, 0.85, 0.88)

	var c_basis := Basis.from_scale(Vector3(1.15, 0.90, 0.68))
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.13
	cyl.bottom_radius = 0.14
	cyl.height = 0.36
	cyl.radial_segments = 8
	_append_primitive(st, cyl, Transform3D(c_basis, Vector3(0.0, 0.18, 0.0)), red)
	var stripe := CylinderMesh.new()
	stripe.top_radius = 0.142
	stripe.bottom_radius = 0.142
	stripe.height = 0.10
	stripe.radial_segments = 8
	_append_primitive(st, stripe, Transform3D(c_basis, Vector3(0.0, 0.20, 0.0)), gold)
	var top := CylinderMesh.new()
	top.top_radius = 0.12
	top.bottom_radius = 0.12
	top.height = 0.03
	top.radial_segments = 8
	_append_primitive(st, top, Transform3D(c_basis, Vector3(0.0, 0.35, 0.0)), silver)
	return _finish(st)
