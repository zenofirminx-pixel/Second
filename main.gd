extends Node3D

const PlayerScript := preload("res://player.gd")
const EnemyScript := preload("res://enemy.gd")
const HudScript := preload("res://hud.gd")
const SfxScript := preload("res://sfx.gd")
const HALF := 22.0
const SPAWNS := [
	Vector3(-19, 0, -19), Vector3(0, 0, -19), Vector3(19, 0, -19), Vector3(-19, 0, 0),
	Vector3(19, 0, 0), Vector3(-19, 0, 19), Vector3(0, 0, 19), Vector3(19, 0, 19)]

var player
var hud
var sfx
var actors: Node3D
var wave := 0
var score := 0
var best := 0
var alive_count := 0
var wave_pause := 0.0

func _ready() -> void:
	_build_world()
	sfx = SfxScript.new()
	add_child(sfx)
	actors = Node3D.new()
	add_child(actors)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = HudScript.new()
	hud.game = self
	layer.add_child(hud)
	var config := ConfigFile.new()
	if config.load("user://score.cfg") == OK:
		best = config.get_value("score", "best", 0)
	_spawn_player()

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.8)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.light_energy = 0.9
	add_child(sun)
	var wall := Color(0.4, 0.37, 0.32)
	var crate := Color(0.5, 0.36, 0.18)
	var concrete := Color(0.52, 0.52, 0.5)
	_solid(Vector3(HALF * 2, 1, HALF * 2), Vector3(0, -0.5, 0), Color(0.34, 0.31, 0.23))
	for s in [-1, 1]:
		_solid(Vector3(HALF * 2, 4, 1), Vector3(0, 2, s * HALF), wall)
		_solid(Vector3(1, 4, HALF * 2), Vector3(s * HALF, 2, 0), wall)
		_solid(Vector3(7, 2.6, 0.8), Vector3(s * 8, 1.3, s * 7), concrete)
		_solid(Vector3(0.8, 2.6, 7), Vector3(s * 9, 1.3, -s * 8), concrete)
		_solid(Vector3(4, 1.1, 0.8), Vector3(0, 0.55, s * 11), concrete)
		_solid(Vector3(0.8, 1.1, 4), Vector3(s * 14, 0.55, 0), concrete)
		_solid(Vector3(2, 2, 2), Vector3(s * 3.5, 1, -s * 2), crate)
		_solid(Vector3(1.2, 1.2, 1.2), Vector3(s * 3.5, 0.6, -s * 3.9), crate)
		_solid(Vector3(2, 2, 2), Vector3(s * 16, 1, s * 14), crate)

func _solid(size: Vector3, pos: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	Util.collider(body, size, Vector3.ZERO)
	Util.box(body, size, Vector3.ZERO, color)
	add_child(body)

func _spawn_player() -> void:
	player = PlayerScript.new()
	player.game = self
	player.position = Vector3(0, 0.1, 6)
	actors.add_child(player)
	player.camera.make_current()
	player.died.connect(_game_over)

func start() -> void:
	for child in actors.get_children():
		actors.remove_child(child)
		child.queue_free()
	_spawn_player()
	wave = 0
	score = 0
	alive_count = 0
	wave_pause = 1.5
	hud.release_all()
	hud.state = "play"
	hud.announce("Prépare-toi !")

func _process(delta: float) -> void:
	if hud.state == "play" and alive_count == 0:
		wave_pause -= delta
		if wave_pause <= 0.0:
			_next_wave()

func _next_wave() -> void:
	wave += 1
	if wave > 1:
		player.reserve = mini(player.reserve + 60, 180)
	hud.announce("Vague %d" % wave)
	var points := SPAWNS.duplicate()
	points.sort_custom(func(a, b): return a.distance_to(player.position) > b.distance_to(player.position))
	var count := mini(2 + wave, 10)
	alive_count = count
	for i in count:
		var enemy := EnemyScript.new()
		enemy.game = self
		enemy.position = points[i % 5] + Vector3(randf_range(-1.5, 1.5), 0.1, randf_range(-1.5, 1.5))
		enemy.speed = minf(2.4 + wave * 0.15, 4.2)
		enemy.power = minf(5.0 + wave, 13.0)
		enemy.died.connect(_enemy_died)
		actors.add_child(enemy)

func _enemy_died() -> void:
	alive_count -= 1
	score += 100
	if alive_count == 0:
		wave_pause = 3.0
		hud.announce("Vague terminée !")

func spark(pos: Vector3) -> void:
	var s := Util.box(actors, Vector3(0.12, 0.12, 0.12), pos, Color(1.0, 0.8, 0.35), true)
	get_tree().create_timer(0.08).timeout.connect(func(): if is_instance_valid(s): s.queue_free())

func _game_over() -> void:
	hud.release_all()
	hud.state = "over"
	if score > best:
		best = score
		var config := ConfigFile.new()
		config.set_value("score", "best", best)
		config.save("user://score.cfg")
