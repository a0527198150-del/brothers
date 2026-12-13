class_name EconomyConfig
extends Resource
## Money rules (plan 00 money section, canon §3, CLAUDE.md §7.5, partD money, partE §2.4 and §8.1).
## The numbers live in res://data/economy/economy_config.tres.

## Station fund at the start of a new game (city opening grant).
@export var start_station_funds: int = 0
## Personal money at the start of a new game.
@export var start_personal_funds: int = 0
## Salary = salary_base + salary_per_rank * rank, paid to the personal wallet.
@export var salary_base: int = 0
## See salary_base.
@export var salary_per_rank: int = 0
## Game days between two salaries (the plan says weekly = 7). Also the length of the week of the city
## budget, and the number of days a daily salary splits the weekly amount into.
@export var salary_period_days: int = 0
## Salary period [open family question]: &"weekly" (the plan: the full salary every salary_period_days)
## or &"daily" (the same weekly amount split over the days of the week and paid every day at pay_hour).
@export var salary_mode: StringName = &"weekly"
## Game day of the first salary.
@export var salary_first_day: int = 0
## Game hour (0..24) at which salaries, budgets and wages are paid.
@export var pay_hour: float = 0.0
## Weekly city budget to the station = weekly_budget_per_rank * rank, once the mission below is done.
@export var weekly_budget_per_rank: int = 0
## Mission after which the weekly city budget starts.
@export var weekly_budget_after_mission: StringName = &""
## Daily wage of one recruited officer, from the station fund.
@export var officer_daily_wage: int = 0
## Station debt (positive number) above which officers' mood drops.
@export var station_debt_limit: int = 0
## City grant to the station when a district is cleaned.
@export var district_cleaned_grant: int = 0
## Bounty to the personal wallet per mafia head id.
@export var bounties: Dictionary = {}
## Hospital fee from the personal wallet per difficulty id.
@export var hospital_fees: Dictionary = {}
## Mission score grades, best first: lowest score of each grade.
@export var grade_min_scores: Array[int] = []
## Grade ids, same order as grade_min_scores.
@export var grade_ids: Array[StringName] = []
## Money multiplier of each grade, same order.
@export var grade_multipliers: Array[float] = []
## Mission money multiplier for a clean arrest (story, side, and spy/partner missions with money).
@export var clean_arrest_money_multiplier: float = 0.0
## Base score of a mission report.
@export var mission_base_score: int = 0
## Vehicle repair: share of the vehicle price per damage stage.
@export var repair_share_per_damage_stage: float = 0.0
## Station mood bonus id raised when the player donates (handled by the officer system).
@export var donation_mood_bonus: int = 0
