extends Node3D
class_name HelperBot

# Cute blue tracked recycling bot "Rosti" (inspired by Screenshot #3!)
# Parks on the hazard pad until unlocked, then physically drives into the landfill,
# scoops real trash + uncovered USBs, and returns to dump them into the Smelter!

var trash_field: TrashField
var base_builder: BaseBuilder

var _eye_mat: StandardMaterial3D
var _head_node: Node3D
var _state: String = "idle" # idle | to_trash | scooping | to_smelter | dumping
var _target_pos: Vector3 = Vector3.ZERO
var _cargo: Array[Dictionary] = []
var _timer: float = 0.0
var _recent_earnings: Array[Dictionary] = []

func _ready() -> void:
	position = BaseBuilder.BOT_HOME_POS
	_build_mesh()

func _make_mat(col: Color, rough: float = 0.55, metal: float = 0.25, emit: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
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

func _build_mesh() -> void:
	var blue_body := _make_mat(Color(0.14, 0.54, 0.86), 0.4, 0.35)
	var tread_mat := _make_mat(Color(0.15, 0.16, 0.18), 0.85, 0.2)
	var yellow_trim := _make_mat(Color(0.95, 0.74, 0.14), 0.45, 0.2)
	var white_frame := _make_mat(Color(0.88, 0.88, 0.84), 0.5, 0.1)

	# Left & right tracks
	_add_box(self, Vector3(0.28, 0.32, 1.05), Vector3(-0.46, 0.16, 0.0), tread_mat)
	_add_box(self, Vector3(0.28, 0.32, 1.05), Vector3(0.46, 0.16, 0.0), tread_mat)
	# Main blue chassis + hazard bumper
	_add_box(self, Vector3(0.76, 0.52, 0.84), Vector3(0.0, 0.46, 0.0), blue_body)
	_add_box(self, Vector3(0.80, 0.14, 0.12), Vector3(0.0, 0.28, -0.45), yellow_trim)
	# Cute side arms
	_add_box(self, Vector3(0.12, 0.14, 0.42), Vector3(-0.48, 0.52, -0.22), tread_mat)
	_add_box(self, Vector3(0.12, 0.14, 0.42), Vector3(0.48, 0.52, -0.22), tread_mat)

	# Head / TV face
	_head_node = Node3D.new()
	_head_node.position = Vector3(0.0, 0.96, -0.04)
	add_child(_head_node)
	_add_box(_head_node, Vector3(0.74, 0.48, 0.42), Vector3.ZERO, white_frame)
	_add_box(_head_node, Vector3(0.60, 0.34, 0.05), Vector3(0.0, 0.0, -0.21), _make_mat(Color(0.07, 0.12, 0.16), 0.2))
	_eye_mat = _make_mat(Color(0.18, 0.24, 0.28), 0.2, 0.1)
	_add_box(_head_node, Vector3(0.14, 0.10, 0.03), Vector3(-0.15, 0.02, -0.23), _eye_mat)
	_add_box(_head_node, Vector3(0.14, 0.10, 0.03), Vector3(0.15, 0.02, -0.23), _eye_mat)

func _process(dt: float) -> void:
	var lvl: int = GameState.get_level("helper_bot")
	if lvl <= 0 or not trash_field:
		_eye_mat.albedo_color = Color(0.18, 0.24, 0.28)
		_eye_mat.emission_enabled = false
		GameState.bot_income_per_min = 0.0
		return

	# Wake up eyes!
	_eye_mat.albedo_color = Color(0.28, 0.98, 0.88)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(0.25, 0.95, 0.85)
	_eye_mat.emission_energy_multiplier = 1.6

	var speed: float = 3.8 + float(lvl) * 1.6
	var capacity: int = 8 + lvl * 8
	var bot_sector: int = mini(3, lvl)

	match _state:
		"idle":
			_target_pos = trash_field.find_nearest_trash_pos(position, bot_sector)
			_state = "to_trash"
		"to_trash":
			if _drive_toward(_target_pos, speed, dt, 1.6):
				_timer = 1.1 - float(lvl) * 0.2
				_state = "scooping"
		"scooping":
			_timer -= dt
			_head_node.rotation.y = sin(Time.get_ticks_msec() * 0.01) * 0.35
			if _timer <= 0.0:
				_head_node.rotation.y = 0.0
				var res: Dictionary = trash_field.harvest_for_bot(position, bot_sector, capacity)
				var items: Array = res["items"]
				for it in items:
					_cargo.append(it)
				if int(res["usbs"]) > 0:
					GameState.toast_requested.emit("🤖 Rosti hat %d USB-Stick(s) gefunden!" % int(res["usbs"]), Color(0.35, 0.9, 1.0))
				_target_pos = BaseBuilder.SMELTER_POS + Vector3(0.8, 0.0, 2.2)
				_state = "to_smelter"
		"to_smelter":
			if _drive_toward(_target_pos, speed * 1.1, dt, 1.6):
				_state = "dumping"
				_timer = 0.15
		"dumping":
			_timer -= dt
			if _timer <= 0.0:
				if not _cargo.is_empty():
					var it: Dictionary = _cargo.pop_back()
					trash_field.launch_trash_to_smelter(position + Vector3(0.0, 0.9, 0.0), BaseBuilder.SMELTER_MOUTH_POS, it)
					_record_bot_earning(float(it["value"]) * GameState.get_smelter_multiplier())
					_timer = 0.12
				else:
					_state = "idle"

	_update_income_rate()

func _drive_toward(goal: Vector3, speed: float, dt: float, stop_dist: float) -> bool:
	var flat_to := Vector3(goal.x - position.x, 0.0, goal.z - position.z)
	var dist: float = flat_to.length()
	if dist <= stop_dist:
		return true
	var dir: Vector3 = flat_to / dist
	position.x += dir.x * speed * dt
	position.z += dir.z * speed * dt
	if trash_field:
		var gy: float = trash_field.get_ground_height(position.x, position.z)
		position.y = lerpf(position.y, gy, minf(1.0, dt * 10.0))
	var target_yaw: float = atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, dt * 8.0))
	return false

func _record_bot_earning(val: float) -> void:
	_recent_earnings.append({"t": Time.get_ticks_msec() * 0.001, "v": val})

func _update_income_rate() -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	var sum: float = 0.0
	for i in range(_recent_earnings.size() - 1, -1, -1):
		if now - float(_recent_earnings[i]["t"]) > 60.0:
			_recent_earnings.remove_at(i)
		else:
			sum += float(_recent_earnings[i]["v"])
	GameState.bot_income_per_min = sum
