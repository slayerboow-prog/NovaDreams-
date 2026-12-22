class_name MeshMerge
extends RefCounted
## Fusión de mallas para el móvil: las piezas sueltas que se construyen con varias MeshInstance3D
## (una plataforma móvil con su tapa, costado, franjas, raíles y ruedas; un aspa con sus tramos)
## cuestan una llamada de dibujo cada una, y otra más en la pasada de sombras. Aquí se juntan en
## una malla por material, con exactamente la misma geometría y los mismos materiales: se ve igual
## y se dibuja con muchas menos llamadas.
##
## Reglas para no romper nada:
##  · Los nodos `keep` (los que se mueven, giran o se ocultan: plataformas, aspas, rodillos,
##    péndulos...) nunca se fusionan con su padre: sus mallas se juntan dentro de ellos, así que
##    siguen moviéndose igual.
##  · No se entra en cuerpos físicos que no estén en `keep` (se tratan como `keep`), ni en nodos
##    con script, Label3D, Sprite3D, partículas, MultiMesh o luces: se dejan como están.
##  · Solo se fusionan MeshInstance3D visibles, sin script, sin hijos que no sean mallas
##    fusionables, opacas y con la misma sombra, distancia de dibujado y capas.

## Fusiona el árbol de `root`. Devuelve [mallas antes, mallas después].
static var enabled := true

static func merge_tree(root: Node3D, keep: Array) -> Array:
	if not enabled:
		return [0, 0]
	var keep_set := {}
	for n in keep:
		if n is Node3D and is_instance_valid(n):
			keep_set[n] = true
	var before := 0
	var after := 0
	var groups: Array = [root]
	var seen := {}
	while not groups.is_empty():
		var g: Node3D = groups.pop_back()
		if seen.has(g):
			continue
		seen[g] = true
		var found: Array = []                 # MeshInstance3D de este grupo
		var sub: Array = []                   # nodos que forman su propio grupo
		_collect(g, g, keep_set, found, sub)
		groups.append_array(sub)
		before += found.size()
		after += _merge_group(g, found)
	return [before, after]

static func _collect(g: Node3D, n: Node, keep_set: Dictionary, found: Array, sub: Array) -> void:
	for c in n.get_children():
		if c is CollisionShape3D or c is CollisionPolygon3D:
			continue
		if keep_set.has(c) or c is CollisionObject3D:
			if c is Node3D:
				sub.append(c)
			continue
		if c.get_script() != null or c is Label3D or c is SpriteBase3D or c is GPUParticles3D \
				or c is CPUParticles3D or c is MultiMeshInstance3D or c is Light3D or not (c is Node3D):
			continue
		if not (c as Node3D).visible:
			continue
		if c is MeshInstance3D and _mergeable(c as MeshInstance3D):
			found.append(c)
		_collect(g, c, keep_set, found, sub)

static func _mergeable(mi: MeshInstance3D) -> bool:
	if mi.mesh == null or mi.skeleton != NodePath("") and mi.get_node_or_null(mi.skeleton) is Skeleton3D:
		return false
	if mi.get_surface_override_material_count() > 0:
		for i in mi.get_surface_override_material_count():
			if mi.get_surface_override_material(i) != null:
				return false
	for i in mi.mesh.get_surface_count():
		var m := _mat(mi, i)
		if m == null or _transparent(m):
			return false
	return true

static func _mat(mi: MeshInstance3D, surf: int) -> Material:
	return mi.material_override if mi.material_override else mi.mesh.surface_get_material(surf)

static func _transparent(m: Material) -> bool:
	if m is BaseMaterial3D:
		return (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	return false

## Junta las mallas de un grupo por (material, sombra, distancia, capas). Devuelve cuántas quedan.
static func _merge_group(g: Node3D, found: Array) -> int:
	if found.size() < 2:
		return found.size()
	var inv := g.global_transform.affine_inverse()
	var buckets := {}
	for mi: MeshInstance3D in found:
		var xf := inv * mi.global_transform
		for s in mi.mesh.get_surface_count():
			if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var m := _mat(mi, s)
			var key := [m.get_instance_id(), mi.cast_shadow, snappedf(mi.visibility_range_end, 0.1), mi.layers]
			var b: Array = buckets.get(key, [])
			if b.is_empty():
				buckets[key] = b
			b.append([mi, s, xf, m])
	var out := 0
	for key in buckets:
		var b: Array = buckets[key]
		if b.size() == 1:
			out += 1              # sola en su material: se queda como estaba
			(b[0][0] as MeshInstance3D).set_meta("mm_keep", true)
			continue
		var st := SurfaceTool.new()
		for e in b:
			st.append_from((e[0] as MeshInstance3D).mesh, int(e[1]), e[2])
		var mesh := st.commit()
		var first: MeshInstance3D = b[0][0]
		var nm := MeshInstance3D.new()
		nm.name = "Merged"
		nm.mesh = mesh
		nm.material_override = b[0][3]
		nm.cast_shadow = first.cast_shadow
		nm.visibility_range_end = first.visibility_range_end
		nm.visibility_range_end_margin = first.visibility_range_end_margin
		nm.layers = first.layers
		g.add_child(nm)
		out += 1
	# Quitar las originales (las que quedaron solas en su material se conservan, con sus hijos)
	for mi: MeshInstance3D in found:
		if mi.has_meta("mm_keep"):
			mi.remove_meta("mm_keep")
			continue
		mi.mesh = null                   # (sin ocultar el nodo: sus hijos no fusionados siguen a la vista)
		mi.set_meta("mm_merged", true)
	# Las fusionadas se liberan si no tienen hijos que sigan a la vista
	for mi: MeshInstance3D in found:
		if is_instance_valid(mi) and mi.has_meta("mm_merged") and not mi.is_queued_for_deletion() and _all_children_merged(mi):
			mi.queue_free()
	return out

static func _all_children_merged(n: Node) -> bool:
	for c in n.get_children():
		if not (c is MeshInstance3D and c.has_meta("mm_merged") and _all_children_merged(c)):
			return false
	return true
