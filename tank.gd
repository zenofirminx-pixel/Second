extends CharacterBody3D
# Tank pilotable : manette = avancer/tourner, TIR = obus.

var game
var camera: Camera3D
var cooldown := 0.0
var speed := 0.0

func setup(mesh: MeshInstance3D) -> void:
	collision_layer = 8
	collision_mask = 1 | 4
	Util.collider(self, Vector3(3.8, 2.4, 6.8), Vector3(0, 1.6, 0.2))
	mesh.get_parent().remove_child(mesh)
	mesh.owner = null
	mesh.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.19, 0))
	add_child(mesh)
	camera = Camera3D.new()
	camera.position = Vector3(0, 6.0, 11.0)
	camera.rotation_degrees.x = -16
	camera.far = 300.0
	add_child(camera)
	park()

func park() -> void:
	position = Vector3(32, 0, 32)
	rotation = Vector3(0, PI / 4, 0)
	speed = 0.0

func _physics_process(delta: float) -> void:
	if not game.driving or game.hud.state != "play":
		return
	var move: Vector2 = game.hud.move_vector()
	rotate_y(-move.x * 0.9 * delta)
	speed = move_toward(speed, -move.y * 7.0, 8.0 * delta)
	velocity = -global_transform.basis.z * speed
	move_and_slide()
	position.y = 0.0
	game.player.position = position
	game.player.rotation.y = rotation.y
	if absf(speed) > 2.0:
		for a in game.actors.get_children():
			if a != game.player and a.has_method("damage") and a.position.distance_to(position) < 4.0:
				a.damage(200.0)
	cooldown -= delta
	if game.hud.firing() and cooldown <= 0.0:
		_fire()

func _fire() -> void:
	cooldown = 2.0
	var forward := -global_transform.basis.z
	var from := global_position + Vector3(0, 2.6, 0) + forward * 4.0
	var query := PhysicsRayQueryParameters3D.create(from, from + forward * 100.0, 1 | 4)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	game.sfx.play("boom", 2.0)
	game.spark(from + forward * 2.5)
	game.explode(hit.position if hit else from + forward * 60.0)
