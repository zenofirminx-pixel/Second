extends CharacterBody3D

signal changed
signal died

const SPEED := 5.5
const GRAVITY := 18.0
const MAG := 30
const FIRE_DELAY := 0.13
const RELOAD_TIME := 1.6

var game
var camera: Camera3D
var gun: Node3D
var flash: MeshInstance3D
var health := 100.0
var ammo := MAG
var reserve := 120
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
	Util.box(gun, Vector3(0.09, 0.12, 0.45), Vector3.ZERO, Color(0.13, 0.14, 0.16))
	Util.box(gun, Vector3(0.04, 0.04, 0.3), Vector3(0, 0.02, -0.34), Color(0.07, 0.07, 0.08))
	Util.box(gun, Vector3(0.07, 0.18, 0.09), Vector3(0, -0.13, 0.05), Color(0.2, 0.17, 0.12))
	flash = Util.box(gun, Vector3(0.1, 0.1, 0.1), Vector3(0, 0.02, -0.54), Color(1.0, 0.85, 0.3), true)
	flash.visible = false

func look(delta_px: Vector2) -> void:
	if not alive:
		return
	rotate_y(-delta_px.x * 0.0045)
	pitch = clampf(pitch - delta_px.y * 0.0045, -1.3, 1.3)
	camera.rotation.x = pitch

func reload() -> void:
	if alive and reload_left <= 0.0 and ammo < MAG and reserve > 0:
		reload_left = RELOAD_TIME
		game.sfx.play("reload")
		changed.emit()

func _physics_process(delta: float) -> void:
	if not alive:
		return
	var move: Vector2 = game.hud.move_vector()
	var dir := transform.basis * Vector3(move.x, 0, move.y)
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	velocity.y = velocity.y - GRAVITY * delta if not is_on_floor() else 0.0
	move_and_slide()

	cooldown -= delta
	since_hit += delta
	if since_hit > 5.0 and health < 100.0:
		health = minf(100.0, health + 12.0 * delta)
		changed.emit()
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			var n := mini(MAG - ammo, reserve)
			ammo += n
			reserve -= n
			changed.emit()
	elif game.hud.firing() and cooldown <= 0.0:
		_shoot()
	gun.position.z = lerpf(gun.position.z, -0.68, 12.0 * delta)
	gun.rotation.x = lerpf(gun.rotation.x, -0.6 if reload_left > 0.0 else 0.0, 10.0 * delta)
	if cooldown < FIRE_DELAY - 0.04:
		flash.visible = false

func _shoot() -> void:
	if ammo <= 0:
		reload()
		return
	ammo -= 1
	cooldown = FIRE_DELAY
	flash.visible = true
	gun.position.z = -0.62
	game.sfx.play("shot", -6.0)
	var from := camera.global_position
	var forward := -camera.global_transform.basis.z
	var spread := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.012
	var to := from + (forward + spread).normalized() * 100.0
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 4)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result:
		var target = result.collider
		if target.has_method("damage"):
			var head: bool = result.position.y - target.global_position.y > 1.45
			target.damage(100.0 if head else 34.0)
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
	health = maxf(0.0, health - amount)
	since_hit = 0.0
	game.sfx.play("hurt")
	game.hud.hurt()
	changed.emit()
	if health <= 0.0:
		alive = false
		died.emit()
