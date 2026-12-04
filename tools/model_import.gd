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


## Cuts the lowest loose piece (triangles sharing no vertex position with the rest) off a mesh.
## Returns [lowest piece, everything else]; `xform` says which way is up.
static func split_lowest(mesh: Mesh, xform: Transform3D) -> Array[ArrayMesh]:
	var links := {}
	var low := Vector3.ZERO
	var low_height := INF
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var first := _key(points[indices[i]])
			for corner in 3:
				var point := points[indices[i + corner]]
				links[_find(links, _key(point))] = _find(links, first)
				var height := (xform * point).y
				if height < low_height:
					low_height = height
					low = point
	var lowest := _find(links, _key(low))
	var result: Array[ArrayMesh] = [ArrayMesh.new(), ArrayMesh.new()]
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var picked: Array = [[], []]
		for index in (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array):
			picked[0 if _find(links, _key(points[index])) == lowest else 1].append(index)
		for side in 2:
			if not picked[side].is_empty():
				result[side].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _subset(arrays, picked[side]))
				result[side].surface_set_material(result[side].get_surface_count() - 1, mesh.surface_get_material(surface))
	return result


static func _key(point: Vector3) -> Vector3i:
	return Vector3i((point * 1000.0).round())


static func _find(links: Dictionary, key: Vector3i) -> Vector3i:
	while links.get(key, key) != key:
		links[key] = links.get(links[key], links[key])
		key = links[key]
	return key


## Surface arrays holding only the vertices that `indices` use.
static func _subset(arrays: Array, indices: Array) -> Array:
	var remap := {}
	var order: Array[int] = []
	var new_indices := PackedInt32Array()
	for index in indices:
		if not remap.has(index):
			remap[index] = order.size()
			order.append(index)
		new_indices.append(remap[index])
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	for channel in Mesh.ARRAY_MAX:
		if channel == Mesh.ARRAY_INDEX or arrays[channel] == null:
			continue
		var source: Variant = arrays[channel]
		var stride: int = source.size() / count
		var target: Variant = source.slice(0, 0)
		for index in order:
			target.append_array(source.slice(index * stride, (index + 1) * stride))
		result[channel] = target
	result[Mesh.ARRAY_INDEX] = new_indices
	return result
