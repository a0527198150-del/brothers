class_name StationScreens
extends RefCounted
## Makes the station screens by id. The world link, the tablet and the tests use the same table.

const IDS: Array[StringName] = [&"armory", &"dealer", &"garage", &"wardrobe", &"office", &"booking", &"cells", &"lab", &"board", &"briefing", &"trophies", &"notes",
	&"rest", &"club", &"informant", &"interrogation", &"witness", &"ceremony"]


## A new screen of [param id] (null = unknown). interrogation, witness and ceremony need their data set before open().
static func make(id: StringName) -> StationScreen:
	match id:
		&"armory", &"dealer":
			var counter: ScreenCounter = ScreenCounter.new()
			counter.kind = id
			return counter
		&"garage":
			return ScreenGarage.new()
		&"wardrobe":
			return ScreenWardrobe.new()
		&"office":
			return ScreenOffice.new()
		&"booking":
			return ScreenBooking.new()
		&"cells":
			return ScreenCells.new()
		&"lab":
			return ScreenLab.new()
		&"board":
			return ScreenBoard.new()
		&"briefing":
			return ScreenBriefing.new()
		&"trophies":
			return ScreenTrophies.new()
		&"notes":
			return ScreenNotes.new()
		&"rest":
			return ScreenRest.new()
		&"club":
			return ScreenClub.new()
		&"informant":
			return ScreenInformant.new()
		&"interrogation":
			return ScreenInterrogation.new()
		&"witness":
			return ScreenWitness.new()
		&"ceremony":
			return ScreenCeremony.new()
	return null
