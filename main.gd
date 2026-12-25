extends Node3D
# Карта, команды и раунды

const Player = preload("res://player.gd")
const Bot = preload("res://bot.gd")
const Hud = preload("res://hud.gd")

const HALF = 30              # половина размера карты, м
const BUY_TIME = 10.0
# Боты: реакция (с) и разброс. По умолчанию стреляют неважно
const DIFF = [
	{"name": "Лёгкие", "react": 1.0, "spread": 0.11},
	{"name": "Средние", "react": 0.6, "spread": 0.06},
	{"name": "Сложные", "react": 0.35, "spread": 0.03},
]
const ROUND_TIME = 115.0
const WIN_SCORE = 8

# Карта: контуры стен сверху [x, z]. Двигайте точки, чтобы менять форму
const WALLS = [
	[[-12,16],[-9,14],[-8,4],[-10,-6],[-13,-5],[-11,4],[-12,11],[-15,14]],
	[[9,17],[13,15],[12,7],[8,2],[8,-7],[11,-8],[11,1],[16,6],[16,16],[12,19]],
	[[-3,1],[0,-3],[4,0],[2,4],[-2,4]],
	[[-30,2],[-23,0],[-20,4],[-22,9],[-30,11]],
	[[30,-1],[23,1],[21,6],[24,10],[30,12]],
	[[-6,-16],[-2,-19],[5,-18],[7,-14],[2,-12],[-4,-13]],
	[[-5,17],[0,15],[5,18],[3,20],[-3,20]],
]
# x, z, радиус, высота
const TOWERS = [[-24,-23,2.5,7], [25,21,2.5,6], [-26,24,3,8], [26,-24,3,8]]
# x, z, размер, поворот в градусах, основание по высоте
const CRATES = [
	[-19,-15,2.0,20,0.7], [-16.5,-11,1.3,-35,0.7], [19,-13,2.2,-15,0.7], [16,-16,1.4,40,0.7],
	[-17,17,1.8,30,0.0], [19,18,1.6,-25,0.0], [-2,-6,1.5,15,0.0], [3,9,1.7,-40,0.0],
	[-24,-5,2.0,10,0.0], [24,-4,1.5,55,0.0], [0,-24,1.8,45,0.0],
]
const BARRELS = [[-14,0], [-14.9,0.8], [13,-3], [20,9], [-6,22], [8,-21], [-21,-19], [22,-9]]
const PALMS = [[-27,-12], [27,15], [-7,27], [9,-27], [-27,19], [14,24], [-13,-25]]

var solids = []
var buy_left = 0.0
var difficulty = 0
var feed = []
var actors = []
var player
var hud
var grid = AStarGrid2D.new()
var score = {"blue": 0, "orange": 0}
var time_left = ROUND_TIME
var round_over = false
var message = ""

func _ready():
	_build_world()
	_build_grid()
	player = Player.new()
	_add_actor(player, "blue", "Вы")
	for i in 4:
		_add_actor(Bot.new(), "blue", "Союзник %d" % (i + 1))
	for i in 5:
		_add_actor(Bot.new(), "orange", "Враг %d" % (i + 1))
	var layer = CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)
	start_round()

func _add_actor(a, team, title):
	a.main = self
	a.team = team
	a.title = title
	actors.append(a)
	add_child(a)

func add_kill(killer, victim):
	feed.append("%s  >  %s" % [killer, victim])
	if feed.size() > 4:
		feed.pop_front()

func start_round():
	feed = []
	buy_left = BUY_TIME
	round_over = false
	message = ""
	time_left = ROUND_TIME
	var n = {"blue": 0, "orange": 0}
	for a in actors:
		var side = 1 if a.team == "blue" else -1
		var pos = Vector3(-6 + n[a.team] * 3, 0.05, 26 * side)
		n[a.team] += 1
		a.respawn(pos, 0.0 if side == 1 else PI)

func alive(team):
	return actors.filter(func(a): return a.team == team and a.hp > 0).size()

func _process(delta):
	if round_over:
		return
	if buy_left > 0:
		buy_left -= delta
		return
	time_left -= delta
	var b = alive("blue")
	var o = alive("orange")
	if b == 0 or o == 0 or time_left <= 0:
		_end_round("blue" if b > o else ("orange" if o > b else ""))

func _end_round(winner):
	round_over = true
	if winner == "":
		message = "Ничья"
	else:
		score[winner] += 1
		message = "Раунд за синими" if winner == "blue" else "Раунд за оранжевыми"
	if winner != "":
		player.add_money(3250 if winner == player.team else 1900)
	var match_over = score.values().max() >= WIN_SCORE
	if match_over:
		message = "ПОБЕДА!" if score["blue"] >= WIN_SCORE else "ПОРАЖЕНИЕ"
	await get_tree().create_timer(4.0).timeout
	if match_over:
		score = {"blue": 0, "orange": 0}
		player.reset_match()
	start_round()

func _build_world():
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.72, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	add_child(env)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var sand = _mat(Color(0.80, 0.68, 0.45), 0.08)
	var stone = _mat(Color(0.72, 0.56, 0.36), 0.25)
	var brick = _mat(Color(0.62, 0.42, 0.27), 0.35)
	var wood = _mat(Color(0.50, 0.33, 0.17), 0.6)
	var dome = _mat(Color(0.25, 0.55, 0.62), 0.2)
	_box(Vector3(0, -0.5, 0), Vector3(HALF * 2, 1, HALF * 2), sand)
	for s in [-1, 1]:
		_box(Vector3(s * (HALF + 0.5), 3, 0), Vector3(1, 6, HALF * 2), brick)
		_box(Vector3(0, 3, s * (HALF + 0.5)), Vector3(HALF * 2 + 2, 6, 1), brick)
		for i in range(-HALF, HALF + 1, 4):
			_box(Vector3(i, 6.4, s * (HALF + 0.5)), Vector3(1.6, 0.8, 1), stone)
			_box(Vector3(s * (HALF + 0.5), 6.4, i), Vector3(1, 0.8, 1.6), stone)
			_cyl(Vector3(i, 2.5, s * HALF), 0.45, 5, stone, false)
	for w in WALLS:
		var pts = PackedVector2Array()
		for p in w:
			pts.append(Vector2(p[0], p[1]))
		_prism(pts, 0.0, 4.2, stone)
		for p in pts:
			_cyl(Vector3(p.x, 2.3, p.y), 0.35, 4.6, brick, false)
	for t in TOWERS:
		_cyl(Vector3(t[0], t[3] / 2.0, t[1]), t[2], t[3], stone, true)
		_dome(Vector3(t[0], t[3], t[1]), t[2] * 1.05, dome)
	for c in CRATES:
		var pts = PackedVector2Array()
		for i in 4:
			var a = deg_to_rad(c[3] + 45 + i * 90)
			pts.append(Vector2(c[0], c[1]) + Vector2(cos(a), sin(a)) * c[2] * 0.707)
		_prism(pts, c[4], c[2] * 0.8, wood)
	for b in BARRELS:
		_cyl(Vector3(b[0], 0.6, b[1]), 0.45, 1.2, _mat(Color(0.25, 0.38, 0.3), 0.5), true)
	for p in PALMS:
		_palm(Vector3(p[0], 0, p[1]))
	# Арки
	_arch(Vector3(-15.5, 0, 4), 4.3, brick)
	_arch(Vector3(6, 0, 0), 2.2, brick)
	_arch(Vector3(0, 0, -23), 3.5, brick)
	# Крыша тоннеля
	_box(Vector3(18.5, 3.6, 9), Vector3(7, 0.5, 7), brick)
	for z in [6, 8, 10, 12]:
		_box(Vector3(18.5, 3.25, z), Vector3(7, 0.25, 0.3), wood)
	# Точки A и B с пандусами
	for site in [["A", -18], ["B", 18]]:
		_platform(Vector3(site[1], 0, -14), 6.0, 4.5, 0.7, stone)
		var label = Label3D.new()
		label.text = site[0]
		label.font_size = 400
		label.modulate = Color(0.75, 0.1, 0.08)
		label.position = Vector3(site[1], 0.72, -11)
		label.rotation_degrees.x = -90
		add_child(label)

func _mat(color, noise_scale):
	var noise = FastNoiseLite.new()
	noise.frequency = noise_scale * 0.1
	var ramp = Gradient.new()
	ramp.set_color(0, color.darkened(0.22))
	ramp.set_color(1, color.lightened(0.1))
	var tex = NoiseTexture2D.new()
	tex.noise = noise
	tex.seamless = true
	tex.color_ramp = ramp
	var mat = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
	return mat

func _mesh(mesh, pos, mat, parent = null):
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	(parent if parent else self).add_child(node)
	return node

func _body(shape, pos, parent = null):
	var body = StaticBody3D.new()
	var col = CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	body.position = pos
	(parent if parent else self).add_child(body)
	return body

func _box(pos, size, mat):
	var mesh = BoxMesh.new()
	mesh.size = size
	_mesh(mesh, pos, mat)
	var shape = BoxShape3D.new()
	shape.size = size
	_body(shape, pos)

# Стена или ящик любой формы по контуру сверху
func _prism(points, base, height, mat):
	var p = CSGPolygon3D.new()
	var flat = PackedVector2Array()
	for v in points:
		flat.append(Vector2(v.x, -v.y))
	p.polygon = flat
	p.depth = height
	p.rotation_degrees.x = -90
	p.position.y = base + height
	p.material = mat
	p.use_collision = true
	add_child(p)
	solids.append(points)

func _cyl(pos, radius, height, mat, solid):
	var mesh = CylinderMesh.new()
	mesh.top_radius = radius * 0.92
	mesh.bottom_radius = radius
	mesh.height = height
	_mesh(mesh, pos, mat)
	if solid:
		var shape = CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		_body(shape, pos)
		var pts = PackedVector2Array()
		for i in 8:
			pts.append(Vector2(pos.x, pos.z) + Vector2.from_angle(i * TAU / 8) * radius)
		solids.append(pts)

func _dome(pos, radius, mat):
	var mesh = SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius
	mesh.is_hemisphere = true
	_mesh(mesh, pos, mat)

func _arch(center, radius, mat):
	for s in [-1, 1]:
		_cyl(center + Vector3(s * radius, 1.3, 0), 0.5, 2.6, mat, true)
	for i in 13:
		var a = i * PI / 12
		var mesh = BoxMesh.new()
		mesh.size = Vector3(0.7, radius * PI / 12 * 1.15, 1.0)
		var stone = _mesh(mesh, center + Vector3(cos(a) * radius, 2.6 + sin(a) * radius * 0.6, 0), mat)
		stone.rotation.z = atan2(cos(a), -sin(a) * 0.6) - PI / 2

func _platform(pos, bottom, top, h, mat):
	var v = PackedVector3Array()
	for level in [[bottom, 0.0], [top, h]]:
		for c in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			v.append(Vector3(c[0] * level[0], level[1], c[1] * level[0]))
	var shape = ConvexPolygonShape3D.new()
	shape.points = v
	_body(shape, pos)
	var mesh = CylinderMesh.new()
	mesh.radial_segments = 4
	mesh.bottom_radius = bottom * sqrt(2.0)
	mesh.top_radius = top * sqrt(2.0)
	mesh.height = h
	var node = _mesh(mesh, pos + Vector3(0, h / 2, 0), mat)
	node.rotation_degrees.y = 45

func _palm(pos):
	var trunk = _mat(Color(0.42, 0.3, 0.18), 1.0)
	var leaf = _mat(Color(0.2, 0.45, 0.15), 1.0)
	_cyl(pos + Vector3(0, 2.8, 0), 0.3, 5.6, trunk, true)
	for i in 7:
		var pivot = Node3D.new()
		pivot.position = pos + Vector3(0, 5.7, 0)
		pivot.rotation = Vector3(0, i * TAU / 7, -0.35)
		add_child(pivot)
		var mesh = SphereMesh.new()
		mesh.radius = 0.5
		mesh.height = 1.0
		var node = _mesh(mesh, Vector3(1.4, 0, 0), leaf, pivot)
		node.scale = Vector3(3.0, 0.1, 0.7)

# Сетка проходимости для ботов
func _build_grid():
	grid.region = Rect2i(-HALF, -HALF, HALF * 2, HALF * 2)
	grid.cell_size = Vector2(1, 1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in range(-HALF, HALF):
		for z in range(-HALF, HALF):
			var p = Vector2(x + 0.5, z + 0.5)
			for poly in solids:
				if _near(p, poly, 0.45):
					grid.set_point_solid(Vector2i(x, z))
					break

func _near(p, poly, margin):
	if Geometry2D.is_point_in_polygon(p, poly):
		return true
	for i in poly.size():
		var c = Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])
		if c.distance_to(p) < margin:
			return true
	return false

# Ближайшая свободная клетка
func _free_cell(v):
	var c = Vector2i(floori(v.x), floori(v.z))
	for r in 6:
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var n = c + Vector2i(dx, dz)
				if grid.is_in_boundsv(n) and not grid.is_point_solid(n):
					return n
	return null

func find_path(from, to):
	var a = _free_cell(from)
	var b = _free_cell(to)
	if a == null or b == null:
		return []
	var result = []
	for c in grid.get_id_path(a, b):
		result.append(Vector3(c.x + 0.5, 0, c.y + 0.5))
	return result
