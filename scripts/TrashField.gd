extends Node3D
class_name TrashField

# Rebuilt ZERO-FLOATING 3D Landfill:
# - Continuous sculpted 3D diggable heightfield terrain mesh (54x50 vertices, PBR compacted-trash texture!)
# - ~2,600 detailed 3D scrapyard props (8 MultiMeshInstance3D pools) SNAPPED to the exact terrain
#   surface height and slope normal — NOTHING EVER FLOATS!
# - Carving/vacuuming trash lowers the underlying 3D terrain crater in real time and immediately
#   settles nearby surviving props onto the newly dug slope!
# - Buried USB sticks (~165 decoys + 3 Clues + 1 True Bitcoin USB) sit underground until you
#   carve the heap down to their depth, then pop onto the ground with a metallic glint!

signal trash_smelted_visual(world_pos: Vector3, earned: float)
signal usb_uncovered_alert(usb_pos: Vector3, is_bitcoin: bool)

const FIELD_X_MIN: float = -26.0
const FIELD_X_MAX: float = 26.0
const FIELD_Z_MIN: float = -54.0
const FIELD_Z_MAX: float = -4.2
const CELL_SIZE: float = 2.5

# Terrain heightfield resolution
const TERRAIN_NX: int = 53
const TERRAIN_NZ: int = 51
const PROP_COUNT: int = 12

var _highlight_ring: MeshInstance3D

var _terrain_mesh_inst: MeshInstance3D
var _terrain_heights: PackedFloat32Array = PackedFloat32Array()
var _terrain_initial: PackedFloat32Array = PackedFloat32Array()
var _terrain_dirty: bool = false

var _multimeshes: Array[MultiMeshInstance3D] = []
var _trash_items: Array[Dictionary] = []
var _cell_buckets: Dictionary = {} # Vector2i -> Array[int]

var _usb_nodes_root: Node3D
var _world_usbs: Array[Dictionary] = []

var _flying_root: Node3D
var _flying_props: Array[Dictionary] = []
var _prop_meshes: Array[Mesh] = []
var _prop_mats: Array[StandardMaterial3D] = []

var _usb_body_mesh: BoxMesh
var _usb_tip_mesh: BoxMesh
var _usb_tip_mat: StandardMaterial3D
var _usb_glint_mesh: SphereMesh
var _time: float = 0.0

func _ready() -> void:
	_terrain_mesh_inst = MeshInstance3D.new()
	_terrain_mesh_inst.name = "LandfillTerrain"
	_terrain_mesh_inst.material_override = ProceduralTextures.get_landfill_terrain_material()
	add_child(_terrain_mesh_inst)

	_usb_nodes_root = Node3D.new()
	_usb_nodes_root.name = "WorldUSBs"
	add_child(_usb_nodes_root)

	_flying_root = Node3D.new()
	_flying_root.name = "FlyingTrash"
	add_child(_flying_root)

	# Crisp glowing 3D selection ring around whatever trash or USB the player aims at!
	_highlight_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.44
	tm.outer_radius = 0.54
	tm.rings = 14
	tm.ring_segments = 8
	_highlight_ring.mesh = tm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.82, 0.20, 0.85)
	hmat.emission_enabled = true
	hmat.emission = Color(1.0, 0.72, 0.12)
	hmat.emission_energy_multiplier = 2.0
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_highlight_ring.material_override = hmat
	_highlight_ring.visible = false
	add_child(_highlight_ring)

	_build_prop_archetypes()
	generate_landfill(GameState.map_seed)

func _build_prop_archetypes() -> void:
	_prop_meshes.clear()
	_prop_mats.clear()

	var baked: Array[ArrayMesh] = TrashModels.build_all_meshes()
	for m in baked:
		_prop_meshes.append(m)

	for i in range(PROP_COUNT):
		_prop_mats.append(ProceduralTextures.get_trash_prop_material(TrashModels.KIND_METALLIC[i], TrashModels.KIND_ROUGHNESS[i]))

	# USB mesh resources
	_usb_body_mesh = BoxMesh.new()
	_usb_body_mesh.size = Vector3(0.14, 0.06, 0.32)
	_usb_tip_mesh = BoxMesh.new()
	_usb_tip_mesh.size = Vector3(0.09, 0.038, 0.11)
	_usb_tip_mat = StandardMaterial3D.new()
	_usb_tip_mat.albedo_color = Color(0.86, 0.89, 0.92)
	_usb_tip_mat.metallic = 0.85
	_usb_tip_mat.roughness = 0.22

	_usb_glint_mesh = SphereMesh.new()
	_usb_glint_mesh.radius = 0.09
	_usb_glint_mesh.height = 0.18
	_usb_glint_mesh.radial_segments = 4
	_usb_glint_mesh.rings = 2

func generate_landfill(seed_val: int) -> void:
	for mm in _multimeshes:
		mm.queue_free()
	_multimeshes.clear()
	for child in _usb_nodes_root.get_children():
		child.queue_free()
	for child in _flying_root.get_children():
		child.queue_free()
	_trash_items.clear()
	_cell_buckets.clear()
	_world_usbs.clear()
	_flying_props.clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# 1. Build sculpted continuous 3D landfill mound heightfield!
	_generate_terrain_heightfield(seed_val)
	_rebuild_terrain_mesh()

	# 2. Populate dense grounded surface trash props snapped strictly to terrain height & slope!
	var per_type_indices: Array = []
	for i in range(PROP_COUNT):
		per_type_indices.append([])

	var total_props: int = 4800
	for _k in range(total_props):
		var px: float = rng.randf_range(FIELD_X_MIN + 0.6, FIELD_X_MAX - 0.6)
		var pz: float = rng.randf_range(FIELD_Z_MIN + 0.6, FIELD_Z_MAX - 0.4)
		var sector: int = _get_sector_for_z(pz)
		var prop_type: int = _pick_prop_type(sector, rng)
		var sc_val: float = rng.randf_range(0.88, 1.38)
		var yaw_val: float = rng.randf_range(0.0, TAU)
		var tilt_x: float = rng.randf_range(-0.48, 0.48)
		var tilt_z: float = rng.randf_range(-0.48, 0.48)
		var col: Color = _pick_prop_color(prop_type, sector, rng)
		var base_value: float = _value_for_sector(sector, rng)

		var ground_y: float = _sample_terrain_height(px, pz)
		var surf_n: Vector3 = _sample_terrain_normal(px, pz)
		# Embed base 12cm into the compacted-trash mound so even tilted/tumbled items NEVER float!
		var pos := Vector3(px, ground_y - 0.12, pz)

		var idx: int = _trash_items.size()
		var sub_idx: int = (per_type_indices[prop_type] as Array).size()
		(per_type_indices[prop_type] as Array).append(idx)

		var cell: Vector2i = _pos_to_cell(px, pz)
		var item: Dictionary = {
			"idx": idx,
			"type": prop_type,
			"sub_idx": sub_idx,
			"pos": pos,
			"yaw": yaw_val,
			"tilt_x": tilt_x,
			"tilt_z": tilt_z,
			"normal": surf_n,
			"scale": sc_val,
			"color": col,
			"sector": sector,
			"value": base_value,
			"alive": true,
			"cell": cell,
		}
		_trash_items.append(item)
		if not _cell_buckets.has(cell):
			_cell_buckets[cell] = []
		(_cell_buckets[cell] as Array).append(idx)

	# 3. Build the 8 batched MultiMeshInstance3D pools
	for t in range(PROP_COUNT):
		var indices: Array = per_type_indices[t]
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "TrashPool_%d" % t
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _prop_meshes[t]
		mm.instance_count = indices.size()
		for k in range(indices.size()):
			var it: Dictionary = _trash_items[int(indices[k])]
			mm.set_instance_transform(k, _make_grounded_transform(it))
			mm.set_instance_color(k, it["color"])
		mmi.multimesh = mm
		mmi.material_override = _prop_mats[t]
		add_child(mmi)
		_multimeshes.append(mmi)

	GameState.trash_total = _trash_items.size()
	GameState.trash_remaining = _trash_items.size()

	# 4. Bury decoy USBs, 3 Clue USBs, and THE ONE TRUE BITCOIN USB inside the mounds!
	_spawn_buried_usbs(rng)

func _generate_terrain_heightfield(seed_val: int) -> void:
	_terrain_heights.resize(TERRAIN_NX * TERRAIN_NZ)
	_terrain_initial.resize(TERRAIN_NX * TERRAIN_NZ)
	var ph1: float = float(seed_val % 997) * 0.13
	var ph2: float = float((seed_val / 7) % 883) * 0.17

	for iz in range(TERRAIN_NZ):
		var vz: float = lerpf(FIELD_Z_MAX, FIELD_Z_MIN, float(iz) / float(TERRAIN_NZ - 1))
		var dist_from_pad: float = maxf(0.0, FIELD_Z_MAX - vz)
		# Smooth ramp from concrete edge (Y = 0) up into massive landfill mountains!
		var edge_ramp: float = clampf(dist_from_pad / 3.8, 0.0, 1.0)
		edge_ramp = edge_ramp * edge_ramp * (3.0 - 2.0 * edge_ramp)
		var depth_base: float = 0.45 + (dist_from_pad / 48.0) * 3.1

		for ix in range(TERRAIN_NX):
			var vx: float = lerpf(FIELD_X_MIN, FIELD_X_MAX, float(ix) / float(TERRAIN_NX - 1))
			# Organic multi-octave junkyard hills & ridges
			var h1: float = sin(vx * 0.15 + ph1) * cos(vz * 0.13 + ph2)
			var h2: float = sin(vx * 0.31 - vz * 0.26 + ph2) * 0.55
			var h3: float = cos(vx * 0.62 + vz * 0.58 + ph1) * 0.22
			# Gentle valley/bowl down the center-front so sightlines from the base feel huge
			var side_rise: float = pow(absf(vx) / 26.0, 2.0) * 1.45
			var h: float = (depth_base + side_rise + (h1 + h2 + h3) * (0.65 + dist_from_pad * 0.025)) * edge_ramp
			h = maxf(0.0, h)
			var idx: int = iz * TERRAIN_NX + ix
			_terrain_heights[idx] = h
			_terrain_initial[idx] = h

func _rebuild_terrain_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var step_x: float = (FIELD_X_MAX - FIELD_X_MIN) / float(TERRAIN_NX - 1)
	var step_z: float = (FIELD_Z_MIN - FIELD_Z_MAX) / float(TERRAIN_NZ - 1)

	# Precompute smooth vertex normals & ambient-occlusion-like valley shading
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	verts.resize(TERRAIN_NX * TERRAIN_NZ)
	norms.resize(TERRAIN_NX * TERRAIN_NZ)
	uvs.resize(TERRAIN_NX * TERRAIN_NZ)
	cols.resize(TERRAIN_NX * TERRAIN_NZ)

	for iz in range(TERRAIN_NZ):
		var vz: float = FIELD_Z_MAX + float(iz) * step_z
		for ix in range(TERRAIN_NX):
			var vx: float = FIELD_X_MIN + float(ix) * step_x
			var i: int = iz * TERRAIN_NX + ix
			var h: float = _terrain_heights[i]
			verts[i] = Vector3(vx, h, vz)
			uvs[i] = Vector2(vx * 0.22, vz * 0.22)

			var hl: float = _terrain_heights[iz * TERRAIN_NX + maxi(0, ix - 1)]
			var hr: float = _terrain_heights[iz * TERRAIN_NX + mini(TERRAIN_NX - 1, ix + 1)]
			var hd: float = _terrain_heights[maxi(0, iz - 1) * TERRAIN_NX + ix]
			var hu: float = _terrain_heights[mini(TERRAIN_NZ - 1, iz + 1) * TERRAIN_NX + ix]
			var dx: float = (hr - hl) / (2.0 * step_x)
			var dz: float = (hu - hd) / (2.0 * step_z)
			norms[i] = Vector3(-dx, 1.0, -dz).normalized()

			# Darker earthy shade inside dug craters & valleys, warmer sun-baked crest on ridges!
			var dug_amt: float = clampf((_terrain_initial[i] - h) * 0.45, 0.0, 0.45)
			var crest: float = clampf(h / 5.5, 0.0, 1.0)
			var shade: float = lerpf(0.76, 1.08, crest) - dug_amt * 0.35
			cols[i] = Color(shade, shade * 0.96, shade * 0.90)

	for iz in range(TERRAIN_NZ - 1):
		for ix in range(TERRAIN_NX - 1):
			var i00: int = iz * TERRAIN_NX + ix
			var i10: int = i00 + 1
			var i01: int = (iz + 1) * TERRAIN_NX + ix
			var i11: int = i01 + 1

			# Godot front faces are CLOCKWISE when viewed from above (+Y)!
			# i00=(x,z), i01=(x,z-1), i11=(x+1,z-1), i10=(x+1,z)
			for vi in [i00, i01, i11, i00, i11, i10]:
				st.set_color(cols[vi])
				st.set_uv(uvs[vi])
				st.add_vertex(verts[vi])

	# Add solid vertical edge skirts around all 4 sides down to Y = -0.6 so no gap is ever visible
	var skirt_col := Color(0.28, 0.22, 0.16)
	# Front & back edges (iz = 0 and iz = TERRAIN_NZ - 1)
	for ix in range(TERRAIN_NX - 1):
		var a: Vector3 = verts[ix]
		var b: Vector3 = verts[ix + 1]
		var a_bot := Vector3(a.x, -0.6, a.z)
		var b_bot := Vector3(b.x, -0.6, b.z)
		for vp in [a, b, b_bot, a, b_bot, a_bot]:
			st.set_color(skirt_col)
			st.set_uv(Vector2(vp.x * 0.2, vp.y * 0.2))
			st.add_vertex(vp)
		var back_off: int = (TERRAIN_NZ - 1) * TERRAIN_NX
		var c: Vector3 = verts[back_off + ix]
		var d: Vector3 = verts[back_off + ix + 1]
		var c_bot := Vector3(c.x, -0.6, c.z)
		var d_bot := Vector3(d.x, -0.6, d.z)
		for vp in [d, c, c_bot, d, c_bot, d_bot]:
			st.set_color(skirt_col)
			st.set_uv(Vector2(vp.x * 0.2, vp.y * 0.2))
			st.add_vertex(vp)

	st.generate_normals()
	st.index()
	st.generate_tangents()
	_terrain_mesh_inst.mesh = st.commit()
	_terrain_dirty = false

func _sample_terrain_height(x: float, z: float) -> float:
	if z >= FIELD_Z_MAX:
		return 0.0
	var fx: float = clampf((x - FIELD_X_MIN) / (FIELD_X_MAX - FIELD_X_MIN), 0.0, 1.0) * float(TERRAIN_NX - 1)
	var fz: float = clampf((FIELD_Z_MAX - z) / (FIELD_Z_MAX - FIELD_Z_MIN), 0.0, 1.0) * float(TERRAIN_NZ - 1)
	var x0: int = clampi(int(floor(fx)), 0, TERRAIN_NX - 2)
	var z0: int = clampi(int(floor(fz)), 0, TERRAIN_NZ - 2)
	var tx: float = fx - float(x0)
	var tz: float = fz - float(z0)
	var h00: float = _terrain_heights[z0 * TERRAIN_NX + x0]
	var h10: float = _terrain_heights[z0 * TERRAIN_NX + (x0 + 1)]
	var h01: float = _terrain_heights[(z0 + 1) * TERRAIN_NX + x0]
	var h11: float = _terrain_heights[(z0 + 1) * TERRAIN_NX + (x0 + 1)]
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), tz)

func _sample_terrain_normal(x: float, z: float) -> Vector3:
	var e: float = 0.55
	var hl: float = _sample_terrain_height(x - e, z)
	var hr: float = _sample_terrain_height(x + e, z)
	var hb: float = _sample_terrain_height(x, z - e)
	var hf: float = _sample_terrain_height(x, z + e)
	return Vector3(hl - hr, 2.0 * e, hb - hf).normalized()

func _carve_terrain_at(world_pos: Vector3, radius: float = 1.65, depth: float = 0.24) -> void:
	var fx: float = ((world_pos.x - FIELD_X_MIN) / (FIELD_X_MAX - FIELD_X_MIN)) * float(TERRAIN_NX - 1)
	var fz: float = ((FIELD_Z_MAX - world_pos.z) / (FIELD_Z_MAX - FIELD_Z_MIN)) * float(TERRAIN_NZ - 1)
	var r_grid: int = int(ceil(radius)) + 1
	var cx: int = int(round(fx))
	var cz: int = int(round(fz))

	for iz in range(maxi(1, cz - r_grid), mini(TERRAIN_NZ - 1, cz + r_grid + 1)):
		for ix in range(maxi(0, cx - r_grid), mini(TERRAIN_NX, cx + r_grid + 1)):
			var dx: float = float(ix) - fx
			var dz: float = float(iz) - fz
			var d: float = sqrt(dx * dx + dz * dz)
			if d < radius:
				var falloff: float = cos((d / radius) * PI * 0.5)
				var i: int = iz * TERRAIN_NX + ix
				_terrain_heights[i] = maxf(0.0, _terrain_heights[i] - depth * falloff)
				_terrain_dirty = true

	# IMMEDIATELY drop & re-snap nearby surviving trash props onto the newly carved ground so ZERO props float!
	var cell: Vector2i = _pos_to_cell(world_pos.x, world_pos.z)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var c := Vector2i(cell.x + dx, cell.y + dz)
			if not _cell_buckets.has(c):
				continue
			for idx_raw in _cell_buckets[c]:
				var it: Dictionary = _trash_items[int(idx_raw)]
				if not bool(it["alive"]):
					continue
				var p: Vector3 = it["pos"]
				if (p.x - world_pos.x) * (p.x - world_pos.x) + (p.z - world_pos.z) * (p.z - world_pos.z) <= (radius + 1.2) * (radius + 1.2):
					var ny: float = _sample_terrain_height(p.x, p.z) - 0.12
					it["pos"] = Vector3(p.x, ny, p.z)
					it["normal"] = _sample_terrain_normal(p.x, p.z)
					var mm: MultiMesh = _multimeshes[int(it["type"])].multimesh
					mm.set_instance_transform(int(it["sub_idx"]), _make_grounded_transform(it))

func _make_grounded_transform(it: Dictionary) -> Transform3D:
	var n: Vector3 = it["normal"]
	var yaw_val: float = float(it["yaw"])
	var forward := Vector3(sin(yaw_val), 0.0, cos(yaw_val))
	var right: Vector3 = n.cross(forward)
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var aligned_fwd: Vector3 = right.cross(n).normalized()
	var tumble := Basis.from_euler(Vector3(float(it.get("tilt_x", 0.0)), 0.0, float(it.get("tilt_z", 0.0))))
	var b := (Basis(right, n, aligned_fwd) * tumble).scaled(Vector3.ONE * float(it["scale"]))
	return Transform3D(b, it["pos"])

func get_ground_height(x: float, z: float) -> float:
	if z >= FIELD_Z_MAX:
		return 0.0
	return _sample_terrain_height(x, z)

# --- Buried USB System ---

func _spawn_buried_usbs(rng: RandomNumberGenerator) -> void:
	var sector_counts: Array[int] = [14, 34, 56, 68]
	var sector_z_ranges: Array[Vector2] = [
		Vector2(-15.0, -5.2),
		Vector2(-27.0, -15.5),
		Vector2(-40.0, -27.5),
		Vector2(-52.5, -40.5),
	]

	# Guarantee 5 shallow starter USBs near the front edge so players discover the laptop loop early!
	for _st_i in range(5):
		var sx: float = rng.randf_range(-10.0, 10.0)
		var sz: float = rng.randf_range(-11.5, -5.8)
		var s_surf: float = _sample_terrain_height(sx, sz)
		var s_pos := Vector3(sx, maxf(0.06, s_surf - 0.14), sz)
		if not _is_too_close_to_other_usb(s_pos, 1.4):
			_create_world_usb(s_pos, UsbCatalog.roll_decoy_usb(0, rng), false)

	for s in range(4):
		var zr: Vector2 = sector_z_ranges[s]
		for _i in range(sector_counts[s]):
			var ux: float = rng.randf_range(FIELD_X_MIN + 1.5, FIELD_X_MAX - 1.5)
			var uz: float = rng.randf_range(zr.x, zr.y)
			var surf_y: float = _sample_terrain_height(ux, uz)
			var bury_depth: float = rng.randf_range(0.18, minf(0.85, maxf(0.22, surf_y * 0.55)))
			var usb_pos := Vector3(ux, maxf(0.08, surf_y - bury_depth), uz)
			if _is_too_close_to_other_usb(usb_pos, 1.4):
				continue
			_create_world_usb(usb_pos, UsbCatalog.roll_decoy_usb(s, rng), false)

	# 3 Clue USBs across Sectors 1, 2, 3
	for clue_sec in [1, 2, 3]:
		var zr: Vector2 = sector_z_ranges[clue_sec]
		var ux: float = rng.randf_range(FIELD_X_MIN + 3.0, FIELD_X_MAX - 3.0)
		var uz: float = rng.randf_range(zr.x, zr.y)
		var surf_y: float = _sample_terrain_height(ux, uz)
		var usb_pos := Vector3(ux, maxf(0.12, surf_y - 0.35), uz)
		_create_world_usb(usb_pos, UsbCatalog.make_clue_usb(clue_sec), false)

	# THE ONE TRUE BITCOIN USB randomly deep in Sector 3 or 4!
	var btc_sector: int = 3 if rng.randf() < 0.72 else 2
	var bzr: Vector2 = sector_z_ranges[btc_sector]
	var bx: float = rng.randf_range(FIELD_X_MIN + 4.0, FIELD_X_MAX - 4.0)
	var bz: float = rng.randf_range(bzr.x, bzr.y)
	var b_surf: float = _sample_terrain_height(bx, bz)
	var btc_pos := Vector3(bx, maxf(0.14, b_surf - 0.65), bz)
	GameState.real_usb_pos = btc_pos
	GameState.real_usb_sector = btc_sector
	_create_world_usb(btc_pos, UsbCatalog.make_bitcoin_usb(btc_sector), true)

	for u in _world_usbs:
		_refresh_usb_cover(u, false)

func _is_too_close_to_other_usb(pos: Vector3, min_dist: float) -> bool:
	var min_sq: float = min_dist * min_dist
	for u in _world_usbs:
		if (u["pos"] as Vector3).distance_squared_to(pos) < min_sq:
			return true
	return false

func _create_world_usb(pos: Vector3, data: Dictionary, is_bitcoin: bool) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = randf() * TAU

	var col: Color = data.get("color", Color(0.8, 0.85, 0.9))
	var body := MeshInstance3D.new()
	body.mesh = _usb_body_mesh
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = col
	bmat.metallic = 0.72 if is_bitcoin else 0.42
	bmat.roughness = 0.25 if is_bitcoin else 0.42
	bmat.emission_enabled = true
	bmat.emission = col
	bmat.emission_energy_multiplier = 0.85 if is_bitcoin else 0.28
	body.material_override = bmat
	holder.add_child(body)

	var tip := MeshInstance3D.new()
	tip.mesh = _usb_tip_mesh
	tip.material_override = _usb_tip_mat
	tip.position = Vector3(0.0, 0.0, 0.20)
	holder.add_child(tip)

	var glint := MeshInstance3D.new()
	glint.mesh = _usb_glint_mesh
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = col
	gmat.emission_enabled = true
	gmat.emission = col
	gmat.emission_energy_multiplier = 1.8 if is_bitcoin else 1.1
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.albedo_color.a = 0.76
	glint.material_override = gmat
	glint.position = Vector3(0.0, 0.26, 0.0)
	holder.add_child(glint)

	# Vertical light shimmer pillar so uncovered USB sticks pop out clearly among the dense trash!
	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.015
	bm.bottom_radius = 0.06
	bm.height = 1.65 if is_bitcoin else 1.15
	bm.radial_segments = 8
	beam.mesh = bm
	var bbeam_mat := StandardMaterial3D.new()
	bbeam_mat.albedo_color = Color(col.r, col.g, col.b, 0.42 if is_bitcoin else 0.24)
	bbeam_mat.emission_enabled = true
	bbeam_mat.emission = col
	bbeam_mat.emission_energy_multiplier = 2.2 if is_bitcoin else 1.2
	bbeam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bbeam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.material_override = bbeam_mat
	beam.position = Vector3(0.0, 0.82 if is_bitcoin else 0.58, 0.0)
	holder.add_child(beam)

	holder.visible = false
	_usb_nodes_root.add_child(holder)

	_world_usbs.append({
		"node": holder,
		"glint": glint,
		"pos": pos,
		"buried_y": pos.y,
		"data": data,
		"is_bitcoin": is_bitcoin,
		"uncovered": false,
		"collected": false,
		"xray_shown": false,
	})

func _refresh_usb_cover(u: Dictionary, notify: bool) -> void:
	if bool(u["collected"]):
		return
	var pos: Vector3 = u["pos"]
	var surf_y: float = _sample_terrain_height(pos.x, pos.z)
	var buried_y: float = float(u["buried_y"])

	# Also count live trash props directly on top of the USB
	var cell: Vector2i = _pos_to_cell(pos.x, pos.z)
	var top_props: int = 0
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var c := Vector2i(cell.x + dx, cell.y + dz)
			if not _cell_buckets.has(c):
				continue
			for idx_raw in _cell_buckets[c]:
				var it: Dictionary = _trash_items[int(idx_raw)]
				if not bool(it["alive"]):
					continue
				var tp: Vector3 = it["pos"]
				if (tp.x - pos.x) * (tp.x - pos.x) + (tp.z - pos.z) * (tp.z - pos.z) < 0.75:
					top_props += 1

	var was_uncovered: bool = bool(u["uncovered"])
	var now_uncovered: bool = (surf_y <= buried_y + 0.14) and top_props == 0
	u["uncovered"] = now_uncovered
	var holder: Node3D = u["node"]
	if now_uncovered:
		# Rest cleanly on top of the excavated ground surface!
		var surface_pos := Vector3(pos.x, surf_y + 0.06, pos.z)
		u["pos"] = surface_pos
		holder.position = surface_pos
	holder.visible = now_uncovered or bool(u["xray_shown"])

	if now_uncovered and not was_uncovered and notify:
		if bool(u["is_bitcoin"]):
			GameState.real_usb_uncovered = true
		usb_uncovered_alert.emit(u["pos"], bool(u["is_bitcoin"]))

func _get_sector_for_z(z: float) -> int:
	if z > -15.5: return 0
	if z > -27.5: return 1
	if z > -40.5: return 2
	return 3

func _pick_prop_type(sector: int, rng: RandomNumberGenerator) -> int:
	# 0: Box, 1: Bag, 2: Tire, 3: Washer, 4: Toaster, 5: CRT, 6: Keyboard, 7: Pizza, 8: Drum, 9: Crate, 10: Microwave, 11: Can
	var r: float = rng.randf()
	match sector:
		0:
			if r < 0.22: return 0 # Cardboard box
			if r < 0.44: return 1 # Garbage bag
			if r < 0.58: return 7 # Pizza box
			if r < 0.72: return 11 # Energy can
			if r < 0.84: return 9 # Wooden crate
			if r < 0.93: return 2 # Tire
			return 4 # Toaster
		1:
			if r < 0.18: return 3 # Washer
			if r < 0.32: return 8 # Oil drum
			if r < 0.46: return 9 # Wooden crate
			if r < 0.60: return 2 # Tire
			if r < 0.74: return 10 # Microwave
			if r < 0.86: return 0 # Box
			return 4 # Toaster
		2:
			if r < 0.24: return 5 # CRT Monitor
			if r < 0.42: return 6 # Keyboard
			if r < 0.58: return 10 # Microwave
			if r < 0.72: return 3 # Washer
			if r < 0.86: return 8 # Oil drum
			return 4 # Toaster
		_:
			if r < 0.26: return 5 # Old CRT
			if r < 0.46: return 8 # Rusted drum
			if r < 0.64: return 3 # Heavy washer
			if r < 0.80: return 6 # Keyboard
			if r < 0.92: return 10 # Microwave
			return 9 # Old crate

func _pick_prop_color(prop_type: int, sector: int, rng: RandomNumberGenerator) -> Color:
	# Rich cohesive Lost-Bitcoin scrapyard color variation across boxes, bags, appliances & e-waste!
	var palette: Array[Color] = [
		Color(1.0, 0.96, 0.90),
		Color(0.95, 0.84, 0.72),
		Color(0.84, 0.88, 0.96),
		Color(1.0, 0.76, 0.56),
		Color(0.86, 0.92, 0.80),
	]
	if prop_type == 0: # Cardboard & colored shipping cartons
		palette = [
			Color(1.0, 0.92, 0.78),
			Color(1.0, 0.72, 0.36),
			Color(0.86, 0.52, 0.32),
			Color(0.76, 0.86, 0.96),
			Color(0.96, 0.82, 0.42),
		]
	elif prop_type == 1: # Garbage bags (charcoal, navy, olive, dark teal)
		palette = [
			Color(0.85, 0.90, 1.0),
			Color(0.75, 0.95, 0.82),
			Color(1.0, 0.88, 0.78),
			Color(0.95, 0.95, 0.95),
		]
	elif prop_type == 3: # Washing machines (off-white, powder blue, worn yellow, dusty red)
		palette = [
			Color(0.98, 0.96, 0.92),
			Color(0.78, 0.90, 1.0),
			Color(1.0, 0.88, 0.62),
			Color(0.95, 0.74, 0.68),
		]
	var base: Color = palette[rng.randi() % palette.size()]
	var v: float = rng.randf_range(0.82, 1.05)
	if sector == 3 and rng.randf() < 0.24:
		base = base.lerp(Color(1.0, 0.84, 0.48), 0.35)
	return Color(clampf(base.r * v, 0.45, 1.0), clampf(base.g * v, 0.45, 1.0), clampf(base.b * v, 0.45, 1.0))

func _value_for_sector(sector: int, rng: RandomNumberGenerator) -> float:
	match sector:
		0: return rng.randf_range(2.2, 4.8)
		1: return rng.randf_range(7.5, 16.0)
		2: return rng.randf_range(24.0, 48.0)
		_: return rng.randf_range(65.0, 135.0)

func _pos_to_cell(x: float, z: float) -> Vector2i:
	return Vector2i(int(floor(x / CELL_SIZE)), int(floor(z / CELL_SIZE)))

# --- Player / Tool / Multiplayer Interactions ---

func find_looked_at_usb(cam_origin: Vector3, cam_dir: Vector3, max_dist: float) -> int:
	# Exact ray-vs-sphere hit test so ONLY the USB directly under the crosshair dot is picked!
	var best_idx: int = -1
	var best_t: float = max_dist + 1.0
	var r: float = 0.24
	var r_sq: float = r * r
	for i in range(_world_usbs.size()):
		var u: Dictionary = _world_usbs[i]
		if bool(u["collected"]) or not bool(u["uncovered"]):
			continue
		var center: Vector3 = (u["pos"] as Vector3) + Vector3(0.0, 0.06, 0.0)
		var oc: Vector3 = center - cam_origin
		var proj: float = oc.dot(cam_dir)
		if proj < 0.15 or proj > max_dist + r:
			continue
		var perp_sq: float = oc.length_squared() - proj * proj
		if perp_sq <= r_sq:
			var t_hit: float = proj - sqrt(maxf(0.0, r_sq - perp_sq))
			if t_hit >= 0.12 and t_hit <= max_dist and t_hit < best_t:
				best_t = t_hit
				best_idx = i
	return best_idx

func collect_world_usb(usb_idx: int, broadcast: bool = true) -> bool:
	if usb_idx < 0 or usb_idx >= _world_usbs.size():
		return false
	var u: Dictionary = _world_usbs[usb_idx]
	if bool(u["collected"]):
		return false
	u["collected"] = true
	(u["node"] as Node3D).visible = false
	if broadcast:
		GameState.collect_usb(u["data"])
		NetworkManager.broadcast_usb_collected(usb_idx, str((u["data"] as Dictionary).get("label", "USB-Stick")))
	return true

func collect_world_usb_remote(usb_idx: int) -> void:
	collect_world_usb(usb_idx, false)

func remove_trash_remote(idx: int) -> void:
	if idx < 0 or idx >= _trash_items.size():
		return
	var it: Dictionary = _trash_items[idx]
	if not bool(it["alive"]):
		return
	it["alive"] = false
	GameState.trash_remaining = maxi(0, GameState.trash_remaining - 1)
	var t: int = int(it["type"])
	var sub_idx: int = int(it["sub_idx"])
	var mm: MultiMesh = _multimeshes[t].multimesh
	mm.set_instance_transform(sub_idx, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -50.0, 0.0)))
	var pos: Vector3 = it["pos"]
	_carve_terrain_at(pos, 1.5, 0.22)
	for u in _world_usbs:
		if bool(u["collected"]) or bool(u["uncovered"]):
			continue
		if (u["pos"] as Vector3).distance_squared_to(pos) < 4.5:
			_refresh_usb_cover(u, false)

func get_world_snapshot() -> Dictionary:
	var rem := PackedInt32Array()
	for it in _trash_items:
		if not bool(it["alive"]):
			rem.append(int(it["idx"]))
	var col_usbs := PackedInt32Array()
	for i in range(_world_usbs.size()):
		if bool(_world_usbs[i]["collected"]):
			col_usbs.append(i)
	return {"removed_trash": rem, "collected_usbs": col_usbs}

func apply_world_snapshot(removed_trash: PackedInt32Array, collected_usbs: PackedInt32Array) -> void:
	for idx in removed_trash:
		remove_trash_remote(idx)
	for uidx in collected_usbs:
		collect_world_usb_remote(uidx)

func get_item_visual_center(it: Dictionary) -> Vector3:
	var t: int = clampi(int(it.get("type", 0)), 0, TrashModels.KIND_CENTER_Y.size() - 1)
	var sc: float = float(it.get("scale", 1.0))
	var n: Vector3 = it.get("normal", Vector3.UP)
	return (it["pos"] as Vector3) + n * (TrashModels.KIND_CENTER_Y[t] * sc)

func find_looked_at_trash(cam_origin: Vector3, cam_dir: Vector3, max_dist: float) -> Dictionary:
	# Exact ray-vs-bounding-sphere intersection — picks the frontmost item pierced by the crosshair dot!
	var best_idx: int = -1
	var best_t: float = max_dist + 1.0
	var checked_cells: Dictionary = {}
	var steps: int = int(ceil(max_dist / 1.2)) + 1
	for s in range(0, steps + 1):
		var sample_p: Vector3 = cam_origin + cam_dir * minf(max_dist, float(s) * 1.2)
		var cell: Vector2i = _pos_to_cell(sample_p.x, sample_p.z)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var c := Vector2i(cell.x + dx, cell.y + dz)
				if checked_cells.has(c):
					continue
				checked_cells[c] = true
				if not _cell_buckets.has(c):
					continue
				for idx_raw in _cell_buckets[c]:
					var idx: int = int(idx_raw)
					var it: Dictionary = _trash_items[idx]
					if not bool(it["alive"]):
						continue
					var t_kind: int = clampi(int(it.get("type", 0)), 0, TrashModels.KIND_HIT_RADIUS.size() - 1)
					var sc: float = float(it.get("scale", 1.0))
					var center: Vector3 = get_item_visual_center(it)
					var radius: float = TrashModels.KIND_HIT_RADIUS[t_kind] * sc
					var oc: Vector3 = center - cam_origin
					var proj: float = oc.dot(cam_dir)
					if proj < 0.15 or proj > max_dist + radius:
						continue
					var perp_sq: float = oc.length_squared() - proj * proj
					var r_sq: float = radius * radius
					if perp_sq <= r_sq:
						var t_hit: float = proj - sqrt(maxf(0.0, r_sq - perp_sq))
						if t_hit >= 0.15 and t_hit <= max_dist and t_hit < best_t:
							best_t = t_hit
							best_idx = idx
	if best_idx == -1:
		return {}
	return _trash_items[best_idx]

func harvest_exact_trash(idx: int, fly_target: Vector3) -> Dictionary:
	if idx < 0 or idx >= _trash_items.size():
		return {}
	return _remove_trash_by_index(idx, fly_target, false)

func harvest_trash_at_ray(cam_origin: Vector3, cam_dir: Vector3, max_dist: float, count: int, max_sector: int, fly_target: Vector3) -> Dictionary:
	var first: Dictionary = find_looked_at_trash(cam_origin, cam_dir, max_dist)
	if first.is_empty():
		return {"items": [], "blocked_sector": -1}
	if int(first["sector"]) > max_sector:
		return {"items": [], "blocked_sector": int(first["sector"])}

	var center: Vector3 = first["pos"]
	var harvested: Array[Dictionary] = []
	var candidate_indices: Array[int] = [int(first["idx"])]

	if count > 1:
		var cell: Vector2i = _pos_to_cell(center.x, center.z)
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var c := Vector2i(cell.x + dx, cell.y + dz)
				if not _cell_buckets.has(c):
					continue
				for idx_raw in _cell_buckets[c]:
					var idx: int = int(idx_raw)
					if idx == int(first["idx"]):
						continue
					var it: Dictionary = _trash_items[idx]
					if not bool(it["alive"]) or int(it["sector"]) > max_sector:
						continue
					if (it["pos"] as Vector3).distance_squared_to(center) < 3.6:
						candidate_indices.append(idx)

	for idx in candidate_indices:
		if harvested.size() >= count:
			break
		var it: Dictionary = _remove_trash_by_index(idx, fly_target, false)
		if not it.is_empty():
			harvested.append(it)
	return {"items": harvested, "blocked_sector": -1}

func vacuum_pull_cone(cam_origin: Vector3, cam_dir: Vector3, max_dist: float, cone_radius: float, max_count: int, max_sector: int, nozzle_pos: Vector3) -> Dictionary:
	var harvested: Array[Dictionary] = []
	var blocked_sector: int = -1
	var usbs_grabbed: int = 0

	for i in range(_world_usbs.size()):
		var u: Dictionary = _world_usbs[i]
		if bool(u["collected"]) or not bool(u["uncovered"]):
			continue
		var to_u: Vector3 = (u["pos"] as Vector3) - cam_origin
		var proj: float = to_u.dot(cam_dir)
		if proj > 0.2 and proj <= max_dist:
			var perp: float = (to_u - cam_dir * proj).length()
			if perp <= cone_radius * 1.15:
				collect_world_usb(i)
				usbs_grabbed += 1

	var checked: Dictionary = {}
	var steps: int = int(ceil(max_dist / 1.8)) + 1
	for s in range(1, steps + 1):
		if harvested.size() >= max_count:
			break
		var sp: Vector3 = cam_origin + cam_dir * minf(max_dist, float(s) * 1.7)
		var cell: Vector2i = _pos_to_cell(sp.x, sp.z)
		var span: int = 1 if cone_radius < 2.2 else 2
		for dx in range(-span, span + 1):
			for dz in range(-span, span + 1):
				var c := Vector2i(cell.x + dx, cell.y + dz)
				if checked.has(c):
					continue
				checked[c] = true
				if not _cell_buckets.has(c):
					continue
				for idx_raw in _cell_buckets[c]:
					if harvested.size() >= max_count:
						break
					var idx: int = int(idx_raw)
					var it: Dictionary = _trash_items[idx]
					if not bool(it["alive"]):
						continue
					var to_t: Vector3 = ((it["pos"] as Vector3) + Vector3(0, 0.25, 0)) - cam_origin
					var proj: float = to_t.dot(cam_dir)
					if proj <= 0.3 or proj > max_dist:
						continue
					var perp: float = (to_t - cam_dir * proj).length()
					if perp <= cone_radius:
						if int(it["sector"]) > max_sector:
							blocked_sector = int(it["sector"])
							continue
						var removed: Dictionary = _remove_trash_by_index(idx, nozzle_pos, false)
						if not removed.is_empty():
							harvested.append(removed)

	return {"items": harvested, "blocked_sector": blocked_sector, "usbs": usbs_grabbed}

func harvest_for_bot(bot_pos: Vector3, max_sector: int, max_count: int) -> Dictionary:
	var items: Array[Dictionary] = []
	var cell: Vector2i = _pos_to_cell(bot_pos.x, bot_pos.z)
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var c := Vector2i(cell.x + dx, cell.y + dz)
			if not _cell_buckets.has(c):
				continue
			for idx_raw in _cell_buckets[c]:
				if items.size() >= max_count:
					break
				var idx: int = int(idx_raw)
				var it: Dictionary = _trash_items[idx]
				if not bool(it["alive"]) or int(it["sector"]) > max_sector:
					continue
				var removed: Dictionary = _remove_trash_by_index(idx, bot_pos + Vector3(0.0, 0.8, 0.0), false)
				if not removed.is_empty():
					items.append(removed)
			if items.size() >= max_count:
				break

	var usbs: int = 0
	for i in range(_world_usbs.size()):
		var u: Dictionary = _world_usbs[i]
		if bool(u["collected"]) or not bool(u["uncovered"]):
			continue
		if (u["pos"] as Vector3).distance_to(bot_pos) <= 4.2:
			collect_world_usb(i)
			usbs += 1
	return {"items": items, "usbs": usbs}

func find_nearest_trash_pos(from_pos: Vector3, max_sector: int) -> Vector3:
	var best_pos: Vector3 = Vector3(0.0, 0.5, -10.0)
	var best_sq: float = 999999.0
	for i in range(0, _trash_items.size(), 5):
		var it: Dictionary = _trash_items[i]
		if not bool(it["alive"]) or int(it["sector"]) > max_sector:
			continue
		var dsq: float = (it["pos"] as Vector3).distance_squared_to(from_pos)
		if dsq < best_sq:
			best_sq = dsq
			best_pos = it["pos"]
	return best_pos

func trigger_magnet_pulse(origin: Vector3, radius: float) -> int:
	var pulled: int = 0
	for i in range(_world_usbs.size()):
		var u: Dictionary = _world_usbs[i]
		if bool(u["collected"]):
			continue
		var d: float = (u["pos"] as Vector3).distance_to(origin)
		if d <= radius:
			if bool(u["uncovered"]) or (GameState.get_level("detector") >= 3 and d <= radius * 0.55):
				collect_world_usb(i)
				pulled += 1
	return pulled

func get_nearest_usb_info(from_pos: Vector3, max_range: float, xray_active: bool) -> Dictionary:
	var best_dist: float = max_range + 1.0
	var best_pos: Vector3 = Vector3.ZERO
	var found: bool = false
	var near_bitcoin: bool = false

	for u in _world_usbs:
		if bool(u["collected"]):
			continue
		var p: Vector3 = u["pos"]
		var d: float = p.distance_to(from_pos)
		var show_xray: bool = xray_active and d <= max_range * 0.65
		if bool(u["xray_shown"]) != show_xray:
			u["xray_shown"] = show_xray
			(u["node"] as Node3D).visible = bool(u["uncovered"]) or show_xray
		if d <= max_range and d < best_dist:
			best_dist = d
			best_pos = p
			found = true
			if bool(u["is_bitcoin"]) and d <= max_range:
				near_bitcoin = true
		elif bool(u["is_bitcoin"]) and d <= max_range:
			near_bitcoin = true

	return {
		"found": found,
		"dist": best_dist,
		"pos": best_pos,
		"near_bitcoin": near_bitcoin,
	}

func launch_trash_to_smelter(start_pos: Vector3, target_pos: Vector3, trash_item: Dictionary) -> void:
	_spawn_flying_prop(
		int(trash_item.get("type", 0)),
		trash_item.get("color", Color.WHITE),
		start_pos,
		target_pos,
		0.36,
		true,
		float(trash_item.get("value", 3.0))
	)

func _remove_trash_by_index(idx: int, fly_target: Vector3, to_smelter: bool) -> Dictionary:
	var it: Dictionary = _trash_items[idx]
	if not bool(it["alive"]):
		return {}
	it["alive"] = false
	GameState.trash_remaining = maxi(0, GameState.trash_remaining - 1)

	var t: int = int(it["type"])
	var sub_idx: int = int(it["sub_idx"])
	var mm: MultiMesh = _multimeshes[t].multimesh
	mm.set_instance_transform(sub_idx, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0.0, -50.0, 0.0)))
	NetworkManager.broadcast_trash_removed(idx)

	var pos: Vector3 = it["pos"]
	_carve_terrain_at(pos, 1.55, 0.24)

	for u in _world_usbs:
		if bool(u["collected"]) or bool(u["uncovered"]):
			continue
		if (u["pos"] as Vector3).distance_squared_to(pos) < 5.0:
			_refresh_usb_cover(u, true)

	if _flying_props.size() < 48:
		_spawn_flying_prop(t, it["color"], pos + Vector3(0, 0.2, 0), fly_target, 0.22, to_smelter, float(it["value"]))

	return {
		"type": t,
		"color": it["color"],
		"value": float(it["value"]),
		"sector": int(it["sector"]),
	}

func _spawn_flying_prop(prop_type: int, col: Color, start_p: Vector3, end_p: Vector3, duration: float, smelt_on_arrive: bool, val: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _prop_meshes[clampi(prop_type, 0, PROP_COUNT - 1)]
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = col
	mat.roughness = 0.65
	mi.material_override = mat
	mi.position = start_p
	mi.scale = Vector3.ONE * 0.72
	_flying_root.add_child(mi)

	_flying_props.append({
		"node": mi,
		"start": start_p,
		"end": end_p,
		"t": 0.0,
		"dur": duration,
		"arc": 1.35 if smelt_on_arrive else 0.55,
		"smelt": smelt_on_arrive,
		"value": val,
	})

func set_highlight_target(active: bool, world_pos: Vector3 = Vector3.ZERO, is_usb: bool = false) -> void:
	if not _highlight_ring:
		return
	_highlight_ring.visible = active
	if active:
		_highlight_ring.position = world_pos + Vector3(0.0, 0.14, 0.0)
		var sc: float = 0.62 if is_usb else 1.05
		_highlight_ring.scale = Vector3(sc, sc, sc)
		var mat: StandardMaterial3D = _highlight_ring.material_override as StandardMaterial3D
		if mat:
			var col: Color = Color(0.28, 1.0, 0.72, 0.9) if is_usb else Color(1.0, 0.82, 0.20, 0.82)
			mat.albedo_color = col
			mat.emission = col

func auto_collect_nearby_usbs(player_pos: Vector3, radius: float = 1.65) -> int:
	var grabbed: int = 0
	for i in range(_world_usbs.size()):
		var u: Dictionary = _world_usbs[i]
		if bool(u["collected"]) or not bool(u["uncovered"]):
			continue
		if (u["pos"] as Vector3).distance_to(player_pos) <= radius:
			collect_world_usb(i)
			grabbed += 1
	return grabbed

func _process(dt: float) -> void:
	_time += dt

	if _highlight_ring and _highlight_ring.visible:
		_highlight_ring.rotation.y += 2.6 * dt

	if _terrain_dirty:
		_rebuild_terrain_mesh()

	for u in _world_usbs:
		if bool(u["collected"]):
			continue
		var holder: Node3D = u["node"]
		if holder.visible:
			var glint: MeshInstance3D = u["glint"]
			glint.rotation.y += 3.2 * dt
			glint.position.y = 0.24 + sin(_time * 4.5 + (u["pos"] as Vector3).x) * 0.05

	for i in range(_flying_props.size() - 1, -1, -1):
		var fp: Dictionary = _flying_props[i]
		fp["t"] = float(fp["t"]) + dt / maxf(0.05, float(fp["dur"]))
		var t: float = clampf(float(fp["t"]), 0.0, 1.0)
		var mi: MeshInstance3D = fp["node"]
		var p: Vector3 = (fp["start"] as Vector3).lerp(fp["end"], t)
		p.y += sin(t * PI) * float(fp["arc"])
		mi.position = p
		mi.rotation += Vector3(6.5, 9.0, 4.2) * dt
		var s: float = lerpf(0.75, 0.22, t)
		mi.scale = Vector3(s, s, s)
		if t >= 1.0:
			if bool(fp["smelt"]):
				var earned: float = GameState.record_smelted_trash(float(fp["value"]))
				trash_smelted_visual.emit(fp["end"], earned)
			mi.queue_free()
			_flying_props.remove_at(i)
