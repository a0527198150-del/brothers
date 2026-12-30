class_name EconomyTables
extends RefCounted
## Paths of the economy data files (res://data/economy/). Only paths here, no gameplay numbers.

const CONFIG_PATH: String = "res://data/economy/economy_config.tres"
const ARREST_REWARDS_PATH: String = "res://data/economy/arrest_rewards.tres"
## Every price table; an item id must be unique across all of them.
const PRICE_TABLE_PATHS: Array[String] = [
	"res://data/economy/equipment_prices.tres",
	"res://data/economy/vehicle_prices.tres",
	"res://data/economy/station_rooms.tres",
	"res://data/economy/services_prices.tres",
	"res://data/economy/personal_shop.tres",
	"res://data/economy/garage_prices.tres",
	"res://data/economy/personal_extra.tres",
	"res://data/economy/station_extra.tres",
]
