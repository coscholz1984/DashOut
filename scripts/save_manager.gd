
extends Node
## Autoload that manages persistent game data, customization catalogs
## and purchases.

const SAVE_PATH := "user://dash-racer-save.json"

## Fixed Standard paint used by all ship models.
## The dictionary retains the skin-shaped structure expected by
## TrafficShip and other ship-building code.
const DEFAULT_SHIP_SKIN := {
	"id": "original", "name": "Standard",
	"body": "ffffff", "roof": "ffffff", "accent": "00f5ff"
}
## Default colours for the three independently customizable ship effects.
const EFFECT_COLORS := {
	"effect_flame": "4080ff",
	"effect_shot": "7326ff",
	"effect_overdrive": "a855f7"
}
## Physical performance ranges used to normalize garage stat bars.
## These ranges define what a rating of 0 and 10 represent.
const SHIP_STAT_RANGES := {
	"max_speed": Vector2(85.0, 130.0),
	"acceleration": Vector2(0.60, 1.50),
	"braking": Vector2(0.60, 1.50),
	"handling": Vector2(0.60, 1.50),
	"ammo_capacity": Vector2(10.0, 50.0),
	"shield_duration": Vector2(1.0, 9.0),
	"max_lives": Vector2(2.0, 9.0)
}
## Available player ship hulls.
## Each entry defines the model identity, background, affiliation and
## fictional performance ratings. Ratings are currently display-only.
## Hull geometry comes from the equipped model; paint and effect colours
## are managed separately.
const SHIP_MODELS := [
	{
		"id": "spectre",
		"name": "VX-7 Spectre",
		"price": 0,
		"desc": "A lightweight reconnaissance racer built for speed.",
		"affiliation": "Vektor Dynamics",
		"description": "Originally developed as a high-speed reconnaissance platform for Vektor Dynamics, the VX-7 was designed to operate ahead of corporate security convoys. Its experimental propulsion system delivers exceptional acceleration and top speed, while its stripped-down frame offers little protection in a collision. Decommissioned prototypes eventually found their way onto the civilian racing circuit.",
		"logo": "res://models/arrow_logo.glb",
		"performance": {
			"max_speed": 110.0,
			"acceleration": 1.10,
			"braking": 1.10,
			"handling": 1.05,
			"starting_ammo": 15,
			"ammo_capacity": 30,
			"shield_duration": 3.0,
			"starting_lives": 3,
			"max_lives": 6
		},
	},
	{
		"id": "dispatcher",
		"name": "Dispatcher VI2",
		"price": 65000,
		"desc": "A heavily armoured logistics and escort craft.",
		"affiliation": "Orion Logistics",
		"description": "Designed by Orion Logistics to protect high-value cargo convoys travelling through contested territory, the Dispatcher prioritises durability and reliability over outright speed. Its reinforced chassis and powerful stabilisation systems make it a dependable platform under pressure, although its considerable mass limits acceleration and manoeuvrability.",
		"logo": "res://models/arrow_logo.glb",
		"performance": {
			"max_speed": 102.0,
			"acceleration": 0.82,
			"braking": 0.90,
			"handling": 0.78,
			"starting_ammo": 15,
			"ammo_capacity": 36,
			"shield_duration": 5.0,
			"starting_lives": 3,
			"max_lives": 7
		},
	},
	{
		"id": "striker",
		"name": "Z-Striker",
		"price": 80000,
		"desc": "A high-performance corporate interceptor.",
		"affiliation": "Kestrel Defence Systems",
		"description": "The Striker was developed by Kestrel Defence Systems as a rapid-response interceptor for urban security forces. Its aggressive propulsion profile and responsive flight-control system allow it to accelerate rapidly and change direction with precision. Although less heavily protected than dedicated escort craft, its integrated offensive systems make it a formidable competitor.",
		"logo": "res://models/arrow_logo.glb",
		"performance": {
			"max_speed": 107.0,
			"acceleration": 1.20,
			"braking": 1.05,
			"handling": 1.20,
			"starting_ammo": 15,
			"ammo_capacity": 32,
			"shield_duration": 3.5,
			"starting_lives": 3,
			"max_lives": 6
		},
	},
	{
		"id": "argon",
		"name": "Argon X7",
		"price": 160000,
		"desc": "An experimental high-speed racing platform.",
		"affiliation": "Argon Aeronautics",
		"description": "The Argon X7 is an experimental racing platform developed by Argon Aeronautics to push the limits of civilian propulsion technology. Its advanced multi-engine configuration produces exceptional top speed without sacrificing too much control. Extremely expensive to manufacture and maintain, the X7 remains a rare sight outside exclusive corporate racing programmes.",
		"logo": "res://models/arrow_logo.glb",
		"performance": {
			"max_speed": 118.0,
			"acceleration": 1.20,
			"braking": 1.05,
			"handling": 1.00,
			"starting_ammo": 15,
			"ammo_capacity": 34,
			"shield_duration": 4.0,
			"starting_lives": 3,
			"max_lives": 6
		},
	},
]
## Available track themes and their world colour palettes.
## Each entry defines its purchase price and the colours used by
## WorldTheme, Scenery and RoadMesh.
const TRACK_SKINS := [
	{
		"id": "day",
		"name": "Neon Day",
		"price": 0,
		"road": "3b3f46",
		"line": "00f5ff",
		"grass2": "ccff00",
		"sky": "87ceeb",
		"fog": "a8d8ea",
		"ground": "17202d",
		"accent": "6bffda"
	},
	{
		"id": "sunset",
		"name": "Neon Sunset",
		"price": 4000,
		"road": "2b2b34",
		"line": "ff7edb",
		"grass2": "332344",
		"sky": "ff7e5f",
		"fog": "ff9a76",
		"ground": "211923",
		"accent": "ffb347"
	},
	{
		"id": "night",
		"name": "Midnight City",
		"price": 9000,
		"road": "505060",
		"line": "4dd4ff",
		"grass2": "0a0a10",
		"sky": "0a0a14",
		"fog": "14142a",
		"ground": "080b14",
		"accent": "b66dff"
	},
	{
		"id": "candy",
		"name": "Candy Land",
		"price": 15000,
		"road": "ffb3c6",
		"line": "ffffff",
		"grass2": "8fd694",
		"sky": "ffd6ec",
		"fog": "ffc2e0",
		"ground": "33283c",
		"accent": "ff6eb4"
	},
	{
		"id": "toxic",
		"name": "Toxic Wasteland",
		"price": 24000,
		"road": "2b321e",
		"line": "d0ff4d",
		"grass2": "1e3b1e",
		"sky": "55a630",
		"fog": "95d5b2",
		"ground": "0f2417",
		"accent": "ffd43b"
	},
	{
		"id": "arctic",
		"name": "Arctic Circuit",
		"price": 35000,
		"road": "86929c",
		"line": "e7f5ff",
		"grass2": "cde8f5",
		"sky": "a5d8ff",
		"fog": "c9e5f7",
		"ground": "182b33",
		"accent": "22d3ee"
	},
	{
		"id": "inferno",
		"name": "Inferno Highway",
		"price": 50000,
		"road": "26120e",
		"line": "ff922b",
		"grass2": "2b1206",
		"sky": "842029",
		"fog": "e8590c",
		"ground": "1a0c08",
		"accent": "ffd43b"
	},
	{
		"id": "void",
		"name": "Void Sector",
		"price": 75000,
		"road": "0b0b12",
		"line": "b197fc",
		"grass2": "05050a",
		"sky": "05050d",
		"fog": "140a2e",
		"ground": "020208",
		"accent": "e599f7"
	},
]


const SHIP_UPGRADES := [
	{
		"id": "top_speed",
		"name": "Propulsion System",
		"desc": "+2.5% top speed per level.",
		"tiers": [5000, 12000, 25000]
	},
	{
		"id": "acceleration",
		"name": "Acceleration Control",
		"desc": "+6% acceleration per level.",
		"tiers": [4000, 10000, 22000]
	},
	{
		"id": "braking",
		"name": "Vector Braking",
		"desc": "+6% braking per level.",
		"tiers": [3500, 9000, 20000]
	},
	{
		"id": "handling",
		"name": "Flight Control",
		"desc": "+6% handling per level.",
		"tiers": [4000, 10000, 22000]
	},
	{
		"id": "ammo_capacity",
		"name": "Expanded Ammunition Bay",
		"desc": "+2 starting ammo and capacity per level.",
		"tiers": [2500, 6000, 14000]
	},
	{
		"id": "shield_duration",
		"name": "Shield Capacitor",
		"desc": "+0.5 seconds shield duration per level.",
		"tiers": [4000, 10000, 22000]
	},
	{
		"id": "max_lives",
		"name": "Reinforced Hull",
		"desc": "+1 starting life and maximum life per level.",
		"tiers": [6000, 14000, 30000]
	}
]

## Returns the factory-default save state.
## Used both for initial data and for resetting all progress.
static func default_data() -> Dictionary:
	var ship_upgrades: Dictionary = {}

	for model in SHIP_MODELS:
		var levels: Dictionary = {}

		for upgrade in SHIP_UPGRADES:
			levels[upgrade.id] = 0

		ship_upgrades[model.id] = levels

	return {
		"cash": 0,
		"best": 0,
		"muted": false,
		"player_name": "PLAYER",
		"highscores": [],
		"track_skin": "day",
		"owned_tracks": ["day"],
		"effect_flame": "4080ff",
		"effect_shot": "7326ff",
		"effect_overdrive": "a855f7",
		"ship_model": "spectre",
		"owned_models": ["spectre"],
		"window_mode": "windowed",
		"resolution": "1280x720",
		"vsync": true,
		"fps_limit": 60,
		"full_shadows": false,
		"engine_hum": true,
		"debug_items": false,
		"music_volume": 100,
		"sfx_volume": 100,
		"ship_upgrades": ship_upgrades
	}

var data := default_data()

## Resets all persistent data to its factory defaults.
func reset_all() -> void:
	data = default_data()
	persist()

## Maximum number of high score entries kept.
const HIGHSCORE_LENGTH := 10

func _ready() -> void:
	_load()

func car_skin() -> Dictionary:
	return DEFAULT_SHIP_SKIN.duplicate()

## Returns the selected effect colour.
## Invalid or unknown values fall back to the configured default.
func effect_color(key: String) -> Color:
	var hex := str(data.get(key, ""))
	if Color.html_is_valid(hex):
		return Color.html(hex)
	return Color.html(str(EFFECT_COLORS.get(key, "ffffff")))

## Updates a customizable effect colour without saving it immediately.
func set_effect_color(key: String, color: Color) -> void:
	if not EFFECT_COLORS.has(key):
		return
	data[key] = color.to_html(false)

## Saves the current game data to disk.
func save_effect_colors() -> void:
	persist()

## Returns the equipped track theme, falling back to the default theme
## if the saved identifier is unknown.
func track_skin() -> Dictionary:
	for skin in TRACK_SKINS:
		if skin.id == data.track_skin: return skin
	return TRACK_SKINS[0]

## Writes the current save data to the user save file.
func persist() -> void:
	var save_file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if save_file: save_file.store_string(JSON.stringify(data))

## Adds a completed run to the high score list.
## Returns its 1-based placement, or 0 if it falls outside the
## maximum number of retained entries.
## A unique timestamp token identifies the entry even when scores
## are identical.
func add_score(entry: Dictionary) -> int:
	var scores: Array = data.highscores
	var token := Time.get_ticks_msec()
	entry["ts"] = token
	entry["date"] = Time.get_date_string_from_system()
	scores.append(entry)
	scores.sort_custom(
		func(a, b): return int(a.score) > int(b.score)
	)

	var placement := 0
	for i in range(scores.size()):
		if int(scores[i].get("ts", -1)) == token:
			placement = i + 1
			break

	while scores.size() > HIGHSCORE_LENGTH:
		scores.remove_at(scores.size() - 1)

	if placement > HIGHSCORE_LENGTH:
		return 0

	persist()
	return placement


## Checks whether a score would qualify for the high score list
## without modifying the saved entries.
func would_make_list(score: int) -> bool:
	var scores: Array = data.highscores
	if scores.size() < HIGHSCORE_LENGTH:
		return true
	return score > int(scores[scores.size() - 1].score)

## Loads saved data and validates it against the current catalogs.
## Unknown references and invalid upgrade levels are discarded.
func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return

	var save_file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not save_file:
		return

	var parsed = JSON.parse_string(save_file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return

	# JSON.parse_string() returns numbers as floats, so integer fields
	# must be converted explicitly before assigning them to save data.
	const INT_FIELDS := ["cash", "best", "music_volume", "sfx_volume"]

	for field in data.keys():
		if not parsed.has(field):
			continue

		if INT_FIELDS.has(field):
			data[field] = int(parsed[field])
		elif typeof(parsed[field]) == typeof(data[field]):
			data[field] = parsed[field]

	# Discard unknown track identifiers and retain the free default.
	data.owned_tracks = data.owned_tracks.filter(
		func(id): return TRACK_SKINS.any(
			func(skin): return skin.id == id
		)
	)

	if not data.owned_tracks.has("day"):
		data.owned_tracks.append("day")

	# Discard unknown model identifiers and retain the starter ship.
	data.owned_models = data.owned_models.filter(
		func(id): return SHIP_MODELS.any(
			func(model): return model.id == id
		)
	)

	if not data.owned_models.has("spectre"):
		data.owned_models.append("spectre")

	# Fall back to the Spectre if the equipped model is unknown or not owned.
	if (
		SHIP_MODELS.all(func(model): return model.id != data.ship_model)
		or not data.owned_models.has(data.ship_model)
	):
		data.ship_model = "spectre"

	# Validate individual ship upgrades against the current upgrade catalog.
	var saved_ship_upgrades: Variant = data.get("ship_upgrades", {})

	if typeof(saved_ship_upgrades) != TYPE_DICTIONARY:
		saved_ship_upgrades = {}

	var clean_ship_upgrades: Dictionary = {}

	for model in SHIP_MODELS:
		var ship_id: String = str(model.id)
		var saved_levels: Variant = saved_ship_upgrades.get(ship_id, {})

		if typeof(saved_levels) != TYPE_DICTIONARY:
			saved_levels = {}

		var clean_levels: Dictionary = {}

		for upgrade in SHIP_UPGRADES:
			var upgrade_id: String = str(upgrade.id)
			clean_levels[upgrade_id] = clampi(
				int(saved_levels.get(upgrade_id, 0)),
				0,
				upgrade.tiers.size()
			)

		clean_ship_upgrades[ship_id] = clean_levels

	data.ship_upgrades = clean_ship_upgrades


## Purchases and equips a track theme.
## Returns false if the theme is unknown, already owned or unaffordable.
func buy_track(id: String) -> bool:
	var skin: Dictionary = {}
	for track in TRACK_SKINS:
		if track.id == id: skin = track
	if skin.is_empty() or data.owned_tracks.has(id): return false
	if data.cash < skin.price: return false
	data.cash -= skin.price
	data.owned_tracks.append(id)
	data.track_skin = id
	persist()
	return true


## Returns the equipped ship model's catalog entry.
## Falls back to the default model if the saved identifier is unknown.
func ship_model() -> Dictionary:
	for model in SHIP_MODELS:
		if model.id == data.ship_model: return model
	return SHIP_MODELS[0]


## Builds the ship configuration passed to PlayerShip.
## The equipped model determines the hull geometry; paint and effect
## colours are managed separately.
func player_ship_skin() -> Dictionary:
	return {"model": str(data.ship_model)}


## Purchases and equips a ship model immediately.
## Returns false if the model is unknown, already owned or unaffordable.
func buy_model(id: String) -> bool:
	var model: Dictionary = {}
	for candidate in SHIP_MODELS:
		if candidate.id == id: model = candidate
	if model.is_empty() or data.owned_models.has(id): return false
	if data.cash < int(model.price): return false
	data.cash -= int(model.price)
	data.owned_models.append(id)
	data.ship_model = id
	persist()
	return true


## Returns the base physical performance values of a ship.
func get_ship_base_performance(ship_id: String) -> Dictionary:
	for model in SHIP_MODELS:
		if str(model.id) == ship_id:
			return model.performance.duplicate(true)

	# Fall back to the first ship if an unknown ID is supplied.
	return SHIP_MODELS[0].performance.duplicate(true)


## Returns the purchased upgrade level for one ship characteristic.
func get_ship_upgrade_level(ship_id: String, stat_id: String) -> int:
	var ship_upgrades: Dictionary = data.get("ship_upgrades", {})
	var levels: Dictionary = ship_upgrades.get(ship_id, {})
	return int(levels.get(stat_id, 0))


## Returns the maximum number of upgrade levels for a characteristic.
func get_ship_upgrade_max_level(stat_id: String) -> int:
	for upgrade in SHIP_UPGRADES:
		if str(upgrade.id) == stat_id:
			return upgrade.tiers.size()
	return 0


## Returns the effective physical performance after applying ship upgrades.
func get_effective_ship_performance(ship_id: String) -> Dictionary:
	var result := get_ship_base_performance(ship_id)

	var speed_level := get_ship_upgrade_level(ship_id, "top_speed")
	var acceleration_level := get_ship_upgrade_level(ship_id, "acceleration")
	var braking_level := get_ship_upgrade_level(ship_id, "braking")
	var handling_level := get_ship_upgrade_level(ship_id, "handling")
	var ammo_level := get_ship_upgrade_level(ship_id, "ammo_capacity")
	var shield_level := get_ship_upgrade_level(ship_id, "shield_duration")
	var lives_level := get_ship_upgrade_level(ship_id, "max_lives")

	result["max_speed"] = minf(
		float(result.max_speed) * pow(1.025, speed_level),
		130.0
	)
	result["acceleration"] = minf(
		float(result.acceleration) * pow(1.06, acceleration_level),
		1.50
	)
	result["braking"] = minf(
		float(result.braking) * pow(1.06, braking_level),
		1.50
	)
	result["handling"] = minf(
		float(result.handling) * pow(1.06, handling_level),
		1.50
	)
	result["ammo_capacity"] = mini(
		int(result.ammo_capacity) + ammo_level * 2,
		50
	)
	result["shield_duration"] = minf(
		float(result.shield_duration) + shield_level * 0.5,
		9.0
	)
	result["max_lives"] = mini(
		int(result.max_lives) + lives_level,
		9
	)

	return result


## Converts a physical characteristic into its normalized 0-10 rating.
func _normalize_ship_stat(stat_id: String, physical_value: float) -> float:
	if not SHIP_STAT_RANGES.has(stat_id):
		return 0.0

	var limits: Vector2 = SHIP_STAT_RANGES[stat_id]
	var span: float = limits.y - limits.x

	if span <= 0.0:
		return 0.0

	return clampf(
		(physical_value - limits.x) / span * 10.0,
		0.0,
		10.0
	)


## Returns the base rating, upgrade contribution and total for a garage bar.
func get_ship_stat_bar_values(ship_id: String, stat_id: String) -> Dictionary:
	var base_performance := get_ship_base_performance(ship_id)
	var effective_performance := get_effective_ship_performance(ship_id)

	# Map the garage display ID to its physical performance key.
	var performance_key := stat_id
	if stat_id == "top_speed":
		performance_key = "max_speed"

	if not base_performance.has(performance_key):
		return {
			"base": 0.0,
			"upgrade": 0.0,
			"total": 0.0
		}

	var base_rating := _normalize_ship_stat(
		performance_key,
		float(base_performance[performance_key])
	)

	var effective_rating := _normalize_ship_stat(
		performance_key,
		float(effective_performance[performance_key])
	)

	return {
		"base": base_rating,
		"upgrade": maxf(0.0, effective_rating - base_rating),
		"total": effective_rating
	}


## Returns the price of the next upgrade level, or 0 if fully upgraded.
func get_ship_upgrade_next_price(stat_id: String, current_level: int) -> int:
	for upgrade in SHIP_UPGRADES:
		if str(upgrade.id) == stat_id:
			if current_level >= upgrade.tiers.size():
				return 0
			return int(upgrade.tiers[current_level])

	return 0


## Purchases a permanent upgrade for an individual owned ship.
func buy_ship_upgrade(ship_id: String, stat_id: String) -> bool:
	if not data.owned_models.has(ship_id):
		return false

	var selected_upgrade: Dictionary = {}

	for upgrade in SHIP_UPGRADES:
		if str(upgrade.id) == stat_id:
			selected_upgrade = upgrade
			break

	if selected_upgrade.is_empty():
		return false

	var current_level := get_ship_upgrade_level(ship_id, stat_id)
	var max_level: int = selected_upgrade.tiers.size()

	if current_level >= max_level:
		return false

	var price: int = int(selected_upgrade.tiers[current_level])

	if int(data.cash) < price:
		return false

	data.cash -= price
	data.ship_upgrades[ship_id][stat_id] = current_level + 1

	persist()
	return true
