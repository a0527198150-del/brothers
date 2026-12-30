class_name OfficerWords
extends RefCounted
## Small Hebrew phrases with numbers for radio lines (keys, never text in code): "less than a minute", "two minutes".


static func tr_key(key: String) -> String:
	return String(TranslationServer.translate(key))


## [param seconds] as spoken minutes.
static func minutes(seconds: float) -> String:
	if seconds < 40.0:
		return tr_key("OFF_TIME_SOON")
	var n: int = maxi(roundi(seconds / 60.0), 1)
	match n:
		1:
			return tr_key("OFF_TIME_ONE")
		2:
			return tr_key("OFF_TIME_TWO")
	return tr_key("OFF_TIME_MANY").format({"n": n})


## [param n] days in words: "a day", "two days", "5 days".
static func days(n: int) -> String:
	match n:
		0, 1:
			return tr_key("OFF_DAYS_ONE")
		2:
			return tr_key("OFF_DAYS_TWO")
	return tr_key("OFF_DAYS_MANY").format({"n": n})
