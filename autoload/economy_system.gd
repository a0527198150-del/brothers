extends Node
## EconomySystem (autoload, stub for stage 0): station funds, personal money, salary, purchases,
## daily upkeep. Amounts are whole shekels.

@warning_ignore_start("unused_signal")
signal funds_changed(station_funds: int, personal_funds: int)
signal purchase_made(item_id: StringName, cost: int)
@warning_ignore_restore("unused_signal")

## Money of the police station.
var station_funds: int = 0
## The player's own money.
var personal_funds: int = 0
