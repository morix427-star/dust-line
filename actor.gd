extends CharacterBody3D
# Общая логика игрока и ботов

var main
var team = ""
var title = ""
var hp = 100
var armor = 100
var shape
var spotted = 0.0   # сколько секунд враг виден на радаре

func _ready():
	collision_layer = 2
	collision_mask = 3
	shape = CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.35
	shape.shape.height = 1.8
	shape.position.y = 0.9
	add_child(shape)

func respawn(pos, yaw):
	global_position = pos
	rotation = Vector3(0, yaw, 0)
	velocity = Vector3.ZERO
	hp = 100
	armor = 100
	spotted = 0.0
	visible = true
	shape.set_deferred("disabled", false)

func take_damage(amount):
	if hp <= 0 or main.round_over:
		return
	var absorbed = mini(armor, int(amount * 0.4))
	armor -= absorbed
	hp = maxi(0, hp - (int(amount) - absorbed))
	if hp == 0:
		shape.set_deferred("disabled", true)
		on_death()

func on_death():
	visible = false

func gravity(delta):
	if not is_on_floor():
		velocity.y -= 14.0 * delta

func on_kill():
	pass

# Выстрел лучом. Возвращает true, если попали во врага
func fire_ray(from, dir, max_dist, damage):
	spotted = 2.0
	var q = PhysicsRayQueryParameters3D.create(from, from + dir * max_dist, 3, [get_rid()])
	var hit = get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var target = hit.collider
	if target.has_method("take_damage") and target.team != team:
		var headshot = hit.position.y - target.global_position.y > 1.45
		var was_alive = target.hp > 0
		target.take_damage(damage * (3 if headshot else 1))
		if was_alive and target.hp == 0:
			main.add_kill(title, target.title)
			on_kill()
		return true
	return false
