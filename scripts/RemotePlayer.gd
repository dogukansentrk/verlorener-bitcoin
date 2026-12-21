extends Node3D
class_name RemotePlayer

# Animated 3D multiplayer avatar representing another player in the landfill!
# Shows hard hat, colored worker vest, animated walking legs, held active tool
# (Hand / Vacuum Cannon / Detector), and floating name tag.

var peer_id: int = 0
var display_name: String = "Spieler"
var target_pos: Vector3 = Vector3(0, 0, 4.8)
var target_yaw: float = 0.0
var active_tool: int = 0
var is_sucking: bool = false

var _name_lbl: Label3D
var _leg_l: MeshInstance3D
var _leg_r: MeshInstance3D
var _tool_hand: Node3D
var _tool_vac: Node3D
var _tool_det: Node3D
var _vac_beam: MeshInstance3D
var _walk_phase: float = 0.0

func setup(p_id: int, p_name: String, vest_col: Color) -> void:
	peer_id = p_id
	display_name = p_name
	_build_avatar(vest_col)

func _make_mat(col: Color, rough: float = 0.55, metal: float = 0.15, emit: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	return m

func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _build_avatar(vest_col: Color) -> void:
	var pants_mat := _make_mat(Color(0.18, 0.24, 0.34), 0.8)
	var vest_mat := _make_mat(vest_col, 0.55, 0.15)
	var stripe_mat := _make_mat(Color(0.95, 0.96, 0.98), 0.35, 0.1, Color(0.9, 0.95, 1.0), 0.45)
	var skin_mat := _make_mat(Color(0.92, 0.76, 0.62), 0.75)
	var hat_mat := _make_mat(Color(0.98, 0.78, 0.12), 0.4, 0.15)

	# Legs
	_leg_l = _add_box(self, Vector3(0.22, 0.68, 0.24), Vector3(-0.15, 0.34, 0.0), pants_mat)
	_leg_r = _add_box(self, Vector3(0.22, 0.68, 0.24), Vector3(0.15, 0.34, 0.0), pants_mat)
	# Torso + reflective safety stripe + backpack
	_add_box(self, Vector3(0.56, 0.66, 0.34), Vector3(0.0, 1.02, 0.0), vest_mat)
	_add_box(self, Vector3(0.58, 0.09, 0.36), Vector3(0.0, 0.96, 0.0), stripe_mat)
	_add_box(self, Vector3(0.40, 0.48, 0.22), Vector3(0.0, 1.04, 0.26), _make_mat(Color(0.24, 0.26, 0.30), 0.65))
	# Head + safety hard hat
	_add_box(self, Vector3(0.36, 0.36, 0.36), Vector3(0.0, 1.56, 0.0), skin_mat)
	_add_box(self, Vector3(0.42, 0.18, 0.44), Vector3(0.0, 1.76, -0.02), hat_mat)
	_add_box(self, Vector3(0.38, 0.05, 0.14), Vector3(0.0, 1.68, -0.26), hat_mat)
	# Eyes
	var eye_m := _make_mat(Color(0.08, 0.09, 0.10), 0.3)
	_add_box(self, Vector3(0.06, 0.06, 0.04), Vector3(-0.09, 1.58, -0.18), eye_m)
	_add_box(self, Vector3(0.06, 0.06, 0.04), Vector3(0.09, 1.58, -0.18), eye_m)

	# Held tool mount on right hand
	var mount := Node3D.new()
	mount.position = Vector3(0.38, 1.08, -0.35)
	add_child(mount)

	_tool_hand = Node3D.new()
	mount.add_child(_tool_hand)
	_add_box(_tool_hand, Vector3(0.16, 0.16, 0.38), Vector3(0.0, 0.0, 0.08), hat_mat)

	_tool_vac = Node3D.new()
	mount.add_child(_tool_vac)
	_add_box(_tool_vac, Vector3(0.18, 0.18, 0.72), Vector3(0.0, 0.0, -0.12), _make_mat(Color(0.20, 0.21, 0.24), 0.4, 0.6))
	_add_box(_tool_vac, Vector3(0.22, 0.22, 0.28), Vector3(0.0, 0.0, 0.18), _make_mat(Color(0.92, 0.46, 0.12), 0.4))
	# Translucent suction beam cone when vacuuming!
	_vac_beam = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 0.45
	cm.height = 1.9
	cm.radial_segments = 10
	_vac_beam.mesh = cm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.35, 0.92, 1.0, 0.28)
	bmat.emission_enabled = true
	bmat.emission = Color(0.25, 0.85, 1.0)
	bmat.emission_energy_multiplier = 1.1
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_vac_beam.material_override = bmat
	_vac_beam.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_vac_beam.position = Vector3(0.0, 0.0, -1.45)
	_vac_beam.visible = false
	_tool_vac.add_child(_vac_beam)

	_tool_det = Node3D.new()
	mount.add_child(_tool_det)
	_add_box(_tool_det, Vector3(0.08, 0.08, 0.52), Vector3(0.0, 0.0, -0.10), _make_mat(Color(0.22, 0.68, 0.92), 0.3, 0.4))

	# Floating Nameplate
	_name_lbl = Label3D.new()
	_name_lbl.text = display_name
	_name_lbl.font_size = 44
	_name_lbl.modulate = Color(1.0, 0.95, 0.72)
	_name_lbl.outline_modulate = Color(0.05, 0.05, 0.07)
	_name_lbl.outline_size = 10
	_name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_lbl.position = Vector3(0.0, 2.22, 0.0)
	_name_lbl.pixel_size = 0.0055
	add_child(_name_lbl)

func apply_network_state(pos: Vector3, yaw_val: float, tool_idx: int, sucking: bool) -> void:
	target_pos = pos
	target_yaw = yaw_val
	active_tool = tool_idx
	is_sucking = sucking

func _process(dt: float) -> void:
	var prev_pos: Vector3 = position
	position = position.lerp(target_pos, minf(1.0, dt * 14.0))
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, dt * 14.0))

	var move_speed: float = Vector2(position.x - prev_pos.x, position.z - prev_pos.z).length() / maxf(0.001, dt)
	if move_speed > 0.35:
		_walk_phase += dt * 11.0
		_leg_l.rotation.x = sin(_walk_phase) * 0.55
		_leg_r.rotation.x = -sin(_walk_phase) * 0.55
	else:
		_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.0, dt * 10.0)
		_leg_r.rotation.x = lerpf(_leg_r.rotation.x, 0.0, dt * 10.0)

	_tool_hand.visible = (active_tool == 0)
	_tool_vac.visible = (active_tool == 1)
	_tool_det.visible = (active_tool == 2)
	_vac_beam.visible = (active_tool == 1 and is_sucking)
