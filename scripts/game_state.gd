class_name GameState
extends Node

## Central economy, simulation clock, weather mood, and dismissible alerts state
## for the Meadowstead stylized nature village-builder.

signal economy_changed(data: Dictionary)
signal time_changed(data: Dictionary)
signal weather_changed(mode: String)
signal alerts_changed(alerts: Array)

const SEASONS: Array[String] = ["Spring", "Summer", "Autumn", "Winter"]
const WEATHER_MODES: Array[String] = ["sunny", "golden", "dusk"]
const DAYS_PER_SEASON: int = 8
const DAY_DURATION_SEC: float = 24.0
const MAX_ALERTS: int = 5

const _COZY_EVENTS: Array[Dictionary] = [
	{"kind": "info", "title": "Sunny Breeze", "body": "Villagers enjoyed warm weather across the clearing."},
	{"kind": "tip", "title": "Wildflower Honey", "body": "Flower beds boost beauty and bring a trickle of coins."},
	{"kind": "info", "title": "Fresh Harvest", "body": "Berries and mushrooms replenished the meadow larder."},
	{"kind": "tip", "title": "Garden Harmony", "body": "Mix oak groves with stone paths for higher happiness."},
]

@export var wood: int = 120
@export var stone: int = 80
@export var food: int = 65
@export var coins: int = 150
@export var population: int = 6
@export var idle_villagers: int = 2
@export var happiness: int = 82
@export var beauty: int = 12

@export var speed: int = 1
@export var day: int = 1
@export var season_idx: int = 0
@export var weather: String = "sunny"

var alerts: Array[Dictionary] = []

var _day_elapsed: float = 0.0
var _time_emit_accum: float = 0.0
var _trickle_accum: float = 0.0
var _next_alert_id: int = 1
var _event_cursor: int = 0


func _ready() -> void:
	season_idx = clampi(season_idx, 0, SEASONS.size() - 1)
	speed = clampi(speed, 0, 3)
	if not WEATHER_MODES.has(weather):
		weather = "sunny"

	if alerts.is_empty():
		push_alert("info", "Meadow Ready", "Shape your valley with groves, stones, and winding paths.")
		push_alert("tip", "Tip: Click any tree/rock to inspect", "Inspect props to view their beauty score and yield.")

	economy_changed.emit(get_economy_snapshot())
	time_changed.emit(get_time_snapshot())
	weather_changed.emit(weather)


func _process(delta: float) -> void:
	if speed <= 0:
		return

	var scaled_dt: float = maxf(delta, 0.0) * float(speed)
	_day_elapsed += scaled_dt
	_time_emit_accum += delta
	_trickle_accum += scaled_dt

	if _trickle_accum >= 8.0:
		_trickle_accum -= 8.0
		food += 1
		coins += 2
		economy_changed.emit(get_economy_snapshot())

	var day_rolled: bool = false
	while _day_elapsed >= DAY_DURATION_SEC:
		_day_elapsed -= DAY_DURATION_SEC
		_advance_day()
		day_rolled = true

	if day_rolled or _time_emit_accum >= 0.45:
		_time_emit_accum = 0.0
		time_changed.emit(get_time_snapshot())


func _advance_day() -> void:
	day += 1
	if day > DAYS_PER_SEASON:
		day = 1
		season_idx = (season_idx + 1) % SEASONS.size()
		var season_name: String = SEASONS[season_idx]
		push_alert("info", "%s Arrives" % season_name, "A new season settles softly over Meadowstead.")

	# Gentle daily passive economy update.
	food += 2
	coins += maxi(3, floori(float(population) * 0.5))
	if beauty >= 24 and happiness < 96:
		happiness = clampi(happiness + 1, 0, 100)
	elif happiness < 80:
		happiness = clampi(happiness + 1, 0, 100)

	if day % 4 == 0:
		var ev: Dictionary = _COZY_EVENTS[_event_cursor % _COZY_EVENTS.size()]
		_event_cursor += 1
		push_alert(String(ev["kind"]), String(ev["title"]), String(ev["body"]))

	economy_changed.emit(get_economy_snapshot())


func push_alert(kind: String, title: String, body: String) -> int:
	var id: int = _next_alert_id
	_next_alert_id += 1
	alerts.append({
		"id": id,
		"kind": kind,
		"title": title,
		"body": body,
	})
	while alerts.size() > MAX_ALERTS:
		alerts.remove_at(0)
	alerts_changed.emit(get_alerts())
	return id


func dismiss_alert(alert_id: int) -> void:
	for i in range(alerts.size() - 1, -1, -1):
		if int(alerts[i].get("id", -1)) == alert_id:
			alerts.remove_at(i)
			alerts_changed.emit(get_alerts())
			return


func get_alerts() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for a in alerts:
		copy.append(a.duplicate())
	return copy


func get_asset_cost(asset_id: String) -> Dictionary:
	if asset_id.begins_with("CommonTree_"):
		return {"wood": 0, "stone": 0, "coins": 12, "beauty": 4, "job": "Forester", "yield_label": "+2 Wood"}
	if asset_id.begins_with("Pine_"):
		return {"wood": 0, "stone": 0, "coins": 10, "beauty": 4, "job": "Forester", "yield_label": "+2 Wood"}
	if asset_id.begins_with("TwistedTree_"):
		return {"wood": 0, "stone": 0, "coins": 16, "beauty": 6, "job": "Herbalist", "yield_label": "+1 Wood · +1 Coin"}
	if asset_id.begins_with("DeadTree_"):
		return {"wood": 0, "stone": 0, "coins": 6, "beauty": 1, "job": "Woodcutter", "yield_label": "+3 Wood"}
	if asset_id == "Bush_Common_Flowers":
		return {"wood": 2, "stone": 0, "coins": 6, "beauty": 4, "job": "Forager", "yield_label": "+2 Food"}
	if asset_id == "Bush_Common":
		return {"wood": 2, "stone": 0, "coins": 4, "beauty": 2, "job": "Forager", "yield_label": "+1 Food"}
	if asset_id.begins_with("Fern_") or asset_id.begins_with("Plant_"):
		var big_bonus: int = 1 if asset_id.ends_with("_Big") else 0
		return {"wood": 0, "stone": 0, "coins": 4 + big_bonus, "beauty": 2 + big_bonus, "job": "Gardener", "yield_label": "+1 Food"}
	if asset_id.begins_with("Clover_"):
		return {"wood": 0, "stone": 0, "coins": 3, "beauty": 3, "job": "Gardener", "yield_label": "+3 Beauty"}
	if asset_id.begins_with("Flower_"):
		var group_bonus: int = 3 if asset_id.ends_with("_Group") else 0
		return {"wood": 0, "stone": 0, "coins": 4 + group_bonus, "beauty": 4 + group_bonus, "job": "Beekeeper", "yield_label": "+1 Coin · +%d Beauty" % (4 + group_bonus)}
	if asset_id.begins_with("Mushroom_"):
		return {"wood": 0, "stone": 0, "coins": 4, "beauty": 2, "job": "Forager", "yield_label": "+2 Food"}
	if asset_id.begins_with("Petal_"):
		return {"wood": 0, "stone": 0, "coins": 1, "beauty": 2, "job": "Gardener", "yield_label": "+2 Beauty"}
	if asset_id.begins_with("Grass_"):
		var tall_coin: int = 2 if asset_id.ends_with("_Tall") else 1
		return {"wood": 0, "stone": 0, "coins": tall_coin, "beauty": 1, "job": "Groundskeeper", "yield_label": "+1 Beauty"}
	if asset_id.begins_with("Rock_Medium_"):
		return {"wood": 0, "stone": 0, "coins": 10, "beauty": 3, "job": "Mason", "yield_label": "+3 Stone"}
	if asset_id.begins_with("Pebble_"):
		return {"wood": 0, "stone": 2, "coins": 2, "beauty": 1, "job": "Mason", "yield_label": "+1 Stone"}
	if asset_id.begins_with("RockPath_"):
		if asset_id.ends_with("_Wide"):
			return {"wood": 0, "stone": 6, "coins": 5, "beauty": 4, "job": "Roadmaker", "yield_label": "+4 Beauty · Path"}
		if asset_id.ends_with("_Thin"):
			return {"wood": 0, "stone": 4, "coins": 4, "beauty": 3, "job": "Roadmaker", "yield_label": "+3 Beauty · Path"}
		return {"wood": 0, "stone": 2, "coins": 2, "beauty": 2, "job": "Roadmaker", "yield_label": "+2 Beauty · Path"}

	return {"wood": 2, "stone": 0, "coins": 5, "beauty": 2, "job": "Villager", "yield_label": "+2 Beauty"}


func can_afford(asset_id: String) -> bool:
	var cost: Dictionary = get_asset_cost(asset_id)
	return (
		wood >= int(cost.get("wood", 0))
		and stone >= int(cost.get("stone", 0))
		and coins >= int(cost.get("coins", 0))
	)


func spend_for(asset_id: String) -> bool:
	if not can_afford(asset_id):
		return false
	var cost: Dictionary = get_asset_cost(asset_id)
	wood = maxi(0, wood - int(cost.get("wood", 0)))
	stone = maxi(0, stone - int(cost.get("stone", 0)))
	coins = maxi(0, coins - int(cost.get("coins", 0)))
	beauty += int(cost.get("beauty", 0))
	economy_changed.emit(get_economy_snapshot())
	return true


func refund_for(asset_id: String) -> void:
	var cost: Dictionary = get_asset_cost(asset_id)
	wood += int(cost.get("wood", 0))
	stone += int(cost.get("stone", 0))
	coins += int(cost.get("coins", 0))
	beauty = maxi(0, beauty - int(cost.get("beauty", 0)))
	economy_changed.emit(get_economy_snapshot())


func cycle_weather() -> String:
	var idx: int = WEATHER_MODES.find(weather)
	var next_idx: int = (idx + 1) % WEATHER_MODES.size()
	set_weather(WEATHER_MODES[next_idx])
	return weather


func set_weather(mode: String) -> void:
	var normalized: String = mode.to_lower().strip_edges()
	if not WEATHER_MODES.has(normalized):
		return
	if weather == normalized:
		return
	weather = normalized
	weather_changed.emit(weather)
	time_changed.emit(get_time_snapshot())


func set_speed(s: int) -> void:
	var next_speed: int = clampi(s, 0, 3)
	if speed == next_speed:
		return
	speed = next_speed
	time_changed.emit(get_time_snapshot())


func get_economy_snapshot() -> Dictionary:
	return {
		"wood": wood,
		"stone": stone,
		"food": food,
		"coins": coins,
		"population": population,
		"idle_villagers": idle_villagers,
		"happiness": happiness,
		"beauty": beauty,
	}


func get_time_snapshot() -> Dictionary:
	var safe_season: int = clampi(season_idx, 0, SEASONS.size() - 1)
	var progress: float = clampf(_day_elapsed / maxf(DAY_DURATION_SEC, 0.1), 0.0, 1.0)
	return {
		"speed": speed,
		"day": day,
		"season_idx": safe_season,
		"season": SEASONS[safe_season],
		"weather": weather,
		"day_progress": progress,
	}
