extends Object
class_name ProceduralTextures

# Generates cohesive procedural PBR textures (Albedo + Bump/Normal) once at startup
# so every surface (concrete, hazard stripes, compacted landfill earth, rusted iron,
# corrugated roof, cardboard, and animated GLSL smelter fire) looks handcrafted and
# grounded — zero flat untextured plastic primitives!

static var _cache: Dictionary = {}

static func get_concrete_material() -> StandardMaterial3D:
	if _cache.has("concrete_mat"):
		return _cache["concrete_mat"]
	var tex_pair: Dictionary = _make_concrete_textures(256)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex_pair["albedo"]
	m.normal_enabled = true
	m.normal_texture = tex_pair["normal"]
	m.normal_scale = 0.65
	m.roughness = 0.90
	m.metallic = 0.04
	m.uv1_scale = Vector3(6.0, 4.0, 1.0)
	_cache["concrete_mat"] = m
	return m

static func get_hazard_material(uv_x: float = 8.0, uv_y: float = 1.0) -> StandardMaterial3D:
	var key: String = "hazard_%.1f_%.1f" % [uv_x, uv_y]
	if _cache.has(key):
		return _cache[key]
	if not _cache.has("hazard_tex"):
		_cache["hazard_tex"] = _make_hazard_texture(256)
	var m := StandardMaterial3D.new()
	m.albedo_texture = _cache["hazard_tex"]
	m.roughness = 0.58
	m.metallic = 0.18
	m.uv1_scale = Vector3(uv_x, uv_y, 1.0)
	_cache[key] = m
	return m

static func get_landfill_terrain_material() -> StandardMaterial3D:
	if _cache.has("landfill_mat"):
		return _cache["landfill_mat"]
	var tex_pair: Dictionary = _make_landfill_textures(256)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex_pair["albedo"]
	m.normal_enabled = true
	m.normal_texture = tex_pair["normal"]
	m.normal_scale = 1.35
	m.roughness = 0.94
	m.metallic = 0.05
	m.vertex_color_use_as_albedo = true
	_cache["landfill_mat"] = m
	return m

static func get_rusted_iron_material(tint: Color = Color(0.62, 0.34, 0.22), uv_scale: float = 2.0) -> StandardMaterial3D:
	var key: String = "iron_%s_%.1f" % [tint.to_html(false), uv_scale]
	if _cache.has(key):
		return _cache[key]
	if not _cache.has("iron_pair"):
		_cache["iron_pair"] = _make_metal_textures(256)
	var pair: Dictionary = _cache["iron_pair"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = pair["albedo"]
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = pair["normal"]
	m.normal_scale = 0.85
	m.roughness = 0.62
	m.metallic = 0.55
	m.uv1_scale = Vector3(uv_scale, uv_scale, 1.0)
	_cache[key] = m
	return m

static func get_corrugated_material(tint: Color = Color(0.24, 0.34, 0.32)) -> StandardMaterial3D:
	var key: String = "corr_%s" % tint.to_html(false)
	if _cache.has(key):
		return _cache[key]
	if not _cache.has("corr_pair"):
		_cache["corr_pair"] = _make_corrugated_textures(256)
	var pair: Dictionary = _cache["corr_pair"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = pair["albedo"]
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = pair["normal"]
	m.normal_scale = 1.2
	m.roughness = 0.55
	m.metallic = 0.48
	m.uv1_scale = Vector3(12.0, 6.0, 1.0)
	_cache[key] = m
	return m

static func get_trash_prop_material(metallic_val: float, rough_val: float) -> StandardMaterial3D:
	var key: String = "trash_clean_%.2f_%.2f" % [metallic_val, rough_val]
	if _cache.has(key):
		return _cache[key]
	# Crisp stylized low-poly surface (like Lost Bitcoin!) — no coarse noisy stucco bump!
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.metallic = metallic_val
	m.roughness = rough_val
	_cache[key] = m
	return m

static func get_smelter_fire_material() -> ShaderMaterial:
	if _cache.has("fire_mat"):
		return _cache["fire_mat"]
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform float intensity : hint_range(0.5, 3.0) = 1.2;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float y_up = 1.0 - uv.y;
	float x_center = abs(uv.x - 0.5) * 2.0;

	vec2 flow = vec2(uv.x * 3.6, y_up * 2.8 - TIME * 2.4);
	float n = fbm(flow) * 0.72 + fbm(flow * 2.1 + vec2(3.1, -TIME * 1.8)) * 0.28;

	// Tapered organic flame silhouette
	float shape = (1.0 - y_up * 0.92) - x_center * x_center * (0.65 + y_up * 0.55);
	float flame = smoothstep(0.18, 0.72, shape + (n - 0.42) * 0.85);

	vec3 col_outer = vec3(0.88, 0.16, 0.02);
	vec3 col_mid = vec3(1.0, 0.48, 0.05);
	vec3 col_core = vec3(1.0, 0.92, 0.52);

	vec3 col = mix(col_outer, col_mid, smoothstep(0.15, 0.58, flame));
	col = mix(col, col_core, smoothstep(0.58, 0.92, flame * (1.0 - y_up * 0.5)));

	ALBEDO = col * (1.15 + intensity * 0.45);
	ALPHA = clamp(flame * smoothstep(0.0, 0.12, y_up) * 1.15, 0.0, 0.96);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_cache["fire_mat"] = mat
	return mat

static func get_molten_coals_material() -> ShaderMaterial:
	if _cache.has("coals_mat"):
		return _cache["coals_mat"]
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.1, 289.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float n1 = noise(UV * 12.0 + vec2(0.0, TIME * 0.25));
	float n2 = noise(UV * 24.0 - vec2(TIME * 0.18, 0.0));
	float heat = clamp(n1 * 0.65 + n2 * 0.35 + sin(TIME * 3.0 + n1 * 6.0) * 0.08, 0.0, 1.0);
	vec3 dark_slag = vec3(0.10, 0.06, 0.05);
	vec3 ember = vec3(0.95, 0.26, 0.03);
	vec3 bright = vec3(1.0, 0.72, 0.14);
	vec3 col = mix(dark_slag, ember, smoothstep(0.32, 0.68, heat));
	col = mix(col, bright, smoothstep(0.68, 0.95, heat));
	ALBEDO = col * 1.35;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_cache["coals_mat"] = mat
	return mat

# --- Image Generators ---

static func _hash2(x: int, y: int, seed_v: int) -> float:
	var n: int = (x * 374761393 + y * 668265263 + seed_v * 1442695041) & 0x7FFFFFFF
	n = (n ^ (n >> 13)) * 1274126177
	n = (n ^ (n >> 16)) & 0x7FFFFFFF
	return float(n) / 2147483647.0

static func _value_noise(fx: float, fy: float, period: int, seed_v: int) -> float:
	var x0: int = int(floor(fx)) % period
	var y0: int = int(floor(fy)) % period
	if x0 < 0: x0 += period
	if y0 < 0: y0 += period
	var x1: int = (x0 + 1) % period
	var y1: int = (y0 + 1) % period
	var tx: float = fx - floor(fx)
	var ty: float = fy - floor(fy)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a: float = _hash2(x0, y0, seed_v)
	var b: float = _hash2(x1, y0, seed_v)
	var c: float = _hash2(x0, y1, seed_v)
	var d: float = _hash2(x1, y1, seed_v)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)

static func _height_to_normal(height_img: Image, strength: float = 2.0) -> ImageTexture:
	var w: int = height_img.get_width()
	var h: int = height_img.get_height()
	var n_img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		for x in range(w):
			var hl: float = height_img.get_pixel((x - 1 + w) % w, y).r
			var hr: float = height_img.get_pixel((x + 1) % w, y).r
			var hd: float = height_img.get_pixel(x, (y - 1 + h) % h).r
			var hu: float = height_img.get_pixel(x, (y + 1) % h).r
			var n := Vector3((hl - hr) * strength, (hd - hu) * strength, 1.0).normalized()
			n_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	n_img.generate_mipmaps()
	return ImageTexture.create_from_image(n_img)

static func _make_concrete_textures(sz: int) -> Dictionary:
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_L8)
	for y in range(sz):
		for x in range(sz):
			var fx: float = float(x) / float(sz)
			var fy: float = float(y) / float(sz)
			var n1: float = _value_noise(fx * 8.0, fy * 8.0, 8, 11)
			var n2: float = _value_noise(fx * 24.0, fy * 24.0, 24, 29)
			var grain: float = _hash2(x, y, 71) * 0.08
			var base: float = 0.28 + n1 * 0.09 + n2 * 0.05 + grain
			# Slab expansion joints
			var seam: bool = (x < 3 or y < 3 or abs(x - sz / 2) <= 1 or abs(y - sz / 2) <= 1)
			if seam:
				base *= 0.58
			# Subtle warm oil/dirt blotches
			var grime: float = smoothstep(0.62, 0.90, _value_noise(fx * 4.0, fy * 4.0, 4, 97))
			var col := Color(base * (1.0 - grime * 0.14), base * 0.96 * (1.0 - grime * 0.18), base * 0.90 * (1.0 - grime * 0.24))
			alb.set_pixel(x, y, col)
			var hv: float = clampf(0.5 + (n2 - 0.5) * 0.4 + grain - (0.35 if seam else 0.0), 0.0, 1.0)
			hgt.set_pixel(x, y, Color(hv, hv, hv))
	alb.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": _height_to_normal(hgt, 2.2)}

static func _make_hazard_texture(sz: int) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		for x in range(sz):
			var diag: int = (x + y) % 64
			var is_yellow: bool = diag < 32
			var wear: float = _value_noise(float(x) / 14.0, float(y) / 14.0, 32, 13)
			var scratch: float = _hash2(x, y, 47) * 0.08
			var col: Color = Color(0.92, 0.68, 0.09) if is_yellow else Color(0.11, 0.11, 0.12)
			# Scuffed metallic edge wear
			if wear > 0.78:
				col = col.lerp(Color(0.26, 0.24, 0.22), 0.45)
			col = Color(clampf(col.r - scratch, 0.04, 1.0), clampf(col.g - scratch, 0.04, 1.0), clampf(col.b - scratch, 0.04, 1.0))
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _make_landfill_textures(sz: int) -> Dictionary:
	# Gritty compacted junkyard earth: dark brown soil + shredded cardboard/scrap flecks + crevices!
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_L8)
	for y in range(sz):
		for x in range(sz):
			var fx: float = float(x) / float(sz)
			var fy: float = float(y) / float(sz)
			var n1: float = _value_noise(fx * 6.0, fy * 6.0, 6, 3)
			var n2: float = _value_noise(fx * 18.0, fy * 18.0, 18, 17)
			var n3: float = _value_noise(fx * 42.0, fy * 42.0, 42, 53)
			var c_earth := Color(0.20, 0.16, 0.12)
			var c_card := Color(0.42, 0.31, 0.20)
			var c_ash := Color(0.13, 0.13, 0.14)
			var col: Color = c_earth.lerp(c_card, smoothstep(0.45, 0.80, n2))
			col = col.lerp(c_ash, smoothstep(0.55, 0.85, n1) * 0.55)
			# Small embedded scrap flecks (plastic/paper/rust bits)
			if n3 > 0.82:
				var pick: float = _hash2(x / 4, y / 4, 88)
				if pick < 0.33:
					col = col.lerp(Color(0.52, 0.28, 0.16), 0.6) # rust
				elif pick < 0.66:
					col = col.lerp(Color(0.56, 0.52, 0.44), 0.5) # crushed paper
				else:
					col = col.lerp(Color(0.24, 0.34, 0.40), 0.5) # scrap plastic
			var shade: float = 0.78 + n3 * 0.38
			col = Color(clampf(col.r * shade, 0.04, 1.0), clampf(col.g * shade, 0.04, 1.0), clampf(col.b * shade, 0.04, 1.0))
			alb.set_pixel(x, y, col)
			var hv: float = clampf(n1 * 0.35 + n2 * 0.35 + n3 * 0.30, 0.0, 1.0)
			hgt.set_pixel(x, y, Color(hv, hv, hv))
	alb.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": _height_to_normal(hgt, 3.2)}

static func _make_metal_textures(sz: int) -> Dictionary:
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_L8)
	for y in range(sz):
		for x in range(sz):
			var fx: float = float(x) / float(sz)
			var fy: float = float(y) / float(sz)
			var n1: float = _value_noise(fx * 6.0, fy * 6.0, 6, 61)
			var n2: float = _value_noise(fx * 20.0, fy * 20.0, 20, 79)
			var panel_seam: bool = (x < 3 or y < 3)
			var rivet: bool = ((x % 32 == 8 or x % 32 == 24) and (y == 8 or y == sz - 8))
			var v: float = 0.72 + n1 * 0.22 + (n2 - 0.5) * 0.16
			if panel_seam:
				v *= 0.48
			elif rivet:
				v = minf(1.0, v * 1.25)
			var rust_mask: float = smoothstep(0.55, 0.85, n1 * 0.7 + n2 * 0.3)
			var col := Color(v, v * (1.0 - rust_mask * 0.16), v * (1.0 - rust_mask * 0.28))
			alb.set_pixel(x, y, col)
			var hv: float = clampf(0.5 + (n2 - 0.5) * 0.3 + (0.35 if rivet else 0.0) - (0.35 if panel_seam else 0.0), 0.0, 1.0)
			hgt.set_pixel(x, y, Color(hv, hv, hv))
	alb.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": _height_to_normal(hgt, 2.5)}

static func _make_corrugated_textures(sz: int) -> Dictionary:
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_L8)
	for y in range(sz):
		for x in range(sz):
			var wave: float = sin(float(x) / float(sz) * TAU * 8.0) * 0.5 + 0.5
			var grime: float = _value_noise(float(x) / 28.0, float(y) / 28.0, 16, 103)
			var v: float = 0.65 + wave * 0.26 - grime * 0.18
			alb.set_pixel(x, y, Color(v, v, v))
			var hv: float = clampf(wave * 0.8 + grime * 0.2, 0.0, 1.0)
			hgt.set_pixel(x, y, Color(hv, hv, hv))
	alb.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": _height_to_normal(hgt, 3.0)}

static func _make_grit_textures(sz: int) -> Dictionary:
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var hgt := Image.create(sz, sz, false, Image.FORMAT_L8)
	for y in range(sz):
		for x in range(sz):
			var fx: float = float(x) / float(sz)
			var fy: float = float(y) / float(sz)
			var n1: float = _value_noise(fx * 10.0, fy * 10.0, 10, 41)
			var n2: float = _hash2(x, y, 59) * 0.12
			var v: float = clampf(0.84 + (n1 - 0.5) * 0.22 + (n2 - 0.06), 0.55, 1.0)
			alb.set_pixel(x, y, Color(v, v, v))
			var hv: float = clampf(n1 * 0.7 + n2 * 2.0, 0.0, 1.0)
			hgt.set_pixel(x, y, Color(hv, hv, hv))
	alb.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": _height_to_normal(hgt, 1.8)}
