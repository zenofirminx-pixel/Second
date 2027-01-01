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
	return Vector2(size.x - 190, size.y - 180)

func reload_center() -> Vector2:
	return Vector2(size.x - 390, size.y - 100)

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
	if state != "play":
		var tap: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed)
		# Évite de relancer par accident juste après la mort.
		if tap and (state == "menu" or idle_time > 1.2):
			game.start()
		return
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if event.pressed:
			if p.distance_to(fire_center()) < 110 and fire_id == -1:
				fire_id = event.index
			elif p.distance_to(reload_center()) < 80:
				game.player.reload()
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
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse_fire = event.pressed
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		game.player.look(event.relative)
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_R:
		game.player.reload()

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

func _draw() -> void:
	var c := size / 2
	if state != "play":
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.65))
		_text("SECOND WARS", c.y - 130, 96, Color(1.0, 0.78, 0.25))
		if state == "over":
			_text("Tu es tombé à la vague %d" % game.wave, c.y - 40, 40)
			_text("Score : %d    Record : %d" % [game.score, game.best], c.y + 20, 34)
			_text("Touche l'écran pour rejouer", c.y + 130, 38, Color(0.5, 0.85, 1.0))
		else:
			_text("Gauche : se déplacer    Droite : viser    Bouton rouge : tirer", c.y - 20, 30)
			_text("Vise la tête. Abrite-toi pour récupérer ta vie.", c.y + 30, 30)
			_text("Touche l'écran pour commencer", c.y + 130, 38, Color(0.5, 0.85, 1.0))
		return
	var player = game.player
	if hurt_alpha > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.0, 0.0, hurt_alpha))
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + d * 7, c + d * 19, Color.WHITE, 3)
	if marker_time > 0.0:
		var col := Color(1, 0.25, 0.2) if marker_head else Color.WHITE
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(c + d * 12, c + d * 28, col, 4)
	# Joystick
	var base := move_origin if move_id != -1 else Vector2(190, size.y - 180)
	var knob := base + (move_pos - move_origin).limit_length(RADIUS) if move_id != -1 else base
	draw_circle(base, RADIUS, Color(1, 1, 1, 0.12))
	draw_circle(knob, 45, Color(1, 1, 1, 0.35))
	# Boutons
	draw_circle(fire_center(), 90, Color(0.9, 0.15, 0.1, 0.75 if firing() else 0.45))
	_label("TIR", fire_center() + Vector2(-30, 12), 34)
	draw_circle(reload_center(), 62, Color(0.1, 0.4, 0.9, 0.5))
	_label("RECH.", reload_center() + Vector2(-43, 9), 28)
	# Vie, munitions, score
	draw_rect(Rect2(40, 30, 300, 26), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(43, 33, 294 * player.health / 100.0, 20), Color(0.2, 0.85, 0.35) if player.health > 35 else Color(0.95, 0.25, 0.2))
	var ammo_text := "Rechargement..." if player.reload_left > 0.0 else "%d / %d" % [player.ammo, player.reserve]
	_label(ammo_text, Vector2(40, 100), 38)
	_label("Vague %d    Score %d    Ennemis %d" % [game.wave, game.score, game.alive_count], Vector2(size.x - 520, 55), 30)
	if message_time > 0.0:
		_text(message, c.y - 140, 52, Color(1.0, 0.78, 0.25))
