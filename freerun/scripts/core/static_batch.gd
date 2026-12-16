class_name StaticBatch
extends RefCounted

## Junta las mallas estáticas de un nodo (obstáculos, bloques, decorado) en pocas mallas: una por
## material y por celda del mundo. En el móvil cada malla es una orden de dibujo (y otra más para
## la sombra); cientos de piezas sueltas hunden los FPS aunque se baje la resolución.
## Solo toca mallas sin script, opacas, con material normal (no shaders) y sin animación.

## Devuelve cuántas mallas se han quitado.
static func merge(root: Node, cell := 48.0, vis_end := 0.0) -> int:
	if root == null:
		return 0
	var groups := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if not _mergeable(mi, root):
			continue
		var p := mi.global_transform * mi.get_aabb().get_center()   # (las mallas del mundo tienen el origen en 0)
		var ck := Vector3i(floori(p.x / cell), 0, floori(p.z / cell))
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.material_override if mi.material_override else mi.get_surface_override_material(s)
			if mat == null:
				mat = mi.mesh.surface_get_material(s)
			var key := [mat, ck, mi.cast_shadow, mi.visibility_range_end, mi.get_meta("vis0", -1.0)]
			if not groups.has(key):
				groups[key] = []
			groups[key].append([mi, s])
	var removed := {}
	for key in groups:
		var items: Array = groups[key]
		if items.size() < 2:
			continue
		var st := SurfaceTool.new()
		var ok := true
		# La malla nueva va en el centro del grupo (la distancia de dibujado se mide desde su origen)
		var to_root: Transform3D = (root as Node3D).global_transform.affine_inverse() if root is Node3D else Transform3D()
		var center := Vector3.ZERO
		for it in items:
			center += to_root * (it[0] as MeshInstance3D).global_transform * (it[0] as MeshInstance3D).get_aabb().get_center()
		center /= float(items.size())
		for it in items:
			var mi: MeshInstance3D = it[0]
			var xf := Transform3D(Basis(), -center) * to_root * mi.global_transform
			var arr: Array = mi.mesh.surface_get_arrays(it[1])
			if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null or arr[Mesh.ARRAY_NORMAL] == null:
				ok = false
				break
			st.append_from(mi.mesh, it[1], xf)
		if not ok:
			continue
		var mat: Material = key[0]
		st.set_material(mat)
		var out := MeshInstance3D.new()
		out.mesh = st.commit()
		out.cast_shadow = key[2]
		out.visibility_range_end = vis_end if vis_end > 0.0 else float(key[3])
		var it0: MeshInstance3D = items[0][0]
		if it0.has_meta("vis0"):
			out.set_meta("vis0", it0.get_meta("vis0"))   # (la distancia de dibujado por calidad sigue valiendo)
		out.name = "Batched"
		out.position = center
		root.add_child(out)
		for it in items:
			removed[it[0]] = true
	for mi in removed:
		(mi as MeshInstance3D).queue_free()
	return removed.size()

static func _mergeable(mi: MeshInstance3D, root: Node) -> bool:
	if mi.mesh == null or not mi.is_visible_in_tree() or mi.get_script() != null:
		return false
	if mi.skeleton != NodePath("") and mi.get_node_or_null(mi.skeleton) is Skeleton3D:
		return false
	if not mi.get_groups().is_empty() or mi.get_meta_list().any(func(m): return m != &"vis0") or mi.get_child_count() > 0:
		return false
	if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0:
		return false
	for s in mi.mesh.get_surface_count():
		var mat: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(s)
		if mat == null:
			return false
		if mat is ShaderMaterial:
			# El material del mundo (surface.gdshader) trabaja en coordenadas del mundo: se puede juntar
			if (mat as ShaderMaterial).shader != WorldKit.SURFACE:
				return false
		elif mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
				return false
		else:
			return false
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
	# Nada que se mueva por encima (scripts en los padres)
	var p := mi.get_parent()
	while p != null and p != root:
		if p.get_script() != null or not (p is Node3D):
			return false
		p = p.get_parent()
	return true

## Las mallas planas (suelos, calzadas, aceras) no proyectan sombra visible: se quita su sombra
## (la pasada de sombras dibuja otra vez cada malla que la proyecta).
static func flat_no_shadow(root: Node, max_h := 0.35) -> void:
	if root == null:
		return
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var bb := mi.get_aabb()
		var sy := (mi.global_transform.basis * Vector3(0, bb.size.y, 0)).length()
		if sy < max_h:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
