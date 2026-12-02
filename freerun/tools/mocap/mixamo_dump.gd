extends SceneTree
## Vuelca las posiciones de los huesos de una animación FBX (Mixamo) a JSON, muestreando las
## pistas de la animación a 30 fps sobre el esqueleto importado.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var scn: Node = (load(args[0]) as PackedScene).instantiate()
	root.add_child(scn)
	await process_frame
	var sk: Skeleton3D = scn.find_children("*", "Skeleton3D", true, false)[0]
	var ap: AnimationPlayer = scn.find_children("*", "AnimationPlayer", true, false)[0]
	var an := ""
	for n in ap.get_animation_list():
		if n != "RESET":
			an = n
	var anim := ap.get_animation(an)
	ap.stop()
	ap.active = false
	var fps := 30.0
	var nfr := int(anim.length * fps) + 1
	var bones := []
	for i in sk.get_bone_count():
		bones.append(sk.get_bone_name(i))
	var frames := []
	for f in nfr:
		var t := f / fps
		for tr in anim.get_track_count():
			var path := String(anim.track_get_path(tr))
			var bn := path.get_slice(":", path.get_slice_count(":") - 1)
			var bi := sk.find_bone(bn)
			if bi < 0:
				continue
			match anim.track_get_type(tr):
				Animation.TYPE_POSITION_3D:
					sk.set_bone_pose_position(bi, anim.position_track_interpolate(tr, t))
				Animation.TYPE_ROTATION_3D:
					sk.set_bone_pose_rotation(bi, anim.rotation_track_interpolate(tr, t))
				Animation.TYPE_SCALE_3D:
					sk.set_bone_pose_scale(bi, anim.scale_track_interpolate(tr, t))
		sk.force_update_all_bone_transforms()
		var fr := {}
		for i in sk.get_bone_count():
			var p: Vector3 = (sk.global_transform * sk.get_bone_global_pose(i)).origin
			fr[bones[i]] = [snappedf(p.x, 0.0001), snappedf(p.y, 0.0001), snappedf(p.z, 0.0001)]
		frames.append(fr)
	var fa := FileAccess.open(args[1], FileAccess.WRITE)
	fa.store_string(JSON.stringify({"anim": an, "length": anim.length, "fps": fps, "bones": bones, "frames": frames}))
	fa.close()
	print("OK ", an, " ", anim.length, " s, ", nfr, " fotogramas, ", bones.size(), " huesos")
	quit()
