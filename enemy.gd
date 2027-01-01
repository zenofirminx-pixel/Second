extends CharacterBody3D

signal died

const GRAVITY := 18.0

var game
var health := 100.0
var speed := 2.6
var power := 7.0
var shoot_timer := 1.5
var strafe := 1.0
var strafe_timer := 0.0
var model: Node3D
var flash: MeshInstance3D
var agent_dir := Vector3.ZERO
var dead := false
var legs: Array[Node3D] = []
var step := 0.0

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	Util.collider(self, Vector3(0.7, 1.85, 0.5), Vector3(0, 0.925, 0))
	model = Node3D.new()
	add_child(model)
	var uniform := Color(0.34, 0.33, 0.22).darkened(randf() * 0.2)
	var dark := Color(0.13, 0.13, 0.11)
	var skin := Color(0.68, 0.48, 0.36).darkened(randf() * 0.4)
	for x in [-0.14, 0.14]:
		var leg := Node3D.new()
		leg.position = Vector3(x, 0.85, 0)
		model.add_child(leg)
		legs.append(leg)
		Util.capsule(leg, 0.11, 0.8, Vector3(0, -0.36, 0), uniform.darkened(0.2))
		Util.box(leg, Vector3(0.19, 0.16, 0.3), Vector3(0, -0.77, -0.04), dark)
	Util.capsule(model, 0.25, 0.75, Vector3(0, 1.15, 0), uniform)
	Util.box(model, Vector3(0.46, 0.4, 0.42), Vector3(0, 1.18, 0), Color(0.2, 0.22, 0.14))
	for x in [-0.13, 0.0, 0.13]:
		Util.box(model, Vector3(0.1, 0.15, 0.08), Vector3(x, 1.06, -0.24), dark)
	Util.box(model, Vector3(0.34, 0.4, 0.16), Vector3(0, 1.2, 0.28), dark)
	Util.capsule(model, 0.085, 0.5, Vector3(0.3, 1.24, -0.1), uniform, Vector3(55, 0, 0))
	Util.capsule(model, 0.085, 0.65, Vector3(-0.18, 1.2, -0.27), uniform, Vector3(75, -50, 0))
	Util.capsule(model, 0.14, 0.34, Vector3(0, 1.65, 0), skin)
	Util.capsule(model, 0.185, 0.38, Vector3(0, 1.76, 0.02), uniform.darkened(0.3), Vector3(0, 0, 90))
	Util.box(model, Vector3(0.27, 0.06, 0.03), Vector3(0, 1.68, -0.14), dark)
	Util.box(model, Vector3(0.08, 0.13, 0.5), Vector3(0.22, 1.18, -0.36), dark)
	Util.cyl(model, 0.022, 0.3, Vector3(0.22, 1.2, -0.72), dark, Vector3(90, 0, 0))
	Util.box(model, Vector3(0.06, 0.2, 0.09), Vector3(0.22, 1.04, -0.38), dark)
	flash = Util.box(model, Vector3(0.16, 0.16, 0.16), Vector3(0.22, 1.18, -0.8), Color(1.0, 0.7, 0.2), true)
	flash.visible = false
	strafe = 1.0 if randf() < 0.5 else -1.0

func _sees_player() -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0, 1.5, 0), game.player.global_position + Vector3(0, 1.3, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _physics_process(delta: float) -> void:
	if dead or not game.player.alive:
		return
	var to: Vector3 = game.player.global_position - global_position
	to.y = 0
	var dist := to.length()
	var forward := to.normalized()
	var side := Vector3(-forward.z, 0, forward.x)
	if dist > 0.1:
		rotation.y = atan2(-to.x, -to.z)
	strafe_timer -= delta
	if strafe_timer <= 0.0:
		strafe_timer = randf_range(0.8, 2.0)
		strafe = -strafe

	var visible_player := _sees_player()
	var dir := Vector3.ZERO
	if not visible_player:
		# Contourne les obstacles en glissant sur le côté.
		dir = (forward + side * strafe * (1.4 if is_on_wall() else 0.3)).normalized()
	elif dist > 12.0:
		dir = forward
	elif dist < 5.0:
		dir = -forward
	else:
		dir = side * strafe * 0.6
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y = velocity.y - GRAVITY * delta if not is_on_floor() else 0.0
	move_and_slide()
	step += delta * speed * 3.0
	for i in legs.size():
		legs[i].rotation.x = sin(step + i * PI) * 0.5

	flash.visible = false
	if visible_player and dist < 28.0:
		shoot_timer -= delta
		if shoot_timer <= 0.0:
			shoot_timer = randf_range(0.9, 1.8)
			flash.visible = true
			game.sfx.play("enemy", -8.0 - dist * 0.3)
			if randf() < clampf(0.85 - dist * 0.025, 0.2, 0.8):
				game.player.damage(power)
	else:
		shoot_timer = maxf(shoot_timer, 0.7)

func damage(amount: float) -> void:
	if dead:
		return
	health -= amount
	if health <= 0.0:
		dead = true
		collision_layer = 0
		collision_mask = 0
		flash.visible = false
		died.emit()
		var tween := create_tween()
		tween.tween_property(model, "rotation:x", PI / 2, 0.35)
		tween.tween_interval(1.5)
		tween.tween_callback(queue_free)
