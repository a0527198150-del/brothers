class_name PriceTable
extends Resource
## A list of ShopItemData (one table per shop or kind of purchase).

## Table id, e.g. &"equipment".
@export var table_id: StringName = &""
## The items.
@export var items: Array[ShopItemData] = []


## The item with [param item_id], or null.
func find_item(item_id: StringName) -> ShopItemData:
	for item: ShopItemData in items:
		if item.item_id == item_id:
			return item
	return null
