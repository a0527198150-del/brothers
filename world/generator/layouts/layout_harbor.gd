class_name LayoutHarbor
extends RefCounted
## Harbour: the coast road along the quay, warehouses, container stacks at the end of the freight line, a small
## sailors' town. Base layout by the city frame; the piers and the basin belong to the harbour agent.

const SEED: int = 5301
const X_COAST: float = 230.0
const X_MID: float = 620.0
const X_EAST: float = 880.0
const NAMES: Dictionary[float, String] = {1310.0: "CITY_ST_CONTAINERS", 1050.0: "CITY_ST_HARBOR", 790.0: "CITY_ST_ANCHOR",
		530.0: "CITY_ST_FISHERMEN", 270.0: "CITY_ST_LIGHTHOUSE"}


static func build(seed_value: int = SEED) -> DistrictLayout:
	var lay: DistrictLayout = LayoutKit.start(CityPlan.HARBOR, seed_value, &"harbor_sheds", &"asphalt_old")
	lay.sidewalk_width = 3.5
	var zs: Array[StringName] = []
	for z: float in [270.0, 530.0, 790.0, 1050.0, 1310.0]:
		var id: String = "harbor_street_%d" % int(z)
		LayoutKit.street_x(lay, id, NAMES[z], z, X_COAST, 1000.0, 7.0, {"surface": "asphalt_old"})
		zs.append(StringName(id))
	LayoutKit.street_z(lay, "harbor_ropes", "CITY_ST_ROPES", X_MID, 90.0, 1050.0, 7.0, {"surface": "asphalt_old"})
	LayoutKit.street_z(lay, "harbor_customs_street", "CITY_ST_CUSTOMS", X_EAST, 270.0, 1310.0, 7.0, {"surface": "asphalt_old"})
	LayoutKit.lot(lay, "harbor_container_yard", &"containers", Rect2(252.0, 1066.0, 250.0, 226.0), 0.0, {"high": 4, "density": 0.8, "aisle": 9.0})
	LayoutKit.lot(lay, "harbor_rail_yard", &"gravel", Rect2(515.0, 1064.0, 70.0, 200.0))
	var town: Dictionary = {"depth": 20.0, "min_w": 11.0, "max_w": 20.0, "lot": {"style": &"harbor_town"}, "center": "yard"}
	var sheds: Dictionary = {"depth": 46.0, "min_w": 34.0, "max_w": 64.0, "center": "parking"}
	for j: int in 3:
		var z0: float = [270.0, 530.0, 790.0][j] + 10.5
		var z1: float = z0 + 239.0
		LayoutKit.fill_block(lay, "ha_w_%d" % j, Rect2(245.0, z0, X_MID - 10.5 - 245.0, z1 - z0), sheds if j != 1 else town)
	LayoutKit.fill_grid(lay, [&"harbor_ropes", &"harbor_customs_street"], [zs[0], zs[1], zs[2], zs[3]], town)
	LayoutKit.fill_block(lay, "ha_e_low", Rect2(660.0, 1060.5, 209.0, 239.0), sheds)
	for j2: int in 4:
		var z2: float = [270.0, 530.0, 790.0, 1050.0][j2] + 10.5
		LayoutKit.fill_block(lay, "ha_e_%d" % j2, Rect2(890.5, z2, 106.0, 239.0), {"depth": 30.0, "min_w": 16.0, "max_w": 26.0, "lot": {"style": &"harbor_town"}})
	LayoutKit.fill_block(lay, "ha_north_a", Rect2(250.0, 96.0, 359.0, 163.0), {"depth": 40.0, "min_w": 34.0, "max_w": 60.0, "sides": ["s", "e"]})
	LayoutKit.fill_block(lay, "ha_north_b", Rect2(630.5, 96.0, 360.0, 163.0), {"depth": 40.0, "min_w": 34.0, "max_w": 60.0, "sides": ["s", "w"]})
	_cameras(lay)
	return lay


static func _cameras(lay: DistrictLayout) -> void:
	LayoutKit.camera(lay, "harbor_container_gate", Vector3(420.0, 6.0, 1319.0), Vector3(400.0, 1.0, 1300.0))
	LayoutKit.camera(lay, "harbor_pier_4", Vector3(215.0, 6.0, 640.0), Vector3(200.0, 1.0, 610.0))
	LayoutKit.camera(lay, "harbor_pier_6", Vector3(215.0, 6.0, 440.0), Vector3(200.0, 1.0, 410.0))
	LayoutKit.camera(lay, "harbor_marina", Vector3(215.0, 6.0, 300.0), Vector3(200.0, 1.0, 330.0))
	LayoutKit.camera(lay, "harbor_anchor_street", Vector3(680.0, 6.0, 799.0), Vector3(710.0, 1.0, 790.0))
	LayoutKit.camera(lay, "harbor_customs", Vector3(890.0, 6.0, 540.0), Vector3(870.0, 1.0, 565.0))
