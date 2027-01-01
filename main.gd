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
var obstacles: Array[Rect2] = []
var grenades := []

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
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.42, 0.62)
	sky_mat.sky_horizon_color = Color(0.72, 0.74, 0.74)
	sky_mat.ground_horizon_color = Color(0.5, 0.44, 0.36)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.7, 0.76)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.65, 0.66)
	env.fog_density = 0.012
	env.fog_sky_affect = 0.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.1
	sun.shadow_enabled = false
	add_child(sun)
	var wall := Util.noisy(Color(0.5, 0.43, 0.34))
	var crate := Util.noisy(Color(0.46, 0.33, 0.17), 0.7)
	var concrete := Util.noisy(Color(0.6, 0.58, 0.54), 0.35)
	_solid(Vector3(HALF * 2, 1, HALF * 2), Vector3(0, -0.5, 0), Util.noisy(Color(0.43, 0.36, 0.25), 0.12, 0.6), false)
	for s in [-1, 1]:
		_solid(Vector3(HALF * 2, 4, 1), Vector3(0, 2, s * HALF), wall)
		_solid(Vector3(1, 4, HALF * 2), Vector3(s * HALF, 2, 0), wall)
		_solid(Vector3(7, 2.6, 0.8), Vector3(s * 8, 1.3, s * 7), concrete)
		_solid(Vector3(0.8, 2.6, 7), Vector3(s * 9, 1.3, -s * 8), concrete)
		_solid(Vector3(2, 2, 2), Vector3(s * 3.5, 1, -s * 2), crate)
		_solid(Vector3(1.2, 1.2, 1.2), Vector3(s * 3.5, 0.6, -s * 3.9), crate)
		_solid(Vector3(2, 2, 2), Vector3(s * 16, 1, s * 14), crate)
		_sandbags(Vector3(0, 0, s * 11), true)
		_sandbags(Vector3(s * 14, 0, 0), false)
		for p in [Vector3(s * 12, 0, s * 15), Vector3(s * 13, 0, s * 15.4), Vector3(-s * 17, 0, s * 5)]:
			_solid(Vector3(0.8, 1.2, 0.8), p + Vector3(0, 0.6, 0), null)
			Util.cyl(self, 0.4, 1.2, p + Vector3(0, 0.6, 0), Color(0.22, 0.28, 0.18) if s > 0 else Color(0.42, 0.2, 0.12))
		# Bâtiments en ruine hors de l'arène (décor).
		for i in 6:
			var h := 6.0 + (i * 7 % 5) * 1.6
			Util.box(self, Vector3(6, h, 5), Vector3(-20 + i * 8, h / 2, s * 27), Color(0.36, 0.33, 0.3))
			Util.box(self, Vector3(5, h, 6), Vector3(s * 27, h / 2, -20 + i * 8), Color(0.4, 0.35, 0.3))

func _sandbags(center: Vector3, along_x: bool) -> void:
	_solid(Vector3(4, 1.1, 0.8) if along_x else Vector3(0.8, 1.1, 4), center + Vector3(0, 0.55, 0), null)
	for row in 3:
		for i in 5 - row % 2:
			var o := -1.6 + i * 0.8 + (row % 2) * 0.4
			Util.capsule(self, 0.22, 0.86, center + Vector3(o if along_x else 0.0, 0.2 + row * 0.36, 0.0 if along_x else o),
				Color(0.55, 0.47, 0.31).darkened((i + row) % 3 * 0.08), Vector3(0, 0, 90) if along_x else Vector3(90, 0, 0))

func _solid(size: Vector3, pos: Vector3, mat: Material, on_map := true) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	Util.collider(body, size, Vector3.ZERO)
	if mat:
		Util.box(body, size, Vector3.ZERO, Color.WHITE).mesh.material = mat
	add_child(body)
	if on_map:
		obstacles.append(Rect2(pos.x - size.x / 2, pos.z - size.z / 2, size.x, size.z))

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
	grenades.clear()
	set_paused(false)
	hud.release_all()
	hud.state = "play"
	hud.announce("Prépare-toi !")

func _process(delta: float) -> void:
	if hud.state != "play":
		return
	_update_grenades(delta)
	if alive_count == 0:
		wave_pause -= delta
		if wave_pause <= 0.0:
			_next_wave()

func _next_wave() -> void:
	wave += 1
	if wave > 1:
		player.resupply()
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

func set_paused(on: bool) -> void:
	actors.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT

func throw_grenade(from: Vector3, vel: Vector3) -> void:
	var m := SphereMesh.new()
	m.radius = 0.1
	m.height = 0.22
	grenades.append({"node": Util.part(actors, m, from, Color(0.15, 0.2, 0.1)), "vel": vel, "time": 1.6})

func _update_grenades(delta: float) -> void:
	for g in grenades.duplicate():
		var n: Node3D = g.node
		g.vel.y -= 14.0 * delta
		var next: Vector3 = n.position + g.vel * delta
		var q := PhysicsRayQueryParameters3D.create(n.position, next, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			g.vel = g.vel.bounce(hit.normal) * 0.4
		else:
			n.position = next
		g.time -= delta
		if g.time <= 0.0:
			for a in actors.get_children():
				if a != player and a.has_method("damage") and a.position.distance_to(n.position) < 6.0:
					a.damage(160.0 - a.position.distance_to(n.position) * 18.0)
			for i in 24:
				spark(n.position + Vector3(randf_range(-1.6, 1.6), randf_range(0, 1.8), randf_range(-1.6, 1.6)))
			sfx.play("boom", 2.0)
			grenades.erase(g)
			n.queue_free()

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
