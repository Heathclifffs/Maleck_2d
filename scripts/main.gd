extends Node2D

@onready var riale := $Riale
@onready var ouda := $Ouda
@onready var player: Node2D = riale
@onready var enemy: Node2D = ouda
@onready var info := $UI/InfoLabel as Label

var rng := RandomNumberGenerator.new()
var hp_text := ""
var stamina_text := ""

var grass_tex: Array[Texture2D] = []
var dirt_tex: Array[Texture2D] = []
var stone_tex: Array[Texture2D] = []
var stair_tex: Texture2D
var floor_material: ShaderMaterial
var step_y := 50.0
var tile_grid: Array[Array] = []
var _attack_hit_this_swing := false

const PICKUP_SCENE := preload("res://scenes/pickup_item.tscn")
const PUSHABLE_SCENE := preload("res://scenes/pushable_block.tscn")
const CLIMBABLE_SCENE := preload("res://scenes/climbable_ledge.tscn")
const WATER_SCENE := preload("res://scenes/water_zone.tscn")

func _ready():
	var chosen := GameState.selected_character
	if chosen == "ouda":
		player = ouda
		enemy = riale
		var rc := riale.get_node_or_null("Camera2D") as Camera2D
		if rc:
			rc.enabled = false
		var pc := ouda.get_node_or_null("Camera2D") as Camera2D
		if pc:
			pc.zoom = Vector2(1.33, 1.33)
	else:
		player = riale
		enemy = ouda
		var oc := ouda.get_node_or_null("Camera2D") as Camera2D
		if oc:
			oc.enabled = false
		var pc := riale.get_node_or_null("Camera2D") as Camera2D
		if pc:
			pc.zoom = Vector2(1.33, 1.33)

	if is_instance_valid(enemy):
		var ai := enemy.get_node_or_null("EnemyController") as Node
		if not ai:
			ai = preload("res://scripts/enemy_controller.gd").new()
			enemy.add_child(ai)
		ai.setup(player)
		var cam := enemy.get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.enabled = false
			cam.zoom = Vector2(1.33, 1.33)
		if enemy.has_method("set_active"):
			enemy.set_active(false)

	var shader := load("res://shaders/tile_pbr.gdshader") as Shader
	if shader:
		floor_material = ShaderMaterial.new()
		floor_material.shader = shader

	if player == riale:
		riale.get_node("Health").health_changed.connect(_on_health_changed)
		riale.get_node("Stamina").stamina_changed.connect(_on_stamina_changed)
		_on_health_changed(riale.get_node("Health").current_hp, riale.get_node("Health").max_hp)
		_on_stamina_changed(riale.get_node("Stamina").current, riale.get_node("Stamina").max_stamina)
	elif player == ouda:
		info.text = "Ouda"
		var st := ouda.get_node_or_null("Stamina")
		if st:
			st.stamina_changed.connect(_on_stamina_changed)
			var stmax := st.get("max_stamina") as float
			_on_stamina_changed(st.get("current"), stmax)
		var heart := get_node_or_null("HeartDisplay")
		if heart:
			heart.visible = false

	_load_textures()
	_build_floor()
	_scatter_props()
	_spawn_test_pickups()
	_spawn_pushable_blocks()
	_spawn_climbable_ledges()
	_spawn_water_zones()

func _load_textures():
	var dir := DirAccess.open("res://art/isometric_floor/")
	if not dir:
		return
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if not dir.current_is_dir() and f.get_extension().to_lower() == "png" and f != "spritesheet_nature-blocks.png":
			var tex := load("res://art/isometric_floor/" + f) as Texture2D
			if tex:
				if f.begins_with("grass"):
					grass_tex.append(tex)
				elif f.begins_with("dirt"):
					dirt_tex.append(tex)
				elif f.begins_with("stone"):
					stone_tex.append(tex)
				elif f.begins_with("stair"):
					stair_tex = tex
		f = dir.get_next()

func _build_floor():
	if grass_tex.is_empty():
		return

	var floor_node := Node2D.new()
	floor_node.name = "Floor"
	add_child(floor_node)
	move_child(floor_node, 0)

	var step_x := 65.0
	tile_grid.clear()
	floor_node.set_meta("tile_grid", tile_grid)
	floor_node.set_meta("step_x", step_x)
	floor_node.set_meta("step_y", step_y)
	for gx in range(25):
		tile_grid.append([])
		for gy in range(25):
			tile_grid[gx].append(0)

	for x in range(-12, 13):
		for y in range(-12, 13):
			var pos := Vector2((x - y) * step_x, (x + y) * step_y)

			var tile_type := 0
			var tex: Texture2D
			if rng.randf() < 0.03 and dirt_tex.size() > 0:
				tile_type = 1
				tex = dirt_tex[rng.randi_range(0, dirt_tex.size() - 1)]
			elif rng.randf() < 0.005 and stone_tex.size() > 0:
				tile_type = 2
				tex = stone_tex[rng.randi_range(0, stone_tex.size() - 1)]
			else:
				tex = grass_tex[rng.randi_range(0, grass_tex.size() - 1)]
			tile_grid[x + 12][y + 12] = tile_type

			var spr := Sprite2D.new()
			spr.texture = tex
			if floor_material:
				spr.material = floor_material

			spr.position = pos
			spr.z_index = (x + y) * 2 + 50
			spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			floor_node.add_child(spr)

	if is_instance_valid(player):
		player.reparent(floor_node, true)
	if is_instance_valid(enemy):
		enemy.reparent(floor_node, true)

func _scatter_props():
	var step_x := 65.0
	var props_node := Node2D.new()
	props_node.name = "Props"
	add_child(props_node)
	move_child(props_node, 1)
	props_node.set_meta("step_x", 65.0)
	props_node.set_meta("step_y", 50.0)

	var prop_shader := load("res://shaders/prop_pbr.gdshader") as Shader

	var categories := {
		"plants": ["res://art/props/plants/", Vector2(-2, -103), Vector2(28, 16)],
		"exotic": ["res://art/props/exotic/", Vector2(-10, -84), Vector2(36, 20)],
		"bamboo": ["res://art/props/bamboo/", Vector2(-18, -234), Vector2(32, 18)],
		"trees": ["res://art/props/trees/", Vector2(-29, -314), Vector2(40, 24)],
	}

	var all_props: Array[Dictionary] = []
	for cat_name in categories:
		var entry := categories[cat_name] as Array
		var dir_path := entry[0] as String
		var cat_offset := entry[1] as Vector2
		var cat_col_shape := entry[2] as Vector2
		var dir := DirAccess.open(dir_path)
		if not dir:
			continue
		dir.list_dir_begin()
		var f := dir.get_next()
		while f != "":
			if not dir.current_is_dir() and f.get_extension().to_lower() == "png":
				var tex := load(dir_path + f) as Texture2D
				if tex:
					all_props.append({"tex": tex, "offset": cat_offset, "col_shape": cat_col_shape})
			f = dir.get_next()

	if all_props.is_empty():
		return

	var used := {}
	var prop_grid_positions: Array[Vector2] = []
	for i in range(80):
		var gx := rng.randi_range(-11, 11)
		var gy := rng.randi_range(-11, 11)
		var key := str(gx) + "," + str(gy)
		if used.has(key):
			continue
		var dist := sqrt(pow(gx - 3.0, 2) + pow(gy - 1.0, 2))
		if dist < 4.0:
			continue

		used[key] = true
		prop_grid_positions.append(Vector2(gx, gy))
		var prop_entry := all_props[rng.randi_range(0, all_props.size() - 1)]

		var body := StaticBody2D.new()
		body.position = Vector2((gx - gy) * step_x, (gx + gy) * step_y)

		var spr := Sprite2D.new()
		spr.texture = prop_entry["tex"]
		spr.offset = prop_entry["offset"]
		spr.z_index = (gx + gy) * 2 + 60
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if prop_shader:
			var mat := ShaderMaterial.new()
			mat.shader = prop_shader
			spr.material = mat
		body.add_child(spr)

		var col_shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = prop_entry["col_shape"]
		col_shape.shape = rect
		col_shape.position = Vector2(0, 0)
		body.add_child(col_shape)

		props_node.add_child(body)

	props_node.set_meta("prop_grid_positions", prop_grid_positions)

func _spawn_test_pickups():
	var step_x := 65.0
	var used := {}
	var item_names := ["Herbe", "Bois", "Pierre", "Pomme", "Champignon"]

	for i in range(40):
		var gx := rng.randi_range(-11, 11)
		var gy := rng.randi_range(-11, 11)
		var key := str(gx) + "," + str(gy)
		if used.has(key):
			continue
		var dist := sqrt(pow(gx, 2) + pow(gy, 2))
		if dist < 3.0:
			continue

		used[key] = true
		var item := PICKUP_SCENE.instantiate() as PickupItem
		item.position = Vector2((gx - gy) * step_x, (gx + gy) * step_y)
		item.item_name = item_names[rng.randi_range(0, item_names.size() - 1)]
		item.z_index = (gx + gy) * 2 + 55
		add_child(item)
		move_child(item, 1)

func _spawn_pushable_blocks():
	var step_x := 65.0
	var used := {}
	for i in range(12):
		var gx := rng.randi_range(-8, 8)
		var gy := rng.randi_range(-8, 8)
		var key := str(gx) + "," + str(gy)
		if used.has(key):
			continue
		var dist := sqrt(pow(gx, 2) + pow(gy, 2))
		if dist < 3.0:
			continue
		used[key] = true
		var block := PUSHABLE_SCENE.instantiate() as PushableBlock
		block.position = Vector2((gx - gy) * step_x, (gx + gy) * step_y)
		block.z_index = (gx + gy) * 2 + 55
		add_child(block)
		move_child(block, 1)

func _spawn_climbable_ledges():
	var step_x := 65.0
	var used := {}
	for i in range(6):
		var gx := rng.randi_range(-11, 11)
		var gy := rng.randi_range(-11, 11)
		var key := str(gx) + "," + str(gy)
		if used.has(key):
			continue
		var dist := sqrt(pow(gx, 2) + pow(gy, 2))
		if dist < 4.0:
			continue
		used[key] = true
		var ledge = CLIMBABLE_SCENE.instantiate()
		ledge.position = Vector2((gx - gy) * step_x, (gx + gy) * step_y)
		ledge.z_index = (gx + gy) * 2 + 55
		add_child(ledge)
		move_child(ledge, 1)

func _spawn_water_zones():
	var step_x := 65.0
	var lake_cells := [
		[-2, -2], [-1, -2], [0, -2], [1, -2],
		[-3, -1], [-2, -1], [-1, -1], [0, -1], [1, -1], [2, -1],
		[-3, 0],  [-2, 0],  [-1, 0],            [1, 0],  [2, 0],
		[-3, 1],  [-2, 1],  [-1, 1],  [0, 1],  [1, 1],  [2, 1],
		[-2, 2],  [-1, 2],  [0, 2],  [1, 2],
	]
	var water_tex := load("res://art/water_spritesheet.png") as Texture2D
	for cell in lake_cells:
		var gx: int = cell[0]
		var gy: int = cell[1]
		var water := WATER_SCENE.instantiate()
		water.position = Vector2((gx - gy) * step_x, (gx + gy) * step_y)
		water.z_index = (gx + gy) * 2 + 55
		add_child(water)
		move_child(water, 1)
		water.set_rect(Vector2(100, 80))
		if water_tex:
			var tile := Sprite2D.new()
			tile.texture = water_tex
			tile.region_enabled = true
			tile.region_rect = Rect2(0, 0, 130, 130)
			tile.position = water.position
			tile.z_index = (gx + gy) * 2 + 54
			tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tile.set_script(preload("res://scripts/water_tile.gd"))
			add_child(tile)
			move_child(tile, 1)

func _update_z_indices():
	if not is_instance_valid(player):
		return
	player.z_index = floori((player.global_position.y + 65.0) / step_y) * 2 + 1 + 50
	if is_instance_valid(enemy):
		enemy.z_index = floori((enemy.global_position.y + 65.0) / step_y) * 2 + 1 + 50

func _process(_delta: float):
	_update_z_indices()
	if not is_instance_valid(player):
		return
	var dir_name: String = player.direction.capitalize().replace("_", " ")
	var state_names := {0: "Idle", 1: "Walk", 2: "Run", 3: "Combat", 8: "Pickup", 9: "Push", 10: "ClimbH", 11: "ClimbUp", 12: "Death", 13: "Swim", 14: "Dmg"}
	var state_name: String = state_names.get(player.state, "?")
	var sprint_tag := ""
	var combat_tag := ""
	if "is_sprinting" in player and player.is_sprinting:
		sprint_tag = " [SPRINT]"
	if "combat_mode" in player and player.combat_mode:
		combat_tag = " [⚔]"
	info.text = state_name + " " + dir_name + sprint_tag + combat_tag + hp_text + stamina_text

	if is_instance_valid(enemy):
		var enemy_tag := ""
		if "direction" in enemy and "state" in enemy:
			var e_dir: String = enemy.direction.capitalize().replace("_", " ")
			var e_state_names := {0: "Idle", 1: "Walk", 2: "Run", 3: "Combat", 8: "Pickup", 9: "Push", 10: "ClimbH", 11: "ClimbUp", 12: "Death", 13: "Swim", 14: "Dmg"}
			var e_st: String = e_state_names.get(enemy.state, "?")
			enemy_tag = "   ENEMY: " + e_st + " " + e_dir
		var enemy_hp_node := enemy.get_node_or_null("EnemyController") as Node
		if enemy_hp_node:
			var ec: Node = enemy_hp_node
			if "current_hp" in ec and "max_hp" in ec:
				enemy_tag += " HP:%d/%d" % [ec.get("current_hp"), ec.get("max_hp")]
		info.text += enemy_tag

	if Input.is_action_just_pressed("ui_accept") and player == riale and is_instance_valid(riale):
		riale.get_node("Health").take_damage(1)
	if Input.is_action_just_pressed("ui_focus_next") and player == riale and is_instance_valid(riale):
		riale.get_node("Health").heal(2)
	if Input.is_action_just_pressed("ui_cancel") and player == riale and is_instance_valid(riale):
		riale.get_node("Health").take_damage(10)

	if is_instance_valid(enemy):
		var enemy_hp := enemy.get_node_or_null("EnemyController") as Node
		if enemy_hp and enemy_hp.has_method("take_damage"):
			_check_attack_hit(enemy_hp)


func _check_attack_hit(enemy_hp: Node):
	if not is_instance_valid(player) or not is_instance_valid(enemy):
		return
	if "state" in player:
		var st = player.get("state")
		if st == 6 or st == 7:
			var dist := player.global_position.distance_to(enemy.global_position)
			if dist < 80.0:
				if not _attack_hit_this_swing:
					_attack_hit_this_swing = true
					enemy_hp.take_damage(1)
		else:
			_attack_hit_this_swing = false

func _on_health_changed(hp, mhp):
	hp_text = "   HP: %d/%d" % [hp, mhp]

func _on_stamina_changed(st, mst):
	stamina_text = "   ST: %d/%d" % [st, mst]
