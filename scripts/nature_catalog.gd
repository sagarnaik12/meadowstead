extends RefCounted
class_name NatureCatalog

## Reusable catalog for the self-contained stylized nature glTF pack (68 assets).
## Copy `res://glTF/` and this script into ANY Godot 4 project to use every model.

const BASE_DIR := "res://glTF/"

const CATEGORIES: Array[Dictionary] = [
	{
		"name": "Trees",
		"items": [
			{"id": "CommonTree_1", "label": "Oak 1"},
			{"id": "CommonTree_2", "label": "Oak 2"},
			{"id": "CommonTree_3", "label": "Oak 3"},
			{"id": "CommonTree_4", "label": "Oak 4"},
			{"id": "CommonTree_5", "label": "Oak 5"},
			{"id": "Pine_1", "label": "Pine 1"},
			{"id": "Pine_2", "label": "Pine 2"},
			{"id": "Pine_3", "label": "Pine 3"},
			{"id": "Pine_4", "label": "Pine 4"},
			{"id": "Pine_5", "label": "Pine 5"},
		],
	},
	{
		"name": "Wild",
		"items": [
			{"id": "TwistedTree_1", "label": "Twisted 1"},
			{"id": "TwistedTree_2", "label": "Twisted 2"},
			{"id": "TwistedTree_3", "label": "Twisted 3"},
			{"id": "TwistedTree_4", "label": "Twisted 4"},
			{"id": "TwistedTree_5", "label": "Twisted 5"},
			{"id": "DeadTree_1", "label": "Dead 1"},
			{"id": "DeadTree_2", "label": "Dead 2"},
			{"id": "DeadTree_3", "label": "Dead 3"},
			{"id": "DeadTree_4", "label": "Dead 4"},
			{"id": "DeadTree_5", "label": "Dead 5"},
		],
	},
	{
		"name": "Bushes",
		"items": [
			{"id": "Bush_Common", "label": "Bush"},
			{"id": "Bush_Common_Flowers", "label": "Flower Bush"},
			{"id": "Fern_1", "label": "Fern"},
			{"id": "Plant_1", "label": "Plant 1"},
			{"id": "Plant_1_Big", "label": "Plant 1 Big"},
			{"id": "Plant_7", "label": "Plant 7"},
			{"id": "Plant_7_Big", "label": "Plant 7 Big"},
			{"id": "Clover_1", "label": "Clover 1"},
			{"id": "Clover_2", "label": "Clover 2"},
		],
	},
	{
		"name": "Flowers",
		"items": [
			{"id": "Flower_3_Single", "label": "Flower 3"},
			{"id": "Flower_3_Group", "label": "Flower 3 Grp"},
			{"id": "Flower_4_Single", "label": "Flower 4"},
			{"id": "Flower_4_Group", "label": "Flower 4 Grp"},
			{"id": "Mushroom_Common", "label": "Mushroom"},
			{"id": "Mushroom_Laetiporus", "label": "Shelf Shroom"},
			{"id": "Petal_1", "label": "Petal 1"},
			{"id": "Petal_2", "label": "Petal 2"},
			{"id": "Petal_3", "label": "Petal 3"},
			{"id": "Petal_4", "label": "Petal 4"},
			{"id": "Petal_5", "label": "Petal 5"},
		],
	},
	{
		"name": "Grass",
		"items": [
			{"id": "Grass_Common_Short", "label": "Short"},
			{"id": "Grass_Common_Tall", "label": "Tall"},
			{"id": "Grass_Wispy_Short", "label": "Wispy Short"},
			{"id": "Grass_Wispy_Tall", "label": "Wispy Tall"},
		],
	},
	{
		"name": "Rocks",
		"items": [
			{"id": "Rock_Medium_1", "label": "Rock 1"},
			{"id": "Rock_Medium_2", "label": "Rock 2"},
			{"id": "Rock_Medium_3", "label": "Rock 3"},
			{"id": "Pebble_Round_1", "label": "Rnd Peb 1"},
			{"id": "Pebble_Round_2", "label": "Rnd Peb 2"},
			{"id": "Pebble_Round_3", "label": "Rnd Peb 3"},
			{"id": "Pebble_Round_4", "label": "Rnd Peb 4"},
			{"id": "Pebble_Round_5", "label": "Rnd Peb 5"},
			{"id": "Pebble_Square_1", "label": "Sq Peb 1"},
			{"id": "Pebble_Square_2", "label": "Sq Peb 2"},
			{"id": "Pebble_Square_3", "label": "Sq Peb 3"},
			{"id": "Pebble_Square_4", "label": "Sq Peb 4"},
			{"id": "Pebble_Square_5", "label": "Sq Peb 5"},
			{"id": "Pebble_Square_6", "label": "Sq Peb 6"},
		],
	},
	{
		"name": "Paths",
		"items": [
			{"id": "RockPath_Round_Small_1", "label": "Rnd Sm 1"},
			{"id": "RockPath_Round_Small_2", "label": "Rnd Sm 2"},
			{"id": "RockPath_Round_Small_3", "label": "Rnd Sm 3"},
			{"id": "RockPath_Round_Thin", "label": "Rnd Thin"},
			{"id": "RockPath_Round_Wide", "label": "Rnd Wide"},
			{"id": "RockPath_Square_Small_1", "label": "Sq Sm 1"},
			{"id": "RockPath_Square_Small_2", "label": "Sq Sm 2"},
			{"id": "RockPath_Square_Small_3", "label": "Sq Sm 3"},
			{"id": "RockPath_Square_Thin", "label": "Sq Thin"},
			{"id": "RockPath_Square_Wide", "label": "Sq Wide"},
		],
	},
]


static func get_asset_path(asset_id: String, base_dir: String = BASE_DIR) -> String:
	return base_dir.path_join(asset_id + ".gltf")


static func get_all_ids() -> Array[String]:
	var ids: Array[String] = []
	for cat in CATEGORIES:
		var items: Array = cat["items"]
		for item in items:
			ids.append(String(item["id"]))
	return ids
