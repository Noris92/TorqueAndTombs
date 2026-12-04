extends RefCounted
## Helpers that turn imported models into the pieces the builders need.
## Every vehicle and turret pack models its front toward +Z; the game faces -Z, hence the half turn.

const TURN := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))
const DERIVED := "res://assets/derived/"


## [{"name", "mesh", "xform"}] for every mesh in an imported scene, in the scene root's space.
static func parts(path: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var root := (load(path) as PackedScene).instantiate() as Node3D
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var xform := Transform3D.IDENTITY
		var step: Node = node
		while step != root:
			xform = (step as Node3D).transform * xform
			step = step.get_parent()
		result.append({"name": String(node.name), "mesh": (node as MeshInstance3D).mesh, "xform": root.transform * xform})
	root.free()
	return result


static func bounds(list: Array[Dictionary]) -> AABB:
	var box := AABB()
	for i in list.size():
		var part: AABB = (list[i]["xform"] as Transform3D) * (list[i]["mesh"] as Mesh).get_aabb()
		box = part if i == 0 else box.merge(part)
	return box


## Transform that turns the model around, scales it and stands it centred on the ground.
static func fit(box: AABB, scale: float) -> Transform3D:
	var basis := TURN.scaled(Vector3.ONE * scale)
	var center := box.get_center()
	return Transform3D(basis, -(basis * Vector3(center.x, box.position.y, center.z)))


## Scale that makes the model `length` long without getting wider than `max_width`.
static func scale_for(box: AABB, length: float, max_width: float) -> float:
	return minf(length / box.size.z, max_width / box.size.x)


## The imported scene itself, fitted into a `length` x `max_width` footprint.
static func instance_fitted(path: String, length: float, max_width: float) -> Node3D:
	var model := (load(path) as PackedScene).instantiate() as Node3D
	var box := bounds(parts(path))
	model.transform = fit(box, scale_for(box, length, max_width)) * model.transform
	return model


## Saves one mesh of an imported model as its own resource, so a scene can place it on a node of
## its own (spinning wheels, a turret without its ground base).
static func save_part(mesh: Mesh, folder: String, part_name: String, override: Material = null) -> Mesh:
	var copy := mesh.duplicate() as ArrayMesh
	copy.shadow_mesh = null
	for surface in copy.get_surface_count():
		var material := override if override != null else copy.surface_get_material(surface)
		if material != null and override == null:
			material = material.duplicate()
		copy.surface_set_material(surface, material)
	var path := DERIVED + folder + "/" + part_name.to_snake_case().validate_filename() + ".res"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	ResourceSaver.save(copy, path)
	return ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE) as Mesh
