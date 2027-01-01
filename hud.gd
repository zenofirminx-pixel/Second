extends Control
# Interface et commandes tactiles (clavier et souris pour les tests sur PC).

var game
var move_id := -1
var look_id := -1
var fire_id := -1
var move_origin := Vector2.ZERO
var move_pos := Vector2.ZERO
var hurt_alpha := 0.0
var marker_time := 0.0
var marker_head := false
var message := ""
var message_time := 0.0
var mouse_fire := false
var state := "menu"
var idle_time := 0.0

const RADIUS := 100.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

var big_map := false

func fire2_center() -> Vector2:
	return Vector2(75, size.y * 0.46)

func map_circle() -> Array:
	return [Vector2(220, 220), 200.0] if big_map else [Vector2(110, 110), 90.0]

func fire_center() -> Vector2:
	return Vector2(size.x - 160, size.y - 175)

func buttons() -> Dictionary:
	var w := size.x
	var h := size.y
	var n: int = game.player.grenade_count
	var list := {
		"aim": [Vector2(w - 65, h - 315), 48.0, "VISER"],
		"jump": [Vector2(w - 65, h - 80), 48.0, "SAUT"],
		"crouch": [Vector2(w - 190, h - 55), 40.0, "BAS"],
		"reload": [Vector2(w - 305, h - 110), 45.0, "RECH."],
		"grenade": [Vector2(w - 312, h - 225), 45.0, "× %d" % n],
		"weapon": [Vector2(w - 200, h - 282), 34.0, ""],
		"pause": [Vector2(w - 40, 40), 28.0, "II"]}
	if game.can_enter_tank() or game.driving:
		list["tank"] = [Vector2(w - 430, h - 215), 48.0, "SORTIR" if game.driving else "TANK"]
	if not game.driving and (game.player.in_cover or not game.player.find_cover().is_empty()):
		list["cover"] = [Vector2(w - 430, h - 95), 48.0, "COUVERT"]
	return list

func press(id: String) -> void:
	var p = game.player
	match id:
		"tank": game.toggle_tank()
		"cover": p.toggle_cover()
		"aim": p.aiming = not p.aiming
		"jump": p.jump()
		"crouch": p.crouching = not p.crouching
		"sprint": p.sprinting = not p.sprinting
		"reload": p.reload()
		"grenade": p.grenade()
		"weapon": p.switch_weapon()
		"pause":
			release_all()
			state = "pause"
			game.set_paused(true)

func move_vector() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W): v.y -= 1
	if Input.is_physical_key_pressed(KEY_S): v.y += 1
	if Input.is_physical_key_pressed(KEY_A): v.x -= 1
	if Input.is_physical_key_pressed(KEY_D): v.x += 1
	if move_id != -1:
		v += (move_pos - move_origin) / RADIUS
	return v.limit_length(1.0)

func firing() -> bool:
	return fire_id != -1 or mouse_fire

func release_all() -> void:
	move_id = -1
	look_id = -1
	fire_id = -1
	mouse_fire = false

func hurt() -> void:
	hurt_alpha = 0.45

func hit_marker(head: bool) -> void:
	marker_time = 0.15
	marker_head = head

func announce(text: String) -> void:
	message = text
	message_time = 2.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all()

func _input(event: InputEvent) -> void:
	if state == "talk":
		return
	if state == "pause":
		if (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey) and event.pressed:
			state = "play"
			game.set_paused(false)
		return
	if state != "play":
		var tap: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)
		# Évite de relancer par accident juste après la mort.
		if tap and (state == "menu" or idle_time > 1.2):
			game.start()
		return
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if event.pressed:
			for id in buttons():
				var b: Array = buttons()[id]
				if p.distance_to(b[0]) < b[1] + 8:
					press(id)
					return
			var mc := map_circle()
			if p.distance_to(mc[0]) < mc[1]:
				big_map = not big_map
			elif (p.distance_to(fire_center()) < 100 or p.distance_to(fire2_center()) < 60) and fire_id == -1:
				fire_id = event.index
			elif p.x < size.x * 0.4 and move_id == -1:
				move_id = event.index
				move_origin = p
				move_pos = p
			elif look_id == -1:
				look_id = event.index
		else:
			if event.index == move_id:
				move_id = -1
				game.player.sprinting = false
			if event.index == look_id: look_id = -1
			if event.index == fire_id: fire_id = -1
	elif event is InputEventScreenDrag:
		if event.index == move_id:
			move_pos = event.position
			game.player.sprinting = move_origin.y - move_pos.y > RADIUS * 1.35
		elif event.index == look_id or event.index == fire_id:
			# On peut viser tout en gardant le doigt sur le bouton de tir.
			game.player.look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		var keys := {KEY_SPACE: "jump", KEY_C: "crouch", KEY_SHIFT: "sprint", KEY_R: "reload", KEY_G: "grenade", KEY_Q: "weapon", KEY_F: "aim", KEY_ESCAPE: "pause", KEY_E: "tank", KEY_V: "cover"}
		if keys.has(event.physical_keycode):
			press(keys[event.physical_keycode])
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse_fire = event.pressed
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		game.player.look(event.relative)

func _process(delta: float) -> void:
	hurt_alpha = maxf(0.0, hurt_alpha - delta)
	marker_time -= delta
	message_time -= delta
	idle_time = idle_time + delta if state == "over" else 0.0
	queue_redraw()

func _text(text: String, y: float, px: int, color := Color.WHITE) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, 8, Color(0, 0, 0, 0.7))
	draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, px, color)

func _label(text: String, pos: Vector2, px: int, color := Color.WHITE) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.7))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

const GOLD := Color(0.93, 0.74, 0.32)

func _panel(r: Rect2) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.04, 0.06, 0.07, 0.72)
	box.border_color = Color(GOLD, 0.55)
	box.border_width_left = 4
	box.set_corner_radius_all(8)
	draw_style_box(box, r)

func _button(id: String, b: Array, on: bool) -> void:
	var p: Vector2 = b[0]
	var r: float = b[1]
	draw_circle(p, r, Color(GOLD, 0.55) if on else Color(0.04, 0.06, 0.07, 0.55))
	draw_arc(p, r, 0, TAU, 48, Color(1, 1, 1, 0.65), 2.0, true)
	var i := p + Vector2(0, -9)
	var w := Color.WHITE
	match id:
		"aim":
			draw_arc(i, 14, 0, TAU, 24, w, 3)
			for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				draw_line(i + d * 8, i + d * 20, w, 3)
		"jump", "crouch":
			var k := -1.0 if id == "jump" else 1.0
			for o in [-7.0, 6.0]:
				draw_polyline([i + Vector2(-13, o - 6 * k), i + Vector2(0, o + 6 * k), i + Vector2(13, o - 6 * k)], w, 4)
		"reload":
			draw_arc(i, 13, 0.5, TAU - 0.4, 24, w, 4)
			draw_colored_polygon([i + Vector2(7, -12), i + Vector2(19, -8), i + Vector2(10, 1)], w)
		"grenade":
			draw_circle(i + Vector2(0, 4), 12, w)
			draw_rect(Rect2(i + Vector2(-5, -15), Vector2(10, 8)), w)
		"weapon":
			draw_rect(Rect2(i + Vector2(-20, -7), Vector2(40, 8)), w)
			draw_rect(Rect2(i + Vector2(-2, 1), Vector2(8, 13)), w)
		"sprint":
			for o in [-9.0, 5.0]:
				draw_polyline([i + Vector2(o - 4, -11), i + Vector2(o + 7, 0), i + Vector2(o - 4, 11)], w, 4)
		"pause":
			for o in [-8.0, 3.0]:
				draw_rect(Rect2(p + Vector2(o, -11), Vector2(6, 22)), w)
			return
	draw_string(ThemeDB.fallback_font, p + Vector2(-r, r - 14), b[2], HORIZONTAL_ALIGNMENT_CENTER, r * 2, 15, w)

func _minimap() -> void:
	var mc := map_circle()
	var o: Vector2 = mc[0]
	var r: float = mc[1]
	var k := r / 24.0
	var p: Node3D = game.player
	var me := Vector2(p.position.x, p.position.z)
	draw_circle(o, r, Color(0.04, 0.09, 0.1, 0.8))
	var ring := PackedVector2Array()
	for i in 40:
		ring.append(o + Vector2.from_angle(TAU * i / 40.0) * (r - 3))
	for rect in game.obstacles:
		var q := PackedVector2Array()
		for v in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
			q.append(o + (v - me) * k)
		for poly in Geometry2D.intersect_polygons(q, ring):
			draw_colored_polygon(poly, Color(0.66, 0.69, 0.65, 0.9))
	for a in game.actors.get_children():
		if a != game.player and a.has_method("damage") and not a.dead:
			draw_circle(o + ((Vector2(a.position.x, a.position.z) - me) * k).limit_length(r - 7), 5, Color(1, 0.23, 0.18))
	var t := Transform2D(-p.rotation.y, o)
	draw_colored_polygon([t * Vector2(0, -11), t * Vector2(7, 8), t * Vector2(0, 4), t * Vector2(-7, 8)], Color(0.3, 0.85, 1.0))
	draw_arc(o, r, 0, TAU, 64, Color(0.3, 0.85, 1.0), 3.0, true)
	draw_arc(o, r * 0.55, 0, TAU, 48, Color(1, 1, 1, 0.15), 1.0, true)
	_label("N", o + Vector2(-6, -r + 20), 16, GOLD)

func _draw() -> void:
	var c := size / 2
	if state == "talk":
		return
	if state != "play" and state != "pause":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.04, 0.72))
		_panel(Rect2(c.x - 440, c.y - 240, 880, 480))
		_text("SECOND WARS", c.y - 120, 92, GOLD)
		if state == "over":
			_text("MISSION TERMINÉE  ·  VAGUE %d" % game.wave, c.y - 30, 36)
			_text("Score %d    Record %d" % [game.score, game.best], c.y + 30, 32)
		else:
			_text("Gauche : se déplacer   ·   Droite : viser", c.y - 30, 28)
			_text("M4 et sniper, grenades, visée, saut, accroupi ; pousser à fond pour courir", c.y + 20, 28)
		_text("TOUCHE L'ÉCRAN POUR COMBATTRE", c.y + 150, 34, Color(0.6, 0.88, 1.0))
		return
	var player = game.player
	if hurt_alpha > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.0, 0.0, hurt_alpha))
	if player.aiming and player.weapon == 1:
		var rad := size.y * 0.42
		draw_arc(c, rad + 600, 0, TAU, 96, Color.BLACK, 1200)
		draw_line(c - Vector2(rad, 0), c + Vector2(rad, 0), Color.BLACK, 2)
		draw_line(c - Vector2(0, rad), c + Vector2(0, rad), Color.BLACK, 2)
	else:
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(c + d * 7, c + d * 18, Color.WHITE, 2)
	if marker_time > 0.0:
		var col := Color(1, 0.25, 0.2) if marker_head else Color.WHITE
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * 10, c + d * 24, col, 4)
	# Santé en bas au centre
	_panel(Rect2(c.x - 175, size.y - 78, 350, 56))
	_label("%d" % ceili(player.health), Vector2(c.x - 155, size.y - 40), 26)
	for i in 20:
		var lit: bool = player.health > i * 5
		draw_rect(Rect2(c.x - 90 + i * 12, size.y - 62, 9, 24), (Color(0.4, 0.85, 0.45) if player.health > 35 else Color(0.95, 0.3, 0.22)) if lit else Color(1, 1, 1, 0.12))
	_panel(Rect2(c.x - 210, 16, 420, 52))
	_text("VAGUE %d   |   SCORE %d   |   HOSTILES %d" % [game.wave, game.score, game.alive_count], 50, 22)
	# Carte de l'arme près du pouce droit
	var card := Vector2(size.x - 285, size.y - 415)
	_panel(Rect2(card, Vector2(170, 86)))
	_label(player.WEAPONS[player.weapon].name, card + Vector2(16, 28), 18, GOLD)
	_label("RECHARGE…" if player.reload_left > 0.0 else "%d / %d" % [player.ammo, player.reserve], card + Vector2(16, 68), 30 if player.reload_left <= 0.0 else 22)
	# Commandes
	_minimap()
	var base := move_origin if move_id != -1 else Vector2(170, size.y - 160)
	var knob := base + (move_pos - move_origin).limit_length(RADIUS) if move_id != -1 else base
	draw_circle(base, 80, Color(0.04, 0.06, 0.07, 0.35))
	draw_arc(base, 80, 0, TAU, 48, Color(1, 1, 1, 0.45), 2.0, true)
	draw_circle(knob, 36, Color(1, 1, 1, 0.45))
	var f2 := fire2_center()
	draw_circle(f2, 50, Color(0.82, 0.16, 0.1, 0.8 if firing() else 0.45))
	draw_arc(f2, 50, 0, TAU, 48, Color(1, 1, 1, 0.7), 2.0, true)
	_label("TIR", f2 + Vector2(-17, 8), 22)
	var f := fire_center()
	draw_circle(f, 82, Color(0.82, 0.16, 0.1, 0.85 if firing() else 0.6))
	draw_arc(f, 82, 0, TAU, 64, Color.WHITE, 3.0, true)
	for x in [-22.0, 0.0, 22.0]:
		draw_circle(f + Vector2(x, -20), 8, Color.WHITE)
		draw_rect(Rect2(f + Vector2(x - 8, -20), Vector2(16, 30)), Color.WHITE)
	draw_string(ThemeDB.fallback_font, f + Vector2(-82, 45), "TIR", HORIZONTAL_ALIGNMENT_CENTER, 164, 24)
	var active := {"aim": player.aiming, "crouch": player.crouching, "cover": player.in_cover, "tank": game.driving}
	for id in buttons():
		_button(id, buttons()[id], active.get(id, false))
	if message_time > 0.0:
		_text(message, c.y - 140, 48, GOLD)
	if state == "pause":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
		_text("PAUSE", c.y, 72, GOLD)
		_text("Touche pour reprendre", c.y + 60, 28)
