class_name GarageUpgrade
extends Resource
## One upgrade of Buddy's garage (partD "מוסך באדי"): price, rank, how long it takes and what it changes. The list
## is data/vehicles/garage/garage_upgrades.tres (GarageCatalog), written by vehicles/tools/build_garage_data.gd.

@export var id: StringName = &""
@export var name_key: String = ""
@export var effect_key: String = ""
## Slot: engine, brakes, tires, armor, push_bar, side_spotlight, computer, siren, paint. A higher level replaces the
## lower one; sirens and paints are owned side by side.
@export var slot: StringName = &""
@export var level: int = 1
@export var price: int = 0
@export var rank_required: int = 1
## Game hours the car is away (small = 1, big = 12).
@export var hours: float = 1.0
## Needs the level below it first.
@export var needs_previous: bool = false
## What it changes: accel, top_speed, brake, wet, grip, armor, mass (shares), siren_tone, paint ...
@export var effects: Dictionary[StringName, float] = {}
@export var paint_a: Color = Color.WHITE
@export var paint_b: Color = Color.WHITE
