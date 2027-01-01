extends Node3D

const PlayerScript := preload("res://player.gd")
const EnemyScript := preload("res://enemy.gd")
const HudScript := preload("res://hud.gd")
const SfxScript := preload("res://sfx.gd")
const CityScene := preload("res://models/urban-war-block.glb")
const TankScript := preload("res://tank.gd")
const DialogueScript := preload("res://dialogue.gd")
const BARKS := ["Rends-toi !", "Ce territoire est à nous !", "Tu es seule, abandonne !", "Elle est là, encerclez-la !", "Pose ton arme !"]
const HALF := 42.0
const SPAWNS := [
	Vector3(-36, 0, -3), Vector3(26, 0, 2), Vector3(0, 0, -36), Vector3(0, 0, 36),
	Vector3(-20, 0, 2), Vector3(20, 0, -2), Vector3(0, 0, -23), Vector3(0, 0, 17)]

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
var tank
var driving := false
var talking := false
var bark_timer := 6.0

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
	_build_sky()
	var city: Node3D = CityScene.instantiate()
	# Le modèle place la rue à 1,2 m de haut : on la ramène à y = 0.
	city.position.y = -1.2
	add_child(city)
	tank = TankScript.new()
	tank.game = self
	add_child(tank)
	tank.setup(city.find_children("Battle_Tank*", "MeshInstance3D", true, false)[0])
	for node in city.find_children("*", "MeshInstance3D", true, false):
		_add_city_collision(node)
	# Sol plat (rue à y = 0) et limites invisibles de la zone de combat.
	_solid(Vector3(200, 1, 200), Vector3(0, -0.5, 0), false)
	for s in [-1, 1]:
		_solid(Vector3(HALF * 2, 8, 1), Vector3(0, 4, s * HALF))
		_solid(Vector3(1, 8, HALF * 2), Vector3(s * HALF, 4, 0))

func _build_sky() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.008
	noise.fractal_octaves = 5
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.55, 0.88])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.5)])
	var clouds := NoiseTexture2D.new()
	clouds.width = 1024
	clouds.height = 512
	clouds.seamless = true
	clouds.noise = noise
	clouds.color_ramp = ramp

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.42, 0.72)
	sky_mat.sky_horizon_color = Color(0.74, 0.76, 0.78)
	sky_mat.ground_horizon_color = Color(0.6, 0.55, 0.47)
	sky_mat.sky_cover = clouds
	sky_mat.sun_angle_max = 12.0
	sky_mat.sun_curve = 0.08

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky_mat
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.68, 0.72, 0.8)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.69, 0.68)
	env.fog_density = 0.005
	env.fog_sky_affect = 0.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 145, 0)
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	# Donne une taille au disque du soleil dans le ciel.
	sun.light_angular_distance = 5.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

func _add_city_collision(mesh: MeshInstance3D) -> void:
	var label := String(mesh.name)
	# Le sol a sa propre collision plate ; cratères et débris restent franchissables.
	for prefix in ["Ground", "Shell_Crater", "Debris", "Tank_Sandbags"]:
		if label.begins_with(prefix):
			return
	mesh.create_trimesh_collision()
	var box: AABB = mesh.global_transform * mesh.get_aabb()
	if box.size.y > 0.7 and not label.begins_with("Street_Lamp") and not label.begins_with("Dead_Tree"):
		obstacles.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z))

func _solid(size: Vector3, pos: Vector3, on_map := true) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	Util.collider(body, size, Vector3.ZERO)
	add_child(body)
	if on_map:
		obstacles.append(Rect2(pos.x - size.x / 2, pos.z - size.z / 2, size.x, size.z))

func _spawn_player() -> void:
	player = PlayerScript.new()
	player.game = self
	player.position = Vector3(0, 0.1, 6)
	actors.add_child(player)
	player.camera.make_current()
	# Évite le scintillement du sol au loin.
	player.camera.near = 0.1
	player.camera.far = 300.0
	player.died.connect(_game_over)

func start() -> void:
	for child in actors.get_children():
		actors.remove_child(child)
		child.queue_free()
	driving = false
	tank.park()
	_spawn_player()
	wave = 0
	score = 0
	alive_count = 0
	wave_pause = 1.5
	grenades.clear()
	set_paused(false)
	hud.release_all()
	_start_dialogue()

func _process(delta: float) -> void:
	if hud.state != "play":
		return
	_update_grenades(delta)
	_bark(delta)
	if alive_count == 0:
		wave_pause -= delta
		if wave_pause <= 0.0:
			_next_wave()

func _start_dialogue() -> void:
	talking = true
	hud.state = "talk"
	wave = 1
	for x in [-2.5, 0.0, 2.5]:
		_spawn_enemy(Vector3(x, 0.1, -2.0 + absf(x) * 0.4)).rotation.y = PI
	alive_count = 3
	var dialogue := DialogueScript.new()
	dialogue.finished.connect(_open_fire)
	hud.get_parent().add_child(dialogue)

func _open_fire() -> void:
	talking = false
	hud.release_all()
	hud.state = "play"
	hud.announce("Feu !")
	sfx.play("shot")
	player.flash.visible = true
	for a in actors.get_children():
		if a != player:
			a.damage(40.0)
			break

func _spawn_enemy(pos: Vector3):
	var enemy := EnemyScript.new()
	enemy.game = self
	enemy.position = pos
	enemy.speed = minf(2.4 + wave * 0.15, 4.2)
	enemy.power = minf(5.0 + wave, 13.0)
	enemy.died.connect(_enemy_died)
	actors.add_child(enemy)
	return enemy

func _bark(delta: float) -> void:
	bark_timer -= delta
	if bark_timer > 0.0:
		return
	bark_timer = randf_range(5.0, 10.0)
	var near := actors.get_children().filter(func(a): return a != player and a.has_method("damage") and not a.dead and a.position.distance_to(player.position) < 30.0)
	if near.is_empty():
		return
	var label := Label3D.new()
	label.text = BARKS.pick_random()
	label.position = Vector3(0, 2.3, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 56
	label.outline_size = 14
	label.pixel_size = 0.006
	near.pick_random().add_child(label)
	get_tree().create_timer(2.5).timeout.connect(func(): if is_instance_valid(label): label.queue_free())

func can_enter_tank() -> bool:
	return not driving and player.position.distance_to(tank.position) < 9.0

func toggle_tank() -> void:
	if driving:
		driving = false
		player.position = tank.position + tank.global_transform.basis.x * 3.2 + Vector3(0, 0.1, 0)
		player.camera.make_current()
	elif can_enter_tank():
		driving = true
		player.in_cover = false
		player.aiming = false
		tank.camera.make_current()
	player.visible = not driving
	player.collision_layer = 0 if driving else 2
	player.collision_mask = 0 if driving else 1 | 4 | 8

func explode(pos: Vector3) -> void:
	for a in actors.get_children():
		if a != player and a.has_method("damage") and a.position.distance_to(pos) < 6.0:
			a.damage(160.0 - a.position.distance_to(pos) * 18.0)
	for i in 24:
		spark(pos + Vector3(randf_range(-1.6, 1.6), randf_range(0, 1.8), randf_range(-1.6, 1.6)))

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
		_spawn_enemy(points[i % 5] + Vector3(randf_range(-1.5, 1.5), 0.1, randf_range(-1.5, 1.5)))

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
			explode(n.position)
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
