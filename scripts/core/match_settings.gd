class_name MatchSettings
extends RefCounted
## Configuración completa y reproducible de una partida.

var seed_value: int = 0
var tier: MazeSize.Tier = MazeSize.Tier.SMALL
var difficulty: BotDifficulty.Level = BotDifficulty.Level.NORMAL
## Opcional: dificultad por participante; vacío usa `difficulty` para todos.
var bot_levels: Array[BotDifficulty.Level] = []
## Solo afecta la presentación.
var environment: StringName = &"castle"
var characters: Array[CharacterStats] = []
## Índice del humano, o -1 si juegan tres bots.
var human_index: int = -1
