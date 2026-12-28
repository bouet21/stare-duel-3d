class_name ArenaBuilder
extends Node3D

## Multi-map procedural arena generator supporting 4 distinct CS2-style maps:
## 0: Mirage Yard (Large Tactical Courtyard ~72x58m)
## 1: Warehouse CQB (Tense Indoor Industrial Warehouse ~50x44m)
## 2: Bhop Bridges (Elevated Bridges, Long Ramps & Speed Lanes ~66x54m)
## 3: Debug Lab (Source-style Dev Grid Test Room with Shooting Range, Bhop Track & LOS Corner)

const MAPS: Array[Dictionary] = [
	{"id": 0, "name": "Mirage Yard"},
	{"id": 1, "name": "Warehouse CQB"},
	{"id": 2, "name": "Bhop Bridges"},
	{"id": 3, "name": "Debug Lab"},
	{"id": 4, "name": "Torre Pilla-Pilla"},
	{"id": 5, "name": "Azoteas Neón"},
	{"id": 6, "name": "Cañón Walljump"},
	{"id": 7, "name": "Laboratorio Springs"},
	{"id": 8, "name": "Fábrica de Madera"},
	{"id": 9, "name": "Estación Subterránea"},
	{"id": 10, "name": "Castillo Nocturno"},
]

static var _mat_floor: StandardMaterial3D
static var _mat_floor_accent: StandardMaterial3D
static var _mat_wall: StandardMaterial3D
static var _mat_wall_trim: StandardMaterial3D
static var _mat_concrete: StandardMaterial3D
static var _mat_crate: StandardMaterial3D
static var _mat_container_blue: StandardMaterial3D
static var _mat_container_red: StandardMaterial3D
static var _mat_ramp: StandardMaterial3D
static var _mat_dev_grey: StandardMaterial3D
static var _mat_dev_orange: StandardMaterial3D
static var _mat_dev_teal: StandardMaterial3D
static var _mat_steel_dark: StandardMaterial3D
static var _mat_brick: StandardMaterial3D
static var _mat_wood_planks: StandardMaterial3D
static var _mat_stone_block: StandardMaterial3D
static var _mat_tile_floor: StandardMaterial3D
static var _mat_metal_plate: StandardMaterial3D
static var _shared_lamp_bulb: BoxMesh = null
static var _shared_lamp_mats: Dictionary = {}
static var _shared_spring_mats: Dictionary = {}

static var _materials_ready: bool = false
static var _mat_snapshots: Array[Dictionary] = []
static var _potato_applied: bool = false
var _climb_links: Array[Dictionary] = []


func _ready() -> void:
	_ensure_materials()


static func _register_arena_mat(mat: StandardMaterial3D, flat_color: Color) -> void:
	if mat == null:
		return
	_mat_snapshots.append({
		"mat": mat,
		"tex": mat.albedo_texture,
		"albedo": mat.albedo_color,
		"flat": flat_color,
		"triplanar": mat.uv1_triplanar,
		"world_triplanar": mat.uv1_world_triplanar,
		"roughness": mat.roughness,
		"metallic": mat.metallic,
	})


static func apply_graphics_mode(potato: bool) -> void:
	if not _materials_ready:
		return
	_potato_applied = potato
	for snap in _mat_snapshots:
		var m := snap["mat"] as StandardMaterial3D
		if m == null:
			continue
		if potato:
			m.albedo_texture = null
			m.albedo_color = snap["flat"]
			m.uv1_triplanar = false
			m.uv1_world_triplanar = false
			m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
			m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			m.roughness = 1.0
			m.metallic = 0.0
		else:
			m.albedo_texture = snap["tex"]
			m.albedo_color = snap["albedo"]
			m.uv1_triplanar = snap["triplanar"]
			m.uv1_world_triplanar = snap["world_triplanar"]
			m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			m.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
			m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
			m.roughness = snap["roughness"]
			m.metallic = snap["metallic"]


func _ensure_materials() -> void:
	if _materials_ready:
		return
	_materials_ready = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 1001

	# 1. Damp dark nocturnal concrete floor grid
	var floor_img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var n := rng.randf_range(-0.018, 0.018)
			var base := 0.14 + n
			if x <= 1 or y <= 1:
				base = 0.08
			elif x == 32 or y == 32:
				base = 0.11
			floor_img.set_pixel(x, y, Color(base * 0.96, base * 0.99, base * 1.06))
	_mat_floor = StandardMaterial3D.new()
	_mat_floor.albedo_texture = ImageTexture.create_from_image(floor_img)
	_mat_floor.uv1_triplanar = true
	_mat_floor.uv1_world_triplanar = true
	_mat_floor.uv1_scale = Vector3(0.5, 0.5, 0.5)
	_mat_floor.roughness = 0.76

	_mat_floor_accent = StandardMaterial3D.new()
	_mat_floor_accent.albedo_color = Color(0.18, 0.17, 0.19)
	_mat_floor_accent.roughness = 0.80

	# 2. Dark weathered nocturnal stonework walls
	var wall_img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var n := rng.randf_range(-0.022, 0.022)
			var is_mortar := (y % 16 == 0) or (((x + (y / 16) * 16) % 32) == 0)
			if is_mortar:
				wall_img.set_pixel(x, y, Color(0.16 + n, 0.16 + n, 0.18 + n))
			else:
				wall_img.set_pixel(x, y, Color(0.27 + n, 0.26 + n, 0.27 + n))
	_mat_wall = StandardMaterial3D.new()
	_mat_wall.albedo_texture = ImageTexture.create_from_image(wall_img)
	_mat_wall.uv1_triplanar = true
	_mat_wall.uv1_world_triplanar = true
	_mat_wall.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_mat_wall.roughness = 0.92

	_mat_wall_trim = StandardMaterial3D.new()
	_mat_wall_trim.albedo_color = Color(0.14, 0.16, 0.20)
	_mat_wall_trim.roughness = 0.78

	_mat_concrete = StandardMaterial3D.new()
	_mat_concrete.albedo_color = Color(0.20, 0.21, 0.25)
	_mat_concrete.roughness = 0.85

	_mat_steel_dark = StandardMaterial3D.new()
	_mat_steel_dark.albedo_color = Color(0.08, 0.09, 0.12)
	_mat_steel_dark.roughness = 0.46
	_mat_steel_dark.metallic = 0.65

	# 3. Dark aged wooden tactical crate
	var crate_img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var border := x < 6 or x > 57 or y < 6 or y > 57
			var diag := absf(float(x - y)) < 4.5
			var plank := (y % 12 == 0)
			if border or diag:
				crate_img.set_pixel(x, y, Color(0.20, 0.13, 0.08))
			elif plank:
				crate_img.set_pixel(x, y, Color(0.15, 0.10, 0.06))
			else:
				var grain := rng.randf_range(-0.018, 0.018)
				crate_img.set_pixel(x, y, Color(0.30 + grain, 0.21 + grain, 0.13 + grain))
	_mat_crate = StandardMaterial3D.new()
	_mat_crate.albedo_texture = ImageTexture.create_from_image(crate_img)
	_mat_crate.roughness = 0.88

	# 4. Dark weathered shipping containers
	_mat_container_blue = _make_corrugated_mat(Color(0.08, 0.16, 0.26), Color(0.05, 0.11, 0.18))
	_mat_container_red = _make_corrugated_mat(Color(0.28, 0.08, 0.08), Color(0.18, 0.05, 0.05))

	_mat_ramp = StandardMaterial3D.new()
	_mat_ramp.albedo_color = Color(0.16, 0.18, 0.22)
	_mat_ramp.roughness = 0.70
	_mat_ramp.metallic = 0.25

	# 5. Dark horror-tactical Dev Grid Textures for Debug Lab (crisp lines, moody dark palette!)
	_mat_dev_grey = _make_dev_grid_mat(Color(0.11, 0.12, 0.15), Color(0.08, 0.09, 0.11), Color(0.24, 0.27, 0.34))
	_mat_dev_orange = _make_dev_grid_mat(Color(0.38, 0.14, 0.10), Color(0.28, 0.10, 0.07), Color(0.68, 0.30, 0.22))
	_mat_dev_teal = _make_dev_grid_mat(Color(0.07, 0.20, 0.26), Color(0.05, 0.14, 0.19), Color(0.20, 0.52, 0.64))

	# 6. Rich procedural architectural textures (Brick, Wood Planks, Carved Stone, Subway Tile, Riveted Metal)
	_mat_brick = _make_brick_mat(rng)
	_mat_wood_planks = _make_wood_planks_mat(rng)
	_mat_stone_block = _make_stone_block_mat(rng)
	_mat_tile_floor = _make_tile_floor_mat(rng)
	_mat_metal_plate = _make_metal_plate_mat(rng)
	# Upgrade concrete & ramp with subtle procedural grain so every existing map also looks richer!
	_mat_concrete.albedo_texture = _mat_stone_block.albedo_texture
	_mat_concrete.albedo_color = Color(0.75, 0.78, 0.84)
	_mat_concrete.uv1_triplanar = true
	_mat_concrete.uv1_world_triplanar = true
	_mat_concrete.uv1_scale = Vector3(0.45, 0.45, 0.45)
	_mat_ramp.albedo_texture = _mat_metal_plate.albedo_texture
	_mat_ramp.albedo_color = Color(0.78, 0.84, 0.92)
	_mat_ramp.uv1_triplanar = true
	_mat_ramp.uv1_world_triplanar = true
	_mat_ramp.uv1_scale = Vector3(0.55, 0.55, 0.55)

	# Register all arena materials so Potato Shading can switch cleanly between full PBR triplanar
	# and ultra-fast flat vertex-lit esports colors (0 triplanar fetches, 0 GGX specular!)
	_mat_snapshots.clear()
	_register_arena_mat(_mat_floor, Color(0.15, 0.16, 0.19))
	_register_arena_mat(_mat_floor_accent, Color(0.20, 0.19, 0.22))
	_register_arena_mat(_mat_wall, Color(0.27, 0.26, 0.28))
	_register_arena_mat(_mat_wall_trim, Color(0.16, 0.19, 0.24))
	_register_arena_mat(_mat_concrete, Color(0.23, 0.25, 0.29))
	_register_arena_mat(_mat_steel_dark, Color(0.11, 0.13, 0.17))
	_register_arena_mat(_mat_crate, Color(0.32, 0.22, 0.13))
	_register_arena_mat(_mat_container_blue, Color(0.10, 0.20, 0.34))
	_register_arena_mat(_mat_container_red, Color(0.34, 0.10, 0.11))
	_register_arena_mat(_mat_ramp, Color(0.22, 0.26, 0.32))
	_register_arena_mat(_mat_dev_grey, Color(0.14, 0.16, 0.20))
	_register_arena_mat(_mat_dev_orange, Color(0.46, 0.18, 0.12))
	_register_arena_mat(_mat_dev_teal, Color(0.10, 0.28, 0.36))
	_register_arena_mat(_mat_brick, Color(0.38, 0.17, 0.14))
	_register_arena_mat(_mat_wood_planks, Color(0.34, 0.22, 0.12))
	_register_arena_mat(_mat_stone_block, Color(0.24, 0.25, 0.29))
	_register_arena_mat(_mat_tile_floor, Color(0.18, 0.21, 0.26))
	_register_arena_mat(_mat_metal_plate, Color(0.20, 0.23, 0.28))
	apply_graphics_mode(GameState.potato_shading)


func _make_brick_mat(rng: RandomNumberGenerator) -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		var row := y / 8
		var off := (row % 2) * 8
		for x in range(64):
			var mortar := (y % 8 == 0) or ((x + off) % 16 == 0)
			var n := rng.randf_range(-0.025, 0.025)
			if mortar:
				img.set_pixel(x, y, Color(0.14 + n, 0.13 + n, 0.13 + n))
			else:
				var brick_hash := float(((row * 17 + ((x + off) / 16) * 31) % 7)) * 0.014
				img.set_pixel(x, y, Color(0.36 + brick_hash + n, 0.15 + brick_hash * 0.4 + n, 0.12 + n))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.65, 0.65, 0.65)
	m.roughness = 0.90
	return m


func _make_wood_planks_mat(rng: RandomNumberGenerator) -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		var plank := y / 16
		var plank_tone := float((plank * 13) % 5) * 0.015
		for x in range(64):
			var seam_h := (y % 16 == 0)
			var seam_v := ((x + plank * 23) % 48 == 0)
			var grain := sin(float(x) * 0.22 + float(plank) * 2.1 + sin(float(y) * 0.35)) * 0.022 + rng.randf_range(-0.012, 0.012)
			if seam_h or seam_v:
				img.set_pixel(x, y, Color(0.11, 0.07, 0.04))
			else:
				img.set_pixel(x, y, Color(0.31 + plank_tone + grain, 0.20 + plank_tone * 0.7 + grain * 0.7, 0.11 + plank_tone * 0.4 + grain * 0.4))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.55, 0.55, 0.55)
	m.roughness = 0.84
	return m


func _make_stone_block_mat(rng: RandomNumberGenerator) -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		var row := y / 16
		var off := (row % 2) * 16
		for x in range(64):
			var joint := (y % 16 <= 1) or ((x + off) % 32 <= 1)
			var n := rng.randf_range(-0.028, 0.028)
			if joint:
				img.set_pixel(x, y, Color(0.10 + n, 0.11 + n, 0.13 + n))
			else:
				var tone := 0.22 + float(((row * 7 + ((x + off) / 32) * 11) % 5)) * 0.016 + n
				img.set_pixel(x, y, Color(tone * 0.94, tone * 0.96, tone * 1.04))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.45, 0.45, 0.45)
	m.roughness = 0.92
	return m


func _make_tile_floor_mat(rng: RandomNumberGenerator) -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var grout := (x % 16 == 0) or (y % 16 == 0)
			var checker := ((x / 16) + (y / 16)) % 2
			var n := rng.randf_range(-0.014, 0.014)
			if grout:
				img.set_pixel(x, y, Color(0.08, 0.09, 0.11))
			elif checker == 0:
				img.set_pixel(x, y, Color(0.18 + n, 0.21 + n, 0.25 + n))
			else:
				img.set_pixel(x, y, Color(0.14 + n, 0.16 + n, 0.20 + n))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.55, 0.55, 0.55)
	m.roughness = 0.48
	m.metallic = 0.12
	return m


func _make_metal_plate_mat(rng: RandomNumberGenerator) -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var border := (x == 0 or y == 0 or x == 63 or y == 63)
			var rivet := ((x % 32 == 4 or x % 32 == 28) and (y % 32 == 4 or y % 32 == 28))
			var tread := ((x + y) % 8 == 0)
			var n := rng.randf_range(-0.012, 0.012)
			if border:
				img.set_pixel(x, y, Color(0.08, 0.09, 0.11))
			elif rivet:
				img.set_pixel(x, y, Color(0.32, 0.35, 0.40))
			elif tread:
				img.set_pixel(x, y, Color(0.22 + n, 0.24 + n, 0.28 + n))
			else:
				img.set_pixel(x, y, Color(0.16 + n, 0.18 + n, 0.22 + n))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.65, 0.65, 0.65)
	m.roughness = 0.42
	m.metallic = 0.58
	return m


func _make_corrugated_mat(c1: Color, c2: Color) -> StandardMaterial3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			img.set_pixel(x, y, c1 if (x % 4 < 2) else c2)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(1.2, 1.2, 1.2)
	m.roughness = 0.55
	m.metallic = 0.45
	return m


func _make_dev_grid_mat(base_col: Color, sub_col: Color, line_col: Color) -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			if x <= 1 or y <= 1 or x >= 62 or y >= 62:
				img.set_pixel(x, y, line_col)
			elif x == 32 or y == 32:
				img.set_pixel(x, y, sub_col)
			else:
				img.set_pixel(x, y, base_col)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.5, 0.5, 0.5)
	m.roughness = 0.82
	return m


## Clears existing map geometry, builds `map_id`, and returns spawn transforms + solo practice dummies.
func build_map(map_id: int) -> Dictionary:
	_ensure_materials()
	_climb_links.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var result: Dictionary
	match clampi(map_id, 0, MAPS.size() - 1):
		1:
			result = _build_warehouse_cqb()
		2:
			result = _build_bhop_bridges()
		3:
			result = _build_debug_lab()
		4:
			result = _build_pilla_tower()
		5:
			result = _build_neon_rooftops()
		6:
			result = _build_walljump_canyon()
		7:
			result = _build_springs_lab()
		8:
			result = _build_lumber_mill()
		9:
			result = _build_metro_station()
		10:
			result = _build_night_castle()
		_:
			result = _build_mirage_yard()
	_add_invisible_skybox_ceiling()
	result["climb_links"] = _climb_links.duplicate(true)
	return result


# ==============================================================================
# MAP 0: MIRAGE YARD (72m x 58m CS2 Tactical Courtyard)
# ==============================================================================
func _build_mirage_yard() -> Dictionary:
	_add_block(Vector3(0.0, -0.5, 0.0), Vector3(72.0, 1.0, 58.0), _mat_floor)
	_add_block(Vector3(0.0, -0.48, 0.0), Vector3(20.0, 1.0, 18.0), _mat_floor_accent)

	# Perimeter walls
	_add_block(Vector3(0.0, 3.75, -29.0), Vector3(72.0, 7.5, 1.4), _mat_wall)
	_add_block(Vector3(0.0, 3.75, 29.0), Vector3(72.0, 7.5, 1.4), _mat_wall)
	_add_block(Vector3(-36.0, 3.75, 0.0), Vector3(1.4, 7.5, 58.0), _mat_wall)
	_add_block(Vector3(36.0, 3.75, 0.0), Vector3(1.4, 7.5, 58.0), _mat_wall)
	_add_block(Vector3(0.0, 7.65, -29.0), Vector3(72.4, 0.4, 1.8), _mat_wall_trim)
	_add_block(Vector3(0.0, 7.65, 29.0), Vector3(72.4, 0.4, 1.8), _mat_wall_trim)
	_add_block(Vector3(-36.0, 7.65, 0.0), Vector3(1.8, 0.4, 58.4), _mat_wall_trim)
	_add_block(Vector3(36.0, 7.65, 0.0), Vector3(1.8, 0.4, 58.4), _mat_wall_trim)

	# Mid Monument + Jump Crates
	_add_block(Vector3(0.0, 2.6, 0.0), Vector3(4.2, 5.2, 4.2), _mat_concrete)
	_add_block(Vector3(0.0, 5.35, 0.0), Vector3(4.8, 0.35, 4.8), _mat_wall_trim)
	_add_block(Vector3(-3.3, 0.55, -1.6), Vector3(2.0, 1.1, 2.0), _mat_crate)
	_add_block(Vector3(3.3, 0.55, 1.6), Vector3(2.0, 1.1, 2.0), _mat_crate)
	_add_block(Vector3(-4.2, 1.0, 4.5), Vector3(2.0, 2.0, 2.0), _mat_crate)
	_add_block(Vector3(4.2, 1.0, -4.5), Vector3(2.0, 2.0, 2.0), _mat_crate)
	_add_block(Vector3(-9.5, 2.2, -5.5), Vector3(1.6, 4.4, 4.5), _mat_wall)
	_add_block(Vector3(9.5, 2.2, -5.5), Vector3(1.6, 4.4, 4.5), _mat_wall)
	_add_block(Vector3(-9.5, 2.2, 6.5), Vector3(1.6, 4.4, 4.5), _mat_wall)
	_add_block(Vector3(9.5, 2.2, 6.5), Vector3(1.6, 4.4, 4.5), _mat_wall)

	# Site A (West)
	_add_block(Vector3(-21.5, 1.65, -2.0), Vector3(3.2, 3.3, 8.5), _mat_container_blue)
	_add_block(Vector3(-18.7, 0.65, -4.8), Vector3(2.0, 1.3, 2.0), _mat_crate)
	_add_block(Vector3(-18.7, 1.25, -2.5), Vector3(2.0, 2.5, 2.0), _mat_crate)
	_add_block(Vector3(-23.0, 2.2, 14.5), Vector3(10.0, 0.4, 4.2), _mat_concrete)
	_add_block(Vector3(-27.2, 1.0, 14.5), Vector3(0.8, 2.0, 3.8), _mat_wall_trim)
	_add_block(Vector3(-18.8, 1.0, 14.5), Vector3(0.8, 2.0, 3.8), _mat_wall_trim)
	_add_block(Vector3(-23.0, 2.95, 12.55), Vector3(6.0, 1.1, 0.35), _mat_wall_trim)
	_add_ramp(Vector3(-30.6, 1.15, 14.5), Vector3(6.4, 0.35, 3.8), Vector3(0.0, 0.0, 0.36), _mat_ramp)
	_add_ramp(Vector3(-15.4, 1.15, 14.5), Vector3(6.4, 0.35, 3.8), Vector3(0.0, 0.0, -0.36), _mat_ramp)
	_add_block(Vector3(-27.0, 2.2, -13.0), Vector3(8.0, 4.4, 1.4), _mat_wall)
	_add_block(Vector3(-31.0, 1.0, -7.5), Vector3(2.2, 2.0, 2.2), _mat_crate)
	_add_block(Vector3(-26.0, 0.65, 6.2), Vector3(2.2, 1.3, 2.2), _mat_crate)

	# Site B (East)
	_add_block(Vector3(21.5, 1.65, -2.0), Vector3(3.2, 3.3, 8.5), _mat_container_red)
	_add_block(Vector3(18.7, 0.65, -4.8), Vector3(2.0, 1.3, 2.0), _mat_crate)
	_add_block(Vector3(18.7, 1.25, -2.5), Vector3(2.0, 2.5, 2.0), _mat_crate)
	_add_block(Vector3(23.0, 2.2, 14.5), Vector3(10.0, 0.4, 4.2), _mat_concrete)
	_add_block(Vector3(27.2, 1.0, 14.5), Vector3(0.8, 2.0, 3.8), _mat_wall_trim)
	_add_block(Vector3(18.8, 1.0, 14.5), Vector3(0.8, 2.0, 3.8), _mat_wall_trim)
	_add_block(Vector3(23.0, 2.95, 12.55), Vector3(6.0, 1.1, 0.35), _mat_wall_trim)
	_add_ramp(Vector3(30.6, 1.15, 14.5), Vector3(6.4, 0.35, 3.8), Vector3(0.0, 0.0, -0.36), _mat_ramp)
	_add_ramp(Vector3(15.4, 1.15, 14.5), Vector3(6.4, 0.35, 3.8), Vector3(0.0, 0.0, 0.36), _mat_ramp)
	_add_block(Vector3(27.0, 2.2, -13.0), Vector3(8.0, 4.4, 1.4), _mat_wall)
	_add_block(Vector3(31.0, 1.0, -7.5), Vector3(2.2, 2.0, 2.2), _mat_crate)
	_add_block(Vector3(26.0, 0.65, 6.2), Vector3(2.2, 1.3, 2.2), _mat_crate)

	# North Entity Sanctuary
	_add_block(Vector3(-12.5, 2.4, -17.5), Vector3(11.0, 4.8, 1.5), _mat_wall)
	_add_block(Vector3(12.5, 2.4, -17.5), Vector3(11.0, 4.8, 1.5), _mat_wall)
	_add_block(Vector3(0.0, 4.1, -17.5), Vector3(14.0, 1.4, 1.6), _mat_wall_trim)
	_add_block(Vector3(0.0, 5.2, -23.0), Vector3(28.0, 0.6, 11.5), _mat_concrete)
	_add_block(Vector3(-8.5, 2.5, -23.0), Vector3(1.6, 5.0, 1.6), _mat_wall_trim)
	_add_block(Vector3(8.5, 2.5, -23.0), Vector3(1.6, 5.0, 1.6), _mat_wall_trim)
	_add_accent_light(Vector3(0.0, 4.3, -23.0), Color(1.0, 0.18, 0.16), 2.8, 20.0)
	# Moody nocturnal street/courtyard pools
	_add_accent_light(Vector3(-22.0, 5.4, 2.0), Color(0.65, 0.80, 1.0), 2.2, 22.0)
	_add_accent_light(Vector3(22.0, 5.4, 2.0), Color(1.0, 0.72, 0.42), 2.2, 22.0)
	_add_accent_light(Vector3(0.0, 6.2, 0.0), Color(0.78, 0.85, 1.0), 2.0, 22.0)

	# South Bhop Runway
	_add_block(Vector3(-10.0, 2.3, 18.5), Vector3(8.5, 4.6, 1.4), _mat_wall)
	_add_block(Vector3(10.0, 2.3, 18.5), Vector3(8.5, 4.6, 1.4), _mat_wall)
	_add_block(Vector3(-12.0, 0.4, 24.0), Vector3(2.4, 0.8, 2.4), _mat_crate)
	_add_block(Vector3(0.0, 0.4, 23.5), Vector3(3.2, 0.8, 2.4), _mat_concrete)
	_add_block(Vector3(12.0, 0.4, 24.0), Vector3(2.4, 0.8, 2.4), _mat_crate)
	_add_accent_light(Vector3(0.0, 4.5, 23.5), Color(0.85, 0.92, 1.0), 1.6, 22.0)

	return {
		"shooter_a": _make_spawn(Vector3(-30.0, 0.1, 2.0), -PI * 0.5),
		"shooter_b": _make_spawn(Vector3(30.0, 0.1, 2.0), PI * 0.5),
		"entity": _make_spawn(Vector3(0.0, 0.1, -24.0), PI),
		"dummies": [
			{"id": 9001, "name": "Sir Bloody Miami Darryl (20/50)", "role": GameState.Role.SHOOTER, "pos": Vector3(-22.5, 0.1, 4.2), "yaw": PI * 0.5, "s_skin": 0, "e_skin": 0},
			{"id": 9002, "name": "Ente de Práctica (Inmortal)", "role": GameState.Role.ENTITY, "pos": Vector3(-22.5, 0.1, 8.2), "yaw": PI * 0.5, "s_skin": 0, "e_skin": 0},
			{"id": 9003, "name": "Bot Mid (Larga distancia)", "role": GameState.Role.SHOOTER, "pos": Vector3(-6.0, 0.1, 2.5), "yaw": PI * 0.5, "s_skin": 2, "e_skin": 0},
		],
	}


# ==============================================================================
# MAP 1: WAREHOUSE CQB (52m x 46m Tense Indoor Industrial Warehouse)
# ==============================================================================
func _build_warehouse_cqb() -> Dictionary:
	_add_block(Vector3(0.0, -0.5, 0.0), Vector3(52.0, 1.0, 46.0), _mat_floor)
	# High warehouse ceiling with skylight gap down center
	_add_block(Vector3(-15.0, 8.2, 0.0), Vector3(22.0, 0.6, 46.0), _mat_steel_dark)
	_add_block(Vector3(15.0, 8.2, 0.0), Vector3(22.0, 0.6, 46.0), _mat_steel_dark)
	# Steel ceiling girders across skylight
	for z_beam in [-16.0, -8.0, 0.0, 8.0, 16.0]:
		_add_block(Vector3(0.0, 8.0, z_beam), Vector3(10.0, 0.6, 0.8), _mat_steel_dark)

	# Perimeter industrial walls
	_add_block(Vector3(0.0, 4.1, -23.0), Vector3(52.0, 8.2, 1.2), _mat_concrete)
	_add_block(Vector3(0.0, 4.1, 23.0), Vector3(52.0, 8.2, 1.2), _mat_concrete)
	_add_block(Vector3(-26.0, 4.1, 0.0), Vector3(1.2, 8.2, 46.0), _mat_concrete)
	_add_block(Vector3(26.0, 4.1, 0.0), Vector3(1.2, 8.2, 46.0), _mat_concrete)

	# Central Killhouse Office (4 doorways, tight blind corners vs The Entity!)
	_add_block(Vector3(-5.0, 2.2, -5.0), Vector3(3.2, 4.4, 1.0), _mat_wall_trim)
	_add_block(Vector3(5.0, 2.2, -5.0), Vector3(3.2, 4.4, 1.0), _mat_wall_trim)
	_add_block(Vector3(-5.0, 2.2, 5.0), Vector3(3.2, 4.4, 1.0), _mat_wall_trim)
	_add_block(Vector3(5.0, 2.2, 5.0), Vector3(3.2, 4.4, 1.0), _mat_wall_trim)
	_add_block(Vector3(-6.2, 2.2, -2.5), Vector3(1.0, 4.4, 4.0), _mat_wall_trim)
	_add_block(Vector3(6.2, 2.2, 2.5), Vector3(1.0, 4.4, 4.0), _mat_wall_trim)
	_add_block(Vector3(0.0, 0.65, 0.0), Vector3(2.4, 1.3, 2.4), _mat_crate)

	# Shipping container alleys (symmetrical CQB lanes)
	_add_block(Vector3(-14.5, 1.7, -8.5), Vector3(3.2, 3.4, 9.0), _mat_container_blue)
	_add_block(Vector3(14.5, 1.7, -8.5), Vector3(3.2, 3.4, 9.0), _mat_container_red)
	_add_block(Vector3(-14.5, 1.7, 9.5), Vector3(3.2, 3.4, 8.0), _mat_container_red)
	_add_block(Vector3(14.5, 1.7, 9.5), Vector3(3.2, 3.4, 8.0), _mat_container_blue)

	# Crates & steel columns for tactical peeks
	for x_col in [-8.0, 8.0]:
		for z_col in [-14.0, 14.0]:
			_add_block(Vector3(x_col, 4.0, z_col), Vector3(1.4, 8.0, 1.4), _mat_steel_dark)
	_add_block(Vector3(-19.5, 0.8, 0.5), Vector3(2.2, 1.6, 2.2), _mat_crate)
	_add_block(Vector3(19.5, 0.8, 0.5), Vector3(2.2, 1.6, 2.2), _mat_crate)
	_add_block(Vector3(0.0, 1.6, -15.5), Vector3(8.0, 3.2, 1.2), _mat_concrete)
	_add_block(Vector3(0.0, 1.0, 16.5), Vector3(6.0, 2.0, 1.6), _mat_crate)

	# Moody industrial spotlights
	_add_accent_light(Vector3(-18.0, 6.8, -12.0), Color(1.0, 0.85, 0.65), 2.4, 24.0)
	_add_accent_light(Vector3(18.0, 6.8, -12.0), Color(1.0, 0.85, 0.65), 2.4, 24.0)
	_add_accent_light(Vector3(-18.0, 6.8, 12.0), Color(0.72, 0.86, 1.0), 2.4, 24.0)
	_add_accent_light(Vector3(18.0, 6.8, 12.0), Color(0.72, 0.86, 1.0), 2.4, 24.0)
	_add_accent_light(Vector3(0.0, 6.5, -19.0), Color(1.0, 0.25, 0.25), 2.2, 18.0)

	return {
		"shooter_a": _make_spawn(Vector3(-22.0, 0.1, 1.0), -PI * 0.5),
		"shooter_b": _make_spawn(Vector3(22.0, 0.1, 1.0), PI * 0.5),
		"entity": _make_spawn(Vector3(0.0, 0.1, -19.5), PI),
		"dummies": [
			{"id": 9001, "name": "Bot Almacén (20/50)", "role": GameState.Role.SHOOTER, "pos": Vector3(-11.0, 0.1, 1.0), "yaw": PI * 0.5, "s_skin": 3, "e_skin": 0},
			{"id": 9002, "name": "Ente Almacén (Inmortal)", "role": GameState.Role.ENTITY, "pos": Vector3(0.0, 0.1, -8.5), "yaw": PI * 0.75, "s_skin": 0, "e_skin": 1},
		],
	}


# ==============================================================================
# MAP 2: BHOP BRIDGES (66m x 54m Elevated Bridges, Long Ramps & Speed Lanes)
# ==============================================================================
func _build_bhop_bridges() -> Dictionary:
	_add_block(Vector3(0.0, -0.5, 0.0), Vector3(66.0, 1.0, 54.0), _mat_floor)

	# Perimeter walls
	_add_block(Vector3(0.0, 4.0, -27.0), Vector3(66.0, 8.0, 1.4), _mat_wall)
	_add_block(Vector3(0.0, 4.0, 27.0), Vector3(66.0, 8.0, 1.4), _mat_wall)
	_add_block(Vector3(-33.0, 4.0, 0.0), Vector3(1.4, 8.0, 54.0), _mat_wall)
	_add_block(Vector3(33.0, 4.0, 0.0), Vector3(1.4, 8.0, 54.0), _mat_wall)

	# Main Central Elevated Bridge Deck (y = 2.6m) running West <-> East
	_add_block(Vector3(0.0, 2.5, 0.0), Vector3(26.0, 0.5, 6.5), _mat_concrete)
	# Bridge support pillars
	_add_block(Vector3(-11.0, 1.2, -2.5), Vector3(1.2, 2.4, 1.2), _mat_wall_trim)
	_add_block(Vector3(-11.0, 1.2, 2.5), Vector3(1.2, 2.4, 1.2), _mat_wall_trim)
	_add_block(Vector3(11.0, 1.2, -2.5), Vector3(1.2, 2.4, 1.2), _mat_wall_trim)
	_add_block(Vector3(11.0, 1.2, 2.5), Vector3(1.2, 2.4, 1.2), _mat_wall_trim)
	# Cover crates on top of main bridge
	_add_block(Vector3(0.0, 3.6, 0.0), Vector3(2.4, 1.7, 2.4), _mat_crate)
	_add_block(Vector3(-7.5, 3.25, -2.2), Vector3(2.2, 1.0, 1.4), _mat_wall_trim)
	_add_block(Vector3(7.5, 3.25, 2.2), Vector3(2.2, 1.0, 1.4), _mat_wall_trim)

	# 2 Long Smooth Ramps up to Main Bridge (West & East)
	_add_ramp(Vector3(-17.4, 1.3, 0.0), Vector3(9.4, 0.4, 6.0), Vector3(0.0, 0.0, 0.28), _mat_ramp)
	_add_ramp(Vector3(17.4, 1.3, 0.0), Vector3(9.4, 0.4, 6.0), Vector3(0.0, 0.0, -0.28), _mat_ramp)

	# North & South Cross-Overpass Decks + Ramps (create vertical ring for insane bhop chains!)
	_add_block(Vector3(0.0, 2.5, -13.5), Vector3(18.0, 0.5, 5.0), _mat_concrete)
	_add_ramp(Vector3(-13.2, 1.3, -13.5), Vector3(9.0, 0.4, 4.6), Vector3(0.0, 0.0, 0.29), _mat_ramp)
	_add_ramp(Vector3(13.2, 1.3, -13.5), Vector3(9.0, 0.4, 4.6), Vector3(0.0, 0.0, -0.29), _mat_ramp)

	_add_block(Vector3(0.0, 2.5, 13.5), Vector3(18.0, 0.5, 5.0), _mat_concrete)
	_add_ramp(Vector3(-13.2, 1.3, 13.5), Vector3(9.0, 0.4, 4.6), Vector3(0.0, 0.0, 0.29), _mat_ramp)
	_add_ramp(Vector3(13.2, 1.3, 13.5), Vector3(9.0, 0.4, 4.6), Vector3(0.0, 0.0, -0.29), _mat_ramp)

	# Connecting North-South elevated catwalk strips at X = +-9
	_add_block(Vector3(-9.0, 2.5, -6.75), Vector3(3.6, 0.5, 8.8), _mat_ramp)
	_add_block(Vector3(9.0, 2.5, 6.75), Vector3(3.6, 0.5, 8.8), _mat_ramp)

	# Ground-level sightline walls & bhop stepping blocks
	_add_block(Vector3(-23.0, 1.6, -7.5), Vector3(2.8, 3.2, 7.0), _mat_container_blue)
	_add_block(Vector3(23.0, 1.6, 7.5), Vector3(2.8, 3.2, 7.0), _mat_container_red)
	_add_block(Vector3(0.0, 2.0, -20.5), Vector3(12.0, 4.0, 1.4), _mat_wall_trim)
	for x_pad in [-16.0, -8.0, 0.0, 8.0, 16.0]:
		_add_block(Vector3(x_pad, 0.35, 21.5), Vector3(2.8, 0.7, 2.8), _mat_crate)

	# Nocturnal bridge lamps & crimson entity spawn beacon
	_add_accent_light(Vector3(0.0, 6.2, 0.0), Color(0.72, 0.86, 1.0), 2.4, 24.0)
	_add_accent_light(Vector3(-18.0, 5.2, 0.0), Color(1.0, 0.72, 0.42), 2.0, 20.0)
	_add_accent_light(Vector3(18.0, 5.2, 0.0), Color(1.0, 0.72, 0.42), 2.0, 20.0)
	_add_accent_light(Vector3(0.0, 5.2, -22.0), Color(1.0, 0.18, 0.18), 2.8, 20.0)
	_add_accent_light(Vector3(0.0, 5.2, 18.0), Color(0.55, 0.80, 1.0), 2.0, 22.0)

	return {
		"shooter_a": _make_spawn(Vector3(-27.5, 0.1, 0.0), -PI * 0.5),
		"shooter_b": _make_spawn(Vector3(27.5, 0.1, 0.0), PI * 0.5),
		"entity": _make_spawn(Vector3(0.0, 0.1, -23.5), PI),
		"dummies": [
			{"id": 9001, "name": "Bot Puente (20/50)", "role": GameState.Role.SHOOTER, "pos": Vector3(-5.0, 2.8, 0.0), "yaw": PI * 0.5, "s_skin": 1, "e_skin": 0},
			{"id": 9002, "name": "Ente Puente (Inmortal)", "role": GameState.Role.ENTITY, "pos": Vector3(-16.0, 0.1, 8.0), "yaw": PI * 0.5, "s_skin": 0, "e_skin": 2},
		],
	}


# ==============================================================================
# MAP 3: DEBUG LAB (56m x 48m Dev-Grid Testing Room)
# ==============================================================================
func _build_debug_lab() -> Dictionary:
	# Clean high-visibility dev-grid floor & walls
	_add_block(Vector3(0.0, -0.5, 0.0), Vector3(56.0, 1.0, 48.0), _mat_dev_grey)
	_add_block(Vector3(0.0, 4.0, -24.0), Vector3(56.0, 8.0, 1.2), _mat_dev_grey)
	_add_block(Vector3(0.0, 4.0, 24.0), Vector3(56.0, 8.0, 1.2), _mat_dev_grey)
	_add_block(Vector3(-28.0, 4.0, 0.0), Vector3(1.2, 8.0, 48.0), _mat_dev_grey)
	_add_block(Vector3(28.0, 4.0, 0.0), Vector3(1.2, 8.0, 48.0), _mat_dev_grey)

	# --- STATION 1: SHOOTING RANGE & BULLET HOLES WALL (North-Center) ---
	_add_block(Vector3(0.0, 2.5, -16.0), Vector3(18.0, 5.0, 1.0), _mat_dev_orange)
	_add_sign(Vector3(0.0, 5.8, -15.2), "GALERÍA DE TIRO · BULLET HOLES · 20 CUERPO / 50 HEADSHOT", Color(1.0, 0.85, 0.35), 0.0)
	# Distance markers (10m, 20m)
	_add_block(Vector3(0.0, 0.02, -6.0), Vector3(18.0, 0.04, 0.25), _mat_dev_orange)
	_add_block(Vector3(0.0, 0.02, 4.0), Vector3(18.0, 0.04, 0.25), _mat_dev_teal)

	# --- STATION 2: BUNNYHOP TRACK & RAMP TESTS (South) ---
	_add_sign(Vector3(0.0, 4.8, 22.8), "PISTA DE BUNNYHOP (380 u/s PISTOLERO · 640 u/s ENTE · TECLA F CAMBIA ROL)", Color(0.45, 0.92, 1.0), PI)
	# Rhythmic bhop blocks (stepped heights: 0.5m, 0.8m, 1.1m, 1.4m)
	_add_block(Vector3(-14.0, 0.25, 16.5), Vector3(3.0, 0.5, 3.0), _mat_dev_teal)
	_add_block(Vector3(-6.0, 0.40, 16.5), Vector3(3.0, 0.8, 3.0), _mat_dev_teal)
	_add_block(Vector3(2.0, 0.55, 16.5), Vector3(3.0, 1.1, 3.0), _mat_dev_teal)
	_add_block(Vector3(10.0, 0.70, 16.5), Vector3(3.0, 1.4, 3.0), _mat_dev_teal)

	# Ramp slope test deck (East side)
	_add_block(Vector3(20.0, 2.2, 6.0), Vector3(7.0, 0.4, 12.0), _mat_dev_orange)
	_add_ramp(Vector3(13.2, 1.15, 2.5), Vector3(7.2, 0.35, 4.2), Vector3(0.0, 0.0, 0.32), _mat_ramp)
	_add_ramp(Vector3(13.2, 1.15, 9.5), Vector3(7.2, 0.35, 4.2), Vector3(0.0, 0.0, 0.32), _mat_dev_teal)
	_add_sign(Vector3(20.0, 4.2, 6.0), "PRUEBA DE RAMPAS Y ALTURA", Color(1.0, 0.8, 0.4), -PI * 0.5)

	# --- STATION 3: WALLHACK & LINE-OF-SIGHT FREEZE WALL (West side) ---
	_add_block(Vector3(-15.0, 2.2, -3.0), Vector3(1.2, 4.4, 10.0), _mat_dev_teal)
	_add_sign(Vector3(-14.2, 4.9, -3.0), "PARED DE WALLHACK / CONGELADO (PULSA F)", Color(1.0, 0.35, 0.35), PI * 0.5)

	# Atmospheric nocturnal lab lighting (shooting range, ghost containment, bhop lane)
	_add_accent_light(Vector3(0.0, 6.2, -8.0), Color(0.85, 0.90, 1.0), 2.8, 24.0)
	_add_accent_light(Vector3(0.0, 6.2, 10.0), Color(0.62, 0.80, 1.0), 2.2, 24.0)
	_add_accent_light(Vector3(-19.5, 5.2, -3.0), Color(1.0, 0.22, 0.24), 2.6, 18.0)
	_add_accent_light(Vector3(16.0, 5.8, 6.0), Color(1.0, 0.74, 0.46), 2.0, 20.0)

	return {
		"shooter_a": _make_spawn(Vector3(0.0, 0.1, 4.0), 0.0), # Faces North straight at the shooting range & all characters!
		"shooter_b": _make_spawn(Vector3(14.0, 0.1, -6.0), PI * 0.5),
		"entity": _make_spawn(Vector3(-21.0, 0.1, -3.0), -PI * 0.5),
		"dummies": [
			{"id": 9001, "name": "Sir Bloody Miami Darryl (20/50)", "role": GameState.Role.SHOOTER, "pos": Vector3(-6.0, 0.1, -10.5), "yaw": PI, "s_skin": 0, "e_skin": 0},
			{"id": 9002, "name": "Darryl Táctico (20/50)", "role": GameState.Role.SHOOTER, "pos": Vector3(-2.0, 0.1, -10.5), "yaw": PI, "s_skin": 1, "e_skin": 0},
			{"id": 9003, "name": "Agente SWAT Azul (20/50)", "role": GameState.Role.SHOOTER, "pos": Vector3(2.0, 0.1, -10.5), "yaw": PI, "s_skin": 2, "e_skin": 0},
			{"id": 9004, "name": "Agente Sombra (20/50)", "role": GameState.Role.SHOOTER, "pos": Vector3(6.0, 0.1, -10.5), "yaw": PI, "s_skin": 3, "e_skin": 0},
			{"id": 9005, "name": "La Niña Espectro (Inmortal)", "role": GameState.Role.ENTITY, "pos": Vector3(-19.5, 0.1, -6.3), "yaw": -PI * 0.5, "s_skin": 0, "e_skin": 0},
			{"id": 9006, "name": "Espectro Sangriento (Inmortal)", "role": GameState.Role.ENTITY, "pos": Vector3(-19.5, 0.1, -4.1), "yaw": -PI * 0.5, "s_skin": 0, "e_skin": 1},
			{"id": 9007, "name": "Aparición Glacial (Inmortal)", "role": GameState.Role.ENTITY, "pos": Vector3(-19.5, 0.1, -1.9), "yaw": -PI * 0.5, "s_skin": 0, "e_skin": 2},
			{"id": 9008, "name": "Sombra del Vacío (Inmortal)", "role": GameState.Role.ENTITY, "pos": Vector3(-19.5, 0.1, 0.3), "yaw": -PI * 0.5, "s_skin": 0, "e_skin": 3},
		],
	}


# ==============================================================================
# MAP 4: TORRE PILLA-PILLA (64m x 56m Multi-Level Walls, Staircases & Walljump Parkour)
# ==============================================================================
func _build_pilla_tower() -> Dictionary:
	# Ground floor & tall perimeter walls (great for outer-ring walljumps!)
	_add_block(Vector3(0.0, -0.5, 0.0), Vector3(64.0, 1.0, 56.0), _mat_floor)
	_add_block(Vector3(0.0, 5.5, -28.0), Vector3(64.0, 11.0, 1.4), _mat_wall)
	_add_block(Vector3(0.0, 5.5, 28.0), Vector3(64.0, 11.0, 1.4), _mat_wall)
	_add_block(Vector3(-32.0, 5.5, 0.0), Vector3(1.4, 11.0, 56.0), _mat_wall)
	_add_block(Vector3(32.0, 5.5, 0.0), Vector3(1.4, 11.0, 56.0), _mat_wall)

	# --- LEVEL 2 (Y = 3.2m): CENTRAL HUB + 4 CORNER TOWERS + BRIDGES ---
	# Central mezzanine platform (12m x 12m) with 4 support columns & parkour divider walls
	_add_block(Vector3(0.0, 3.0, 0.0), Vector3(12.0, 0.4, 12.0), _mat_concrete)
	for sx in [-5.2, 5.2]:
		for sz in [-5.2, 5.2]:
			_add_block(Vector3(sx, 1.5, sz), Vector3(1.0, 3.0, 1.0), _mat_steel_dark)
	# Cross-shaped low/tall walljump dividers on top of Level 2 center
	_add_block(Vector3(-3.6, 4.7, 0.0), Vector3(0.6, 3.0, 4.8), _mat_wall)
	_add_block(Vector3(3.6, 4.7, 0.0), Vector3(0.6, 3.0, 4.8), _mat_wall)

	# 4 Corner Tower Decks (Y = 3.2m) + support pillars
	var corners: Array[Vector2] = [
		Vector2(-21.0, -17.0),
		Vector2(21.0, -17.0),
		Vector2(-21.0, 17.0),
		Vector2(21.0, 17.0),
	]
	for c in corners:
		_add_block(Vector3(c.x, 3.0, c.y), Vector3(10.0, 0.4, 10.0), _mat_concrete)
		_add_block(Vector3(c.x - 4.3, 1.5, c.y - 4.3), Vector3(0.9, 3.0, 0.9), _mat_wall_trim)
		_add_block(Vector3(c.x + 4.3, 1.5, c.y + 4.3), Vector3(0.9, 3.0, 0.9), _mat_wall_trim)

	# 4 Outer Perimeter Bridges linking the 4 Corner Towers on Level 2 (Y = 3.2m)
	_add_block(Vector3(0.0, 3.0, -19.5), Vector3(32.0, 0.4, 3.6), _mat_ramp)
	_add_block(Vector3(0.0, 3.0, 19.5), Vector3(32.0, 0.4, 3.6), _mat_ramp)
	_add_block(Vector3(-23.5, 3.0, 0.0), Vector3(3.6, 0.4, 24.0), _mat_ramp)
	_add_block(Vector3(23.5, 3.0, 0.0), Vector3(3.6, 0.4, 24.0), _mat_ramp)

	# 4 Radial Bridges connecting Center Hub -> Outer Bridges on Level 2 (Y = 3.2m)
	_add_block(Vector3(0.0, 3.0, -11.8), Vector3(3.6, 0.4, 11.6), _mat_concrete)
	_add_block(Vector3(0.0, 3.0, 11.8), Vector3(3.6, 0.4, 11.6), _mat_concrete)
	_add_block(Vector3(-13.8, 3.0, 0.0), Vector3(15.6, 0.4, 3.6), _mat_concrete)
	_add_block(Vector3(13.8, 3.0, 0.0), Vector3(15.6, 0.4, 3.6), _mat_concrete)

	# --- 8 GROUND -> LEVEL 2 STAIRCASES (0.0m -> 3.2m, super smooth bhop climb!) ---
	# 4 Central Hub staircases (facing all 4 cardinal directions)
	_add_staircase(Vector3(-4.0, 0.0, -11.5), Vector3(-4.0, 3.2, -5.8), 2.8, 12, _mat_wall_trim)
	_add_staircase(Vector3(4.0, 0.0, 11.5), Vector3(4.0, 3.2, 5.8), 2.8, 12, _mat_wall_trim)
	_add_staircase(Vector3(-11.5, 0.0, 4.0), Vector3(-5.8, 3.2, 4.0), 2.8, 12, _mat_wall_trim)
	_add_staircase(Vector3(11.5, 0.0, -4.0), Vector3(5.8, 3.2, -4.0), 2.8, 12, _mat_wall_trim)
	# 4 Corner Tower staircases (outer quadrants -> corner decks)
	_add_staircase(Vector3(-11.0, 0.0, -17.0), Vector3(-16.2, 3.2, -17.0), 2.8, 12, _mat_ramp)
	_add_staircase(Vector3(11.0, 0.0, -17.0), Vector3(16.2, 3.2, -17.0), 2.8, 12, _mat_ramp)
	_add_staircase(Vector3(-11.0, 0.0, 17.0), Vector3(-16.2, 3.2, 17.0), 2.8, 12, _mat_ramp)
	_add_staircase(Vector3(11.0, 0.0, 17.0), Vector3(16.2, 3.2, 17.0), 2.8, 12, _mat_ramp)

	# --- LEVEL 3 (Y = 6.4m): SKYBRIDGES, HIGH TOWERS & 4 UPPER STAIRCASES ---
	# 4 High Corner Sky Decks (Y = 6.4m)
	_add_block(Vector3(-23.5, 6.2, -19.5), Vector3(7.0, 0.4, 7.0), _mat_steel_dark)
	_add_block(Vector3(23.5, 6.2, -19.5), Vector3(7.0, 0.4, 7.0), _mat_steel_dark)
	_add_block(Vector3(-23.5, 6.2, 19.5), Vector3(7.0, 0.4, 7.0), _mat_steel_dark)
	_add_block(Vector3(23.5, 6.2, 19.5), Vector3(7.0, 0.4, 7.0), _mat_steel_dark)

	# 4 Staircases Level 2 -> Level 3 (3.2m -> 6.4m) along the outer catwalks!
	_add_staircase(Vector3(-23.5, 3.2, -9.5), Vector3(-23.5, 6.4, -16.2), 2.6, 12, _mat_wall_trim)
	_add_staircase(Vector3(23.5, 3.2, -9.5), Vector3(23.5, 6.4, -16.2), 2.6, 12, _mat_wall_trim)
	_add_staircase(Vector3(-23.5, 3.2, 9.5), Vector3(-23.5, 6.4, 16.2), 2.6, 12, _mat_wall_trim)
	_add_staircase(Vector3(23.5, 3.2, 9.5), Vector3(23.5, 6.4, 16.2), 2.6, 12, _mat_wall_trim)

	# High Skybridges on Level 3 (with deliberate 4.5m walljump gaps & side jump-walls!)
	_add_block(Vector3(0.0, 6.2, -19.5), Vector3(24.0, 0.4, 3.0), _mat_steel_dark)
	_add_block(Vector3(0.0, 6.2, 19.5), Vector3(24.0, 0.4, 3.0), _mat_steel_dark)
	_add_block(Vector3(0.0, 6.2, 0.0), Vector3(4.2, 0.4, 36.0), _mat_steel_dark)
	# Walljump fins next to the Level 3 skybridge gaps so skilled players can walljump straight across!
	for gx in [-16.0, 16.0]:
		for gz in [-22.4, 22.4]:
			_add_block(Vector3(gx, 7.6, gz), Vector3(7.5, 3.2, 0.7), _mat_container_blue if gx < 0 else _mat_container_red)

	# --- DENSE PARKOUR & WALLJUMP LABYRINTH WALLS (GROUND + MID LEVEL) ---
	# 4 Narrow Twin-Wall Walljump Alleys (3.8m apart!) in each quadrant
	var quad_signs: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
	for qs in quad_signs:
		var qx := qs.x
		var qz := qs.y
		# Parallel twin walljump corridor (chain strafe-walljump between them straight to Level 2!)
		_add_block(Vector3(qx * 13.0, 2.3, qz * 7.5), Vector3(0.8, 4.6, 7.2), _mat_wall)
		_add_block(Vector3(qx * 17.4, 2.3, qz * 7.5), Vector3(0.8, 4.6, 7.2), _mat_wall)
		# L-shaped line-of-sight juke wall
		_add_block(Vector3(qx * 7.5, 1.9, qz * 11.5), Vector3(5.2, 3.8, 0.8), _mat_container_red if qx * qz > 0 else _mat_container_blue)
		_add_block(Vector3(qx * 9.8, 1.9, qz * 14.0), Vector3(0.8, 3.8, 4.4), _mat_wall_trim)
		# Outer perimeter walljump wall & vaultable parkour crates
		_add_block(Vector3(qx * 27.5, 2.4, qz * 7.0), Vector3(0.9, 4.8, 8.5), _mat_wall)
		_add_block(Vector3(qx * 21.0, 0.65, qz * 11.5), Vector3(2.2, 1.3, 2.2), _mat_crate)
		_add_block(Vector3(qx * 8.5, 0.55, qz * 23.0), Vector3(3.2, 1.1, 2.0), _mat_crate)
		# Mid-level cover & walljump fins on Level 2 outer bridges
		_add_block(Vector3(qx * 10.5, 4.6, qz * 19.5), Vector3(0.7, 2.8, 3.4), _mat_wall_trim)

	# Extra vertical parkour walls along North/South outer lanes
	_add_block(Vector3(0.0, 2.3, -23.8), Vector3(9.0, 4.6, 0.9), _mat_wall)
	_add_block(Vector3(0.0, 2.3, 23.8), Vector3(9.0, 4.6, 0.9), _mat_wall)
	_add_block(Vector3(-27.8, 2.3, 0.0), Vector3(0.9, 4.6, 8.0), _mat_wall)
	_add_block(Vector3(27.8, 2.3, 0.0), Vector3(0.9, 4.6, 8.0), _mat_wall)

	# Atmospheric nocturnal lighting (stairwells + central crimson tower + skybridge cyan)
	_add_accent_light(Vector3(0.0, 8.6, 0.0), Color(1.0, 0.22, 0.24), 3.0, 26.0)
	_add_accent_light(Vector3(-21.0, 5.4, -17.0), Color(1.0, 0.74, 0.42), 2.4, 22.0)
	_add_accent_light(Vector3(21.0, 5.4, -17.0), Color(0.55, 0.85, 1.0), 2.4, 22.0)
	_add_accent_light(Vector3(-21.0, 5.4, 17.0), Color(0.55, 0.85, 1.0), 2.4, 22.0)
	_add_accent_light(Vector3(21.0, 5.4, 17.0), Color(1.0, 0.74, 0.42), 2.4, 22.0)
	_add_accent_light(Vector3(0.0, 5.4, -19.5), Color(0.65, 0.88, 1.0), 2.0, 20.0)
	_add_accent_light(Vector3(0.0, 5.4, 19.5), Color(0.65, 0.88, 1.0), 2.0, 20.0)

	return {
		"shooter_a": _make_spawn(Vector3(-21.0, 3.35, -17.0), -PI * 0.25),
		"shooter_b": _make_spawn(Vector3(21.0, 3.35, 17.0), PI * 0.75),
		"entity": _make_spawn(Vector3(0.0, 0.1, 0.0), 0.0),
		"dummies": [
			{"id": 9001, "name": "Corredor Darryl (Práctica)", "role": GameState.Role.SHOOTER, "pos": Vector3(-13.0, 0.1, -12.0), "yaw": 0.0, "s_skin": 0, "e_skin": 0},
			{"id": 9002, "name": "Corredor SWAT (Práctica)", "role": GameState.Role.SHOOTER, "pos": Vector3(13.0, 0.1, 12.0), "yaw": PI, "s_skin": 2, "e_skin": 0},
			{"id": 9003, "name": "Ente Torre (Inmortal)", "role": GameState.Role.ENTITY, "pos": Vector3(0.0, 3.35, 0.0), "yaw": 0.0, "s_skin": 0, "e_skin": 1},
		],
	}


# ==============================================================================
# MAP 5: AZOTEAS NEÓN (76m x 66m Urban Rooftop Parkour, Billboards & Alley Shafts)
# ==============================================================================
func _build_neon_rooftops() -> Dictionary:
	# Street-level floor & tall nocturnal skyline perimeter
	_add_block(Vector3(0.0, -0.5, 0.0), Vector3(76.0, 1.0, 66.0), _mat_floor)
	_add_block(Vector3(0.0, 6.5, -33.0), Vector3(76.0, 13.0, 1.4), _mat_wall)
	_add_block(Vector3(0.0, 6.5, 33.0), Vector3(76.0, 13.0, 1.4), _mat_wall)
	_add_block(Vector3(-38.0, 6.5, 0.0), Vector3(1.4, 13.0, 66.0), _mat_wall)
	_add_block(Vector3(38.0, 6.5, 0.0), Vector3(1.4, 13.0, 66.0), _mat_wall)

	# --- 6 DISTINCT MULTI-HEIGHT BUILDINGS WITH UNDER-PASSAGES ---
	# West-North Building (Roof Y = 3.6m, 18x16m)
	_add_block(Vector3(-23.0, 3.4, -18.0), Vector3(18.0, 0.5, 16.0), _mat_concrete)
	_add_block(Vector3(-30.5, 1.7, -18.0), Vector3(2.0, 3.4, 14.0), _mat_wall)
	_add_block(Vector3(-15.5, 1.7, -23.0), Vector3(2.0, 3.4, 5.0), _mat_wall_trim)
	_add_block(Vector3(-15.5, 1.7, -13.0), Vector3(2.0, 3.4, 5.0), _mat_wall_trim)
	# HVAC rooftop jump boxes & parapet walls
	_add_block(Vector3(-24.0, 4.3, -19.0), Vector3(3.4, 1.3, 2.6), _mat_steel_dark)
	_add_block(Vector3(-18.5, 4.9, -15.5), Vector3(0.7, 2.6, 5.0), _mat_container_blue)

	# East-North High-Rise (Roof Y = 6.2m, 18x16m + Mid Terrace Y = 3.2m)
	_add_block(Vector3(23.0, 6.0, -18.0), Vector3(18.0, 0.5, 16.0), _mat_concrete)
	_add_block(Vector3(30.5, 3.0, -18.0), Vector3(2.0, 6.0, 14.0), _mat_wall)
	_add_block(Vector3(15.5, 3.0, -23.0), Vector3(2.0, 6.0, 5.0), _mat_wall_trim)
	_add_block(Vector3(15.5, 3.0, -13.0), Vector3(2.0, 6.0, 5.0), _mat_wall_trim)
	_add_block(Vector3(22.0, 7.0, -18.0), Vector3(3.2, 1.5, 3.2), _mat_crate)
	# Mid terrace stepping ledge on East-North
	_add_block(Vector3(10.5, 3.0, -18.0), Vector3(7.0, 0.45, 11.0), _mat_ramp)

	# West-South High-Rise (Roof Y = 6.2m, mirrored for balanced parkour loops!)
	_add_block(Vector3(-23.0, 6.0, 18.0), Vector3(18.0, 0.5, 16.0), _mat_concrete)
	_add_block(Vector3(-30.5, 3.0, 18.0), Vector3(2.0, 6.0, 14.0), _mat_wall)
	_add_block(Vector3(-15.5, 3.0, 23.0), Vector3(2.0, 6.0, 5.0), _mat_wall_trim)
	_add_block(Vector3(-15.5, 3.0, 13.0), Vector3(2.0, 6.0, 5.0), _mat_wall_trim)
	_add_block(Vector3(-22.0, 7.0, 18.0), Vector3(3.2, 1.5, 3.2), _mat_crate)
	_add_block(Vector3(-10.5, 3.0, 18.0), Vector3(7.0, 0.45, 11.0), _mat_ramp)

	# East-South Building (Roof Y = 3.6m, 18x16m)
	_add_block(Vector3(23.0, 3.4, 18.0), Vector3(18.0, 0.5, 16.0), _mat_concrete)
	_add_block(Vector3(30.5, 1.7, 18.0), Vector3(2.0, 3.4, 14.0), _mat_wall)
	_add_block(Vector3(15.5, 1.7, 23.0), Vector3(2.0, 3.4, 5.0), _mat_wall_trim)
	_add_block(Vector3(15.5, 1.7, 13.0), Vector3(2.0, 3.4, 5.0), _mat_wall_trim)
	_add_block(Vector3(24.0, 4.3, 19.0), Vector3(3.4, 1.3, 2.6), _mat_steel_dark)
	_add_block(Vector3(18.5, 4.9, 15.5), Vector3(0.7, 2.6, 5.0), _mat_container_red)

	# Central Neon Skylight Penthouse (Roof Y = 5.0m + Top Spire Deck Y = 8.4m!)
	_add_block(Vector3(0.0, 4.8, 0.0), Vector3(16.0, 0.5, 14.0), _mat_steel_dark)
	for px in [-6.8, 6.8]:
		for pz in [-5.8, 5.8]:
			_add_block(Vector3(px, 2.4, pz), Vector3(1.2, 4.8, 1.2), _mat_wall_trim)
	_add_block(Vector3(0.0, 8.2, 0.0), Vector3(8.5, 0.45, 8.5), _mat_concrete)
	# Twin vertical walljump shafts rising from Y=0 -> Y=8.4m right next to central tower!
	_add_block(Vector3(-4.2, 4.4, 0.0), Vector3(0.7, 8.8, 5.0), _mat_wall)
	_add_block(Vector3(4.2, 4.4, 0.0), Vector3(0.7, 8.8, 5.0), _mat_wall)

	# --- BILLBOARD WALLJUMP BRIDGES SPANNING THE ROOFTOP GAPS ---
	# Giant vertical neon billboards between buildings (walljump across 10m rooftop chasms!)
	_add_block(Vector3(-23.0, 6.2, 0.0), Vector3(0.7, 4.8, 16.0), _mat_container_blue)
	_add_block(Vector3(23.0, 6.2, 0.0), Vector3(0.7, 4.8, 16.0), _mat_container_red)
	_add_block(Vector3(0.0, 5.8, -18.0), Vector3(14.0, 4.4, 0.7), _mat_container_red)
	_add_block(Vector3(0.0, 5.8, 18.0), Vector3(14.0, 4.4, 0.7), _mat_container_blue)
	# Narrow rooftop-to-rooftop catwalk beams & slanted bhop launch ramps
	_add_block(Vector3(-27.5, 4.8, 0.0), Vector3(3.0, 0.4, 18.0), _mat_ramp)
	_add_block(Vector3(27.5, 4.8, 0.0), Vector3(3.0, 0.4, 18.0), _mat_ramp)
	_add_ramp(Vector3(-12.5, 4.2, -7.5), Vector3(8.5, 0.35, 3.6), Vector3(0.0, 0.0, 0.22), _mat_ramp)
	_add_ramp(Vector3(12.5, 4.2, 7.5), Vector3(8.5, 0.35, 3.6), Vector3(0.0, 0.0, -0.22), _mat_ramp)

	# --- 8 SMOOTH PARKOUR STAIRCASES CONNECTING STREETS -> ROOFS -> PENTHOUSE ---
	# Ground -> West-North & East-South roofs (0 -> 3.6m)
	_add_staircase(Vector3(-14.5, 0.0, -5.0), Vector3(-14.5, 3.6, -11.5), 3.0, 13, _mat_wall_trim)
	_add_staircase(Vector3(14.5, 0.0, 5.0), Vector3(14.5, 3.6, 11.5), 3.0, 13, _mat_wall_trim)
	# Ground -> Mid terraces (0 -> 3.2m) -> High-Rise roofs (3.2 -> 6.2m)
	_add_staircase(Vector3(10.5, 0.0, -6.5), Vector3(10.5, 3.2, -12.8), 2.8, 12, _mat_ramp)
	_add_staircase(Vector3(8.5, 3.2, -21.0), Vector3(14.5, 6.2, -21.0), 2.8, 12, _mat_wall_trim)
	_add_staircase(Vector3(-10.5, 0.0, 6.5), Vector3(-10.5, 3.2, 12.8), 2.8, 12, _mat_ramp)
	_add_staircase(Vector3(-8.5, 3.2, 21.0), Vector3(-14.5, 6.2, 21.0), 2.8, 12, _mat_wall_trim)
	# Penthouse Mid (5.0m) -> Top Spire Deck (8.4m)
	_add_staircase(Vector3(-7.0, 5.0, -5.2), Vector3(-1.5, 8.4, -5.2), 2.4, 12, _mat_steel_dark)
	_add_staircase(Vector3(7.0, 5.0, 5.2), Vector3(1.5, 8.4, 5.2), 2.4, 12, _mat_steel_dark)

	# Street-level alley walljump dividers & crates
	for ax in [-10.0, 10.0]:
		_add_block(Vector3(ax, 2.2, 0.0), Vector3(0.8, 4.4, 7.5), _mat_wall)
	for az in [-26.0, 26.0]:
		_add_block(Vector3(0.0, 2.4, az), Vector3(12.0, 4.8, 0.9), _mat_wall)
	_add_block(Vector3(-23.0, 0.7, 0.0), Vector3(3.0, 1.4, 3.0), _mat_crate)
	_add_block(Vector3(23.0, 0.7, 0.0), Vector3(3.0, 1.4, 3.0), _mat_crate)

	# Cyberpunk nocturnal rooftop lighting
	_add_accent_light(Vector3(0.0, 10.8, 0.0), Color(1.0, 0.20, 0.45), 3.0, 28.0)
	_add_accent_light(Vector3(-23.0, 7.2, -18.0), Color(0.28, 0.88, 1.0), 2.6, 24.0)
	_add_accent_light(Vector3(23.0, 9.2, -18.0), Color(1.0, 0.55, 0.18), 2.6, 24.0)
	_add_accent_light(Vector3(-23.0, 9.2, 18.0), Color(1.0, 0.55, 0.18), 2.6, 24.0)
	_add_accent_light(Vector3(23.0, 7.2, 18.0), Color(0.28, 0.88, 1.0), 2.6, 24.0)
	_add_accent_light(Vector3(0.0, 4.2, -25.0), Color(0.75, 0.35, 1.0), 2.2, 22.0)
	_add_accent_light(Vector3(0.0, 4.2, 25.0), Color(0.75, 0.35, 1.0), 2.2, 22.0)

	return {
		"shooter_a": _make_spawn(Vector3(-23.0, 3.8, -18.0), -PI * 0.25),
		"shooter_b": _make_spawn(Vector3(23.0, 3.8, 18.0), PI * 0.75),
		"entity": _make_spawn(Vector3(0.0, 5.2, 0.0), 0.0),
		"dummies": [
			{"id": 9001, "name": "Corredor Azotea (Práctica)", "role": GameState.Role.SHOOTER, "pos": Vector3(23.0, 6.4, -18.0), "yaw": PI * 0.5, "s_skin": 4, "e_skin": 0},
			{"id": 9002, "name": "Corredor Neón (Práctica)", "role": GameState.Role.SHOOTER, "pos": Vector3(-23.0, 6.4, 18.0), "yaw": -PI * 0.5, "s_skin": 5, "e_skin": 0},
			{"id": 9003, "name": "Ente Azotea (Inmortal)", "role": GameState.Role.ENTITY, "pos": Vector3(0.0, 0.1, -12.0), "yaw": 0.0, "s_skin": 0, "e_skin": 4},
		],
	}


# ==============================================================================
# MAP 6: CAÑÓN WALLJUMP (72m x 58m Vertical Parkour Chutes, Surf Ramps & Zigzags)
# ==============================================================================
func _build_walljump_canyon() -> Dictionary:
	_add_block(Vector3(0.0, -0.5, 0.0), Vector3(72.0, 1.0, 58.0), _mat_floor)
	_add_block(Vector3(0.0, 6.5, -29.0), Vector3(72.0, 13.0, 1.4), _mat_wall)
	_add_block(Vector3(0.0, 6.5, 29.0), Vector3(72.0, 13.0, 1.4), _mat_wall)
	_add_block(Vector3(-36.0, 6.5, 0.0), Vector3(1.4, 13.0, 58.0), _mat_wall)
	_add_block(Vector3(36.0, 6.5, 0.0), Vector3(1.4, 13.0, 58.0), _mat_wall)

	# --- CENTRAL WALLJUMP CANYON (TWIN TALL PARALLEL WALLS + SUSPENDED BRIDGES) ---
	# Long central canyon with alternating walljump baffles (3.8m corridor width!)
	for cx in [-12.0, 0.0, 12.0]:
		_add_block(Vector3(cx, 3.8, -5.5), Vector3(1.0, 7.6, 8.5), _mat_wall)
		_add_block(Vector3(cx, 3.8, 5.5), Vector3(1.0, 7.6, 8.5), _mat_wall)
	# Interlocking staggered walls creating high-speed S-curve walljump lanes
	for sx in [-6.0, 6.0]:
		_add_block(Vector3(sx, 3.8, 0.0), Vector3(1.0, 7.6, 9.0), _mat_container_blue if sx < 0 else _mat_container_red)

	# --- 2 LONG SWEPT SIDE CANYON DECKS (Y = 3.6m & Y = 7.2m) ---
	# North & South elevated speed decks (Y = 3.6m)
	_add_block(Vector3(0.0, 3.4, -21.5), Vector3(56.0, 0.45, 7.0), _mat_concrete)
	_add_block(Vector3(0.0, 3.4, 21.5), Vector3(56.0, 0.45, 7.0), _mat_concrete)
	# West & East connecting elevated decks (Y = 3.6m)
	_add_block(Vector3(-28.0, 3.4, 0.0), Vector3(7.5, 0.45, 36.0), _mat_concrete)
	_add_block(Vector3(28.0, 3.4, 0.0), Vector3(7.5, 0.45, 36.0), _mat_concrete)

	# High Tier-3 Overpass Skywalks (Y = 7.2m) bridging West <-> East & North <-> South
	_add_block(Vector3(0.0, 7.0, -14.5), Vector3(38.0, 0.45, 3.4), _mat_steel_dark)
	_add_block(Vector3(0.0, 7.0, 14.5), Vector3(38.0, 0.45, 3.4), _mat_steel_dark)
	_add_block(Vector3(-19.5, 7.0, 0.0), Vector3(4.0, 0.45, 32.0), _mat_steel_dark)
	_add_block(Vector3(19.5, 7.0, 0.0), Vector3(4.0, 0.45, 32.0), _mat_steel_dark)
	# Floating central platform at Y = 7.4m reached by chaining walljumps up the canyon!
	_add_block(Vector3(0.0, 7.2, 0.0), Vector3(7.0, 0.45, 7.0), _mat_ramp)

	# --- ANGLED BHOP / SURF RAMPS (SWEEPING MOMENTUM GAINERS!) ---
	# 4 long angled surf-style bhop ramps flanking the center canyon
	_add_ramp(Vector3(-21.5, 1.8, -11.5), Vector3(11.0, 0.35, 4.2), Vector3(0.0, 0.0, 0.31), _mat_ramp)
	_add_ramp(Vector3(21.5, 1.8, -11.5), Vector3(11.0, 0.35, 4.2), Vector3(0.0, 0.0, -0.31), _mat_ramp)
	_add_ramp(Vector3(-21.5, 1.8, 11.5), Vector3(11.0, 0.35, 4.2), Vector3(0.0, 0.0, 0.31), _mat_ramp)
	_add_ramp(Vector3(21.5, 1.8, 11.5), Vector3(11.0, 0.35, 4.2), Vector3(0.0, 0.0, -0.31), _mat_ramp)
	# High banked side surf walls along the outer lanes (chain bhop -> slide -> walljump!)
	_add_ramp(Vector3(0.0, 1.6, -26.5), Vector3(26.0, 0.4, 3.8), Vector3(0.55, 0.0, 0.0), _mat_ramp)
	_add_ramp(Vector3(0.0, 1.6, 26.5), Vector3(26.0, 0.4, 3.8), Vector3(-0.55, 0.0, 0.0), _mat_ramp)

	# --- 8 INTERLOCKING STAIRCASES (0 -> 3.6m & 3.6m -> 7.2m) ---
	_add_staircase(Vector3(-12.0, 0.0, -13.0), Vector3(-12.0, 3.6, -18.5), 2.8, 13, _mat_wall_trim)
	_add_staircase(Vector3(12.0, 0.0, -13.0), Vector3(12.0, 3.6, -18.5), 2.8, 13, _mat_wall_trim)
	_add_staircase(Vector3(-12.0, 0.0, 13.0), Vector3(-12.0, 3.6, 18.5), 2.8, 13, _mat_wall_trim)
	_add_staircase(Vector3(12.0, 0.0, 13.0), Vector3(12.0, 3.6, 18.5), 2.8, 13, _mat_wall_trim)
	# Tier 2 -> Tier 3 staircases
	_add_staircase(Vector3(-26.5, 3.6, -18.5), Vector3(-20.0, 7.2, -14.5), 2.6, 13, _mat_steel_dark)
	_add_staircase(Vector3(26.5, 3.6, -18.5), Vector3(20.0, 7.2, -14.5), 2.6, 13, _mat_steel_dark)
	_add_staircase(Vector3(-26.5, 3.6, 18.5), Vector3(-20.0, 7.2, 14.5), 2.6, 13, _mat_steel_dark)
	_add_staircase(Vector3(26.5, 3.6, 18.5), Vector3(20.0, 7.2, 14.5), 2.6, 13, _mat_steel_dark)

	# Extra vertical parkour pillars on Tier 2 decks for instant jukes
	for px in [-28.0, 28.0]:
		for pz in [-8.0, 8.0]:
			_add_block(Vector3(px, 5.2, pz), Vector3(0.8, 3.2, 4.5), _mat_wall_trim)

	# Atmospheric canyon lighting
	_add_accent_light(Vector3(0.0, 9.8, 0.0), Color(1.0, 0.26, 0.22), 3.0, 28.0)
	_add_accent_light(Vector3(-24.0, 6.2, 0.0), Color(0.32, 0.85, 1.0), 2.5, 24.0)
	_add_accent_light(Vector3(24.0, 6.2, 0.0), Color(0.32, 0.85, 1.0), 2.5, 24.0)
	_add_accent_light(Vector3(0.0, 6.2, -21.0), Color(1.0, 0.72, 0.35), 2.4, 24.0)
	_add_accent_light(Vector3(0.0, 6.2, 21.0), Color(1.0, 0.72, 0.35), 2.4, 24.0)

	return {
		"shooter_a": _make_spawn(Vector3(-28.0, 3.8, -14.0), -PI * 0.5),
		"shooter_b": _make_spawn(Vector3(28.0, 3.8, 14.0), PI * 0.5),
		"entity": _make_spawn(Vector3(0.0, 0.1, 0.0), 0.0),
		"dummies": [
			{"id": 9001, "name": "Corredor Cañón (Práctica)", "role": GameState.Role.SHOOTER, "pos": Vector3(-16.0, 0.1, 0.0), "yaw": -PI * 0.5, "s_skin": 6, "e_skin": 0},
			{"id": 9002, "name": "Corredor Fénix (Práctica)", "role": GameState.Role.SHOOTER, "pos": Vector3(16.0, 0.1, 0.0), "yaw": PI * 0.5, "s_skin": 7, "e_skin": 0},
			{"id": 9003, "name": "Ente Cañón (Inmortal)", "role": GameState.Role.ENTITY, "pos": Vector3(0.0, 7.6, 0.0), "yaw": 0.0, "s_skin": 0, "e_skin": 6},
		],
	}


# ==============================================================================
# MAP 7: LABORATORIO SPRINGS [PRUEBA] (70m x 62m — ONLY MAP WITH JUMP PADS / SPRINGS!)
# ==============================================================================
func _build_springs_lab() -> Dictionary:
	# High-ceiling vertical bounce arena (16m walls!)
	_add_block(Vector3(0.0, -0.5, 0.0), Vector3(70.0, 1.0, 62.0), _mat_floor)
	_add_block(Vector3(0.0, 8.0, -31.0), Vector3(70.0, 16.0, 1.4), _mat_wall)
	_add_block(Vector3(0.0, 8.0, 31.0), Vector3(70.0, 16.0, 1.4), _mat_wall)
	_add_block(Vector3(-35.0, 8.0, 0.0), Vector3(1.4, 16.0, 62.0), _mat_wall)
	_add_block(Vector3(35.0, 8.0, 0.0), Vector3(1.4, 16.0, 62.0), _mat_wall)

	_add_sign(Vector3(0.0, 12.8, -29.8), "LABORATORIO SPRINGS [PRUEBA] · VERDE = SALTO VERTICAL · CIAN = IMPULSO · MAGENTA = REBOTE EN PARED", Color(0.42, 1.0, 0.78), 0.0)

	# --- 3 FLOATING AERIAL PLATFORM TIERS ---
	# Central Apex Arena Deck (Y = 5.2m, 14x14m) + High Crown Platform (Y = 10.2m, 9x9m)
	_add_block(Vector3(0.0, 5.0, 0.0), Vector3(14.0, 0.5, 14.0), _mat_concrete)
	for cx in [-6.0, 6.0]:
		for cz in [-6.0, 6.0]:
			_add_block(Vector3(cx, 2.5, cz), Vector3(1.1, 5.0, 1.1), _mat_steel_dark)
	_add_block(Vector3(0.0, 10.0, 0.0), Vector3(9.0, 0.45, 9.0), _mat_steel_dark)

	# 4 Corner Sky Islands (Y = 5.2m, 12x12m) + 4 High Balcony Pads (Y = 9.4m, 7x7m)
	var islands: Array[Vector2] = [
		Vector2(-22.0, -18.0), Vector2(22.0, -18.0),
		Vector2(-22.0, 18.0), Vector2(22.0, 18.0),
	]
	for isl in islands:
		_add_block(Vector3(isl.x, 5.0, isl.y), Vector3(12.0, 0.5, 12.0), _mat_concrete)
		_add_block(Vector3(isl.x * 1.18, 9.2, isl.y * 1.18), Vector3(7.0, 0.45, 7.0), _mat_ramp)

	# Mid-level connecting narrow catwalks (Y = 5.2m) & walljump dividers
	_add_block(Vector3(0.0, 5.0, -19.0), Vector3(28.0, 0.45, 3.6), _mat_ramp)
	_add_block(Vector3(0.0, 5.0, 19.0), Vector3(28.0, 0.45, 3.6), _mat_ramp)
	_add_block(Vector3(-23.0, 5.0, 0.0), Vector3(3.6, 0.45, 22.0), _mat_ramp)
	_add_block(Vector3(23.0, 5.0, 0.0), Vector3(3.6, 0.45, 22.0), _mat_ramp)

	# 4 Ground -> Tier 2 Staircases (so players can mix stairs + springs!)
	_add_staircase(Vector3(-12.0, 0.0, -19.0), Vector3(-16.5, 5.2, -19.0), 2.8, 16, _mat_wall_trim)
	_add_staircase(Vector3(12.0, 0.0, -19.0), Vector3(16.5, 5.2, -19.0), 2.8, 16, _mat_wall_trim)
	_add_staircase(Vector3(-12.0, 0.0, 19.0), Vector3(-16.5, 5.2, 19.0), 2.8, 16, _mat_wall_trim)
	_add_staircase(Vector3(12.0, 0.0, 19.0), Vector3(16.5, 5.2, 19.0), 2.8, 16, _mat_wall_trim)

	# Walljump & bounce pillars on ground floor
	for px in [-11.5, 11.5]:
		for pz in [-10.0, 10.0]:
			_add_block(Vector3(px, 2.8, pz), Vector3(1.2, 5.6, 6.2), _mat_wall)

	# --- INTERACTIVE SPRINGS / JUMP PADS (EXCLUSIVELY IN MAP 7!) ---
	var col_vert := Color(0.28, 1.0, 0.62)  # Neon Mint = Vertical Super-Spring
	var col_dir := Color(0.22, 0.85, 1.0)   # Neon Cyan = Directional Launch Booster
	var col_wall := Color(1.0, 0.28, 0.82)  # Neon Magenta = Wall Bounce Pad

	# 1) 4 Ground Vertical Super-Springs launching straight up onto the 4 Corner Sky Islands (Y = 5.2m)!
	_add_spring_pad(Vector3(-22.0, 0.08, -9.5), Vector3(2.4, 0.24, 2.4), Vector3(0.0, 14.8, -3.2), col_vert)
	_add_spring_pad(Vector3(22.0, 0.08, -9.5), Vector3(2.4, 0.24, 2.4), Vector3(0.0, 14.8, -3.2), col_vert)
	_add_spring_pad(Vector3(-22.0, 0.08, 9.5), Vector3(2.4, 0.24, 2.4), Vector3(0.0, 14.8, 3.2), col_vert)
	_add_spring_pad(Vector3(22.0, 0.08, 9.5), Vector3(2.4, 0.24, 2.4), Vector3(0.0, 14.8, 3.2), col_vert)

	# 2) 4 Central Deck Vertical Springs launching straight up to the Top Crown (Y = 10.2m)!
	_add_spring_pad(Vector3(0.0, 5.30, -5.2), Vector3(2.2, 0.24, 2.2), Vector3(0.0, 13.6, 2.2), col_vert)
	_add_spring_pad(Vector3(0.0, 5.30, 5.2), Vector3(2.2, 0.24, 2.2), Vector3(0.0, 13.6, -2.2), col_vert)
	_add_spring_pad(Vector3(-5.2, 5.30, 0.0), Vector3(2.2, 0.24, 2.2), Vector3(2.2, 13.6, 0.0), col_vert)
	_add_spring_pad(Vector3(5.2, 5.30, 0.0), Vector3(2.2, 0.24, 2.2), Vector3(-2.2, 13.6, 0.0), col_vert)

	# 3) 4 Directional Launch Boosters catapulting across huge gaps between Islands & Central Deck!
	_add_spring_pad(Vector3(-17.5, 5.30, -14.0), Vector3(2.4, 0.24, 2.4), Vector3(12.5, 10.2, 9.5), col_dir, Vector3(0.22, -0.65, 0.0))
	_add_spring_pad(Vector3(17.5, 5.30, -14.0), Vector3(2.4, 0.24, 2.4), Vector3(-12.5, 10.2, 9.5), col_dir, Vector3(0.22, 0.65, 0.0))
	_add_spring_pad(Vector3(-17.5, 5.30, 14.0), Vector3(2.4, 0.24, 2.4), Vector3(12.5, 10.2, -9.5), col_dir, Vector3(-0.22, 0.65, 0.0))
	_add_spring_pad(Vector3(17.5, 5.30, 14.0), Vector3(2.4, 0.24, 2.4), Vector3(-12.5, 10.2, -9.5), col_dir, Vector3(-0.22, -0.65, 0.0))

	# 4) 2 Ground-level Directional Launchers shooting diagonally over the center!
	_add_spring_pad(Vector3(-29.0, 0.08, 0.0), Vector3(2.4, 0.24, 2.8), Vector3(15.5, 12.2, 0.0), col_dir)
	_add_spring_pad(Vector3(29.0, 0.08, 0.0), Vector3(2.4, 0.24, 2.8), Vector3(-15.5, 12.2, 0.0), col_dir)

	# 5) 4 Wall-Mounted Magenta Bounce Pads on the inner walls (slingshot sideways mid-air!)
	_add_spring_pad(Vector3(-10.75, 2.6, -10.0), Vector3(0.28, 2.6, 2.6), Vector3(13.5, 7.6, 0.0), col_wall)
	_add_spring_pad(Vector3(10.75, 2.6, -10.0), Vector3(0.28, 2.6, 2.6), Vector3(-13.5, 7.6, 0.0), col_wall)
	_add_spring_pad(Vector3(-10.75, 2.6, 10.0), Vector3(0.28, 2.6, 2.6), Vector3(13.5, 7.6, 0.0), col_wall)
	_add_spring_pad(Vector3(10.75, 2.6, 10.0), Vector3(0.28, 2.6, 2.6), Vector3(-13.5, 7.6, 0.0), col_wall)

	# Atmospheric lab lighting
	_add_accent_light(Vector3(0.0, 13.5, 0.0), Color(0.32, 1.0, 0.72), 3.0, 30.0)
	_add_accent_light(Vector3(-22.0, 8.8, -18.0), Color(0.28, 0.85, 1.0), 2.5, 24.0)
	_add_accent_light(Vector3(22.0, 8.8, -18.0), Color(0.28, 0.85, 1.0), 2.5, 24.0)
	_add_accent_light(Vector3(-22.0, 8.8, 18.0), Color(1.0, 0.32, 0.82), 2.5, 24.0)
	_add_accent_light(Vector3(22.0, 8.8, 18.0), Color(1.0, 0.32, 0.82), 2.5, 24.0)

	return {
		"shooter_a": _make_spawn(Vector3(-22.0, 5.4, -18.0), -PI * 0.25),
		"shooter_b": _make_spawn(Vector3(22.0, 5.4, 18.0), PI * 0.75),
		"entity": _make_spawn(Vector3(0.0, 0.1, 0.0), 0.0),
		"dummies": [
			{"id": 9001, "name": "Corredor Springs", "role": GameState.Role.SHOOTER, "pos": Vector3(-12.0, 0.1, 0.0), "yaw": -PI * 0.5, "s_skin": 0, "e_skin": 0},
			{"id": 9002, "name": "Ente Springs", "role": GameState.Role.ENTITY, "pos": Vector3(0.0, 5.4, 0.0), "yaw": 0.0, "s_skin": 0, "e_skin": 7},
		],
	}


# ==============================================================================
# MAP 8: FÁBRICA DE MADERA (68m x 56m Brick & Timber Lumber Mill — Pilla-Pilla)
# ==============================================================================
func _build_lumber_mill() -> Dictionary:
	_add_block(Vector3(0.0, -0.5, 0.0), Vector3(68.0, 1.0, 56.0), _mat_wood_planks)
	_add_block(Vector3(0.0, 6.0, -28.0), Vector3(68.0, 12.0, 1.4), _mat_brick)
	_add_block(Vector3(0.0, 6.0, 28.0), Vector3(68.0, 12.0, 1.4), _mat_brick)
	_add_block(Vector3(-34.0, 6.0, 0.0), Vector3(1.4, 12.0, 56.0), _mat_brick)
	_add_block(Vector3(34.0, 6.0, 0.0), Vector3(1.4, 12.0, 56.0), _mat_brick)

	# Central Brick Saw-Tower (Y = 3.4m & Y = 6.8m timber loft!)
	_add_block(Vector3(0.0, 3.2, 0.0), Vector3(14.0, 0.45, 14.0), _mat_wood_planks)
	for sx in [-6.0, 6.0]:
		for sz in [-6.0, 6.0]:
			_add_block(Vector3(sx, 1.6, sz), Vector3(1.2, 3.2, 1.2), _mat_brick)
	_add_block(Vector3(0.0, 6.6, 0.0), Vector3(10.0, 0.4, 10.0), _mat_wood_planks)
	# Twin brick furnace chimney walljump walls flanking the central loft
	_add_block(Vector3(-5.5, 4.8, 0.0), Vector3(0.9, 6.8, 6.0), _mat_brick)
	_add_block(Vector3(5.5, 4.8, 0.0), Vector3(0.9, 6.8, 6.0), _mat_brick)

	# Wooden Perimeter Rafters & 4 Corner Timber Lofts (Y = 3.4m)
	for lx in [-23.0, 23.0]:
		for lz in [-18.0, 18.0]:
			_add_block(Vector3(lx, 3.2, lz), Vector3(12.0, 0.45, 10.0), _mat_wood_planks)
			_add_block(Vector3(lx, 1.6, lz - 4.2), Vector3(0.9, 3.2, 0.9), _mat_brick)
			_add_block(Vector3(lx, 1.6, lz + 4.2), Vector3(0.9, 3.2, 0.9), _mat_brick)
	# Overhead wooden catwalk beams & bhop lumber stacks
	_add_block(Vector3(0.0, 3.2, -19.5), Vector3(36.0, 0.4, 3.4), _mat_wood_planks)
	_add_block(Vector3(0.0, 3.2, 19.5), Vector3(36.0, 0.4, 3.4), _mat_wood_planks)
	_add_block(Vector3(-25.0, 3.2, 0.0), Vector3(3.4, 0.4, 26.0), _mat_wood_planks)
	_add_block(Vector3(25.0, 3.2, 0.0), Vector3(3.4, 0.4, 26.0), _mat_wood_planks)
	# Upper steel rafters (Y = 6.6m) linking North <-> South & East <-> West
	_add_block(Vector3(0.0, 6.6, -13.0), Vector3(3.2, 0.35, 17.0), _mat_metal_plate)
	_add_block(Vector3(0.0, 6.6, 13.0), Vector3(3.2, 0.35, 17.0), _mat_metal_plate)
	_add_block(Vector3(-15.0, 6.6, 0.0), Vector3(20.0, 0.35, 3.0), _mat_metal_plate)
	_add_block(Vector3(15.0, 6.6, 0.0), Vector3(20.0, 0.35, 3.0), _mat_metal_plate)

	# 10 Timber Staircases (0 -> 3.4m & 3.4m -> 6.6m)
	_add_staircase(Vector3(-13.5, 0.0, -5.0), Vector3(-7.0, 3.4, -5.0), 2.8, 12, _mat_wood_planks)
	_add_staircase(Vector3(13.5, 0.0, 5.0), Vector3(7.0, 3.4, 5.0), 2.8, 12, _mat_wood_planks)
	_add_staircase(Vector3(-5.0, 0.0, 13.5), Vector3(-5.0, 3.4, 7.0), 2.8, 12, _mat_wood_planks)
	_add_staircase(Vector3(5.0, 0.0, -13.5), Vector3(5.0, 3.4, -7.0), 2.8, 12, _mat_wood_planks)
	_add_staircase(Vector3(-11.5, 0.0, -18.0), Vector3(-17.5, 3.4, -18.0), 2.8, 12, _mat_wood_planks)
	_add_staircase(Vector3(11.5, 0.0, -18.0), Vector3(17.5, 3.4, -18.0), 2.8, 12, _mat_wood_planks)
	_add_staircase(Vector3(-11.5, 0.0, 18.0), Vector3(-17.5, 3.4, 18.0), 2.8, 12, _mat_wood_planks)
	_add_staircase(Vector3(11.5, 0.0, 18.0), Vector3(17.5, 3.4, 18.0), 2.8, 12, _mat_wood_planks)
	_add_staircase(Vector3(-25.0, 3.4, -8.0), Vector3(-25.0, 6.6, -1.5), 2.5, 12, _mat_metal_plate)
	_add_staircase(Vector3(25.0, 3.4, 8.0), Vector3(25.0, 6.6, 1.5), 2.5, 12, _mat_metal_plate)

	# Dense stacked timber walls, brick partitions & walljump alleys
	for qs in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_add_block(Vector3(qs.x * 16.5, 2.2, qs.y * 9.0), Vector3(0.85, 4.4, 7.2), _mat_brick)
		_add_block(Vector3(qs.x * 20.6, 2.2, qs.y * 9.0), Vector3(0.85, 4.4, 7.2), _mat_wood_planks)
		_add_block(Vector3(qs.x * 9.5, 1.6, qs.y * 12.0), Vector3(4.5, 3.2, 1.1), _mat_crate)
		_add_block(Vector3(qs.x * 28.5, 2.3, qs.y * 8.0), Vector3(0.9, 4.6, 8.0), _mat_brick)

	# Warm lantern / forge lighting
	_add_accent_light(Vector3(0.0, 9.2, 0.0), Color(1.0, 0.56, 0.22), 3.0, 28.0)
	_add_accent_light(Vector3(-23.0, 5.6, -18.0), Color(1.0, 0.72, 0.36), 2.4, 24.0)
	_add_accent_light(Vector3(23.0, 5.6, -18.0), Color(1.0, 0.72, 0.36), 2.4, 24.0)
	_add_accent_light(Vector3(-23.0, 5.6, 18.0), Color(0.55, 0.80, 1.0), 2.2, 24.0)
	_add_accent_light(Vector3(23.0, 5.6, 18.0), Color(0.55, 0.80, 1.0), 2.2, 24.0)

	return {
		"shooter_a": _make_spawn(Vector3(-23.0, 3.6, -18.0), -PI * 0.25),
		"shooter_b": _make_spawn(Vector3(23.0, 3.6, 18.0), PI * 0.75),
		"entity": _make_spawn(Vector3(0.0, 0.1, 0.0), 0.0),
		"dummies": [
			{"id": 9001, "name": "Bot Fábrica", "role": GameState.Role.SHOOTER, "pos": Vector3(-13.0, 0.1, -10.0), "yaw": 0.0, "s_skin": 1, "e_skin": 0},
			{"id": 9002, "name": "Ente Fábrica", "role": GameState.Role.ENTITY, "pos": Vector3(0.0, 3.6, 0.0), "yaw": 0.0, "s_skin": 0, "e_skin": 5},
		],
	}


# ==============================================================================
# MAP 9: ESTACIÓN SUBTERRÁNEA (74m x 54m Tiled Metro Concourse & Train Roofs — Pilla-Pilla)
# ==============================================================================
func _build_metro_station() -> Dictionary:
	_add_block(Vector3(0.0, -0.5, 0.0), Vector3(74.0, 1.0, 54.0), _mat_tile_floor)
	_add_block(Vector3(0.0, 5.5, -27.0), Vector3(74.0, 11.0, 1.4), _mat_brick)
	_add_block(Vector3(0.0, 5.5, 27.0), Vector3(74.0, 11.0, 1.4), _mat_brick)
	_add_block(Vector3(-37.0, 5.5, 0.0), Vector3(1.4, 11.0, 54.0), _mat_stone_block)
	_add_block(Vector3(37.0, 5.5, 0.0), Vector3(1.4, 11.0, 54.0), _mat_stone_block)

	# 2 Long Parked Metro Train Cars down the central track lane (jumpable roofs Y = 3.2m + gap between cars!)
	_add_block(Vector3(-14.0, 1.6, 0.0), Vector3(20.0, 3.2, 4.4), _mat_container_blue)
	_add_block(Vector3(14.0, 1.6, 0.0), Vector3(20.0, 3.2, 4.4), _mat_container_red)
	# Side Boarding Platforms (Y = 1.1m) running the whole station length
	_add_block(Vector3(0.0, 0.55, -12.5), Vector3(68.0, 1.1, 11.0), _mat_tile_floor)
	_add_block(Vector3(0.0, 0.55, 12.5), Vector3(68.0, 1.1, 11.0), _mat_tile_floor)
	# Smooth bhop ramps up onto the boarding platforms
	for rx in [-24.0, 0.0, 24.0]:
		_add_ramp(Vector3(rx, 0.55, -6.2), Vector3(4.2, 0.35, 3.2), Vector3(-0.34, 0.0, 0.0), _mat_metal_plate)
		_add_ramp(Vector3(rx, 0.55, 6.2), Vector3(4.2, 0.35, 3.2), Vector3(0.34, 0.0, 0.0), _mat_metal_plate)

	# Upper Ticket Mezzanine & 3 Cross-Station Overpasses (Y = 4.6m!)
	_add_block(Vector3(0.0, 4.4, -21.5), Vector3(66.0, 0.45, 7.5), _mat_concrete)
	_add_block(Vector3(0.0, 4.4, 21.5), Vector3(66.0, 0.45, 7.5), _mat_concrete)
	for ox in [-22.0, 0.0, 22.0]:
		_add_block(Vector3(ox, 4.4, 0.0), Vector3(4.4, 0.45, 38.0), _mat_metal_plate)
		# Walljump ticket-booth fins on the overpasses
		_add_block(Vector3(ox + 2.4, 6.0, -7.0), Vector3(0.6, 3.0, 5.0), _mat_brick)
		_add_block(Vector3(ox - 2.4, 6.0, 7.0), Vector3(0.6, 3.0, 5.0), _mat_brick)

	# 8 Wide Metro Staircases (Platform Y=1.1m -> Upper Mezzanine Y=4.6m)
	for sx in [-29.0, -11.0, 11.0, 29.0]:
		_add_staircase(Vector3(sx, 1.1, -13.0), Vector3(sx, 4.6, -18.2), 3.0, 13, _mat_metal_plate)
		_add_staircase(Vector3(sx, 1.1, 13.0), Vector3(sx, 4.6, 18.2), 3.0, 13, _mat_metal_plate)

	# Station support pillars & tiled turnstile divider walls (tons of juke corners!)
	for px in [-26.0, -14.0, -4.0, 4.0, 14.0, 26.0]:
		_add_block(Vector3(px, 2.8, -11.5), Vector3(1.1, 4.4, 1.1), _mat_brick)
		_add_block(Vector3(px, 2.8, 11.5), Vector3(1.1, 4.4, 1.1), _mat_brick)
	for wx in [-18.0, 18.0]:
		_add_block(Vector3(wx, 2.7, -15.5), Vector3(5.2, 3.4, 0.8), _mat_stone_block)
		_add_block(Vector3(wx, 2.7, 15.5), Vector3(5.2, 3.4, 0.8), _mat_stone_block)

	# Fluorescent subway lighting (cool cyan platforms + crimson track glow)
	_add_accent_light(Vector3(0.0, 8.2, 0.0), Color(1.0, 0.24, 0.24), 2.8, 26.0)
	_add_accent_light(Vector3(-22.0, 7.2, -14.0), Color(0.45, 0.88, 1.0), 2.5, 24.0)
	_add_accent_light(Vector3(22.0, 7.2, -14.0), Color(0.45, 0.88, 1.0), 2.5, 24.0)
	_add_accent_light(Vector3(-22.0, 7.2, 14.0), Color(0.95, 0.78, 0.45), 2.4, 24.0)
	_add_accent_light(Vector3(22.0, 7.2, 14.0), Color(0.95, 0.78, 0.45), 2.4, 24.0)

	return {
		"shooter_a": _make_spawn(Vector3(-30.0, 1.3, -12.5), -PI * 0.5),
		"shooter_b": _make_spawn(Vector3(30.0, 1.3, 12.5), PI * 0.5),
		"entity": _make_spawn(Vector3(0.0, 4.8, 0.0), 0.0),
		"dummies": [
			{"id": 9001, "name": "Bot Metro", "role": GameState.Role.SHOOTER, "pos": Vector3(-14.0, 3.4, 0.0), "yaw": -PI * 0.5, "s_skin": 5, "e_skin": 0},
			{"id": 9002, "name": "Ente Metro", "role": GameState.Role.ENTITY, "pos": Vector3(0.0, 0.1, 0.0), "yaw": 0.0, "s_skin": 0, "e_skin": 3},
		],
	}


# ==============================================================================
# MAP 10: CASTILLO NOCTURNO (66m x 66m Gothic Stone Keep, Battlements & Towers — Pilla-Pilla)
# ==============================================================================
func _build_night_castle() -> Dictionary:
	_add_block(Vector3(0.0, -0.5, 0.0), Vector3(66.0, 1.0, 66.0), _mat_stone_block)
	_add_block(Vector3(0.0, 6.5, -33.0), Vector3(66.0, 13.0, 1.6), _mat_stone_block)
	_add_block(Vector3(0.0, 6.5, 33.0), Vector3(66.0, 13.0, 1.6), _mat_stone_block)
	_add_block(Vector3(-33.0, 6.5, 0.0), Vector3(1.6, 13.0, 66.0), _mat_stone_block)
	_add_block(Vector3(33.0, 6.5, 0.0), Vector3(1.6, 13.0, 66.0), _mat_stone_block)

	# 4 Tall Corner Watchtowers (Y = 3.6m & Y = 7.2m) + Outer Stone Battlement Ring (Y = 3.6m)
	for tx in [-23.0, 23.0]:
		for tz in [-23.0, 23.0]:
			_add_block(Vector3(tx, 3.4, tz), Vector3(11.0, 0.5, 11.0), _mat_stone_block)
			_add_block(Vector3(tx, 7.0, tz), Vector3(9.0, 0.5, 9.0), _mat_wood_planks)
			_add_block(Vector3(tx - 4.6, 3.5, tz - 4.6), Vector3(1.2, 7.0, 1.2), _mat_stone_block)
			_add_block(Vector3(tx + 4.6, 3.5, tz + 4.6), Vector3(1.2, 7.0, 1.2), _mat_stone_block)

	# Outer Rampart Walkways (Y = 3.6m) with stone crenelations / cover blocks
	_add_block(Vector3(0.0, 3.4, -24.5), Vector3(36.0, 0.5, 4.4), _mat_stone_block)
	_add_block(Vector3(0.0, 3.4, 24.5), Vector3(36.0, 0.5, 4.4), _mat_stone_block)
	_add_block(Vector3(-24.5, 3.4, 0.0), Vector3(4.4, 0.5, 36.0), _mat_stone_block)
	_add_block(Vector3(24.5, 3.4, 0.0), Vector3(4.4, 0.5, 36.0), _mat_stone_block)

	# Central Gothic Keep Sanctuary (Y = 3.6m timber hall + Y = 7.2m high balcony)
	_add_block(Vector3(0.0, 3.4, 0.0), Vector3(15.0, 0.5, 15.0), _mat_wood_planks)
	_add_block(Vector3(0.0, 7.0, 0.0), Vector3(9.0, 0.45, 9.0), _mat_stone_block)
	# 4 Wooden drawbridges connecting Central Keep -> Outer Ramparts (Y = 3.6m)
	_add_block(Vector3(0.0, 3.4, -15.0), Vector3(3.8, 0.4, 15.5), _mat_wood_planks)
	_add_block(Vector3(0.0, 3.4, 15.0), Vector3(3.8, 0.4, 15.5), _mat_wood_planks)
	_add_block(Vector3(-15.0, 3.4, 0.0), Vector3(15.5, 0.4, 3.8), _mat_wood_planks)
	_add_block(Vector3(15.0, 3.4, 0.0), Vector3(15.5, 0.4, 3.8), _mat_wood_planks)

	# High Sky-Battlements (Y = 7.2m) linking the 4 Watchtowers to the Keep Balcony
	_add_block(Vector3(-12.5, 7.0, -12.5), Vector3(16.0, 0.4, 3.0), _mat_wood_planks)
	_add_block(Vector3(12.5, 7.0, 12.5), Vector3(16.0, 0.4, 3.0), _mat_wood_planks)
	_add_block(Vector3(-12.5, 7.0, 12.5), Vector3(3.0, 0.4, 16.0), _mat_wood_planks)
	_add_block(Vector3(12.5, 7.0, -12.5), Vector3(3.0, 0.4, 16.0), _mat_wood_planks)

	# 8 Castle Stone & Wood Staircases (0 -> 3.6m & 3.6m -> 7.2m)
	_add_staircase(Vector3(-12.0, 0.0, -24.5), Vector3(-18.0, 3.6, -24.5), 3.0, 13, _mat_stone_block)
	_add_staircase(Vector3(12.0, 0.0, -24.5), Vector3(18.0, 3.6, -24.5), 3.0, 13, _mat_stone_block)
	_add_staircase(Vector3(-12.0, 0.0, 24.5), Vector3(-18.0, 3.6, 24.5), 3.0, 13, _mat_stone_block)
	_add_staircase(Vector3(12.0, 0.0, 24.5), Vector3(18.0, 3.6, 24.5), 3.0, 13, _mat_stone_block)
	_add_staircase(Vector3(-24.5, 3.6, -11.0), Vector3(-24.5, 7.2, -18.0), 2.8, 13, _mat_wood_planks)
	_add_staircase(Vector3(24.5, 3.6, -11.0), Vector3(24.5, 7.2, -18.0), 2.8, 13, _mat_wood_planks)
	_add_staircase(Vector3(-24.5, 3.6, 11.0), Vector3(-24.5, 7.2, 18.0), 2.8, 13, _mat_wood_planks)
	_add_staircase(Vector3(24.5, 3.6, 11.0), Vector3(24.5, 7.2, 18.0), 2.8, 13, _mat_wood_planks)

	# Courtyard Stone Cloister Walls & Narrow Walljump Alleys in all 4 Quadrants
	for qs in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_add_block(Vector3(qs.x * 11.5, 2.4, qs.y * 11.5), Vector3(0.9, 4.8, 7.5), _mat_stone_block)
		_add_block(Vector3(qs.x * 15.6, 2.4, qs.y * 11.5), Vector3(0.9, 4.8, 7.5), _mat_brick)
		_add_block(Vector3(qs.x * 14.0, 1.9, qs.y * 18.0), Vector3(6.0, 3.8, 0.9), _mat_stone_block)
		_add_block(Vector3(qs.x * 29.0, 2.4, qs.y * 9.0), Vector3(0.9, 4.8, 8.0), _mat_brick)

	# Torchlight & moonlit gothic atmosphere
	_add_accent_light(Vector3(0.0, 10.0, 0.0), Color(0.85, 0.30, 1.0), 2.8, 28.0)
	_add_accent_light(Vector3(-23.0, 9.5, -23.0), Color(1.0, 0.58, 0.18), 2.5, 24.0)
	_add_accent_light(Vector3(23.0, 9.5, -23.0), Color(1.0, 0.58, 0.18), 2.5, 24.0)
	_add_accent_light(Vector3(-23.0, 9.5, 23.0), Color(1.0, 0.58, 0.18), 2.5, 24.0)
	_add_accent_light(Vector3(23.0, 9.5, 23.0), Color(1.0, 0.58, 0.18), 2.5, 24.0)

	return {
		"shooter_a": _make_spawn(Vector3(-23.0, 3.8, -23.0), -PI * 0.25),
		"shooter_b": _make_spawn(Vector3(23.0, 3.8, 23.0), PI * 0.75),
		"entity": _make_spawn(Vector3(0.0, 0.1, 0.0), 0.0),
		"dummies": [
			{"id": 9001, "name": "Bot Castillo", "role": GameState.Role.SHOOTER, "pos": Vector3(-11.0, 0.1, -18.0), "yaw": 0.0, "s_skin": 3, "e_skin": 0},
			{"id": 9002, "name": "Ente Castillo", "role": GameState.Role.ENTITY, "pos": Vector3(0.0, 3.8, 0.0), "yaw": 0.0, "s_skin": 0, "e_skin": 6},
		],
	}


func _make_spawn(pos: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), pos)


func _add_block(pos: Vector3, size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos

	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	col.shape = box_shape
	body.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_inst.mesh = box_mesh
	mesh_inst.material_override = mat
	mesh_inst.layers = 1
	mesh_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# Flat ground slabs & floor stripes never need to cast shadows (saves shadow pass draw calls!)
	if pos.y + size.y * 0.5 <= 0.08:
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(mesh_inst)

	add_child(body)


## Adds an invisible solid ceiling + upper perimeter skybox walls to every map so players
## can never super-jump, walljump, grapple or blink out of bounds while preserving headroom.
func _add_invisible_skybox_ceiling() -> void:
	var min_x: float = INF
	var max_x: float = -INF
	var min_z: float = INF
	var max_z: float = -INF
	var max_y: float = 0.0

	for child in get_children():
		if not (child is StaticBody3D):
			continue
		for sub in child.get_children():
			if sub is CollisionShape3D and (sub as CollisionShape3D).shape is BoxShape3D:
				var hs := ((sub as CollisionShape3D).shape as BoxShape3D).size * 0.5
				var p: Vector3 = (child as Node3D).position
				min_x = minf(min_x, p.x - hs.x)
				max_x = maxf(max_x, p.x + hs.x)
				min_z = minf(min_z, p.z - hs.z)
				max_z = maxf(max_z, p.z + hs.z)
				max_y = maxf(max_y, p.y + hs.y)

	if not is_finite(min_x) or not is_finite(max_x) or max_y <= 0.5:
		return

	var cx := (min_x + max_x) * 0.5
	var cz := (min_z + max_z) * 0.5
	var span_x := (max_x - min_x)
	var span_z := (max_z - min_z)
	# Generous headroom above tallest platforms/walls so parkour feels unobstructed
	var ceil_y := max_y + 2.6

	# 1. Invisible solid skybox ceiling slab (bottom face at Y = ceil_y)
	_add_invisible_collider("InvisibleCeiling", Vector3(cx, ceil_y + 0.5, cz), Vector3(span_x + 2.0, 1.0, span_z + 2.0))

	# 2. Invisible upper perimeter skirt walls sealing any gap from perimeter walls up to ceiling
	var wall_h := ceil_y + 1.0
	var wall_cy := wall_h * 0.5
	var inset := 0.7
	_add_invisible_collider("InvisibleWallN", Vector3(cx, wall_cy, min_z + inset), Vector3(span_x + 1.0, wall_h, 0.8))
	_add_invisible_collider("InvisibleWallS", Vector3(cx, wall_cy, max_z - inset), Vector3(span_x + 1.0, wall_h, 0.8))
	_add_invisible_collider("InvisibleWallW", Vector3(min_x + inset, wall_cy, cz), Vector3(0.8, wall_h, span_z + 1.0))
	_add_invisible_collider("InvisibleWallE", Vector3(max_x - inset, wall_cy, cz), Vector3(0.8, wall_h, span_z + 1.0))


func _add_invisible_collider(node_name: String, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.add_to_group(&"invisible_barrier")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)


func _add_ramp(pos: Vector3, size: Vector3, rot: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	body.rotation = rot

	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	col.shape = box_shape
	body.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_inst.mesh = box_mesh
	mesh_inst.material_override = mat
	mesh_inst.layers = 1
	mesh_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	body.add_child(mesh_inst)
	body.add_to_group(&"walkable_slope")

	add_child(body)
	# Register ramp bottom -> top navigation link for smart AI pathing!
	# Pick whichever rotated horizontal axis carries the actual slope rise (fixes wide Z-sloped ramps on Map 9!)
	var b := Basis.from_euler(rot)
	var ax_x := b.x * (size.x * 0.5)
	var ax_z := b.z * (size.z * 0.5)
	var axis := ax_z if absf(ax_z.y) >= absf(ax_x.y) else ax_x
	var p_a := pos - axis
	var p_b := pos + axis
	if p_a.y > p_b.y:
		var tmp := p_a
		p_a = p_b
		p_b = tmp
	if p_b.y - p_a.y >= 0.4:
		_climb_links.append({"start": p_a, "end": p_b, "kind": "ramp"})


## Builds a real stepped staircase rendered in 1 single MultiMesh draw call with a
## butter-smooth inclined collision ramp so running/bhopping up & down stairs never snags!
func _add_staircase(base_start: Vector3, top_end: Vector3, width: float, step_count: int, mat: Material) -> void:
	var horiz := Vector3(top_end.x - base_start.x, 0.0, top_end.z - base_start.z)
	var run := horiz.length()
	var rise := top_end.y - base_start.y
	if run < 0.2 or absf(rise) < 0.1 or step_count <= 0:
		return

	var fwd := horiz / run
	var yaw := atan2(fwd.x, fwd.z)
	var pitch := atan2(rise, run)
	var slope_len := sqrt(run * run + rise * rise)
	var mid := (base_start + top_end) * 0.5

	# 1. Smooth inclined collision ramp (zero step-snagging during high-speed bhop!)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var ramp_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	body.transform = Transform3D(ramp_basis, mid - ramp_basis.y * 0.18)

	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(width, 0.36, slope_len + 0.15)
	col.shape = box_shape
	body.add_child(col)
	body.add_to_group(&"walkable_slope")
	add_child(body)
	# Register staircase bottom -> top navigation link for smart AI stair climbing!
	var s_low := base_start if base_start.y <= top_end.y else top_end
	var s_high := top_end if base_start.y <= top_end.y else base_start
	_climb_links.append({"start": s_low, "end": s_high, "kind": "stair"})

	# 2. Crisp visual stepped treads in 1 single MultiMesh draw call
	var step_d := run / float(step_count)
	var step_h := rise / float(step_count)
	var step_mesh := BoxMesh.new()
	step_mesh.size = Vector3(width, maxf(absf(step_h) + 0.08, 0.18), step_d + 0.06)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = step_mesh
	mm.instance_count = step_count

	var step_basis := Basis(Vector3.UP, yaw)
	for i in range(step_count):
		var frac := (float(i) + 0.5) / float(step_count)
		var pos := base_start + fwd * (frac * run) + Vector3(0.0, frac * rise - step_h * 0.5, 0.0)
		mm.set_instance_transform(i, Transform3D(step_basis, pos))

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.layers = 1
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


## Interactive glowing kinetic Jump Pad / Spring (used EXCLUSIVELY in Map 7: Laboratorio Springs [PRUEBA])
func _add_spring_pad(pos: Vector3, size: Vector3, launch_vel: Vector3, glow_color: Color, tilt_rot: Vector3 = Vector3.ZERO) -> void:
	var pad_root := Node3D.new()
	pad_root.position = pos
	pad_root.rotation = tilt_rot
	add_child(pad_root)

	# Glowing kinetic plate mesh
	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = size
	plate.mesh = pm
	var sp_key := glow_color.to_html(false)
	var pmat: StandardMaterial3D = _shared_spring_mats.get(sp_key, null) as StandardMaterial3D
	if pmat == null:
		pmat = StandardMaterial3D.new()
		pmat.albedo_color = glow_color * 0.65
		pmat.emission_enabled = true
		pmat.emission = glow_color
		pmat.emission_energy_multiplier = 2.6
		pmat.roughness = 0.25
		pmat.metallic = 0.55
		_shared_spring_mats[sp_key] = pmat
	plate.material_override = pmat
	plate.layers = 1
	plate.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad_root.add_child(plate)
	if launch_vel.y >= 4.0:
		_climb_links.append({
			"start": pos,
			"end": pos + Vector3(launch_vel.x * 0.45, maxf(3.2, launch_vel.y * 0.38), launch_vel.z * 0.45),
			"kind": "spring",
		})

	# Dark metallic rim frame around the spring
	var rim := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(size.x + 0.24, maxf(size.y * 0.6, 0.14), size.z + 0.24)
	rim.mesh = rm
	rim.position = Vector3(0.0, -size.y * 0.22, 0.0)
	rim.material_override = _mat_steel_dark
	rim.layers = 1
	rim.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad_root.add_child(rim)

	# Area3D trigger detecting PlayerController (Layer 2 -> mask 2)
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.monitoring = true
	area.monitorable = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x + 0.45, size.y + 0.65, size.z + 0.45)
	col.shape = shape
	col.position = Vector3(0.0, 0.20, 0.0)
	area.add_child(col)
	area.body_entered.connect(func(body: Node3D) -> void:
		if body != null and body.has_method("apply_spring_launch"):
			body.call("apply_spring_launch", launch_vel, true)
	)
	pad_root.add_child(area)


func _add_accent_light(pos: Vector3, color: Color, energy: float, light_range: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.omni_attenuation = 1.35
	l.light_cull_mask = 1
	add_child(l)

	# Subtle glowing industrial lamp bulb parented to the OmniLight3D so Deep Blackout hides bulbs too!
	if _shared_lamp_bulb == null:
		_shared_lamp_bulb = BoxMesh.new()
		_shared_lamp_bulb.size = Vector3(0.75, 0.14, 0.24)
	var f_key := color.to_html(false)
	var fmat: StandardMaterial3D = _shared_lamp_mats.get(f_key, null) as StandardMaterial3D
	if fmat == null:
		fmat = StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = color
		fmat.emission_enabled = true
		fmat.emission = color
		fmat.emission_energy_multiplier = 2.6
		_shared_lamp_mats[f_key] = fmat
	var fixture := MeshInstance3D.new()
	fixture.mesh = _shared_lamp_bulb
	fixture.position = Vector3(0.0, 0.22, 0.0)
	fixture.layers = 1
	fixture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fixture.material_override = fmat
	l.add_child(fixture)


func _add_sign(pos: Vector3, text: String, color: Color, yaw: float) -> void:
	var lbl := Label3D.new()
	lbl.position = pos
	lbl.rotation = Vector3(0.0, yaw, 0.0)
	lbl.text = text
	lbl.font_size = 56
	lbl.outline_size = 10
	lbl.modulate = color
	add_child(lbl)
