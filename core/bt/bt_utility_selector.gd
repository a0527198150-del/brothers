class_name BTUtilitySelector
extends BTComposite
## Scored choice: every child has a score Callable func(bb: BTBlackboard) -> float. Each tick the child
## with the highest score (>= [member min_score]) runs; ties go to the earlier child. A child that was
## running is reset when another wins. With [member commit_while_running] a running child keeps the
## turn until it finishes (scores are not looked at meanwhile).

var scorers: Array[Callable] = []
## Children scoring below this are never chosen.
var min_score: float = -INF
var commit_while_running: bool = false
## Scores of the last evaluation (same order as the children), for debugging and tests.
var last_scores: Array[float] = []
## Index of the last chosen child (-1 = none).
var last_choice: int = -1

var _running_index: int = -1


## Adds [param child] with its [param scorer] and returns this node.
func add_scored(child: BTNode, scorer: Callable) -> BTUtilitySelector:
	children.append(child)
	scorers.append(scorer)
	return self


## Index of the highest score that is >= [param floor_score] (first one on ties), -1 if none.
static func pick_best(scores: Array[float], floor_score: float = -INF) -> int:
	var best: int = -1
	var best_score: float = -INF
	for i: int in scores.size():
		var score: float = scores[i]
		if score < floor_score:
			continue
		if best < 0 or score > best_score:
			best = i
			best_score = score
	return best


## Scores every child now (does not tick anything).
func evaluate(bb: BTBlackboard) -> Array[float]:
	var scores: Array[float] = []
	for i: int in children.size():
		var scorer: Callable = scorers[i] if i < scorers.size() else Callable()
		scores.append(float(scorer.call(bb)) if scorer.is_valid() else -INF)
	return scores


func _tick(bb: BTBlackboard, delta: float) -> Status:
	var choice: int = -1
	if commit_while_running and _running_index >= 0:
		choice = _running_index
	else:
		last_scores = evaluate(bb)
		choice = pick_best(last_scores, min_score)
	if choice < 0:
		if _running_index >= 0:
			children[_running_index].reset()
		_running_index = -1
		last_choice = -1
		return Status.FAILURE
	if _running_index >= 0 and _running_index != choice:
		children[_running_index].reset()
	last_choice = choice
	var status: Status = children[choice].tick(bb, delta)
	_running_index = choice if status == Status.RUNNING else -1
	return status


func _on_reset() -> void:
	_running_index = -1
