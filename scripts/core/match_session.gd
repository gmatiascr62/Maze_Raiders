class_name MatchSession
extends RefCounted
## Une laberinto, reglas y bots. Es el punto común entre la partida en pantalla
## y la simulación sin gráficos.

var settings: MatchSettings
var maze: MazeData
var sim: MatchSim
## Un cerebro por participante; null en el lugar del humano.
var brains: Array[BotBrain] = []


func _init(p_settings: MatchSettings, balance: BalanceConfig = null) -> void:
	settings = p_settings
	var size: Vector2i = MazeSize.CELLS[settings.tier]
	maze = MazeGenerator.generate(settings.seed_value, size)
	sim = MatchSim.new(maze, settings.characters, balance if balance else BalanceConfig.load_default())
	for i in settings.characters.size():
		if i == settings.human_index:
			brains.append(null)
		else:
			var level := settings.difficulty if settings.bot_levels.is_empty() else settings.bot_levels[i]
			brains.append(BotBrain.new(size.x, size.y, settings.characters[i],
					BotDifficulty.create(level), hash([settings.seed_value, "bot", i])))


func step(human_command: MoveCommand = null) -> void:
	var commands: Array[MoveCommand] = []
	for i in brains.size():
		if brains[i] == null:
			commands.append(human_command if human_command else MoveCommand.new())
		else:
			commands.append(brains[i].think(BotPercept.gather(sim, i)))
	sim.step(commands)
	if sim.is_finished():
		for i in brains.size():
			if brains[i]:
				brains[i].finish(i == sim.winner)
