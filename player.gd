extends CharacterBody3D

signal changed
signal died

const SPEED := 5.5
const WEAPONS := [
	{"name": "FUSIL M4", "mag": 30, "delay": 0.13, "reload": 1.6, "dmg": 34.0, "spread": 0.014, "fov": 50.0},
	{"name": "SNIPER", "mag": 5, "delay": 1.1, "reload": 2.4, "dmg": 100.0, "spread": 0.04, "fov": 22.0}]
const GRAVITY := 18.0

var game
var camera: Camera3D
var gun: Node3D
var flash: MeshInstance3D
var health := 100.0
var ammo := 30
var reserve := 120
var weapon := 0
var stored := [5, 20]
var grenade_count := 3
var aiming := false
var crouching := false
var sprinting := false
var cs_shape: CapsuleShape3D
var cooldown := 0.0
var reload_left := 0.0
var since_hit := 10.0
var pitch := 0.0
var alive := true
var model: Node3D
var skel: Skeleton3D
var bones := {}
var base := {}
var eye := 1.6
var step := 0.0
var recoil := 0.0
var bent := 0.0
const FOOT_HEIGHT := 0.13
var in_cover := false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4 | 8
	var cs := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	cs.shape = capsule
	cs_shape = capsule
	cs.position.y = 0.9
	add_child(cs)
	camera = Camera3D.new()
	camera.fov = 75
	camera.near = 0.05
	add_child(camera)
	_build_model()
	gun = Node3D.new()
	add_child(gun)
	_build_gun()
	flash = Util.box(gun, Vector3(0.1, 0.1, 0.1), Vector3(0, 0.02, -0.72), Color(1.0, 0.85, 0.3), true)
	flash.visible = false

func _build_gun() -> void:
	for c in gun.get_children():
		if c != flash:
			c.queue_free()
	var metal := Color(0.12, 0.13, 0.14)
	var tan := Color(0.36, 0.3, 0.2) if weapon == 0 else Color(0.2, 0.26, 0.17)
	Util.box(gun, Vector3(0.075, 0.11, 0.32), Vector3.ZERO, metal)
	Util.box(gun, Vector3(0.085, 0.085, 0.22), Vector3(0, 0, -0.26), tan)
	Util.cyl(gun, 0.018, 0.32 if weapon == 0 else 0.48, Vector3(0, 0.015, -0.5), metal, Vector3(90, 0, 0))
	Util.box(gun, Vector3(0.055, 0.19, 0.085), Vector3(0, -0.13, -0.07), metal).rotation.x = 0.25
	Util.box(gun, Vector3(0.05, 0.14, 0.065), Vector3(0, -0.11, 0.1), tan).rotation.x = -0.35
	Util.box(gun, Vector3(0.065, 0.1, 0.22), Vector3(0, -0.025, 0.26), tan)
	if weapon == 0:
		Util.box(gun, Vector3(0.015, 0.05, 0.02), Vector3(0, 0.08, -0.33), metal)
		Util.box(gun, Vector3(0.05, 0.045, 0.06), Vector3(0, 0.075, 0.08), metal)
	else:
		Util.cyl(gun, 0.035, 0.26, Vector3(0, 0.11, -0.02), metal, Vector3(90, 0, 0))

func _build_model() -> void:
	model = load("res://joueur.glb").instantiate()
	model.rotation.y = PI
	add_child(model)
	var ap: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	for a in ap.get_animation_list():
		if "mixamo" in a:
			ap.play(a)
			ap.seek(0.0, true)
			ap.stop(true)
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in skel.get_bone_count():
		for n in ["LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "RightHand"]:
			if skel.get_bone_name(i).ends_with(n):
				bones[n] = i
				base[n] = skel.get_bone_pose_rotation(i)

func _bend(bone: String, angle: float) -> void:
	skel.set_bone_pose_rotation(bones[bone], base[bone] * Quaternion(Vector3.RIGHT, angle))

# Jambes animées par le code (le fichier ne contient pas de marche), caméra et fusil.
func _pose(delta: float) -> void:
	var pace := Vector2(velocity.x, velocity.z).length()
	step += delta * pace * 1.9
	var amp := minf(pace / 5.5, 1.3) * 0.55
	var target := 1.0 if crouching or not is_on_floor() else 0.0
	bent = move_toward(bent, target, 6.0 * delta)
	var side := 0
	for n in ["Left", "Right"]:
		var swing := sin(step + side * PI) * amp
		# Cuisse vers l'avant (+), genou replié vers l'arrière (-).
		var thigh := swing + bent * 0.95
		var knee := -maxf(0.0, cos(step + side * PI)) * amp * 1.4 - bent * 1.75
		_bend(n + "UpLeg", thigh)
		_bend(n + "Leg", knee)
		# Le pied compense pour rester à plat.
		_bend(n + "Foot", -(thigh + knee))
		side += 1
	# Le corps descend jusqu'à ce que le pied le plus bas touche le sol.
	var drop := 0.0
	if is_on_floor():
		var low := INF
		for n in ["LeftFoot", "RightFoot"]:
			var foot: Vector3 = skel.global_transform * skel.get_bone_global_pose(bones[n]).origin
			low = minf(low, foot.y - model.global_position.y)
		drop = FOOT_HEIGHT - low
	model.position.y = drop
	var scope := aiming and weapon == 1
	eye = lerpf(eye, 1.15 if crouching else 1.6, 10.0 * delta)
	var pivot := global_position + Vector3(0, eye, 0)
	var view := global_transform.basis * Basis(Vector3.RIGHT, pitch)
	var want := pivot
	if not scope:
		want += view * (Vector3(0.55, 0.2, 1.4) if aiming else Vector3(0.65, 0.3, 2.4))
		var q := PhysicsRayQueryParameters3D.create(pivot, want, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			want = hit.position.lerp(pivot, 0.1)
	camera.global_position = want
	model.visible = not scope
	gun.visible = not scope
	recoil = lerpf(recoil, 0.0, 12.0 * delta)
	var aim := view * Basis(Vector3.RIGHT, -0.6 if reload_left > 0.0 else 0.0)
	var hand: Vector3 = (skel.global_transform * skel.get_bone_global_pose(bones["RightHand"])).origin
	gun.global_transform = Transform3D(aim, hand - aim * Vector3(0, -0.11, 0.1 - recoil))

func resupply() -> void:
	reserve = mini(reserve + (60 if weapon == 0 else 10), 180 if weapon == 0 else 30)
	grenade_count = mini(grenade_count + 1, 5)
	changed.emit()

func switch_weapon() -> void:
	if not alive:
		return
	var keep := [ammo, reserve]
	ammo = stored[0]
	reserve = stored[1]
	stored = keep
	weapon = 1 - weapon
	reload_left = 0.0
	cooldown = 0.4
	aiming = false
	_build_gun()

func jump() -> void:
	if alive and is_on_floor():
		crouching = false
		velocity.y = 6.5

func grenade() -> void:
	if alive and grenade_count > 0:
		grenade_count -= 1
		var f := -camera.global_transform.basis.z
		game.throw_grenade(global_position + Vector3(0, eye, 0) + f * 0.6, f * 13.0 + Vector3(0, 3.5, 0))

func look(delta_px: Vector2) -> void:
	if not alive:
		return
	rotate_y(-delta_px.x * 0.0045 * camera.fov / 75.0)
	pitch = clampf(pitch - delta_px.y * 0.0045 * camera.fov / 75.0, -1.3, 1.3)
	camera.rotation.x = pitch

func reload() -> void:
	if alive and reload_left <= 0.0 and ammo < WEAPONS[weapon].mag and reserve > 0:
		reload_left = WEAPONS[weapon].reload
		game.sfx.play("reload")
		changed.emit()

func _physics_process(delta: float) -> void:
	if not alive or game.driving:
		return
	if game.talking:
		_pose(delta)
		return
	var move: Vector2 = game.hud.move_vector()
	if in_cover:
		if move.length() > 0.4:
			in_cover = false
			crouching = false
		else:
			# On se relève seulement pour viser ou tirer.
			crouching = not (aiming or game.hud.firing())
	var dir := transform.basis * Vector3(move.x, 0, move.y)
	var speed := SPEED
	if crouching:
		speed = 2.8
	elif sprinting and not aiming and not game.hud.firing():
		speed = 8.2
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	cs_shape.height = 1.2 if crouching else 1.8
	get_child(0).position.y = cs_shape.height / 2.0
	camera.fov = lerpf(camera.fov, WEAPONS[weapon].fov if aiming else 75.0, 12.0 * delta)
	move_and_slide()
	_pose(delta)

	cooldown -= delta
	since_hit += delta
	if since_hit > 5.0 and health < 100.0:
		health = minf(100.0, health + 12.0 * delta)
		changed.emit()
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			var n := mini(WEAPONS[weapon].mag - ammo, reserve)
			ammo += n
			reserve -= n
			changed.emit()
	elif game.hud.firing() and cooldown <= 0.0:
		_shoot()
	if cooldown < WEAPONS[weapon].delay - 0.04:
		flash.visible = false

func _shoot() -> void:
	if ammo <= 0:
		reload()
		return
	ammo -= 1
	cooldown = WEAPONS[weapon].delay
	flash.visible = true
	recoil = 0.07
	game.sfx.play("shot" if weapon == 0 else "sniper", -4.0)
	var forward := -camera.global_transform.basis.z
	# Le tir part à hauteur du joueur, pour ne rien toucher entre lui et la caméra.
	var from := camera.global_position + forward * camera.global_position.distance_to(global_position + Vector3(0, eye, 0))
	var spread: Vector3 = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * WEAPONS[weapon].spread * (0.2 if aiming else 1.0)
	var to: Vector3 = from + (forward + spread).normalized() * 100.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 4)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result:
		var target = result.collider
		if target.has_method("damage"):
			var head: bool = result.position.y - target.global_position.y > 1.5
			target.damage(100.0 if head else WEAPONS[weapon].dmg)
			game.hud.hit_marker(head)
			game.sfx.play("hit", -4.0)
		else:
			game.spark(result.position)
	if ammo == 0:
		reload()
	changed.emit()

# Obstacle le plus proche à hauteur de genou.
func find_cover() -> Dictionary:
	var from := global_position + Vector3(0, 0.5, 0)
	var best := {}
	for i in 16:
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16.0) * 2.5, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit and (best.is_empty() or from.distance_to(hit.position) < from.distance_to(best.position)):
			best = hit
	return best

func toggle_cover() -> void:
	var hit := find_cover()
	if in_cover or hit.is_empty():
		in_cover = false
		crouching = false
		return
	var spot: Vector3 = hit.position + hit.normal * 0.55
	global_position = Vector3(spot.x, global_position.y, spot.z)
	in_cover = true
	crouching = true

func damage(amount: float) -> void:
	if not alive:
		return
	if game.driving:
		amount *= 0.12 # blindage
	health = maxf(0.0, health - amount * (0.6 if crouching else 1.0))
	since_hit = 0.0
	game.sfx.play("hurt")
	game.hud.hurt()
	changed.emit()
	if health <= 0.0:
		alive = false
		if game.driving:
			game.toggle_tank()
		model.rotation.x = PI / 2
		gun.visible = false
		died.emit()
