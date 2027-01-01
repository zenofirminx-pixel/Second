extends CharacterBody3D

signal died

const GRAVITY := 18.0
const IDLE_SCENE := preload("res://models/idle.fbx")
const DYING_SCENE := preload("res://models/dying.fbx")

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
var anim: AnimationPlayer

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8
	Util.collider(self, Vector3(0.7, 1.85, 0.5), Vector3(0, 0.925, 0))
	model = Node3D.new()
	model.rotation.y = PI # Les modèles Mixamo regardent vers +Z.
	add_child(model)
	var soldier: Node3D = IDLE_SCENE.instantiate()
	model.add_child(soldier)
	anim = soldier.find_child("AnimationPlayer", true, false)
	var lib := AnimationLibrary.new()
	var idle: Animation = anim.get_animation("mixamo_com").duplicate()
	idle.loop_mode = Animation.LOOP_LINEAR
	lib.add_animation("idle", idle)
	var dying_scene: Node = DYING_SCENE.instantiate()
	lib.add_animation("die", dying_scene.find_child("AnimationPlayer", true, false).get_animation("mixamo_com"))
	dying_scene.free()
	anim.add_animation_library("s", lib)
	anim.play("s/idle")
	anim.advance(randf() * idle.length)
	_attach_rifle(soldier.find_child("Skeleton3D", true, false))
	flash = Util.box(model, Vector3(0.16, 0.16, 0.16), Vector3(0.11, 1.46, 0.78), Color(1.0, 0.7, 0.2), true)
	flash.visible = false
	strafe = 1.0 if randf() < 0.5 else -1.0

func _sees_player() -> bool:
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0, 1.5, 0), game.player.global_position + Vector3(0, 0.6 if game.player.in_cover and game.player.crouching else 1.3, 0), 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _physics_process(delta: float) -> void:
	if dead or not game.player.alive or game.talking:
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
		anim.play("s/die", 0.15, 1.8)
		var tween := create_tween()
		tween.tween_interval(3.2)
		tween.tween_callback(queue_free)


# Fusil accroché à la main droite, orienté vers la main gauche.
func _attach_rifle(skeleton: Skeleton3D) -> void:
	var hold := BoneAttachment3D.new()
	hold.bone_name = "mixamorig_RightHand"
	skeleton.add_child(hold)
	var right := skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_RightHand"))
	var left := skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_LeftHand"))
	var aim := (left.origin - right.origin).normalized()
	var gun := Node3D.new()
	hold.add_child(gun)
	gun.transform = right.affine_inverse() * Transform3D(Basis.looking_at(aim), right.origin)
	var dark := Color(0.08, 0.08, 0.08)
	Util.box(gun, Vector3(0.06, 0.11, 0.5), Vector3(0, 0.05, -0.12), dark)
	Util.cyl(gun, 0.018, 0.34, Vector3(0, 0.06, -0.52), dark, Vector3(90, 0, 0))
	Util.box(gun, Vector3(0.045, 0.18, 0.08), Vector3(0, -0.07, -0.16), dark)
