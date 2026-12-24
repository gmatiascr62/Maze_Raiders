class_name BotPercept
extends RefCounted
## Todo lo que un bot puede saber en un instante. El cerebro nunca recibe el
## laberinto: solo las celdas que tiene a la vista por los pasillos.

const VIEW_CELLS := 3

var index: int
var position: Vector2
var stamina_ratio: float
var exhausted: bool
var stunned: bool
## Null mientras está aturdido.
var radar: RadarSnapshot
## Celda visible -> máscara de lados abiertos.
var seen: Dictionary = {}
## Falso si debe separarse del portador antes de poder robar.
var can_contact_carrier: bool = true
## Rivales aturdidos: el jugador también lo ve en el HUD.
var stunned_rivals: Array[int] = []


static func gather(sim: MatchSim, index: int) -> BotPercept:
	var p := sim.participants[index]
	var percept := BotPercept.new()
	percept.index = index
	percept.position = p.position
	percept.stamina_ratio = p.stamina_ratio()
	percept.exhausted = p.exhausted
	percept.stunned = p.is_stunned()
	if percept.stunned:
		return percept
	percept.radar = sim.radar_for(index)
	if sim.carrier != MatchSim.NOBODY and sim.carrier != index:
		percept.can_contact_carrier = sim.contact_is_armed(index, sim.carrier)
	for rival in sim.participants:
		if rival.index != index and rival.is_stunned():
			percept.stunned_rivals.append(rival.index)
	var origin := MazeData.world_to_cell(p.position)
	percept.seen[origin] = sim.maze.mask_at(origin)
	for dir in 4:
		var cell := origin
		for distance in VIEW_CELLS:
			if not sim.maze.is_open(cell, dir):
				break
			cell += MazeData.DIRS[dir]
			percept.seen[cell] = sim.maze.mask_at(cell)
	return percept
