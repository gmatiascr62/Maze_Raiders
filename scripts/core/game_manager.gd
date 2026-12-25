extends Node
## Estado de la aplicación: guardado, campeonato activo y navegación entre pantallas.

enum Mode { QUICK, CHAMPIONSHIP, SPECTATOR, TUTORIAL }

const SCENES := {
	"menu": "res://scenes/menus/main_menu.tscn",
	"setup": "res://scenes/menus/setup_screen.tscn",
	"hub": "res://scenes/menus/championship_hub.tscn",
	"history": "res://scenes/menus/history_screen.tscn",
	"ceremony": "res://scenes/menus/ceremony_screen.tscn",
	"settings": "res://scenes/menus/settings_screen.tscn",
	"remove_ads": "res://scenes/menus/remove_ads_screen.tscn",
	"match": "res://scenes/gameplay/match.tscn",
}

var mode: Mode = Mode.QUICK
var season: TournamentSeason
var history := CareerHistory.new()
var preferences := Preferences.new()
var monetization := MonetizationState.new()
## Preferencias de la última partida rápida.
var character_id: StringName = &"max"
var tier: MazeSize.Tier = MazeSize.Tier.SMALL
var difficulty: BotDifficulty.Level = BotDifficulty.Level.NORMAL
## Ambientación elegida, o vacío para sortearla en cada partida.
var environment_id: StringName = &""
## Qué configura la pantalla de selección: "quick", "championship" o "browse".
var setup_mode: String = "quick"

var fixture: Fixture
var _store := SaveStore.new()
## Partida oficial interrumpida: {key, version, inputs}.
var _suspended: Dictionary = {}


func _ready() -> void:
	_load()
	monetization.changed.connect(save)
	preferences.apply_language()


func go_to(screen: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(SCENES[screen])


func has_active_season() -> bool:
	return season != null and season.stage != TournamentSeason.Stage.FINISHED


func start_season(player: StringName, level: BotDifficulty.Level) -> void:
	history.seasons_started += 1
	season = TournamentSeason.create(history.seasons_started, randi(), player, level)
	_suspended = {}
	save()
	go_to("hub")


func start_quick() -> void:
	mode = Mode.QUICK
	fixture = null
	save()
	go_to("match")


func start_tutorial() -> void:
	mode = Mode.TUTORIAL
	fixture = null
	go_to("match")


func is_official() -> bool:
	return mode == Mode.CHAMPIONSHIP or mode == Mode.SPECTATOR


func play_fixture(target: Fixture) -> void:
	mode = Mode.CHAMPIONSHIP if target.ids.has(season.player_id) else Mode.SPECTATOR
	fixture = target
	go_to("match")


func build_session() -> MatchSession:
	if mode == Mode.TUTORIAL:
		return TutorialSession.create(character_id)
	return MatchSession.new(season.settings_for(fixture) if is_official() else _quick_settings())


func _quick_settings() -> MatchSettings:
	var settings := MatchSettings.new()
	settings.seed_value = randi()
	settings.tier = tier
	settings.difficulty = difficulty
	settings.human_index = 0
	settings.environment = environment_id if environment_id != &"" else EnvironmentDatabase.IDS.pick_random()
	settings.characters.append(CharacterDatabase.get_character(character_id))
	var rivals := CharacterDatabase.IDS.duplicate()
	rivals.erase(character_id)
	rivals.shuffle()
	for i in 2:
		settings.characters.append(CharacterDatabase.get_character(rivals[i]))
	return settings


## Registra el resultado oficial y guarda. Un resultado ya registrado no cambia.
func complete(target: Fixture, result: MatchResult) -> void:
	if result != null and season.record(target, result):
		history.register(season, target)
		if _suspended.get("key") == target.key():
			_suspended = {}
		save()


func suspend_match(log: InputLog) -> void:
	_suspended = {"key": fixture.key(), "version": _app_version(), "inputs": log.to_dict()}
	save()


## Movimientos de la partida interrumpida, o un registro vacío si no hay. Otra
## versión del juego podría reproducirla distinto: en ese caso empieza de nuevo.
func suspended_log() -> InputLog:
	if fixture and _suspended.get("key") == fixture.key() and _suspended.get("version") == _app_version():
		return InputLog.from_dict(_suspended["inputs"])
	return InputLog.new()


func has_suspended(target: Fixture) -> bool:
	return _suspended.get("key") == target.key() and _suspended.get("version") == _app_version()


func save() -> void:
	_store.write({
		"season": season.to_dict() if season else null,
		"history": history.to_dict(),
		"suspended": _suspended,
		"quick": {"character": String(character_id), "tier": tier, "difficulty": difficulty,
				"environment": String(environment_id)},
		"preferences": preferences.to_dict(),
		"monetization": monetization.to_dict(),
	})


func _load() -> void:
	var data := _store.read()
	if data.is_empty():
		return
	history = CareerHistory.from_dict(data["history"])
	if data["season"] != null:
		season = TournamentSeason.from_dict(data["season"])
	_suspended = data["suspended"]
	character_id = StringName(data["quick"]["character"])
	tier = int(data["quick"]["tier"]) as MazeSize.Tier
	difficulty = int(data["quick"]["difficulty"]) as BotDifficulty.Level
	# Los guardados anteriores a la versión 0.5 no traen estos datos.
	environment_id = StringName(data["quick"].get("environment", ""))
	preferences = Preferences.from_dict(data.get("preferences", {}))
	monetization = MonetizationState.from_dict(data.get("monetization", {}))


func _app_version() -> String:
	return ProjectSettings.get_setting("application/config/version")
