class_name ShopItemData
extends Resource
## One thing that can be bought or is handed out (equipment, vehicle, station room, service, personal
## item). Prices from CLAUDE.md §7.5, partD and partE §7.2; they live in res://data/economy/*.tres.

## Unique id, e.g. &"taser".
@export var item_id: StringName = &""
## Translation key of the name (SHOP_<ID upper case>).
@export var name_key: String = ""
## Category, e.g. &"equipment", &"vehicle", &"room", &"service", &"uniform", &"housing", &"private_car", &"treat".
@export var category: StringName = &""
## Which wallet pays: &"station" or &"personal".
@export var wallet: StringName = &"station"
## Price in whole dollars (0 = free / handed out).
@export var price: int = 0
## Lowest rank that may buy or carry it.
@export var rank_required: int = 1
## True when it is handed out (no purchase needed once the rank and mission allow it).
@export var given: bool = false
## Mission that must be finished first (e.g. &"m_0_4"). Empty = none.
@export var required_mission: StringName = &""
## Item that must be owned first (e.g. &"cells_1" before &"cells_2"). Empty = none.
@export var required_item: StringName = &""
## True when it can be bought again and again (cameras, repairs, extra cars, grenades).
@export var repeatable: bool = false
## Most copies that may be owned when repeatable (0 = no limit).
@export var max_count: int = 0
