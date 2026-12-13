extends SceneTree
## Headless generator: builds the South Quarter layout, saves it to data/districts/layout/, and writes
## every chunk scene (world/chunks/chunk_x_y.tscn + merged meshes in world/chunks/meshes/) and the HLOD
## tile meshes (world/hlod/). Run: godot --headless --path . -s res://world/generator/district_build.gd


func _initialize() -> void:
	var t0: int = Time.get_ticks_msec()
	var lay: DistrictLayout = DistrictLayoutSouth.build()
	var err: Error = ResourceSaver.save(lay, "res://data/districts/layout/south_quarter_layout.tres")
	print("layout saved: %s (%d streets, %d lots, %d cameras, %d locations)" % [error_string(err), lay.streets.size(),
			lay.lots.size(), lay.cameras.size(), lay.locations.size()])
	for c: Vector2i in lay.chunks:
		var root: DistrictChunk = DistrictGenerator.build_chunk(lay, c, true)
		_own(root, root)
		var ps: PackedScene = PackedScene.new()
		ps.pack(root)
		var path: String = DistrictGenerator.chunk_scene_path(c)
		var e2: Error = ResourceSaver.save(ps, path)
		print("chunk %s -> %s (%s), %d tile meshes" % [str(c), path, error_string(e2), root.get_tile_mesh_count()])
		root.free()
		var hl: Array[ArrayMesh] = DistrictGenerator.build_hlod(lay, c)
		for t: int in hl.size():
			ResourceSaver.save(hl[t], DistrictGenerator.hlod_mesh_path(c, t), ResourceSaver.FLAG_COMPRESS)
	print("district build done in %d ms" % (Time.get_ticks_msec() - t0))
	quit(0)


func _own(node: Node, owner_node: Node) -> void:
	for child: Node in node.get_children():
		child.owner = owner_node
		_own(child, owner_node)
