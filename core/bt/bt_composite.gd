class_name BTComposite
extends BTNode
## A node with ordered children (base of BTSequence, BTSelector, BTUtilitySelector).

var children: Array[BTNode] = []


## Adds [param child] and returns this node, so trees can be written as chains.
func add(child: BTNode) -> BTComposite:
	children.append(child)
	return self


## Children in order.
func get_children() -> Array[BTNode]:
	return children
