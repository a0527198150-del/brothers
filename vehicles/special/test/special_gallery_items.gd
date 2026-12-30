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
	return null
