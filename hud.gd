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

func fire_center() -> Vector2:
	return Vector2(size.x - 185, size.y - 185)

func reload_center() -> Vector2:
	return Vector2(size.x - 345, size.y - 85)

func buttons() -> Dictionary:
	var w := size.x
	var h := size.y
	return {
		"aim": [Vector2(w - 90, h - 340), 55.0, "VISER"],
		"jump": [Vector2(w - 70, h - 75), 55.0, "SAUT"],
		"crouch": [Vector2(w - 200, h - 55), 46.0, "BAS"],
		"reload": [reload_center(), 55.0, "RECH."],
		"grenade": [Vector2(w - 360, h - 220), 55.0, "GREN."],
		"weapon": [Vector2(w - 235, h - 330), 52.0, "ARME"],
		"sprint": [Vector2(455, h - 250), 46.0, "COURSE"],
		"pause": [Vector2(w - 45, 45), 30.0, "II"]}

func press(id: String) -> void:
	var p = game.player
	match id:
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
			if p.distance_to(fire_center()) < 110 and fire_id == -1:
				fire_id = event.index
			elif p.x < size.x * 0.4 and move_id == -1:
				move_id = event.index
				move_origin = p
				move_pos = p
			elif look_id == -1:
				look_id = event.index
		else:
			if event.index == move_id: move_id = -1
			if event.index == look_id: look_id = -1
			if event.index == fire_id: fire_id = -1
	elif event is InputEventScreenDrag:
		if event.index == move_id:
			move_pos = event.position
		elif event.index == look_id or event.index == fire_id:
			# On peut viser tout en gardant le doigt sur le bouton de tir.
			game.player.look(event.relative)
	elif event is InputEventKey and event.pressed and not event.echo:
		var keys := {KEY_SPACE: "jump", KEY_C: "crouch", KEY_SHIFT: "sprint", KEY_R: "reload", KEY_G: "grenade", KEY_Q: "weapon", KEY_F: "aim", KEY_ESCAPE: "pause"}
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
	var r := Rect2(20, size.y - 240, 220, 220)
	_panel(r.grow(6))
	var k: float = r.size.x / (game.HALF * 2.0)
	var o := r.get_center()
	for g in range(1, 4):
		var d: float = r.size.x * g / 4.0
		draw_line(r.position + Vector2(d, 0), r.position + Vector2(d, 220), Color(1, 1, 1, 0.07), 1)
		draw_line(r.position + Vector2(0, d), r.position + Vector2(220, d), Color(1, 1, 1, 0.07), 1)
	for rect in game.obstacles:
		var m := Rect2(o + rect.position * k, rect.size * k).intersection(r)
		draw_rect(m, Color(0.62, 0.64, 0.6, 0.85))
	for a in game.actors.get_children():
		if a != game.player and a.has_method("damage") and not a.dead:
			draw_circle(o + Vector2(a.position.x, a.position.z) * k, 5, Color(1, 0.23, 0.18))
	var p: Node3D = game.player
	var at := o + Vector2(p.position.x, p.position.z) * k
	var t := Transform2D(-p.rotation.y, at)
	draw_colored_polygon([t * Vector2(0, -11), t * Vector2(7, 8), t * Vector2(0, 4), t * Vector2(-7, 8)], Color(0.3, 0.85, 1.0))
	_label("N", Vector2(o.x - 6, r.position.y + 18), 16, GOLD)

func _draw() -> void:
	var c := size / 2
	if state != "play" and state != "pause":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.04, 0.72))
		_panel(Rect2(c.x - 440, c.y - 240, 880, 480))
		_text("SECOND WARS", c.y - 120, 92, GOLD)
		if state == "over":
			_text("MISSION TERMINÉE  ·  VAGUE %d" % game.wave, c.y - 30, 36)
			_text("Score %d    Record %d" % [game.score, game.best], c.y + 30, 32)
		else:
			_text("Gauche : se déplacer   ·   Droite : viser", c.y - 30, 28)
			_text("M4 et sniper, grenades, visée, saut, accroupi, course", c.y + 20, 28)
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
	# Santé et mission
	_panel(Rect2(20, 20, 330, 74))
	_label("SANTÉ  %d" % ceili(player.health), Vector2(40, 48), 22)
	for i in 20:
		var lit: bool = player.health > i * 5
		draw_rect(Rect2(40 + i * 15, 60, 12, 18), (Color(0.4, 0.85, 0.45) if player.health > 35 else Color(0.95, 0.3, 0.22)) if lit else Color(1, 1, 1, 0.12))
	_panel(Rect2(c.x - 210, 16, 420, 52))
	_text("VAGUE %d   |   SCORE %d   |   HOSTILES %d" % [game.wave, game.score, game.alive_count], 50, 22)
	# Arme et munitions
	_panel(Rect2(size.x - 370, 20, 280, 90))
	_label(player.WEAPONS[player.weapon].name, Vector2(size.x - 350, 48), 20, GOLD)
	_label("RECHARGE…" if player.reload_left > 0.0 else "%d / %d" % [player.ammo, player.reserve], Vector2(size.x - 350, 94), 38)
	_label("GRENADES %d" % player.grenade_count, Vector2(size.x - 225, 48), 18)
	# Commandes
	_minimap()
	var base := move_origin if move_id != -1 else Vector2(355, size.y - 120)
	var knob := base + (move_pos - move_origin).limit_length(RADIUS) if move_id != -1 else base
	draw_circle(base, 80, Color(0.04, 0.06, 0.07, 0.35))
	draw_arc(base, 80, 0, TAU, 48, Color(1, 1, 1, 0.45), 2.0, true)
	draw_circle(knob, 36, Color(1, 1, 1, 0.45))
	var f := fire_center()
	draw_circle(f, 82, Color(0.82, 0.16, 0.1, 0.85 if firing() else 0.6))
	draw_arc(f, 82, 0, TAU, 64, Color.WHITE, 3.0, true)
	for x in [-22.0, 0.0, 22.0]:
		draw_circle(f + Vector2(x, -20), 8, Color.WHITE)
		draw_rect(Rect2(f + Vector2(x - 8, -20), Vector2(16, 30)), Color.WHITE)
	draw_string(ThemeDB.fallback_font, f + Vector2(-82, 45), "TIR", HORIZONTAL_ALIGNMENT_CENTER, 164, 24)
	var active := {"aim": player.aiming, "crouch": player.crouching, "sprint": player.sprinting}
	for id in buttons():
		_button(id, buttons()[id], active.get(id, false))
	if message_time > 0.0:
		_text(message, c.y - 140, 48, GOLD)
	if state == "pause":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
		_text("PAUSE", c.y, 72, GOLD)
		_text("Touche pour reprendre", c.y + 60, 28)
