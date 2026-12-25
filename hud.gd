extends Control
# Интерфейс и сенсорное управление

var main
var shop_open = false
var move_id = -1
var look_id = -1
var fire_id = -1
var move_origin = Vector2.ZERO
var move_pos = Vector2.ZERO

func _ready():
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.player.hud_ref = self

func toggle_shop():
	shop_open = not shop_open and main.buy_left > 0
	if shop_open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		main.player.touch_fire = false
		main.player.touch_move = Vector2.ZERO
		move_id = -1
		look_id = -1
		fire_id = -1

# Строки магазина: [прямоугольник, товар]. -1 броня, -2 сложность, -3 закрыть
func shop_rows():
	var rows = []
	var y = 90.0
	for item in [0, 1, 2, 3, -1, -2, -3]:
		rows.append([Rect2(size.x / 2 - 220, y, 440, 50), item])
		y += 58
	return rows

func shop_click(pos):
	for row in shop_rows():
		if row[0].has_point(pos):
			match row[1]:
				-2: main.difficulty = (main.difficulty + 1) % 3
				-3: toggle_shop()
				_: main.player.buy(row[1])

func _process(_delta):
	if main.buy_left <= 0:
		shop_open = false
	queue_redraw()

# Кнопки: центр и радиус
func buttons():
	var s = size
	return {
		"fire": [Vector2(s.x - 170, s.y - 180), 70.0],
		"jump": [Vector2(s.x - 65, s.y - 270), 45.0],
		"crouch": [Vector2(s.x - 70, s.y - 70), 45.0],
		"reload": [Vector2(s.x - 300, s.y - 80), 40.0],
		"weapon": [Vector2(s.x - 80, 60), 50.0],
		"shop": [Vector2(70, 230), 45.0],
	}

func _input(e):
	var p = main.player
	if shop_open:
		var click = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT
		if click or (e is InputEventScreenTouch and e.pressed):
			shop_click(e.position)
			get_viewport().set_input_as_handled()
			return
		if e is InputEventScreenTouch or e is InputEventScreenDrag:
			return
	if e is InputEventScreenTouch:
		if e.pressed:
			var b = buttons()
			for key in b:
				if e.position.distance_to(b[key][0]) <= b[key][1]:
					match key:
						"fire":
							fire_id = e.index
							p.touch_fire = true
						"jump": p.want_jump = true
						"crouch": p.crouch = not p.crouch
						"reload": p.reload()
						"weapon": p.next_weapon()
						"shop": toggle_shop()
					return
			if e.position.x < size.x * 0.4:
				move_id = e.index
				move_origin = e.position
				move_pos = e.position
			else:
				look_id = e.index
		else:
			if e.index == move_id:
				move_id = -1
				p.touch_move = Vector2.ZERO
			if e.index == fire_id:
				fire_id = -1
				p.touch_fire = false
			if e.index == look_id:
				look_id = -1
	elif e is InputEventScreenDrag:
		if e.index == move_id:
			move_pos = e.position
			p.touch_move = ((move_pos - move_origin) / 70.0).limit_length(1.0)
		elif e.index == look_id or e.index == fire_id:
			p.look(e.relative * 0.005)

func text(pos, s, fs = 24, color = Color.WHITE, centered = false):
	var font = ThemeDB.fallback_font
	if centered:
		pos.x -= font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / 2
	draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.7))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

func _draw():
	var p = main.player
	var s = size
	var c = s / 2
	var cross = Color.RED if p.hit_marker > 0 else Color.GREEN
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + d * 4, c + d * 11, cross, 2)
	var t = int(ceil(maxf(main.time_left, 0)))
	text(Vector2(c.x, 34), "%d:%02d" % [t / 60, t % 60], 30, Color.WHITE, true)
	text(Vector2(c.x - 70, 66), str(main.score["blue"]), 28, Color.DODGER_BLUE, true)
	text(Vector2(c.x + 70, 66), str(main.score["orange"]), 28, Color.ORANGE, true)
	text(Vector2(c.x, 66), "%d : %d" % [main.alive("blue"), main.alive("orange")], 20, Color.WHITE, true)
	text(Vector2(c.x - 170, s.y - 24), "HP %d   Броня %d" % [p.hp, p.armor], 28)
	var w = p.WEAPONS[p.weapon]
	var info = w.name
	if w.mag > 0:
		info += "  %d / %d" % [p.ammo[p.weapon], p.reserve[p.weapon]]
	if p.reload_left > 0:
		info = "Перезарядка..."
	text(Vector2(c.x + 90, s.y - 24), info, 28, Color(1, 0.9, 0.55))
	if main.message != "":
		text(Vector2(c.x, c.y - 90), main.message, 44, Color.YELLOW, true)
	elif p.hp <= 0:
		text(Vector2(c.x, c.y - 90), "Вы погибли. Ждите конца раунда", 30, Color.WHITE, true)

	var names = {"fire": "ОГОНЬ", "jump": "ПРЫЖОК", "crouch": "СЕСТЬ", "reload": "R", "weapon": "СМЕНА", "shop": "МАГАЗИН"}
	var b = buttons()
	for key in b:
		draw_circle(b[key][0], b[key][1], Color(0, 0, 0, 0.35))
		text(b[key][0] + Vector2(0, 6), names[key], 16, Color.WHITE, true)
	if move_id != -1:
		draw_arc(move_origin, 70, 0, TAU, 40, Color(1, 1, 1, 0.5), 3)
		draw_circle(move_origin + (move_pos - move_origin).limit_length(70), 25, Color(1, 1, 1, 0.5))

	text(Vector2(20, 300), "$%d" % p.money, 30, Color(0.6, 1, 0.5))
	if main.buy_left > 0:
		text(Vector2(c.x, 104), "Закупка: %d  (B или МАГАЗИН)" % int(ceil(main.buy_left)), 22, Color.YELLOW, true)
	for i in main.feed.size():
		text(Vector2(s.x - 330, 140 + i * 26), main.feed[i], 18)

	# Радар
	var o = Vector2(100, 100)
	var k = 80.0 / main.HALF
	draw_rect(Rect2(o - Vector2(80, 80), Vector2(160, 160)), Color(0, 0, 0, 0.55))
	for poly in main.solids:
		var pts = PackedVector2Array()
		for v in poly:
			pts.append(o + v * k)
		draw_colored_polygon(pts, Color.GRAY)
	for a in main.actors:
		if a.hp > 0 and (a.team == p.team or a.spotted > 0):
			var col = Color.YELLOW if a == p else (Color.DODGER_BLUE if a.team == "blue" else Color.RED)
			draw_circle(o + Vector2(a.global_position.x, a.global_position.z) * k, 4, col)

	if shop_open:
		draw_rect(Rect2(c.x - 240, 40, 480, 462), Color(0, 0, 0, 0.88))
		text(Vector2(c.x, 74), "МАГАЗИН   $%d" % p.money, 28, Color.WHITE, true)
		for row in shop_rows():
			var r = row[0]
			var item = row[1]
			var label = "Закрыть"
			var col = Color.WHITE
			if item == -2:
				label = "Боты: " + main.DIFF[main.difficulty].name
			elif item != -3:
				var price = 650 if item == -1 else p.WEAPONS[item].price
				var have = p.armor >= 100 if item == -1 else item in p.owned
				label = ("Броня" if item == -1 else p.WEAPONS[item].name) + ("   есть" if have else "   $%d" % price)
				col = Color.GREEN if have else (Color.WHITE if p.money >= price else Color.GRAY)
			draw_rect(r, Color(1, 1, 1, 0.12))
			text(Vector2(c.x, r.position.y + 33), label, 24, col, true)
