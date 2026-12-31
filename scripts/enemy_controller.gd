extends Node

@export var max_hp := 5
@export var speed := 30.0
@export var attack_range := 40.0
@export var attack_cooldown := 1.5
@export var damage := 1
@export var agro_range := 300.0

var current_hp: int
var player: Node2D
var _attack_timer := 0.0
var _dead := false


func _ready():
	current_hp = max_hp
	var parent := get_parent()
	if parent and parent.has_method("set_active"):
		parent.set_active(false)


func setup(p: Node2D):
	player = p


func _process(delta):
	if _dead or not is_instance_valid(player):
		return
	_attack_timer = max(0.0, _attack_timer - delta)
	var parent := get_parent() as Node2D
	if not parent:
		return
	var dist := parent.global_position.distance_to(player.global_position)
	if dist < agro_range:
		if "state" in parent and parent.state in [6, 7]:
			parent.velocity = Vector2.ZERO
		else:
			_move_toward(parent)
	if dist < attack_range and _attack_timer <= 0.0:
		_try_attack()


func _move_toward(parent: Node2D):
	var char := parent as CharacterBody2D
	if not char:
		return
	var dir_vec := (player.global_position - char.global_position).normalized()
	var char_dir := _dir_from_vec(dir_vec)
	if "direction" in char:
		char.direction = char_dir
	char.velocity = dir_vec * speed


func _dir_from_vec(v: Vector2) -> String:
	var angle := rad_to_deg(atan2(v.y, v.x))
	if angle < -157.5 or angle > 157.5:
		return "left"
	if angle < -112.5:
		return "up_left"
	if angle < -67.5:
		return "up"
	if angle < -22.5:
		return "up_right"
	if angle < 22.5:
		return "right"
	if angle < 67.5:
		return "down_right"
	if angle < 112.5:
		return "down"
	if angle < 157.5:
		return "down_left"
	return "left"


func _try_attack():
	var char := get_parent() as CharacterBody2D
	if not char:
		return
	if "_change_to" in char:
		char._change_to(6)  # State.ATTACK1
	char.velocity = Vector2.ZERO
	var health := player.get_node_or_null("Health") as Node
	if health and health.has_method("take_damage"):
		health.take_damage(damage)
	_attack_timer = attack_cooldown


func take_damage(amount: int):
	if _dead:
		return
	current_hp -= amount
	if current_hp <= 0:
		_die()


func _die():
	_dead = true
	var char := get_parent() as CharacterBody2D
	if not char:
		return
	char.velocity = Vector2.ZERO
	var health := char.get_node_or_null("Health") as Node
	if health and health.has_method("take_damage"):
		health.take_damage(health.get("current_hp"))
		_remove_after_death_anim()
	else:
		var sprite := char.get_node_or_null("Sprite") as AnimatedSprite2D
		if sprite:
			sprite.visible = false
		var collision := char.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if collision:
			collision.disabled = true
		await get_tree().create_timer(2.0).timeout
		if is_instance_valid(char):
			char.queue_free()


func _remove_after_death_anim():
	var char := get_parent() as CharacterBody2D
	if not char:
		return
	var sprite := char.get_node_or_null("Sprite") as AnimatedSprite2D
	if sprite and not sprite.animation_finished.is_connected(_on_death_anim_done):
		sprite.animation_finished.connect(_on_death_anim_done)


func _on_death_anim_done():
	var char := get_parent() as CharacterBody2D
	if is_instance_valid(char):
		char.queue_free()
