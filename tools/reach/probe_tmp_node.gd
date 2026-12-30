extends Node
func _ready() -> void:
	_run.call_deferred()
func _run() -> void:
	var st: Landmark = (load("res://world/landmarks/station/station_stand.gd") as GDScript).new()
	add_child(st)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := st.get_world_3d().direct_space_state
	for a in OS.get_cmdline_user_args():
		var v := a.split_floats(",")
		if v.size() < 3: continue
		var p := Vector3(v[0], v[1], v[2])
		var q := PhysicsShapeQueryParameters3D.new()
		var c := CapsuleShape3D.new()
		c.radius = 0.33; c.height = 1.5
		q.shape = c
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.32 + 0.75, 0))
		q.collision_mask = 0xffff
		print("AT ", p)
		for h in space.intersect_shape(q, 12):
			var b := h["collider"] as CollisionObject3D
			var o := b.shape_find_owner(h["shape"])
			var sh := b.shape_owner_get_shape(o, 0) as BoxShape3D
			print("   ", b.get_path().get_concatenated_names().right(60), " at ", b.global_transform * b.shape_owner_get_transform(o).origin, " size ", sh.size if sh else null)
		var r := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -3, 0), 0xffff)
		var hit := space.intersect_ray(r)
		print("   ray down: ", hit.get("position", "none"))
	get_tree().quit()
