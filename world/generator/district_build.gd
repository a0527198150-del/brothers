extends SceneTree
## Headless city generator. Builds a district's layout (world/generator/layouts/layout_<id>.gd), saves it to
## data/districts/layout/<id>_layout.tres and bakes its chunks: world/chunks/chunk_x_y.res (ChunkData) and
## world/hlod/hlod_x_y.res (the far mesh). Run from the project folder:
##     godot --headless --path . -s res://world/generator/district_build.gd -- --district=harbor
## --district=<id>   one district (its neighbours' saved layouts give the roads that meet its own)
## --district=all    every district (also the default)
## --chunk=x,y       only that chunk of the district (quick look while working)
## --layout-only     save the layout, bake nothing
## --bake-only       do not save the layout (tools/build_city.sh: several districts bake side by side)
## --props           only rebuild the shared vehicle meshes (parked cars, traffic; after TrafficCar's bodies changed)


func _initialize() -> void:
	var only: String = "all"
	var chunk: Vector2i = Vector2i(-99, -99)
	var bake: bool = true
	var save_layout: bool = true
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--district="):
			only = arg.get_slice("=", 1)
		elif arg.begins_with("--chunk="):
			var v: String = arg.get_slice("=", 1)
			chunk = Vector2i(int(v.get_slice(",", 0)), int(v.get_slice(",", 1)))
		elif arg == "--layout-only":
			bake = false
		elif arg == "--bake-only":
			save_layout = false
		elif arg == "--props":
			ParkedCarKit.bake_meshes()
			TrafficVehicleKit.bake_meshes()
			quit(0)
			return
	var ids: Array[StringName] = []
	for id: StringName in CityPlan.DISTRICT_IDS:
		if only == "all" or String(id) == only:
			ids.append(id)
	if ids.is_empty():
		push_error("district_build: no district '%s' (use one of %s)" % [only, ", ".join(CityPlan.DISTRICT_IDS)])
		quit(1)
		return
	var t0: int = Time.get_ticks_msec()
	var layouts: Array[DistrictLayout] = []
	for id2: StringName in CityPlan.DISTRICT_IDS:
		layouts.append(CityLayout.build_district(id2) if ids.has(id2) or not ResourceLoader.exists(CityLayout.path_of(id2))
				else load(CityLayout.path_of(id2)) as DistrictLayout)
	for id3: StringName in ids:
		var lay: DistrictLayout = layouts[CityPlan.DISTRICT_IDS.find(id3)]
		var err: Error = ResourceSaver.save(lay, CityLayout.path_of(id3)) if save_layout else OK
		print("%s: layout %s (%d streets, %d paths, %d lots)" % [id3, error_string(err), lay.streets.size(), lay.paths.size(), lay.lots.size()])
	if not bake:
		quit(0)
		return
	var net: CityRoadNet = CityRoadNet.build(layouts, CityFrame.roads())
	print("roads: %d, links %d, nodes %d (%d ms)" % [net.roads.size(), net.links.size(), net.nodes.size(), Time.get_ticks_msec() - t0])
	var failed: int = 0
	for id4: StringName in ids:
		var lay2: DistrictLayout = layouts[CityPlan.DISTRICT_IDS.find(id4)]
		for c: Vector2i in lay2.chunks:
			if chunk.x > -99 and c != chunk:
				continue
			var t1: int = Time.get_ticks_msec()
			var ctx: ChunkContext = DistrictGenerator.build_context(lay2, c, net, layouts)
			var data: ChunkData = ctx.bake()
			var e1: Error = ResourceSaver.save(data, ChunkData.path_of(c), ResourceSaver.FLAG_COMPRESS)
			var e2: Error = ResourceSaver.save(ctx.bake_far(), ChunkData.far_path_of(c), ResourceSaver.FLAG_COMPRESS)
			if e1 != OK or e2 != OK:
				failed += 1
				push_error("chunk %s: %s / %s" % [str(c), error_string(e1), error_string(e2)])
			print("  chunk %d_%d: %d KB, %d boxes, %d meshes, %d lamps, %d parked, %d ms" % [c.x, c.y,
					FileAccess.get_file_as_bytes(ChunkData.path_of(c)).size() / 1024, data.box_count(), data.meshes.size(),
					data.lamps.size() / 6, data.parked.size() / 6, Time.get_ticks_msec() - t1])
	print("done in %d ms" % (Time.get_ticks_msec() - t0))
	quit(1 if failed > 0 else 0)
