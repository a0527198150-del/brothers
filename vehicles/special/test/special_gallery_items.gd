class_name SpecialGalleryItems
extends RefCounted
## What special_gallery.tscn can show.


static func build(root: Node3D, id: String, args: PackedStringArray) -> Node3D:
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
		if args.has("--siren"):
			boat.set_siren(true)
		if args.has("--lamp"):
			boat.toggle_searchlight()
			boat.searchlight.aim_at(boat.global_position + Vector3(6.0, 0.0, 60.0))
		if args.has("--crew"):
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
	if id.begins_with("heli"):
		_ground(root)
		var pad: LandingPad = LandingPad.create(&"test")
		root.add_child(pad)
		var h: Helicopter = Helicopter.create(Helicopter.KIND_PRIVATE if id.begins_with("heli_private") else Helicopter.KIND_POLICE)
		root.add_child(h)
		h.add_crew()
		h.strobes_on = true
		h.global_position = Vector3(0.0, 0.15, 0.0)
		if id.ends_with("_fly"):
			h.set_flying(Vector3(0.0, 9.0, 0.0), 0.0)
			h._air = Vector3(0.0, 0.0, 20.0)
			var pilot: HelicopterPilot = HelicopterPilot.attach(h)
			pilot.hover_at(Vector3(0.0, 9.0, 400.0))
			if args.has("--lamp") and h.searchlight != null:
				h.searchlight.set_on(true)
				h.searchlight.aim_at(Vector3(4.0, 0.0, 60.0))
		return h
	if id.begins_with("plane"):
		_ground(root)
		var plane: LightPlane = LightPlane.create({"plane": PlaneBuilder.LIGHT, "plane_dark": PlaneBuilder.DARK, "plane_duster": PlaneBuilder.DUSTER, "plane_emergency": PlaneBuilder.LIGHT}[id])
		root.add_child(plane)
		if id == "plane_emergency":
			plane.land_in_emergency(Vector3(0.0, 0.0, 850.0), Vector3(0.0, 0.0, 1700.0))
		return plane
	if id.begins_with("drone"):
		_ground(root)
		var drone: Drone = Drone.launch(root, Vector3(0.0, 0.02 if id == "drone_ground" else 1.6, 0.0), null)
		drone.is_flying = id != "drone_ground"
		drone._air = Vector3.ZERO
		return drone
	if id == "ship":
		var water: TestWater = TestWater.new()
		root.add_child(water)
		var ship: CargoShip = CargoShip.create()
		root.add_child(ship)
		return ship
	if id.begins_with("metro"):
		return _metro(root, id)
	return null


## Red line in its real place: metro_market, metro_street_4, metro_portal, metro_square, metro_tunnel, metro_room,
## metro_curve; "_train" puts a train there. Camera values are relative to the middle of the platform / the point.
static func _metro(root: Node3D, id: String) -> Node3D:
	_ground(root)
	var ground: Node3D = root.get_child(root.get_child_count() - 1) as Node3D
	var line: MetroLine = MetroLine.new()
	line.force_service = true
	root.add_child(line)
	line.set_physics_process(false)
	var at: Vector3 = Vector3.ZERO
	var station: StringName = &""
	match id.trim_suffix("_train"):
		"metro_market":
			station = MetroPlan.MARKET
		"metro_street_4":
			station = MetroPlan.STREET_4
			var deck: Node3D = ElevatedTrainBuilder.build(240.0, false, 0.0, "Deck")
			root.add_child(deck)
			deck.global_position = Vector3(1300.0, 0.0, 1753.0)
		"metro_square":
			station = MetroPlan.CENTRAL_SQUARE
		"metro_portal":
			at = Vector3(1420.0, 0.0, 1515.0)
		"metro_curve":
			at = Vector3(480.0, 8.84, 1791.0)
		"metro_tunnel":
			at = Vector3(1560.0, -12.0, 540.0)
		"metro_room":
			at = Vector3(1560.0, -12.0, MetroPlan.SERVICE_ROOM_Z)
	if station != &"":
		at = MetroPlan.get_platform(station, 1).origin
	ground.position = Vector3(at.x, 0.0, at.z)
	if at.y < -1.0:
		ground.visible = false
	line.structure.update_view(at, true)
	line.structure.set_process(false)
	if id.ends_with("_train"):
		var run: MetroRun = MetroRun.create(1, 1, 0.0)
		if station != &"":
			var k: int = run.profile.stations.find(station)
			run.t = run.profile.arrive_s[k] + 8.0
		else:
			var s: float = MetroPlan.track(1).closest(at) - 14.0
			while run.t < run.profile.total_s and run.profile.place(run.t) < s:
				run.t += 0.25
		line.runs.clear()
		line.runs.append(run)
		line.show_run(run)
	var marker: Node3D = Node3D.new()
	root.add_child(marker)
	marker.global_position = at
	return marker


static func _ground(root: Node3D) -> void:
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(1600.0, 1600.0)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = WorldMaterials.get_material(&"ground")
	root.add_child(mi)
