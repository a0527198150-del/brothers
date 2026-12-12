extends Node
## CrimeSystem (autoload, stub for stage 0): crime meter and trust meter per district, crime floor,
## share of criminal cars, random events. Holds numbers per district index (0 .. DISTRICT_COUNT - 1).

@warning_ignore_start("unused_signal")
signal crime_changed(district: int, value: float)
signal trust_changed(district: int, value: float)
signal district_cleaned(district: int)
@warning_ignore_restore("unused_signal")

## Crime meter per district, 0.0 .. 1.0.
var crime: Array[float] = []
## Trust meter per district, 0.0 .. 1.0.
var trust: Array[float] = []
## True once the district boss is free (not arrested yet), per district.
var boss_free: Array[bool] = []


func _init() -> void:
	crime.resize(Constants.DISTRICT_COUNT)
	crime.fill(0.0)
	trust.resize(Constants.DISTRICT_COUNT)
	trust.fill(0.0)
	boss_free.resize(Constants.DISTRICT_COUNT)
	boss_free.fill(true)
