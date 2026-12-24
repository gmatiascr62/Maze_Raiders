extends Node
## Navegación entre pantallas y configuración de la próxima partida.

const MENU_SCENE := "res://scenes/menus/main_menu.tscn"
const MATCH_SCENE := "res://scenes/gameplay/match.tscn"

var character_id: StringName = &"max"
var tier: MazeSize.Tier = MazeSize.Tier.SMALL
var difficulty: BotDifficulty.Level = BotDifficulty.Level.NORMAL


func build_settings() -> MatchSettings:
	var settings := MatchSettings.new()
	settings.seed_value = randi()
	settings.tier = tier
	settings.difficulty = difficulty
	settings.human_index = 0
	settings.characters.append(CharacterDatabase.get_character(character_id))
	var rivals := CharacterDatabase.get_all()
	for rival in rivals:
		if rival.id != character_id and settings.characters.size() < 3:
			settings.characters.append(rival)
	return settings


func start_match() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MATCH_SCENE)


func go_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)
