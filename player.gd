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

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | 4
	var cs := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	cs.shape = capsule
	cs_shape = capsule
	cs.position.y = 0.9
	add_child(cs)
	camera = Camera3D.new()
	camera.position.y = 1.6
	camera.fov = 75
	camera.near = 0.05
	add_child(camera)
	gun = Node3D.new()
	gun.position = Vector3(0.28, -0.3, -0.68)
	camera.add_child(gun)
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
	# Mains et avant-bras.
	for p in [Vector3(-0.03, -0.08, -0.24), Vector3(0.03, -0.12, 0.12)]:
		Util.capsule(gun, 0.042, 0.13, p, Color(0.1, 0.1, 0.09), Vector3(0, 0, 90))
		Util.capsule(gun, 0.05, 0.36, p + Vector3(signf(p.x) * 0.1, -0.12, 0.17), Color(0.27, 0.3, 0.2), Vector3(50, signf(p.x) * 25, 0))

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
		game.throw_grenade(camera.global_position + f * 0.4, f * 13.0 + Vector3(0, 3.5, 0))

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
	if not alive:
		return
	var move: Vector2 = game.hud.move_vector()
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
	camera.position.y = lerpf(camera.position.y, 1.05 if crouching else 1.6, 10.0 * delta)
	cs_shape.height = 1.2 if crouching else 1.8
	get_child(0).position.y = cs_shape.height / 2.0
	camera.fov = lerpf(camera.fov, WEAPONS[weapon].fov if aiming else 75.0, 12.0 * delta)
	gun.position.x = lerpf(gun.position.x, 0.0 if aiming else 0.24, 12.0 * delta)
	gun.position.y = lerpf(gun.position.y, -0.13 if aiming else -0.25, 12.0 * delta)
	gun.visible = not (aiming and weapon == 1)
	move_and_slide()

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
	gun.position.z = lerpf(gun.position.z, -0.68, 12.0 * delta)
	gun.rotation.x = lerpf(gun.rotation.x, -0.6 if reload_left > 0.0 else 0.0, 10.0 * delta)
	if cooldown < WEAPONS[weapon].delay - 0.04:
		flash.visible = false

func _shoot() -> void:
	if ammo <= 0:
		reload()
		return
	ammo -= 1
	cooldown = WEAPONS[weapon].delay
	flash.visible = true
	gun.position.z = -0.62
	game.sfx.play("shot", -6.0)
	var from := camera.global_position
	var forward := -camera.global_transform.basis.z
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

func damage(amount: float) -> void:
	if not alive:
		return
	health = maxf(0.0, health - amount * (0.6 if crouching else 1.0))
	since_hit = 0.0
	game.sfx.play("hurt")
	game.hud.hurt()
	changed.emit()
	if health <= 0.0:
		alive = false
		died.emit()
