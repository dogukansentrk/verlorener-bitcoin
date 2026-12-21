extends Node3D
class_name BaseBuilder

# Handcrafted industrial scrapyard base built with procedural PBR textures & GLSL fire:
# - Textured concrete slab pad with diagonal hazard-stripe curbs & pillar footings
# - Corrugated steel roof canopy with steel cross-beams & hanging cage lamps
# - Heavy riveted iron Smelter (SCHMELZOFEN) with GLSL animated fire shader, molten coal bed & angled chute
# - Retro USB-Reader Workbench (inspired by Screenshot #1!) with coffee mug, CRT, keyboard & 4 USB docking towers
# - Detailed industrial Shop Terminal, lattice Cranes, and golden-hour atmospheric lighting

const SMELTER_POS: Vector3 = Vector3(-4.0, 0.0, 0.4)
const SMELTER_MOUTH_POS: Vector3 = Vector3(-3.65, 1.45, 0.75)
const LAPTOP_POS: Vector3 = Vector3(1.9, 0.0, 0.6)
const SHOP_POS: Vector3 = Vector3(7.0, 0.0, 1.8)
const BOT_HOME_POS: Vector3 = Vector3(-8.0, 0.0, -1.6)

var smelter_light: OmniLight3D
var smelter_fire_mat: ShaderMaterial
var laptop_screen_label: Label3D
var usb_slot_meshes: Array[Node3D] = []
var usb_slot_leds: Array[MeshInstance3D] = []
var usb_slot_locks: Array[MeshInstance3D] = []

var _coin_burst_items: Array[Dictionary] = []
var _coin_mesh: CylinderMesh
var _coin_mat: StandardMaterial3D
var _ember_items: Array[Dictionary] = []
var _ember_mesh: BoxMesh
var _ember_mat: StandardMaterial3D
var _world_popups: Array[Dictionary] = []
var _clouds: Array[Node3D] = []
var _fx_root: Node3D
var _time: float = 0.0

func _ready() -> void:
	_fx_root = Node3D.new()
	_fx_root.name = "BaseFX"
	add_child(_fx_root)
	_setup_shared_fx_resources()
	_build_environment_and_lights()
	_build_ground_and_base_pad()
	_build_canopy_structure()
	_build_smelter()
	_build_laptop_station()
	_build_shop_kiosk()
	_build_landfill_perimeter_and_cranes()
	_build_distant_skyline_and_clouds()
	_build_sector_markers()
	_init_embers()

func _setup_shared_fx_resources() -> void:
	_coin_mesh = CylinderMesh.new()
	_coin_mesh.top_radius = 0.11
	_coin_mesh.bottom_radius = 0.11
	_coin_mesh.height = 0.025
	_coin_mesh.radial_segments = 12
	_coin_mat = StandardMaterial3D.new()
	_coin_mat.albedo_color = Color(1.0, 0.80, 0.18)
	_coin_mat.metallic = 0.90
	_coin_mat.roughness = 0.22
	_coin_mat.emission_enabled = true
	_coin_mat.emission = Color(0.95, 0.62, 0.06)
	_coin_mat.emission_energy_multiplier = 0.55

	_ember_mesh = BoxMesh.new()
	_ember_mesh.size = Vector3(0.055, 0.09, 0.055)
	_ember_mat = StandardMaterial3D.new()
	_ember_mat.albedo_color = Color(1.0, 0.55, 0.10)
	_ember_mat.emission_enabled = true
	_ember_mat.emission = Color(1.0, 0.42, 0.04)
	_ember_mat.emission_energy_multiplier = 2.0
	_ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func _make_mat(col: Color, rough: float = 0.72, metal: float = 0.15, emit_col: Color = Color.BLACK, emit_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_energy > 0.0:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_energy
	return m

func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, segs: int = 12, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _build_environment_and_lights() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.24, 0.38)
	sky_mat.sky_horizon_color = Color(0.92, 0.54, 0.26)
	sky_mat.ground_bottom_color = Color(0.14, 0.11, 0.08)
	sky_mat.ground_horizon_color = Color(0.68, 0.40, 0.22)
	sky_mat.sun_angle_max = 24.0
	sky_mat.sun_curve = 0.10

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.40, 0.46)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.84, 0.55, 0.34)
	env.fog_density = 0.0075
	env.fog_sky_affect = 0.42

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Low golden-hour sun casting crisp diagonal shadows across trash mounds & machinery
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.80, 0.56)
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.rotation_degrees = Vector3(-26.0, -42.0, 0.0)
	add_child(sun)

func _build_ground_and_base_pad() -> void:
	# Solid opaque earth bed right at Y = -0.02 so even deep craters hit solid dirt, never void!
	var dirt_mat := ProceduralTextures.get_landfill_terrain_material()
	_add_box(self, Vector3(160.0, 0.6, 160.0), Vector3(0.0, -0.32, -26.0), dirt_mat)

	# Textured weathered concrete slab pad (flush with landfill start at Z = -4.2)
	var concrete_mat := ProceduralTextures.get_concrete_material()
	_add_box(self, Vector3(24.0, 0.30, 15.2), Vector3(0.0, -0.15, 3.35), concrete_mat)

	# Crisp continuous diagonal hazard-stripe curb along landfill drop-off edge (Z = -4.2)
	var hazard_long := ProceduralTextures.get_hazard_material(20.0, 0.5)
	_add_box(self, Vector3(24.0, 0.08, 0.52), Vector3(0.0, 0.02, -4.12), hazard_long)

	# Subtle yellow safety line around smelter working zone
	var hazard_short := ProceduralTextures.get_hazard_material(4.0, 0.4)
	_add_box(self, Vector3(4.2, 0.02, 0.16), SMELTER_POS + Vector3(0.35, 0.01, 2.25), hazard_short, Vector3(0, 18, 0))

	# Helper bot parking bay with hazard border (like Screenshot #3!)
	var bay_border := ProceduralTextures.get_hazard_material(3.5, 0.35)
	_add_box(self, Vector3(2.4, 0.05, 0.20), BOT_HOME_POS + Vector3(0.0, 0.025, -1.1), bay_border)
	_add_box(self, Vector3(2.4, 0.05, 0.20), BOT_HOME_POS + Vector3(0.0, 0.025, 1.1), bay_border)
	_add_box(self, Vector3(0.20, 0.05, 2.4), BOT_HOME_POS + Vector3(-1.1, 0.025, 0.0), bay_border)
	_add_box(self, Vector3(0.20, 0.05, 2.4), BOT_HOME_POS + Vector3(1.1, 0.025, 0.0), bay_border)

func _build_canopy_structure() -> void:
	var steel_mat := ProceduralTextures.get_rusted_iron_material(Color(0.36, 0.32, 0.29), 2.0)
	var footing_mat := ProceduralTextures.get_concrete_material()
	var hazard_foot := ProceduralTextures.get_hazard_material(3.0, 0.4)
	var roof_mat := ProceduralTextures.get_corrugated_material(Color(0.22, 0.32, 0.30))

	var pillars: Array[Vector3] = [
		Vector3(-10.6, 3.4, -3.4),
		Vector3(10.6, 3.4, -3.4),
		Vector3(-10.6, 3.4, 8.9),
		Vector3(10.6, 3.4, 8.9),
	]
	for p in pillars:
		_add_cyl(self, 0.26, 0.30, 6.8, p, steel_mat, 12)
		# Heavy concrete footing with hazard stripe collar (like Screenshot #3!)
		_add_box(self, Vector3(1.05, 0.55, 1.05), Vector3(p.x, 0.275, p.z), footing_mat)
		_add_box(self, Vector3(1.10, 0.16, 1.10), Vector3(p.x, 0.46, p.z), hazard_foot)

	# Corrugated industrial canopy roof + steel girders
	_add_box(self, Vector3(23.0, 0.22, 13.8), Vector3(0.0, 6.92, 2.75), roof_mat)
	for gz in [-3.4, 0.5, 4.5, 8.9]:
		_add_box(self, Vector3(22.2, 0.26, 0.24), Vector3(0.0, 6.58, gz), steel_mat)
	# Side bracing beams
	_add_box(self, Vector3(0.24, 0.26, 12.6), Vector3(-10.6, 6.58, 2.75), steel_mat)
	_add_box(self, Vector3(0.24, 0.26, 12.6), Vector3(10.6, 6.58, 2.75), steel_mat)

	# 2 Hanging industrial work lamps under the canopy
	var shade_m := _make_mat(Color(0.16, 0.18, 0.20), 0.45, 0.65)
	var bulb_m := _make_mat(Color(1.0, 0.92, 0.72), 0.2, 0.0, Color(1.0, 0.88, 0.62), 2.2)
	for lx in [-3.0, 3.6]:
		_add_cyl(self, 0.03, 0.03, 0.95, Vector3(lx, 6.1, 1.6), shade_m, 6)
		_add_cyl(self, 0.18, 0.42, 0.24, Vector3(lx, 5.55, 1.6), shade_m, 10)
		_add_cyl(self, 0.14, 0.14, 0.08, Vector3(lx, 5.42, 1.6), bulb_m, 8)

	var lamp := OmniLight3D.new()
	lamp.position = Vector3(1.2, 5.2, 1.6)
	lamp.light_color = Color(1.0, 0.88, 0.68)
	lamp.light_energy = 0.80
	lamp.omni_range = 15.0
	add_child(lamp)

func _build_smelter() -> void:
	var root := Node3D.new()
	root.name = "Smelter"
	root.position = SMELTER_POS
	root.rotation_degrees = Vector3(0.0, 18.0, 0.0)
	add_child(root)

	var iron_dark := ProceduralTextures.get_rusted_iron_material(Color(0.22, 0.20, 0.19), 2.0)
	var iron_rust := ProceduralTextures.get_rusted_iron_material(Color(0.56, 0.27, 0.16), 2.0)
	var soot_mat := _make_mat(Color(0.07, 0.06, 0.06), 0.95, 0.15)
	var hazard_trim := ProceduralTextures.get_hazard_material(4.5, 0.45)
	var hazard_vert := ProceduralTextures.get_hazard_material(0.45, 4.0)
	var coals_mat := ProceduralTextures.get_molten_coals_material()
	smelter_fire_mat = ProceduralTextures.get_smelter_fire_material()

	# Heavy steel base & sloped loading ramp/chute (inspired by Screenshot #4!)
	_add_box(root, Vector3(3.8, 0.52, 3.0), Vector3(0.0, 0.26, 0.0), iron_dark)
	_add_box(root, Vector3(2.55, 0.14, 0.95), Vector3(0.0, 0.34, 1.72), iron_dark, Vector3(18.0, 0.0, 0.0))

	# Outer armored furnace walls + beveled side wing doors
	_add_box(root, Vector3(0.62, 3.0, 2.7), Vector3(-1.56, 1.85, 0.0), iron_rust)
	_add_box(root, Vector3(0.62, 3.0, 2.7), Vector3(1.56, 1.85, 0.0), iron_rust)
	_add_box(root, Vector3(3.75, 3.1, 0.72), Vector3(0.0, 1.90, -1.08), iron_dark)
	# Angled open furnace blast-shield wings on left & right of mouth!
	_add_box(root, Vector3(0.14, 2.35, 0.72), Vector3(-1.38, 1.75, 1.56), iron_rust, Vector3(0.0, -24.0, 0.0))
	_add_box(root, Vector3(0.14, 2.35, 0.72), Vector3(1.38, 1.75, 1.56), iron_rust, Vector3(0.0, 24.0, 0.0))

	# Top exhaust hood + heavy riveted chimney stack
	_add_box(root, Vector3(4.0, 0.62, 3.2), Vector3(0.0, 3.52, 0.16), iron_rust)
	_add_box(root, Vector3(3.2, 0.35, 2.4), Vector3(0.0, 3.96, -0.05), iron_dark)
	_add_cyl(root, 0.46, 0.60, 3.4, Vector3(0.0, 5.5, -0.35), iron_dark, 12)

	# Diagonal hazard-stripe framing around furnace mouth
	_add_box(root, Vector3(2.85, 0.22, 0.24), Vector3(0.0, 3.12, 1.32), hazard_trim)
	_add_box(root, Vector3(2.85, 0.20, 0.28), Vector3(0.0, 0.58, 1.32), hazard_trim)
	_add_box(root, Vector3(0.22, 2.45, 0.24), Vector3(-1.32, 1.85, 1.32), hazard_vert)
	_add_box(root, Vector3(0.22, 2.45, 0.24), Vector3(1.32, 1.85, 1.32), hazard_vert)

	# Dark soot-blackened firebox interior + animated glowing molten coal bed
	_add_box(root, Vector3(2.38, 2.45, 0.12), Vector3(0.0, 1.85, -0.68), soot_mat)
	_add_box(root, Vector3(2.38, 0.22, 1.75), Vector3(0.0, 0.62, 0.15), coals_mat)
	# Iron grate bars across the coals
	for gx in [-0.85, -0.42, 0.0, 0.42, 0.85]:
		_add_box(root, Vector3(0.08, 0.06, 1.55), Vector3(gx, 0.74, 0.15), iron_dark)

	# Crossed volumetric GLSL Fire Shader planes (NO cartoon cones!)
	var fire_specs: Array[Dictionary] = [
		{"size": Vector2(2.35, 2.15), "pos": Vector3(0.0, 1.72, 0.12), "rot": Vector3(0, 0, 0)},
		{"size": Vector2(2.15, 2.05), "pos": Vector3(0.0, 1.68, 0.36), "rot": Vector3(0, 14, 0)},
		{"size": Vector2(2.05, 1.95), "pos": Vector3(0.0, 1.65, -0.15), "rot": Vector3(0, -16, 0)},
		{"size": Vector2(1.55, 1.85), "pos": Vector3(-0.55, 1.60, 0.18), "rot": Vector3(0, 48, 0)},
		{"size": Vector2(1.55, 1.85), "pos": Vector3(0.55, 1.60, 0.18), "rot": Vector3(0, -48, 0)},
	]
	for fs in fire_specs:
		var qm := QuadMesh.new()
		qm.size = fs["size"]
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.material_override = smelter_fire_mat
		mi.position = fs["pos"]
		mi.rotation_degrees = fs["rot"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

	# Warm flickering furnace OmniLight
	smelter_light = OmniLight3D.new()
	smelter_light.position = Vector3(0.0, 1.75, 1.55)
	smelter_light.light_color = Color(1.0, 0.48, 0.12)
	smelter_light.light_energy = 2.1
	smelter_light.omni_range = 10.5
	root.add_child(smelter_light)

	# Side exhaust duct pipes & pressure gauge on smelter for authentic scrapyard detail!
	_add_cyl(root, 0.14, 0.14, 2.4, Vector3(-1.95, 2.1, -0.35), iron_dark, 10)
	_add_cyl(root, 0.14, 0.14, 0.9, Vector3(-1.75, 3.2, -0.35), iron_dark, 10, Vector3(0, 0, 90))
	_add_cyl(root, 0.18, 0.18, 0.08, Vector3(1.56, 2.25, 1.38), _make_mat(Color(0.88, 0.86, 0.78), 0.35), 12, Vector3(90, 0, 0))
	_add_cyl(root, 0.21, 0.21, 0.05, Vector3(1.56, 2.25, 1.35), iron_dark, 12, Vector3(90, 0, 0))

	# Industrial neon sign board above hood
	var sign_bg := _add_box(root, Vector3(2.85, 0.56, 0.16), Vector3(0.0, 4.18, 1.38), _make_mat(Color(0.07, 0.09, 0.09), 0.45, 0.3))
	var lbl := Label3D.new()
	lbl.text = "SCHMELZOFEN"
	lbl.font_size = 64
	lbl.modulate = Color(1.0, 0.84, 0.24)
	lbl.position = Vector3(0.0, 0.0, 0.10)
	lbl.pixel_size = 0.0054
	sign_bg.add_child(lbl)

func _build_laptop_station() -> void:
	# Directly inspired by Screenshot #1: industrial workbench, beige retro CRT monitor,
	# tilted keyboard, coffee mug, PC tower underneath, and 4 chunky numbered USB dock towers
	# with golden Bitcoin medallions!
	var root := Node3D.new()
	root.name = "LaptopStation"
	root.position = LAPTOP_POS
	root.rotation_degrees = Vector3(0.0, -14.0, 0.0)
	add_child(root)

	var desk_top := ProceduralTextures.get_rusted_iron_material(Color(0.46, 0.36, 0.26), 1.5)
	var desk_frame := ProceduralTextures.get_rusted_iron_material(Color(0.24, 0.25, 0.28), 2.0)
	var beige_pc := _make_mat(Color(0.84, 0.80, 0.68), 0.58, 0.08)
	var beige_dark := _make_mat(Color(0.68, 0.64, 0.54), 0.65, 0.08)
	var dark_key := _make_mat(Color(0.18, 0.19, 0.21), 0.68, 0.15)
	var crt_screen := _make_mat(Color(0.04, 0.14, 0.07), 0.18, 0.1, Color(0.06, 0.34, 0.14), 1.0)
	var dock_body := ProceduralTextures.get_rusted_iron_material(Color(0.22, 0.23, 0.25), 2.0)
	var mug_mat := _make_mat(Color(0.28, 0.62, 0.58), 0.35, 0.1)

	# Heavy workbench top + steel frame legs + under-desk retro PC tower
	_add_box(root, Vector3(3.35, 0.11, 1.42), Vector3(0.0, 0.96, 0.0), desk_top)
	_add_box(root, Vector3(3.25, 0.08, 1.32), Vector3(0.0, 0.87, 0.0), desk_frame)
	for lx in [-1.52, 1.52]:
		for lz in [-0.56, 0.56]:
			_add_box(root, Vector3(0.11, 0.94, 0.11), Vector3(lx, 0.47, lz), desk_frame)
	# Under-desk PC tower
	_add_box(root, Vector3(0.54, 0.62, 0.64), Vector3(0.88, 0.31, -0.10), beige_dark)
	_add_box(root, Vector3(0.38, 0.06, 0.04), Vector3(0.88, 0.48, 0.23), dark_key)
	# Coffee mug on left of keyboard (just like Screenshot #1!)
	_add_cyl(root, 0.065, 0.058, 0.14, Vector3(-1.38, 1.08, 0.34), mug_mat, 10)

	# Retro CRT Monitor with recessed bezel
	_add_box(root, Vector3(0.96, 0.78, 0.42), Vector3(-0.78, 1.50, -0.10), beige_pc)
	_add_box(root, Vector3(0.70, 0.58, 0.32), Vector3(-0.78, 1.48, -0.44), beige_dark)
	_add_box(root, Vector3(0.46, 0.14, 0.38), Vector3(-0.78, 1.08, -0.12), beige_dark)
	var scr := _add_box(root, Vector3(0.76, 0.56, 0.04), Vector3(-0.78, 1.52, 0.12), crt_screen)
	# Red power button on monitor bezel
	_add_box(root, Vector3(0.05, 0.05, 0.03), Vector3(-0.40, 1.18, 0.12), _make_mat(Color(0.92, 0.24, 0.16), 0.3))
	# Tilted mechanical keyboard
	_add_box(root, Vector3(0.76, 0.05, 0.28), Vector3(-0.78, 1.04, 0.40), beige_pc, Vector3(9.0, 0.0, 0.0))
	_add_box(root, Vector3(0.66, 0.025, 0.20), Vector3(-0.78, 1.07, 0.40), dark_key, Vector3(9.0, 0.0, 0.0))

	laptop_screen_label = Label3D.new()
	laptop_screen_label.text = "USB-LESER\n\n1: FREI\n2: [GESPERRT]\n3: [GESPERRT]\n4: [GESPERRT]"
	laptop_screen_label.font_size = 24
	laptop_screen_label.modulate = Color(0.45, 1.0, 0.58)
	laptop_screen_label.position = Vector3(0.0, 0.0, 0.03)
	laptop_screen_label.pixel_size = 0.0020
	scr.add_child(laptop_screen_label)

	# 4 Chunky Industrial USB Docking Bays on right side of desk (like Screenshot #1!)
	_add_box(root, Vector3(1.56, 0.16, 0.58), Vector3(0.68, 1.09, -0.02), dock_body)
	usb_slot_meshes.clear()
	usb_slot_leds.clear()
	usb_slot_locks.clear()

	var gold_medallion := _make_mat(Color(0.98, 0.72, 0.14), 0.28, 0.65, Color(0.92, 0.58, 0.06), 0.45)
	var silver_ring := _make_mat(Color(0.72, 0.75, 0.78), 0.3, 0.8)

	for i in range(4):
		var sx: float = 0.11 + float(i) * 0.38
		# Dock pedestal
		_add_box(root, Vector3(0.32, 0.28, 0.38), Vector3(sx, 1.31, -0.02), dock_body)
		var nl := Label3D.new()
		nl.text = str(i + 1)
		nl.font_size = 34
		nl.modulate = Color(1.0, 0.86, 0.36)
		nl.position = Vector3(sx, 1.34, 0.18)
		nl.pixel_size = 0.0034
		root.add_child(nl)

		# 3 Glowing amber LED dots row on front of dock
		var led := _add_box(root, Vector3(0.22, 0.045, 0.04), Vector3(sx, 1.21, 0.18), _make_mat(Color(0.22, 0.25, 0.22), 0.3))
		usb_slot_leds.append(led)

		# Red/dark lock cap when hub port isn't unlocked yet
		var lock := _add_box(root, Vector3(0.26, 0.08, 0.24), Vector3(sx, 1.49, -0.02), _make_mat(Color(0.52, 0.16, 0.14), 0.55))
		usb_slot_locks.append(lock)

		# Detailed chunky USB Stick tower with keychain ring & golden emblem medallion!
		var stick_grp := Node3D.new()
		stick_grp.position = Vector3(sx, 1.72, -0.02)
		var sbody := _add_box(stick_grp, Vector3(0.22, 0.44, 0.10), Vector3.ZERO, _make_mat(Color(0.22, 0.20, 0.19), 0.45, 0.35))
		sbody.name = "Body"
		# Keychain loop at top
		_add_cyl(stick_grp, 0.07, 0.07, 0.04, Vector3(0.0, 0.26, 0.0), silver_ring, 10, Vector3(90, 0, 0))
		# Golden circular emblem on front face
		_add_cyl(stick_grp, 0.09, 0.09, 0.025, Vector3(0.0, 0.02, 0.055), gold_medallion, 12, Vector3(90, 0, 0))
		stick_grp.visible = false
		root.add_child(stick_grp)
		usb_slot_meshes.append(stick_grp)

	# Overhead hanging terminal sign
	var top_sign := _add_box(root, Vector3(2.45, 0.42, 0.10), Vector3(0.0, 2.48, -0.58), _make_mat(Color(0.08, 0.11, 0.12), 0.5))
	var sl := Label3D.new()
	sl.text = "USB-LESER [E]"
	sl.font_size = 48
	sl.modulate = Color(0.45, 0.98, 0.62)
	sl.position = Vector3(0.0, 0.0, 0.06)
	sl.pixel_size = 0.0044
	top_sign.add_child(sl)

func _build_shop_kiosk() -> void:
	var root := Node3D.new()
	root.name = "ShopKiosk"
	root.position = SHOP_POS
	root.rotation_degrees = Vector3(0.0, -38.0, 0.0)
	add_child(root)

	var body_mat := ProceduralTextures.get_rusted_iron_material(Color(0.24, 0.29, 0.36), 2.0)
	var hazard_m := ProceduralTextures.get_hazard_material(3.0, 0.4)
	_add_box(root, Vector3(2.3, 2.35, 1.15), Vector3(0.0, 1.175, 0.0), body_mat)
	_add_box(root, Vector3(2.45, 0.22, 1.28), Vector3(0.0, 2.42, 0.0), hazard_m)
	var scr := _add_box(root, Vector3(1.72, 1.08, 0.06), Vector3(0.0, 1.50, 0.58), _make_mat(Color(0.06, 0.12, 0.18), 0.2, 0.1, Color(0.14, 0.42, 0.72), 0.85))
	var lbl := Label3D.new()
	lbl.text = "SCHROTT-SHOP\nSKILL-TREE\n[E] oder [B]"
	lbl.font_size = 44
	lbl.modulate = Color(1.0, 0.88, 0.35)
	lbl.position = Vector3(0.0, 0.0, 0.04)
	lbl.pixel_size = 0.0044
	scr.add_child(lbl)

func _build_landfill_perimeter_and_cranes() -> void:
	var wall_mat := ProceduralTextures.get_concrete_material()
	var crane_mat := ProceduralTextures.get_rusted_iron_material(Color(0.82, 0.48, 0.14), 3.0)
	var steel_dark := ProceduralTextures.get_rusted_iron_material(Color(0.24, 0.25, 0.28), 2.0)

	# Perimeter concrete retaining walls
	_add_box(self, Vector3(58.0, 5.2, 1.5), Vector3(0.0, 2.4, -55.2), wall_mat)
	_add_box(self, Vector3(1.5, 5.2, 68.0), Vector3(-27.2, 2.4, -22.0), wall_mat)
	_add_box(self, Vector3(1.5, 5.2, 68.0), Vector3(27.2, 2.4, -22.0), wall_mat)
	_add_box(self, Vector3(58.0, 4.4, 1.5), Vector3(0.0, 2.0, 10.6), wall_mat)

	# 2 Detailed Industrial Tower Cranes with open-frame masts, cabs & hanging scrap hooks
	var crane_coords: Array[Dictionary] = [
		{"pos": Vector3(-23.5, 0.0, -45.0), "rot": 34.0},
		{"pos": Vector3(24.5, 0.0, -33.0), "rot": -132.0},
	]
	for c in crane_coords:
		var cr := Node3D.new()
		cr.position = c["pos"]
		cr.rotation_degrees = Vector3(0.0, float(c["rot"]), 0.0)
		add_child(cr)
		# 4 corner tower legs (lattice feel instead of solid block!)
		for lx in [-0.72, 0.72]:
			for lz in [-0.72, 0.72]:
				_add_box(cr, Vector3(0.24, 22.0, 0.24), Vector3(lx, 11.0, lz), crane_mat)
		for y in [3.0, 7.0, 11.0, 15.0, 19.0]:
			_add_box(cr, Vector3(1.65, 0.20, 1.65), Vector3(0.0, y, 0.0), crane_mat)
		# Operator cab + boom arm + counterweight
		_add_box(cr, Vector3(2.2, 2.0, 2.4), Vector3(0.0, 20.6, 0.5), steel_dark)
		_add_box(cr, Vector3(1.1, 1.1, 25.0), Vector3(0.0, 21.8, 8.2), crane_mat)
		_add_box(cr, Vector3(2.4, 1.8, 3.0), Vector3(0.0, 21.4, -4.2), wall_mat)
		# Hanging cable & suspended appliance/container
		_add_cyl(cr, 0.06, 0.06, 9.5, Vector3(0.0, 16.5, 16.5), steel_dark, 6)
		_add_box(cr, Vector3(1.7, 1.7, 1.7), Vector3(0.0, 11.3, 16.5), _make_mat(Color(0.30, 0.44, 0.52), 0.55, 0.35))

func _build_sector_markers() -> void:
	var pole_mat := ProceduralTextures.get_rusted_iron_material(Color(0.26, 0.26, 0.28), 2.0)
	var sign_mat := _make_mat(Color(0.10, 0.12, 0.14), 0.62, 0.25)
	var markers: Array[Dictionary] = [
		{"z": -7.5, "text": "SEKTOR 1\nHAUSMÜLL", "col": Color(0.58, 0.92, 0.55)},
		{"z": -19.0, "text": "SEKTOR 2\nSPERRMÜLL", "col": Color(0.42, 0.82, 0.98)},
		{"z": -31.5, "text": "SEKTOR 3\nELEKTROSCHROTT", "col": Color(0.80, 0.52, 0.98)},
		{"z": -44.5, "text": "SEKTOR 4\nDEPONIE 2010", "col": Color(1.0, 0.78, 0.24)},
	]
	for mk in markers:
		for side in [-24.8, 24.8]:
			var p := Node3D.new()
			p.position = Vector3(side, 0.0, float(mk["z"]))
			p.rotation_degrees = Vector3(0.0, 90.0 if side < 0.0 else -90.0, 0.0)
			add_child(p)
			_add_cyl(p, 0.13, 0.16, 7.6, Vector3(0.0, 3.8, 0.0), pole_mat, 8)
			var board := _add_box(p, Vector3(4.5, 1.45, 0.18), Vector3(0.0, 7.45, 0.0), sign_mat)
			var lbl := Label3D.new()
			lbl.text = str(mk["text"])
			lbl.font_size = 54
			lbl.modulate = mk["col"]
			lbl.position = Vector3(0.0, 0.0, 0.12)
			lbl.pixel_size = 0.0078
			board.add_child(lbl)

func _init_embers() -> void:
	for i in range(22):
		var mi := MeshInstance3D.new()
		mi.mesh = _ember_mesh
		mi.material_override = _ember_mat
		_fx_root.add_child(mi)
		_ember_items.append({
			"node": mi,
			"phase": randf() * 3.0,
			"speed": randf_range(1.4, 2.8),
			"offset": Vector3(randf_range(-0.9, 0.9), 0.0, randf_range(-0.4, 0.4)),
		})

func _build_distant_skyline_and_clouds() -> void:
	# Distant hazy industrial skyline, smokestacks & sunset clouds (like Lost Bitcoin title screen!)
	var haze_mat := _make_mat(Color(0.46, 0.31, 0.24), 0.92, 0.05)
	var bldg_specs: Array[Array] = [
		[-52.0, -78.0, 9.0, 20.0, 8.0],
		[-38.0, -82.0, 12.0, 28.0, 10.0],
		[-22.0, -86.0, 8.0, 16.0, 8.0],
		[-6.0, -84.0, 14.0, 24.0, 9.0],
		[12.0, -88.0, 10.0, 32.0, 10.0],
		[28.0, -82.0, 11.0, 19.0, 9.0],
		[46.0, -78.0, 10.0, 26.0, 9.0],
		[-62.0, -42.0, 10.0, 18.0, 12.0],
		[62.0, -48.0, 11.0, 22.0, 12.0],
	]
	for b in bldg_specs:
		_add_box(self, Vector3(float(b[2]), float(b[3]), float(b[4])), Vector3(float(b[0]), float(b[3]) * 0.5 - 1.0, float(b[1])), haze_mat)
	# Distant industrial smokestacks
	for sx in [-30.0, 18.0, 40.0]:
		_add_cyl(self, 0.85, 1.35, 34.0, Vector3(sx, 16.0, -80.0), haze_mat, 10)

	# Stylized warm sunset low-poly clouds drifting slowly overhead
	var cloud_mat := _make_mat(Color(0.98, 0.78, 0.58), 0.95, 0.0, Color(0.96, 0.68, 0.42), 0.25)
	var cloud_coords: Array[Vector3] = [
		Vector3(-34.0, 28.0, -64.0),
		Vector3(6.0, 32.0, -72.0),
		Vector3(38.0, 26.0, -58.0),
		Vector3(-18.0, 34.0, -42.0),
		Vector3(24.0, 30.0, -34.0),
	]
	for cp in cloud_coords:
		var cg := Node3D.new()
		cg.position = cp
		add_child(cg)
		_add_box(cg, Vector3(9.0, 1.8, 4.2), Vector3.ZERO, cloud_mat)
		_add_box(cg, Vector3(5.6, 2.2, 3.4), Vector3(1.6, 1.1, 0.0), cloud_mat)
		_add_box(cg, Vector3(4.8, 1.6, 3.0), Vector3(-2.4, 0.7, 0.3), cloud_mat)
		_clouds.append(cg)

func spawn_smelter_world_popup(earned: float) -> void:
	if _world_popups.size() > 14:
		return
	var lbl := Label3D.new()
	lbl.text = "+%s" % GameState.format_money(earned)
	lbl.font_size = 52
	lbl.modulate = Color(1.0, 0.88, 0.24)
	lbl.outline_modulate = Color(0.08, 0.04, 0.01)
	lbl.outline_size = 10
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.pixel_size = 0.0055
	lbl.position = SMELTER_MOUTH_POS + Vector3(randf_range(-0.65, 0.65), 1.05, randf_range(-0.2, 0.35))
	_fx_root.add_child(lbl)
	_world_popups.append({"node": lbl, "life": 0.95, "max_life": 0.95})

func spawn_coin_burst(count: int = 8) -> void:
	var n: int = clampi(count, 2, 18)
	for i in range(n):
		if _coin_burst_items.size() > 70:
			break
		var mi := MeshInstance3D.new()
		mi.mesh = _coin_mesh
		mi.material_override = _coin_mat
		mi.position = SMELTER_MOUTH_POS + Vector3(randf_range(-0.6, 0.6), randf_range(0.0, 0.5), randf_range(-0.3, 0.4))
		_fx_root.add_child(mi)
		_coin_burst_items.append({
			"node": mi,
			"vel": Vector3(randf_range(-2.2, 2.2), randf_range(3.8, 6.8), randf_range(-1.8, 2.4)),
			"life": randf_range(0.65, 1.15),
		})

func _process(dt: float) -> void:
	_time += dt

	if smelter_light:
		var combo_boost: float = clampf((GameState.smelter_combo - 1.0) * 1.1, 0.0, 2.0)
		smelter_light.light_energy = 2.0 + combo_boost + sin(_time * 17.0) * 0.35 + cos(_time * 29.0) * 0.18
	if smelter_fire_mat:
		smelter_fire_mat.set_shader_parameter("intensity", clampf(1.0 + (GameState.smelter_combo - 1.0) * 0.7, 0.9, 2.6))

	for e in _ember_items:
		var mi: MeshInstance3D = e["node"]
		var t: float = fmod(_time * float(e["speed"]) + float(e["phase"]), 1.8) / 1.8
		var base_off: Vector3 = e["offset"]
		mi.position = SMELTER_MOUTH_POS + Vector3(
			base_off.x + sin(_time * 4.0 + float(e["phase"])) * 0.28,
			t * 3.5,
			base_off.z + cos(_time * 3.5 + float(e["phase"])) * 0.22
		)
		var sc: float = (1.0 - t) * 1.1
		mi.scale = Vector3(sc, sc, sc)

	for i in range(_coin_burst_items.size() - 1, -1, -1):
		var c: Dictionary = _coin_burst_items[i]
		var mi: MeshInstance3D = c["node"]
		var vel: Vector3 = c["vel"]
		vel.y -= 11.5 * dt
		mi.position += vel * dt
		mi.rotation.x += 9.0 * dt
		mi.rotation.y += 12.0 * dt
		c["vel"] = vel
		c["life"] = float(c["life"]) - dt
		if float(c["life"]) <= 0.0:
			mi.queue_free()
			_coin_burst_items.remove_at(i)

	for c_node in _clouds:
		c_node.position.x += 0.35 * dt
		if c_node.position.x > 65.0:
			c_node.position.x = -65.0

	for i in range(_world_popups.size() - 1, -1, -1):
		var wp: Dictionary = _world_popups[i]
		var lbl: Label3D = wp["node"]
		wp["life"] = float(wp["life"]) - dt
		var r: float = clampf(float(wp["life"]) / float(wp["max_life"]), 0.0, 1.0)
		lbl.position.y += 1.45 * dt
		lbl.modulate.a = r
		lbl.outline_modulate.a = r
		if float(wp["life"]) <= 0.0:
			lbl.queue_free()
			_world_popups.remove_at(i)

	_update_laptop_3d_visuals()

func _update_laptop_3d_visuals() -> void:
	var unlocked: int = GameState.get_unlocked_usb_ports()
	var lines: PackedStringArray = ["USB-LESER"]
	for i in range(4):
		var slot: Dictionary = GameState.laptop_slots[i]
		var is_unlocked: bool = i < unlocked
		usb_slot_locks[i].visible = not is_unlocked

		var stick_grp: Node3D = usb_slot_meshes[i]
		var led_mesh: MeshInstance3D = usb_slot_leds[i]
		var led_mat: StandardMaterial3D = led_mesh.material_override as StandardMaterial3D

		if not is_unlocked:
			stick_grp.visible = false
			if led_mat:
				led_mat.albedo_color = Color(0.22, 0.14, 0.14)
				led_mat.emission_enabled = false
			lines.append("%d: [GESPERRT]" % (i + 1))
			continue

		if bool(slot["occupied"]):
			stick_grp.visible = true
			var usb: Dictionary = slot["usb"]
			var body_mi: MeshInstance3D = stick_grp.get_node_or_null("Body") as MeshInstance3D
			if body_mi and body_mi.material_override is StandardMaterial3D:
				(body_mi.material_override as StandardMaterial3D).albedo_color = (usb.get("color", Color(0.26, 0.24, 0.22)) as Color).darkened(0.35)
			var st: String = str(slot["state"])
			var pct: int = int(round(float(slot["progress"]) * 100.0))
			if st == "virus_blocked":
				lines.append("%d: ! VIRUS !" % (i + 1))
				if led_mat:
					led_mat.albedo_color = Color(1.0, 0.2, 0.2)
					led_mat.emission_enabled = true
					led_mat.emission = Color(1.0, 0.15, 0.15)
			elif st == "vault_locked":
				lines.append("%d: TRESOR [E]" % (i + 1))
				if led_mat:
					led_mat.albedo_color = Color(1.0, 0.65, 0.15)
					led_mat.emission_enabled = true
					led_mat.emission = Color(1.0, 0.6, 0.1)
			else:
				lines.append("%d: LESE %d%%" % [i + 1, pct])
				if led_mat:
					led_mat.albedo_color = Color(1.0, 0.85, 0.25)
					led_mat.emission_enabled = true
					led_mat.emission = Color(1.0, 0.78, 0.18)
		else:
			stick_grp.visible = false
			if led_mat:
				led_mat.albedo_color = Color(0.18, 0.26, 0.20)
				led_mat.emission_enabled = false
			lines.append("%d: FREI" % (i + 1))

	if not GameState.usb_pouch.is_empty():
		lines.append("[E] +%d einstecken" % GameState.usb_pouch.size())
	if laptop_screen_label:
		laptop_screen_label.text = "\n".join(lines)
