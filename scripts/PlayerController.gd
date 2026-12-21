extends Node3D
class_name PlayerController

# First-person controller with smooth height-following over carvable trash heaps,
# 3 tactile 3D viewmodel tools (Hands/Claw, Vacuum Cannon, USB Detector/Magnet),
# and context interactions with the Smelter, Laptop Desk, Shop Kiosk, and Landfill.

signal open_laptop_requested
signal open_shop_requested
signal context_prompt_changed(prompt: String)
signal target_info_changed(info: Dictionary)
signal detector_updated(info: Dictionary)

const EYE_HEIGHT: float = 1.84
const GRAVITY: float = 20.0
const BOUNDS_X: float = 26.2
const BOUNDS_Z_MIN: float = -54.0
const BOUNDS_Z_MAX: float = 8.6

var camera: Camera3D
var trash_field: TrashField
var base_builder: BaseBuilder

var yaw: float = 0.0
var pitch: float = -0.08
var vel_y: float = 0.0
var on_ground: bool = true
var input_enabled: bool = false
var is_vacuum_sucking: bool = false

# Tool viewmodels
var _tool_pivot: Node3D
var _hand_model: Node3D
var _hand_carried_mesh: MeshInstance3D
var _hand_trash_meshes: Array[ArrayMesh] = []
var _hand_last_type: int = -1
var _vacuum_model: Node3D
var _vacuum_nozzle_tip: Node3D
var _vacuum_vortex: MeshInstance3D
var _detector_model: Node3D
var _detector_led_mat: StandardMaterial3D

var _bob_phase: float = 0.0
var _recoil: float = 0.0
var _grab_cd: float = 0.0
var _vacuum_accum: float = 0.0
var _blow_accum: float = 0.0
var _magnet_cd: float = 0.0
var _radar_ping_timer: float = 0.0
var _blocked_msg_cd: float = 0.0
var _targeted_usb_idx: int = -1
var _targeted_trash_idx: int = -1

func _ready() -> void:
	camera = Camera3D.new()
	camera.fov = 74.0
	camera.near = 0.08
	camera.far = 180.0
	camera.position = Vector3(0.0, EYE_HEIGHT, 0.0)
	add_child(camera)

	_build_tool_viewmodels()
	reset_to_spawn()

func reset_to_spawn() -> void:
	position = Vector3(0.0, 0.0, 4.8)
	yaw = 0.0
	pitch = -0.06
	vel_y = 0.0
	on_ground = true
	rotation.y = yaw
	camera.rotation.x = pitch

func _make_mat(col: Color, rough: float = 0.5, metal: float = 0.2, emit: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_e
	return m

func _add_part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _build_tool_viewmodels() -> void:
	_tool_pivot = Node3D.new()
	_tool_pivot.position = Vector3(0.38, -0.34, -0.62)
	camera.add_child(_tool_pivot)

	# --- 1. WEATHERED WORK GLOVE VIEWMODEL ---
	_hand_model = Node3D.new()
	_tool_pivot.add_child(_hand_model)
	var sleeve_mat := ProceduralTextures.get_rusted_iron_material(Color(0.26, 0.34, 0.42), 1.5)
	var cuff_mat := _make_mat(Color(0.12, 0.13, 0.15), 0.78, 0.1)
	var leather_mat: StandardMaterial3D = ProceduralTextures.get_trash_prop_material(0.05, 0.78).duplicate() as StandardMaterial3D
	leather_mat.vertex_color_use_as_albedo = false
	leather_mat.albedo_color = Color(0.68, 0.46, 0.20)

	var arm_mesh := CylinderMesh.new()
	arm_mesh.top_radius = 0.062
	arm_mesh.bottom_radius = 0.072
	arm_mesh.height = 0.40
	arm_mesh.radial_segments = 10
	_add_part(_hand_model, arm_mesh, Vector3(0.07, -0.09, 0.17), sleeve_mat, Vector3(84, -12, 0))
	var cuff_mesh := CylinderMesh.new()
	cuff_mesh.top_radius = 0.072
	cuff_mesh.bottom_radius = 0.072
	cuff_mesh.height = 0.07
	cuff_mesh.radial_segments = 10
	_add_part(_hand_model, cuff_mesh, Vector3(0.04, -0.065, -0.02), cuff_mat, Vector3(84, -12, 0))
	var palm_mesh := BoxMesh.new()
	palm_mesh.size = Vector3(0.13, 0.075, 0.15)
	_add_part(_hand_model, palm_mesh, Vector3(0.02, -0.055, -0.12), leather_mat, Vector3(6, -10, 0))
	var thumb_mesh := BoxMesh.new()
	thumb_mesh.size = Vector3(0.042, 0.048, 0.095)
	_add_part(_hand_model, thumb_mesh, Vector3(-0.06, -0.03, -0.13), leather_mat, Vector3(12, 22, 12))
	var fingers_mesh := BoxMesh.new()
	fingers_mesh.size = Vector3(0.12, 0.052, 0.085)
	_add_part(_hand_model, fingers_mesh, Vector3(0.015, -0.05, -0.22), leather_mat, Vector3(-20, -10, 0))
	_hand_trash_meshes = TrashModels.build_all_meshes()
	_hand_carried_mesh = MeshInstance3D.new()
	_hand_carried_mesh.mesh = _hand_trash_meshes[0]
	var carry_mat := StandardMaterial3D.new()
	carry_mat.vertex_color_use_as_albedo = true
	carry_mat.roughness = 0.65
	carry_mat.metallic = 0.15
	_hand_carried_mesh.material_override = carry_mat
	_hand_carried_mesh.position = Vector3(-0.08, -0.02, -0.24)
	_hand_carried_mesh.rotation_degrees = Vector3(12, 28, -8)
	_hand_carried_mesh.scale = Vector3.ONE * 0.34
	_hand_carried_mesh.visible = false
	_hand_model.add_child(_hand_carried_mesh)

	# --- 2. HEAVY INDUSTRIAL VACUUM CANNON (inspired directly by Screenshot #4!) ---
	_vacuum_model = Node3D.new()
	_tool_pivot.add_child(_vacuum_model)
	var gun_dark := ProceduralTextures.get_rusted_iron_material(Color(0.24, 0.25, 0.28), 2.0)
	var gun_orange := ProceduralTextures.get_rusted_iron_material(Color(0.76, 0.36, 0.12), 2.0)
	var rib_mat := _make_mat(Color(0.12, 0.12, 0.13), 0.72, 0.35)
	var glow_ring := _make_mat(Color(0.98, 0.56, 0.12), 0.2, 0.2, Color(1.0, 0.48, 0.08), 1.4)

	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.088
	barrel.bottom_radius = 0.108
	barrel.height = 0.66
	barrel.radial_segments = 14
	_add_part(_vacuum_model, barrel, Vector3(0.02, -0.04, -0.10), gun_dark, Vector3(90, 0, 0))

	# Ribbed turbine rings near rear intake (just like Screenshot #4!)
	var rib := CylinderMesh.new()
	rib.top_radius = 0.145
	rib.bottom_radius = 0.145
	rib.height = 0.03
	rib.radial_segments = 14
	for rz in [0.06, 0.12, 0.18, 0.24]:
		_add_part(_vacuum_model, rib, Vector3(0.02, -0.05, rz), rib_mat, Vector3(90, 0, 0))

	var body := CylinderMesh.new()
	body.top_radius = 0.135
	body.bottom_radius = 0.135
	body.height = 0.32
	body.radial_segments = 14
	_add_part(_vacuum_model, body, Vector3(0.02, -0.05, 0.14), gun_orange, Vector3(90, 0, 0))

	# Top carry handle & side canister drum
	var handle_bar := BoxMesh.new()
	handle_bar.size = Vector3(0.035, 0.04, 0.24)
	_add_part(_vacuum_model, handle_bar, Vector3(0.02, 0.12, 0.06), gun_dark)
	var canister := CylinderMesh.new()
	canister.top_radius = 0.065
	canister.bottom_radius = 0.065
	canister.height = 0.24
	canister.radial_segments = 12
	_add_part(_vacuum_model, canister, Vector3(-0.12, -0.04, -0.08), gun_dark, Vector3(0, 0, 12))

	var nozzle := CylinderMesh.new()
	nozzle.top_radius = 0.135
	nozzle.bottom_radius = 0.088
	nozzle.height = 0.18
	nozzle.radial_segments = 14
	_add_part(_vacuum_model, nozzle, Vector3(0.02, -0.04, -0.48), gun_dark, Vector3(90, 0, 0))

	var ring := CylinderMesh.new()
	ring.top_radius = 0.105
	ring.bottom_radius = 0.105
	ring.height = 0.035
	ring.radial_segments = 14
	_add_part(_vacuum_model, ring, Vector3(0.02, -0.04, -0.34), glow_ring, Vector3(90, 0, 0))

	_vacuum_nozzle_tip = Node3D.new()
	_vacuum_nozzle_tip.position = Vector3(0.02, -0.04, -0.60)
	_vacuum_model.add_child(_vacuum_nozzle_tip)

	# Translucent swirling suction cone VFX when holding [LMB]!
	_vacuum_vortex = MeshInstance3D.new()
	var vm := CylinderMesh.new()
	vm.top_radius = 0.08
	vm.bottom_radius = 0.56
	vm.height = 2.6
	vm.radial_segments = 12
	vm.cap_top = false
	vm.cap_bottom = false
	_vacuum_vortex.mesh = vm
	var vmat := StandardMaterial3D.new()
	vmat.albedo_color = Color(0.55, 0.92, 1.0, 0.22)
	vmat.emission_enabled = true
	vmat.emission = Color(0.35, 0.85, 1.0)
	vmat.emission_energy_multiplier = 1.2
	vmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	vmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_vacuum_vortex.material_override = vmat
	_vacuum_vortex.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_vacuum_vortex.position = Vector3(0.02, -0.04, -1.85)
	_vacuum_vortex.visible = false
	_vacuum_model.add_child(_vacuum_vortex)

	# --- 3. USB DETECTOR & MAGNET VIEWMODEL ---
	_detector_model = Node3D.new()
	_tool_pivot.add_child(_detector_model)
	var handle := BoxMesh.new()
	handle.size = Vector3(0.11, 0.12, 0.32)
	_add_part(_detector_model, handle, Vector3(0.0, -0.06, 0.06), _make_mat(Color(0.22, 0.25, 0.30), 0.45, 0.5))
	var rod := CylinderMesh.new()
	rod.top_radius = 0.025
	rod.bottom_radius = 0.025
	rod.height = 0.45
	_add_part(_detector_model, rod, Vector3(0.0, -0.05, -0.26), _make_mat(Color(0.75, 0.78, 0.82), 0.3, 0.8), Vector3(90, 0, 0))
	var coil := CylinderMesh.new()
	coil.top_radius = 0.17
	coil.bottom_radius = 0.17
	coil.height = 0.045
	coil.radial_segments = 14
	_add_part(_detector_model, coil, Vector3(0.0, -0.08, -0.48), _make_mat(Color(0.14, 0.58, 0.82), 0.35, 0.4), Vector3(14, 0, 0))
	var led := BoxMesh.new()
	led.size = Vector3(0.07, 0.035, 0.05)
	_detector_led_mat = _make_mat(Color(0.2, 0.95, 0.55), 0.2, 0.1, Color(0.2, 0.95, 0.55), 1.4)
	_add_part(_detector_model, led, Vector3(0.0, 0.015, -0.02), _detector_led_mat)

func _input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		var sens: float = 0.0023 * GameState.sensitivity
		yaw -= mm.relative.x * sens
		pitch = clampf(pitch - mm.relative.y * sens, -1.38, 1.38)
		rotation.y = yaw
		camera.rotation.x = pitch
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_cycle_tool(-1)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_cycle_tool(1)
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				_handle_primary_press()
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				_handle_secondary_press()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("slot_1"):
			GameState.active_tool = 0
			GameState.state_changed.emit()
		elif event.is_action_pressed("slot_2"):
			if GameState.get_level("vacuum") > 0:
				GameState.active_tool = 1
				GameState.state_changed.emit()
			else:
				GameState.toast_requested.emit("Kaufe zuerst den Müll-Staubsauger im Shop [B]!", Color(1.0, 0.72, 0.25))
		elif event.is_action_pressed("slot_3"):
			if GameState.get_level("detector") > 0:
				GameState.active_tool = 2
				GameState.state_changed.emit()
			else:
				GameState.toast_requested.emit("Kaufe zuerst den USB-Detektor im Shop [B]!", Color(0.35, 0.85, 1.0))
		elif event.is_action_pressed("interact"):
			_handle_context_interact()
		elif event.is_action_pressed("throw_item"):
			_handle_secondary_press()

func _cycle_tool(dir: int) -> void:
	var unlocked: Array[int] = [0]
	if GameState.get_level("vacuum") > 0:
		unlocked.append(1)
	if GameState.get_level("detector") > 0:
		unlocked.append(2)
	var idx: int = unlocked.find(GameState.active_tool)
	if idx == -1:
		idx = 0
	idx = (idx + dir + unlocked.size()) % unlocked.size()
	GameState.active_tool = unlocked[idx]
	GameState.state_changed.emit()

func _process(dt: float) -> void:
	_grab_cd = maxf(0.0, _grab_cd - dt)
	_magnet_cd = maxf(0.0, _magnet_cd - dt)
	_blocked_msg_cd = maxf(0.0, _blocked_msg_cd - dt)
	_recoil = maxf(0.0, _recoil - dt * 5.0)

	_update_tool_visibility()

	if not input_enabled:
		return

	_process_movement(dt)
	_process_continuous_tools(dt)
	_process_detector(dt)
	_update_context_prompt()

	if _vacuum_vortex:
		_vacuum_vortex.visible = (GameState.active_tool == 1 and is_vacuum_sucking)
		if _vacuum_vortex.visible:
			_vacuum_vortex.rotation.z += 12.0 * dt
			var pulse: float = 0.92 + sin(Time.get_ticks_msec() * 0.025) * 0.10
			_vacuum_vortex.scale = Vector3(pulse, 1.0, pulse)

	if trash_field:
		trash_field.auto_collect_nearby_usbs(position, 1.55)

func _update_tool_visibility() -> void:
	var t: int = GameState.active_tool
	_hand_model.visible = (t == 0)
	_vacuum_model.visible = (t == 1)
	_detector_model.visible = (t == 2)
	_hand_carried_mesh.visible = (t == 0 and not GameState.carried_trash.is_empty())
	if _hand_carried_mesh.visible:
		var last: Dictionary = GameState.carried_trash[GameState.carried_trash.size() - 1]
		var ltype: int = clampi(int(last.get("type", 0)), 0, _hand_trash_meshes.size() - 1)
		if ltype != _hand_last_type:
			_hand_last_type = ltype
			_hand_carried_mesh.mesh = _hand_trash_meshes[ltype]
		var mat: StandardMaterial3D = _hand_carried_mesh.material_override as StandardMaterial3D
		if mat:
			mat.albedo_color = last.get("color", Color.WHITE)

	# Smooth viewmodel sway & recoil
	var bob_y: float = sin(_bob_phase) * 0.022
	var bob_x: float = cos(_bob_phase * 0.5) * 0.016
	_tool_pivot.position = Vector3(0.38 + bob_x, -0.34 + bob_y, -0.62 + _recoil * 0.09)

func _process_movement(dt: float) -> void:
	var move_dir := Vector3.ZERO
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))

	if Input.is_action_pressed("move_forward"):
		move_dir += forward
	if Input.is_action_pressed("move_back"):
		move_dir -= forward
	if Input.is_action_pressed("move_right"):
		move_dir += right
	if Input.is_action_pressed("move_left"):
		move_dir -= right

	var speed: float = GameState.get_move_speed()
	if Input.is_action_pressed("sprint"):
		speed *= 1.45

	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()
		position.x += move_dir.x * speed * dt
		position.z += move_dir.z * speed * dt
		_bob_phase += dt * (11.5 if Input.is_action_pressed("sprint") else 8.2)
	else:
		_bob_phase = lerpf(_bob_phase, 0.0, dt * 6.0)

	# Keep inside landfill perimeter & out of solid smelter/desk boxes
	position.x = clampf(position.x, -BOUNDS_X, BOUNDS_X)
	position.z = clampf(position.z, BOUNDS_Z_MIN, BOUNDS_Z_MAX)
	_push_out_of_box(BaseBuilder.SMELTER_POS, 2.15, 1.85)
	_push_out_of_box(BaseBuilder.LAPTOP_POS, 1.85, 1.15)
	_push_out_of_box(BaseBuilder.SHOP_POS, 1.5, 1.1)

	# Smooth walkable height over carvable trash heaps!
	var ground_y: float = 0.0
	if trash_field:
		ground_y = trash_field.get_ground_height(position.x, position.z)

	if on_ground and Input.is_action_just_pressed("jump"):
		vel_y = 6.8 + float(GameState.get_level("boots")) * 0.75
		on_ground = false

	if not on_ground:
		vel_y -= GRAVITY * dt
		position.y += vel_y * dt
		if position.y <= ground_y:
			position.y = ground_y
			vel_y = 0.0
			on_ground = true
	else:
		# Never let camera/feet dip below terrain height when running uphill!
		if ground_y >= position.y:
			position.y = ground_y
		else:
			position.y = lerpf(position.y, ground_y, minf(1.0, dt * 16.0))
			if position.y < ground_y:
				position.y = ground_y

func _push_out_of_box(center: Vector3, half_x: float, half_z: float) -> void:
	var dx: float = position.x - center.x
	var dz: float = position.z - center.z
	if absf(dx) < half_x and absf(dz) < half_z:
		var ox: float = half_x - absf(dx)
		var oz: float = half_z - absf(dz)
		if ox < oz:
			position.x += ox if dx >= 0.0 else -ox
		else:
			position.z += oz if dz >= 0.0 else -oz

func _cam_origin() -> Vector3:
	return camera.global_position

func _cam_dir() -> Vector3:
	return -camera.global_transform.basis.z.normalized()

func _is_near_smelter() -> bool:
	return position.distance_to(BaseBuilder.SMELTER_POS) <= 7.6

func _is_near_laptop() -> bool:
	return position.distance_to(BaseBuilder.LAPTOP_POS) <= 3.8

func _is_near_shop() -> bool:
	return position.distance_to(BaseBuilder.SHOP_POS) <= 3.8

func _handle_context_interact() -> void:
	_targeted_usb_idx = -1
	_targeted_trash_idx = -1
	if _is_near_laptop():
		var plugged: int = GameState.insert_usbs_into_laptop()
		if plugged > 0:
			GameState.toast_requested.emit("%d USB-Stick(s) in den Laptop eingesteckt!" % plugged, Color(0.45, 0.98, 0.6))
		open_laptop_requested.emit()
		return
	if _is_near_shop():
		open_shop_requested.emit()
		return
	if _is_near_smelter() and not GameState.carried_trash.is_empty():
		_throw_carried_to_smelter(mini(4, GameState.carried_trash.size()))
		return
	_try_hand_grab()

func _handle_primary_press() -> void:
	# Allow clicking stations directly when close
	if _is_near_laptop() and _looking_near(BaseBuilder.LAPTOP_POS + Vector3(0, 1.2, 0), 0.80):
		var plugged: int = GameState.insert_usbs_into_laptop()
		if plugged > 0:
			GameState.toast_requested.emit("%d USB-Stick(s) eingesteckt!" % plugged, Color(0.45, 0.98, 0.6))
		open_laptop_requested.emit()
		return
	if _is_near_shop() and _looking_near(BaseBuilder.SHOP_POS + Vector3(0, 1.3, 0), 0.80):
		open_shop_requested.emit()
		return

	if GameState.active_tool == 0:
		if _is_near_smelter() and not GameState.carried_trash.is_empty():
			_throw_carried_to_smelter(mini(3, GameState.carried_trash.size()))
			return
		_try_hand_grab()
	elif GameState.active_tool == 2:
		_try_magnet_pulse()

func _handle_secondary_press() -> void:
	if GameState.carried_trash.is_empty():
		return
	if _is_near_smelter():
		_throw_carried_to_smelter(mini(3, GameState.carried_trash.size()))
	else:
		GameState.toast_requested.emit("Geh näher an den Schmelzofen, um Müll zu verbrennen!", Color(1.0, 0.65, 0.25))

func _looking_near(target_pos: Vector3, min_dot: float) -> bool:
	var to_t: Vector3 = (target_pos - _cam_origin()).normalized()
	return to_t.dot(_cam_dir()) >= min_dot

func _try_hand_grab() -> void:
	if _grab_cd > 0.0 or not trash_field:
		return
	# Strictly pick up ONLY the exact USB or trash item pierced by the crosshair dot!
	var reach: float = 5.4 + float(GameState.get_level("gloves")) * 0.6
	var usb_idx: int = _targeted_usb_idx if _targeted_usb_idx != -1 else trash_field.find_looked_at_usb(_cam_origin(), _cam_dir(), reach)
	if usb_idx != -1:
		trash_field.collect_world_usb(usb_idx)
		_targeted_usb_idx = -1
		_recoil = 0.6
		_grab_cd = 0.16
		return

	var cap: int = GameState.get_current_capacity()
	if GameState.carried_trash.size() >= cap:
		GameState.toast_requested.emit("Hände/Tank voll (%d/%d)! Ab in den Schmelzofen!" % [GameState.carried_trash.size(), cap], Color(1.0, 0.72, 0.2))
		return

	var target_idx: int = _targeted_trash_idx
	if target_idx == -1:
		var found: Dictionary = trash_field.find_looked_at_trash(_cam_origin(), _cam_dir(), reach)
		if not found.is_empty():
			target_idx = int(found["idx"])
	if target_idx == -1:
		return

	var fly_to: Vector3 = _cam_origin() + _cam_dir() * 0.55 + Vector3(0.2, -0.25, 0.0)
	var picked: Dictionary = trash_field.harvest_exact_trash(target_idx, fly_to)
	if not picked.is_empty():
		GameState.carried_trash.append(picked)
		_targeted_trash_idx = -1
		SoundFX.play("grab", randf_range(0.92, 1.12))
		_recoil = 0.8
		_grab_cd = GameState.get_hand_cooldown()
		GameState.state_changed.emit()

func _try_magnet_pulse() -> void:
	if GameState.get_level("detector") < 2:
		GameState.toast_requested.emit("Upgrade den Detektor auf Lv2 im Shop [B] für den Magnet-Impuls!", Color(0.35, 0.85, 1.0))
		return
	if _magnet_cd > 0.0 or not trash_field:
		return
	_magnet_cd = 1.8
	_recoil = 1.0
	SoundFX.play("magnet_pulse")
	var rad: float = 9.0 if GameState.get_level("detector") == 2 else 15.0
	var pulled: int = trash_field.trigger_magnet_pulse(position, rad)
	if pulled > 0:
		GameState.toast_requested.emit("🧲 Magnet-Impuls! %d USB-Stick(s) rausgezogen!" % pulled, Color(0.3, 0.95, 0.95))
	else:
		GameState.toast_requested.emit("🧲 Magnet-Impuls! Kein freiliegender USB in Reichweite.", Color(0.75, 0.82, 0.9))

func _throw_carried_to_smelter(count: int) -> void:
	if not trash_field or GameState.carried_trash.is_empty():
		return
	var start_p: Vector3 = _vacuum_nozzle_tip.global_position if GameState.active_tool == 1 else (_cam_origin() + _cam_dir() * 0.65)
	var tossed: int = 0
	for _i in range(count):
		if GameState.carried_trash.is_empty():
			break
		var it: Dictionary = GameState.carried_trash.pop_back()
		trash_field.launch_trash_to_smelter(start_p, BaseBuilder.SMELTER_MOUTH_POS + Vector3(randf_range(-0.4, 0.4), randf_range(-0.2, 0.25), 0.0), it)
		tossed += 1
	if tossed > 0:
		SoundFX.play("toss", randf_range(0.95, 1.15))
		_recoil = 0.7
		GameState.state_changed.emit()

func _process_continuous_tools(dt: float) -> void:
	is_vacuum_sucking = false
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or not trash_field:
		return

	# Allow smooth hold-to-grab with Hand tool too (respects slow starter cooldown!)
	if GameState.active_tool == 0:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _grab_cd <= 0.0 and not _is_near_smelter() and not _is_near_laptop() and not _is_near_shop():
			_try_hand_grab()
		return

	if GameState.active_tool != 1 or GameState.get_level("vacuum") <= 0:
		return

	# Vacuum SUCTION (Hold LMB)
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		is_vacuum_sucking = true
		var cap: int = GameState.get_current_capacity()
		var has_recycler: bool = GameState.get_level("field_shredder") > 0
		if GameState.carried_trash.size() < cap or has_recycler:
			_vacuum_accum += GameState.get_vacuum_rate() * dt
			var pull_n: int = int(floor(_vacuum_accum))
			if pull_n > 0:
				_vacuum_accum -= float(pull_n)
				var room: int = cap - GameState.carried_trash.size()
				var to_pull: int = pull_n if has_recycler else mini(pull_n, room)
				if to_pull > 0:
					var res: Dictionary = trash_field.vacuum_pull_cone(
						_cam_origin(),
						_cam_dir(),
						GameState.get_vacuum_range(),
						GameState.get_vacuum_cone_radius(),
						to_pull,
						GameState.get_max_clearable_sector(),
						_vacuum_nozzle_tip.global_position
					)
					var items: Array = res["items"]
					for it in items:
						if GameState.carried_trash.size() < cap:
							GameState.carried_trash.append(it)
						elif has_recycler:
							GameState.record_smelted_trash(float(it["value"]) * 0.6)
					if not items.is_empty():
						SoundFX.play("vacuum_tick", randf_range(0.88, 1.22), -5.0)
						_recoil = 0.35
						GameState.state_changed.emit()
					elif int(res["blocked_sector"]) >= 0 and _blocked_msg_cd <= 0.0:
						_show_sector_locked_msg(int(res["blocked_sector"]))
		elif _blocked_msg_cd <= 0.0:
			_blocked_msg_cd = 2.0
			GameState.toast_requested.emit("Sauger-Tank voll! Ziele auf den Schmelzofen & halte [RMB / Q]!", Color(1.0, 0.72, 0.2))

	# Vacuum BLAST into smelter (Hold RMB or Q)
	if (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_action_pressed("throw_item")) and not GameState.carried_trash.is_empty():
		if _is_near_smelter():
			var fire_rate: float = 12.0 + float(GameState.get_level("vacuum")) * 9.0 + float(GameState.get_level("smelter_speed")) * 5.0
			_blow_accum += fire_rate * dt
			var shoot_n: int = int(floor(_blow_accum))
			if shoot_n > 0:
				_blow_accum -= float(shoot_n)
				_throw_carried_to_smelter(mini(shoot_n, 5))

func _process_detector(dt: float) -> void:
	if not trash_field:
		return
	var det_lvl: int = GameState.get_level("detector")
	var det_range: float = GameState.get_detector_range()
	var active_xray: bool = (det_lvl >= 3 and GameState.active_tool == 2)
	var info: Dictionary = {"enabled": false, "found": false, "dist": 999.0, "strength": 0.0, "near_bitcoin": false, "clue_dist": -1.0}

	if det_lvl > 0:
		var u_info: Dictionary = trash_field.get_nearest_usb_info(position, det_range, active_xray)
		info["enabled"] = true
		info["found"] = bool(u_info["found"])
		info["dist"] = float(u_info["dist"])
		info["near_bitcoin"] = bool(u_info["near_bitcoin"])
		if bool(u_info["found"]):
			var strength: float = clampf(1.0 - (float(u_info["dist"]) / maxf(1.0, det_range)), 0.08, 1.0)
			info["strength"] = strength
			if GameState.active_tool == 2:
				_radar_ping_timer -= dt
				if _radar_ping_timer <= 0.0:
					_radar_ping_timer = lerpf(0.75, 0.14, strength)
					var pitch_val: float = 1.45 if bool(u_info["near_bitcoin"]) else lerpf(0.85, 1.25, strength)
					SoundFX.play("radar_ping", pitch_val, -6.0)
					if _detector_led_mat:
						var lc: Color = Color(1.0, 0.85, 0.15) if bool(u_info["near_bitcoin"]) else Color(0.2, 0.98, 0.55)
						_detector_led_mat.albedo_color = lc
						_detector_led_mat.emission = lc

	# Clue #3 unlocks live distance pinger for THE real Bitcoin USB!
	if GameState.clues_found >= 3 and not GameState.real_usb_in_pouch and not GameState.victory_achieved_flag:
		info["clue_dist"] = position.distance_to(GameState.real_usb_pos)

	info["magnet_cd"] = _magnet_cd
	detector_updated.emit(info)

func _show_sector_locked_msg(sector: int) -> void:
	_blocked_msg_cd = 2.2
	var req: String = "Müll-Staubsauger oder Greifzange"
	if sector == 2:
		req = "Industrie-Sauger (Lv2) oder Hydraulik-Kralle (Lv3)"
	elif sector >= 3:
		req = "Turbo-Zyklon-Sauger (Lv3)"
	GameState.toast_requested.emit("Zu schwerer Müll (%s)! Benötigt: %s (Shop [B])" % [UsbCatalog.get_sector_name(sector), req], Color(1.0, 0.45, 0.25))

func _update_context_prompt() -> void:
	var prompt: String = ""
	var info: Dictionary = {"title": "", "tag": "", "tag_col": Color.WHITE, "hint": "", "warn": ""}

	_targeted_usb_idx = -1
	_targeted_trash_idx = -1
	if _is_near_laptop():
		if trash_field:
			trash_field.set_highlight_target(false)
		info["title"] = "USB-LESER (DumpOS)"
		info["tag"] = "%d/%d Ports" % [GameState.get_unlocked_usb_ports(), 4]
		info["tag_col"] = Color(0.32, 0.96, 0.56)
		if not GameState.usb_pouch.is_empty():
			info["hint"] = "[E / Linksklick] %d USB-Stick(s) anstecken & prüfen" % GameState.usb_pouch.size()
		else:
			info["hint"] = "[E / Linksklick] Laptop-Terminal öffnen"
		prompt = str(info["hint"])
	elif _is_near_shop():
		if trash_field:
			trash_field.set_highlight_target(false)
		info["title"] = "SCHROTT-SHOP"
		info["tag"] = "Upgrades"
		info["tag_col"] = Color(1.0, 0.78, 0.22)
		info["hint"] = "[E / B] Skill-Tree & Werkzeuge öffnen"
		prompt = str(info["hint"])
	elif _is_near_smelter():
		if trash_field:
			trash_field.set_highlight_target(false)
		info["title"] = "SCHMELZOFEN"
		info["tag"] = "Combo x%.2f" % GameState.smelter_combo
		info["tag_col"] = Color(1.0, 0.56, 0.16)
		if not GameState.carried_trash.is_empty():
			if GameState.active_tool == 1:
				info["hint"] = "[Rechtsklick / Q halten] %d Müllteile in den Ofen schießen!" % GameState.carried_trash.size()
			else:
				info["hint"] = "[Linksklick / Q] Müll in den Ofen werfen (%d)" % GameState.carried_trash.size()
		else:
			info["hint"] = "Hol Müll aus der Halde und schmelze ihn zu Gold!"
		prompt = str(info["hint"])
	elif trash_field:
		var reach: float = 5.4 + float(GameState.get_level("gloves")) * 0.6
		var usb_idx: int = trash_field.find_looked_at_usb(_cam_origin(), _cam_dir(), reach)
		if usb_idx != -1:
			_targeted_usb_idx = usb_idx
			var u_pos: Vector3 = trash_field._world_usbs[usb_idx]["pos"]
			trash_field.set_highlight_target(true, u_pos, true)
			info["title"] = "USB-Stick"
			info["tag"] = "SELTEN"
			info["tag_col"] = Color(1.0, 0.84, 0.20)
			info["warn"] = "Erst am Laptop lesen, nicht verbrennen!"
			info["hint"] = "[Linksklick / E] USB-Stick einsammeln"
			prompt = str(info["hint"])
		else:
			var t: Dictionary = trash_field.find_looked_at_trash(_cam_origin(), _cam_dir(), reach)
			if not t.is_empty():
				_targeted_trash_idx = int(t["idx"])
				trash_field.set_highlight_target(true, trash_field.get_item_visual_center(t), false)
				var sec: int = int(t["sector"])
				var kind_idx: int = clampi(int(t.get("type", 0)), 0, TrashModels.KIND_NAMES.size() - 1)
				var est_val: float = float(t.get("value", 3.0)) * GameState.get_smelter_multiplier()
				info["title"] = TrashModels.KIND_NAMES[kind_idx]
				info["tag"] = "Sektor %d · ~%s" % [sec + 1, GameState.format_money(est_val)]
				info["tag_col"] = Color(0.55, 0.92, 0.58) if sec == 0 else (Color(0.38, 0.84, 1.0) if sec == 1 else (Color(0.82, 0.50, 1.0) if sec == 2 else Color(1.0, 0.80, 0.22)))
				if GameState.active_tool == 1:
					info["hint"] = "[Linksklick halten] Einsaugen (%d/%d)  ·  [B] Shop" % [GameState.carried_trash.size(), GameState.get_current_capacity()]
				else:
					info["hint"] = "[Linksklick / E] Genau dieses Teil greifen (%d/%d)  ·  [B] Shop" % [GameState.carried_trash.size(), GameState.get_current_capacity()]
				prompt = str(info["hint"])
			else:
				trash_field.set_highlight_target(false)

	context_prompt_changed.emit(prompt)
	target_info_changed.emit(info)
