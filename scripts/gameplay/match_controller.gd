class_name MatchController
extends Node2D
## Conecta la partida con la pantalla: avanza la simulación a paso fijo y refleja
## su estado en las vistas.

const RESULT_DELAY := 1.6

var session: MatchSession

@onready var _maze_view: MazeView = $MazeView
@onready var _gates: Node2D = $Gates
@onready var _actors: Node2D = $Actors
@onready var _treasure: TreasureView = $Treasure
@onready var _camera: Camera2D = $Camera
@onready var _hud: MatchHud = $Hud

var _views: Array[CharacterView] = []
var _gate_views: Array[GateView] = []
var _human: int


func _ready() -> void:
	var settings := GameManager.build_settings()
	_human = settings.human_index
	session = MatchSession.new(settings)
	var sim := session.sim
	_maze_view.build(session.maze)
	for p in sim.participants:
		var gate := GateView.new()
		gate.color = PlayerColors.ALL[p.index]
		gate.position = MazeData.cell_to_world(p.base_cell)
		_gates.add_child(gate)
		_gate_views.append(gate)
		var view := CharacterView.new()
		view.setup(p, PlayerColors.ALL[p.index], p.index == _human)
		_actors.add_child(view)
		_views.append(view)
	_hud.setup(sim, _human)
	_hud.controls.pause_pressed.connect(_pause)
	_hud.resume_requested.connect(_resume)
	_hud.restart_requested.connect(GameManager.start_match)
	_hud.menu_requested.connect(GameManager.go_to_menu)
	sim.treasure_picked.connect(_on_picked)
	sim.treasure_stolen.connect(_on_stolen)
	sim.finished.connect(_on_finished)
	_sync(0.0)
	_camera.reset_smoothing()
	_hud.show_message(tr("MSG_START"))


func _physics_process(delta: float) -> void:
	if not session.sim.is_finished():
		session.step(_hud.controls.command())
	_sync(delta)


func _notification(what: int) -> void:
	# Android: al perder el foco o tocar "atrás" la partida queda en pausa.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_node_ready():
			_pause()


func _sync(delta: float) -> void:
	var sim := session.sim
	for view in _views:
		view.position = view.participant.position
	_camera.position = sim.participants[_human].position
	_treasure.position = sim.treasure_position
	if sim.carrier != MatchSim.NOBODY:
		_treasure.position += Vector2(0, -62)
	_gate_views[_human].highlighted = sim.carrier == _human
	_hud.refresh(delta)


func _pause() -> void:
	if get_tree().paused or session.sim.is_finished():
		return
	get_tree().paused = true
	_hud.show_pause()


func _resume() -> void:
	_hud.close_overlay()
	get_tree().paused = false


func _on_picked(index: int) -> void:
	if index == _human:
		_hud.show_message(tr("MSG_FOUND") + " " + tr("MSG_RETURN"), 3.0)
	else:
		_show_rival_has(index)


func _on_stolen(thief: int, victim: int) -> void:
	if victim == _human:
		_hud.show_message(tr("MSG_ROBBED"), 3.0)
	elif thief == _human:
		var recovered := session.sim.participants[_human].picked_first or session.sim.participants[_human].steals > 1
		_hud.show_message(tr("MSG_RECOVERED" if recovered else "MSG_STOLE") + " " + tr("MSG_RETURN"), 3.0)
	elif not session.sim.participants[_human].is_stunned():
		_show_rival_has(thief)


func _show_rival_has(index: int) -> void:
	_hud.show_message(tr("MSG_RIVAL_HAS").format({"name": session.sim.participants[index].stats.display_name}))


func _on_finished(winner: int) -> void:
	_views[winner].victorious = true
	_hud.show_message(tr("RESULT_VICTORY" if winner == _human else "RESULT_DEFEAT"), RESULT_DELAY)
	await get_tree().create_timer(RESULT_DELAY).timeout
	_hud.show_result()
