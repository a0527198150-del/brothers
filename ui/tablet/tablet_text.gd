class_name TabletText
extends RefCounted
## Text helpers of the tablet and the map: money and numbers with thousands separators, and bidi isolation
## so numbers and Latin keys keep their order inside a Hebrew line (AGENT_BRIEF "Hebrew with numbers").

## Left-to-right isolate (U+2066 ... U+2069): a number or "$1,500" keeps its order inside Hebrew text.
## (The marks are built with String.chr: GDScript refuses invisible direction characters in string literals.)
const LRI_CODE: int = 0x2066
const PDI_CODE: int = 0x2069
## Right-to-left mark.
const RLM_CODE: int = 0x200F


## [param text] wrapped as a left-to-right island.
static func ltr(text: String) -> String:
	return String.chr(LRI_CODE) + text + String.chr(PDI_CODE)


## Right-to-left mark (U+200F) as a one-character string.
static func rlm() -> String:
	return String.chr(RLM_CODE)


## Whole number with thousands separators: 10450 -> "10,450" (no isolation).
static func number(value: int) -> String:
	var digits: String = str(absi(value))
	var result: String = ""
	while digits.length() > 3:
		result = "," + digits.substr(digits.length() - 3) + result
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if value < 0 else "") + digits + result


## Dollars: 5000 -> "$5,000", -300 -> "-$300" (no isolation).
static func money(amount: int) -> String:
	var plain: String = number(absi(amount))
	return ("-$" if amount < 0 else "$") + plain


## Money as a left-to-right island, for use inside a Hebrew sentence.
static func money_ltr(amount: int) -> String:
	return ltr(money(amount))


## Number as a left-to-right island, for use inside a Hebrew sentence.
static func number_ltr(value: int) -> String:
	return ltr(number(value))
