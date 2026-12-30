class_name SpecialGalleryItems
extends RefCounted
## What special_gallery.tscn can show.


static func build(root: Node3D, id: String, _args: PackedStringArray) -> Node3D:
	if BoatCatalog.KINDS.has(StringName(id)):
		var water: TestWater = TestWater.new()
		root.add_child(water)
		var boat: Boat = Boat.new()
		boat.kind = StringName(id)
		boat.name = "Boat"
		root.add_child(boat)
		boat.place(Transform3D(Basis.IDENTITY, Vector3(-300.0, 0.0, 600.0)))
		water.follow = boat
		boat.auto_lod = false
		if _args.has("--siren"):
			boat.set_siren(true)
		if _args.has("--lamp"):
			boat.toggle_searchlight()
			boat.searchlight.aim_at(boat.global_position + Vector3(6.0, 0.0, 60.0))
		if _args.has("--crew"):
			var man: HumanModel = HumanModel.new()
			man.look = HumanLook.police_officer()
			boat.add_child(man)
			man.position = boat.spec.helm
			man.rotation.y = PI
			PersonPose.hold_wheel(man)
		return boat
	match id:
		"freight", "freight_bridge", "roof":
			_ground(root)
			var line: FreightLine = FreightLine.new()
			line.show_crossings = false
			line.track = RailTrack.from_polyline([Vector3(0.0, 0.4, -500.0), Vector3(0.0, 0.4, 60.0), Vector3(-60.0, 8.0, 190.0), Vector3(-220.0, 8.0, 420.0), Vector3(-220.0, 8.0, 900.0)] as Array[Vector3], 90.0)
			line.junction_s = -1.0
			root.add_child(line)
			line.take_control(&"mixed")
			line.slow_zones = false
			var focus: float = 500.0 if id != "freight_bridge" else 760.0
			line.head_s = focus + 10.0
			line.speed = 6.0
			line.speed_limit = 6.0
			line.phase = FreightLine.Phase.RUN
			line.add_crossing(&"x", 530.0, true)
			if id == "freight_bridge":
				var beam: OverheadBeam = OverheadBeam.create(line.track, 770.0)
				line.beams.append(beam)
				line.add_child(beam)
			var rails: RailStructure = RailStructure.create(line.track)
			root.add_child(rails)
			rails.update_view(line.track.sample(focus), true)
			line.update_view(Vector3.ZERO, true)
			var marker: Node3D = Node3D.new()
			root.add_child(marker)
			marker.global_position = Vector3(line.track.sample(focus))
			return marker
	return null


static func _ground(root: Node3D) -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(1600.0, 1600.0)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = WorldMaterials.get_material(&"ground")
	root.add_child(mi)
