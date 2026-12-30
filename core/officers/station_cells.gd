class_name StationCells
extends RefCounted
## The cells of the station as the units see them (partD "transport suspect": when they are full the unit drives on to the
## central prison). The men themselves are the records of the booking office (StationOps.booking): ArrestFlow opens one
## for every arrested suspect, so nothing is counted twice here.


## Men on the bench and in the cells.
static func get_used() -> int:
	return StationOps.booking.get_in_stage(BookingOffice.STAGE_DESK).size() + StationOps.booking.get_in_stage(BookingOffice.STAGE_CELL).size()


static func get_capacity() -> int:
	return StationOps.rooms.get_cell_capacity()


## True when there is room for [param count] more; else they go to the central prison.
static func has_room(count: int) -> bool:
	return get_used() + count <= get_capacity()
