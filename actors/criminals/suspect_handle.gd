class_name SuspectHandle
extends Interactable
## E on a cuffed suspect (partE §3.3): hold 2 s = search, a short tap = take him by the arm (escort).
## After the search, a tap is enough (hold time 0). The suspect listens to [signal tapped] and
## [signal Interactable.interaction_completed].

## E was tapped (released before the hold threshold) by [param actor].
signal tapped(actor: Node)

var _held_s: float = 0.0
var _who: Node = null


func begin(actor: Node) -> bool:
	_held_s = 0.0
	_who = actor
	return super(actor)


func advance(delta: float) -> bool:
	_held_s += delta
	return super(delta)


func cancel() -> void:
	var who: Node = _who
	var held: float = _held_s
	_who = null
	super()
	if who != null and held <= Constants.INPUT_HOLD_THRESHOLD_S:
		tapped.emit(who)
