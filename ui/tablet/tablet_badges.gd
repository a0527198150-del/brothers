class_name TabletBadges
extends RefCounted
## How many new things wait behind a tab: the number in the gold circle on its button. Reads only.


static func get_count(tab_id: StringName, context: TabletContext) -> int:
	match tab_id:
		TabletModel.TAB_MESSAGES:
			return StationOps.inbox.get_unread_count()
		TabletModel.TAB_BOARD:
			return CaseFiles.evidence.get_unread_count()
		TabletModel.TAB_SUSPECTS:
			return count_talkers()
		TabletModel.TAB_CALLS:
			return 1 if has_offer(context) else 0
		TabletModel.TAB_CAMERAS:
			return CameraSystem.broken.size()
		TabletModel.TAB_SPIES:
			return 1 if has_unread_report() else 0
		TabletModel.TAB_STATION:
			return StationOps.booking.get_in_stage(BookingOffice.STAGE_DESK).size()
	return 0


## Suspects who wait in the cells for a talk.
static func count_talkers() -> int:
	var count: int = 0
	for id: StringName in CaseFiles.get_waiting_suspects():
		if CaseFiles.get_interrogation_block(id) == &"":
			count += 1
	return count


static func has_unread_report() -> bool:
	return not CaseFiles.spies.reports.is_empty() and not StationData.b(CaseFiles.spies.reports[0].get("read", false))


static func has_offer(context: TabletContext) -> bool:
	var world: Node = context.probe.world if context != null and context.probe != null else null
	if not is_instance_valid(world) or not world.get(&"extension_nodes") is Array:
		return false
	for node: Variant in world.get(&"extension_nodes"):
		if node is DispatchDirector:
			return (node as DispatchDirector).offered_call != null
	return false
