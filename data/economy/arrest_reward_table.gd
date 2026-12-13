class_name ArrestRewardTable
extends Resource
## All ArrestRewardData rows.

@export var rewards: Array[ArrestRewardData] = []


## Row for [param suspect_type], or null.
func find(suspect_type: StringName) -> ArrestRewardData:
	for row: ArrestRewardData in rewards:
		if row.suspect_type == suspect_type:
			return row
	return null
