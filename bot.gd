extends "res://actor.gd"

const SPEED = 3.6
var path = []
var reaction = 0.0
var cooldown = 0.0
var think = 0.0
var target
var legs = []
var step = 0.0

func _ready():
	super()
	var cloth = Color(0.2, 0.35, 0.7) if team == "blue" else Color(0.8, 0.45, 0.12)
	var dark = cloth.darkened(0.55)
	for s in [-1, 1]:
		legs.append(_part(Vector3(s * 0.15, 0.45, 0), Vector3(0.22, 0.9, 0.25), dark))
		_part(Vector3(s * 0.34, 1.2, -0.15), Vector3(0.14, 0.14, 0.55), cloth)
	_part(Vector3(0, 1.2, 0), Vector3(0.55, 0.65, 0.32), cloth)
	_part(Vector3(0, 1.66, 0), Vector3(0.28, 0.3, 0.28), Color(0.8, 0.62, 0.48))
	_part(Vector3(0, 1.84, 0), Vector3(0.34, 0.12, 0.34), dark)
	_part(Vector3(0.15, 1.15, -0.5), Vector3(0.08, 0.12, 0.7), Color(0.1, 0.1, 0.1))

func _part(pos, size, color):
	var node = MeshInstance3D.new()
	node.mesh = BoxMesh.new()
	node.mesh.size = size
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	node.material_override = mat
	node.position = pos
	add_child(node)
	return node

func respawn(pos, yaw):
	super(pos, yaw)
	path = []
	target = null

func can_see(other):
	var q = PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.6,
		other.global_position + Vector3.UP * 1.3, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func find_target():
	var best = null
	var best_d = 30.0
	for a in main.actors:
		if a.team != team and a.hp > 0:
			var d = global_position.distance_to(a.global_position)
			if d < best_d and can_see(a):
				best = a
				best_d = d
	return best

func _physics_process(delta):
	spotted -= delta
	if hp <= 0:
		return
	gravity(delta)
	think -= delta
	cooldown -= delta
	if think <= 0:
		think = 0.2
		var seen = find_target()
		if seen != target:
			reaction = main.DIFF[main.difficulty].react * randf_range(0.8, 1.4)
		target = seen
	var move = Vector3.ZERO
	if main.round_over or main.buy_left > 0:
		pass
	elif target != null and target.hp > 0:
		var to = target.global_position - global_position
		rotation.y = atan2(-to.x, -to.z)
		reaction -= delta
		if reaction <= 0 and cooldown <= 0:
			cooldown = randf_range(0.25, 0.5)
			var from = global_position + Vector3.UP * 1.6
			var aim = (target.global_position + Vector3.UP * 1.1 - from).normalized()
			aim += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * main.DIFF[main.difficulty].spread
			fire_ray(from, aim.normalized(), 40.0, 18)
	else:
		if path.is_empty():
			var enemies = main.actors.filter(func(a): return a.team != team and a.hp > 0)
			if not enemies.is_empty():
				var goal = enemies.pick_random().global_position
				goal += Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
				path = main.find_path(global_position, goal)
		if not path.is_empty():
			var to = path[0] - global_position
			to.y = 0
			if to.length() < 0.35:
				path.pop_front()
			else:
				move = to.normalized()
				rotation.y = atan2(-move.x, -move.z)
	# шаги
	step += delta * 9.0 * move.length()
	for i in legs.size():
		legs[i].position.z = sin(step + i * PI) * 0.2 * move.length()
	velocity.x = move.x * SPEED
	velocity.z = move.z * SPEED
	move_and_slide()
