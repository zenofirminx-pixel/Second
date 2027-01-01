class_name Util

static func material(color: Color, glow := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

static func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material(color, glow)
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi

static func collider(parent: CollisionObject3D, size: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	parent.add_child(cs)
	return cs

static func noisy(color: Color, scale := 0.25, contrast := 0.45) -> StandardMaterial3D:
	var m := material(color)
	var n := FastNoiseLite.new()
	n.frequency = 0.02
	n.fractal_octaves = 5
	var ramp := Gradient.new()
	ramp.set_color(0, Color.WHITE.darkened(contrast))
	ramp.set_color(1, Color.WHITE)
	var t := NoiseTexture2D.new()
	t.seamless = true
	t.noise = n
	t.color_ramp = ramp
	m.albedo_texture = t
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	return m

static func part(parent: Node3D, mesh: PrimitiveMesh, pos: Vector3, color: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mesh.material = material(color)
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot
	parent.add_child(mi)
	return mi

static func capsule(parent: Node3D, r: float, h: float, pos: Vector3, color: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 10
	m.rings = 4
	return part(parent, m, pos, color, rot)

static func cyl(parent: Node3D, r: float, h: float, pos: Vector3, color: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 12
	return part(parent, m, pos, color, rot)
