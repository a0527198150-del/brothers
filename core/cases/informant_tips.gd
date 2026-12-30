class_name InformantTips
extends RefCounted
## What a tip of Jimmy does right away: a hot spot on the map, a wanted plate, evidence for a case. A lie does the
## same - the player finds out when he gets there.


## Applies [param tip] and returns what Jimmy says, translated.
static func apply(tip: Dictionary) -> String:
	var spot: StringName = StringName(str(tip["spot"]))
	var spot_name: String = StationData.text(str(StationOps.city.get_spot(spot).get("name_key", ""))) if spot != &"" else ""
	if spot != &"":
		CaseFiles.open_lead(spot, "")
	match str(tip["offer"]):
		"medium":
			CameraSystem.add_wanted_plate(str(tip["plate"]))
			return StationData.text("JIMMY_TIP_CAR").format({"plate": TabletText.ltr(str(tip["plate"])), "spot": spot_name, "vehicle": StationData.text("WITNESS_VEHICLE_%d" % (absi(hash(str(tip["plate"]))) % 5 + 1))})
		"big":
			if StationData.b(tip["true"]):
				CaseFiles.add_evidence(&"informant_tip", {"case": str(tip["case"]), "points": 4, "finder_key": "JIMMY_NAME"})
			else:
				CaseFiles.add_evidence(&"informant_tip", {"case": str(tip["case"]), "points": 0, "quality": 10, "finder_key": "JIMMY_NAME"})
			return StationData.text("JIMMY_TIP_CASE")
	return StationData.text("JIMMY_TIP_SPOT").format({"spot": spot_name})
