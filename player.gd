extends "res://actor.gd"

# урон, пауза между выстрелами, магазин, запас, дальность, отдача
const WEAPONS = [
	{"name": "АК-47", "price": 2700, "dmg": 36, "rate": 0.10, "mag": 30, "reserve": 90, "range": 60.0, "kick": 0.016, "size": Vector3(0.08, 0.1, 0.65), "color": Color(0.45, 0.25, 0.1)},
	{"name": "М4А1", "price": 3100, "dmg": 31, "rate": 0.09, "mag": 30, "reserve": 90, "range": 60.0, "kick": 0.010, "size": Vector3(0.08, 0.11, 0.6), "color": Color(0.12, 0.13, 0.15)},
	{"name": "Глок-18", "price": 200, "dmg": 22, "rate": 0.15, "mag": 20, "reserve": 120, "range": 40.0, "kick": 0.012, "size": Vector3(0.06, 0.1, 0.25), "color": Color(0.22, 0.22, 0.2)},
	{"name": "Пистолет", "price": 500, "dmg": 26, "rate": 0.25, "mag": 12, "reserve": 36, "range": 40.0, "kick": 0.02, "size": Vector3(0.06, 0.1, 0.23), "color": Color(0.55, 0.55, 0.58)},
	{"name": "Нож", "price": 0, "dmg": 55, "rate": 0.6, "mag": 0, "reserve": 0, "range": 2.0, "kick": 0.0, "size": Vector3(0.02, 0.05, 0.3), "color": Color(0.8, 0.8, 0.85)},
]

var camera
var money = 800
var owned = [2, 4]
var fresh = true
var hud_ref
var gun
var weapon = 0
var ammo = []
var reserve = []
var cooldown = 0.0
var reload_left = 0.0
var hit_marker = 0.0
# заполняется интерфейсом (сенсор)
var touch_move = Vector2.ZERO
var touch_fire = false
var crouch = false
var want_jump = false

func _ready():
	super()
	camera = Camera3D.new()
	camera.fov = 75
	camera.position.y = 1.6
	add_child(camera)
	camera.make_current()
	gun = MeshInstance3D.new()
	gun.mesh = BoxMesh.new()
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.15, 0.17)
	gun.material_override = mat
	gun.position = Vector3(0.22, -0.2, -0.45)
	camera.add_child(gun)

func respawn(pos, yaw):
	var survived = hp > 0 and not fresh
	var old_armor = armor
	super(pos, yaw)
	fresh = false
	armor = old_armor if survived else 0
	if not survived:
		owned = [2, 4]
	camera.rotation = Vector3.ZERO
	ammo = WEAPONS.map(func(w): return w.mag)
	reserve = WEAPONS.map(func(w): return w.reserve)
	crouch = false
	select(owned[0])

func reset_match():
	money = 800
	fresh = true

func add_money(n):
	money = mini(money + n, 16000)

func on_kill():
	add_money(300)

# item: номер оружия или -1 для брони
func buy(item):
	if main.buy_left <= 0 or hp <= 0:
		return
	var price = 650 if item == -1 else WEAPONS[item].price
	var have = armor >= 100 if item == -1 else item in owned
	if have:
		if item != -1:
			select(item)
		return
	if money < price:
		return
	money -= price
	if item == -1:
		armor = 100
	else:
		owned.append(item)
		owned.sort()
		select(item)

func next_weapon():
	select(owned[(owned.find(weapon) + 1) % owned.size()])

func select(i):
	weapon = i
	reload_left = 0.0
	cooldown = 0.3
	gun.mesh.size = WEAPONS[i].size
	gun.material_override.albedo_color = WEAPONS[i].color

func reload():
	var w = WEAPONS[weapon]
	if reload_left <= 0 and ammo[weapon] < w.mag and reserve[weapon] > 0:
		reload_left = 2.2

func look(rel):
	rotation.y -= rel.x
	camera.rotation.x = clampf(camera.rotation.x - rel.y, -1.4, 1.4)

func on_death():
	touch_fire = false

func _unhandled_input(e):
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(e.relative * 0.0025)
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_1:
				if 0 in owned: select(0)
			KEY_2:
				if 1 in owned: select(1)
			KEY_3:
				if 2 in owned: select(2)
			KEY_4:
				if 3 in owned: select(3)
			KEY_5:
				if 4 in owned: select(4)
			KEY_R: reload()
			KEY_B: hud_ref.toggle_shop()
			KEY_C: crouch = not crouch
			KEY_SPACE: want_jump = true
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _physics_process(delta):
	hit_marker -= delta
	cooldown -= delta
	spotted -= delta
	if hp <= 0:
		return
	gravity(delta)
	var keys = Vector2(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	var input = (keys + touch_move).limit_length(1.0) if main.buy_left <= 0 else Vector2.ZERO
	var dir = transform.basis * Vector3(input.x, 0, input.y)
	var speed = 2.2 if crouch else 4.5
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if want_jump and is_on_floor():
		velocity.y = 5.0
	want_jump = false
	move_and_slide()
	camera.position.y = lerpf(camera.position.y, 1.1 if crouch else 1.6, 12 * delta)
	shape.shape.height = 1.3 if crouch else 1.8
	shape.position.y = shape.shape.height / 2
	gun.position.z = lerpf(gun.position.z, -0.45, 15 * delta)

	if reload_left > 0:
		reload_left -= delta
		if reload_left <= 0:
			var n = mini(WEAPONS[weapon].mag - ammo[weapon], reserve[weapon])
			ammo[weapon] += n
			reserve[weapon] -= n
		return
	var mouse_fire = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if (touch_fire or mouse_fire) and cooldown <= 0 and not main.round_over and main.buy_left <= 0:
		shoot()

func shoot():
	var w = WEAPONS[weapon]
	if w.mag > 0:
		if ammo[weapon] <= 0:
			reload()
			return
		ammo[weapon] -= 1
	cooldown = w.rate
	var spread = 0.0
	if w.mag > 0:
		spread = 0.05 if Vector2(velocity.x, velocity.z).length() > 1 else 0.008
	var dir = -camera.global_transform.basis.z
	dir += Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))
	if fire_ray(camera.global_position, dir.normalized(), w.range, w.dmg):
		hit_marker = 0.15
	camera.rotation.x = minf(camera.rotation.x + w.kick, 1.4)
	gun.position.z = -0.38
