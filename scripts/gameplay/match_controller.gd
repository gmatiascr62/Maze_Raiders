class_name MatchController
extends Node2D
## Conecta la partida con la pantalla: avanza la simulación a paso fijo y refleja
## su estado en las vistas.

const RESULT_DELAY := 1.6
## Tiempo por fotograma dedicado a reconstruir una partida interrumpida.
const REPLAY_BUDGET_MSEC := 25

var session: MatchSession

@onready var _maze_view: MazeView = $MazeView
@onready var _gates: Node2D = $Gates
@onready var _actors: Node2D = $Actors
@onready var _treasure: TreasureView = $Treasure
@onready var _guide: PathGuide = $Guide
@onready var _weather: WeatherView = $Weather
@onready var _camera: Camera2D = $Camera
@onready var _hud: MatchHud = $Hud

var _views: Array[CharacterView] = []
var _gate_views: Array[GateView] = []
## Índice del usuario, o -1 en modo espectador.
var _human: int
var _log := InputLog.new()
var _ready_to_play: bool = false
var _speed: int = 1
var _followed: int = -1
var _tutorial: TutorialSession
var _countdown: int = 0


func _ready() -> void:
	session = GameManager.build_session()
	_tutorial = session as TutorialSession
	_human = session.settings.human_index
	var sim := session.sim
	var style := EnvironmentDatabase.get_style(session.settings.environment)
	_maze_view.build(session.maze, style)
	_treasure.style = style
	_weather.setup(style)
	AudioManager.play_environment(style.id)
	for p in sim.participants:
		var gate := GateView.new()
		gate.style = style
		gate.color = PlayerColors.ALL[p.index]
		gate.position = MazeData.cell_to_world(p.base_cell)
		_gates.add_child(gate)
		_gate_views.append(gate)
		var view := CharacterView.new()
		view.setup(p, PlayerColors.ALL[p.index], p.index == _human)
		view.stepped.connect(_on_stepped.bind(p))
		_actors.add_child(view)
		_views.append(view)
	_hud.controls.pause_pressed.connect(_pause)
	_hud.resume_requested.connect(_resume)
	_hud.next_requested.connect(_on_next)
	_hud.menu_requested.connect(_leave)
	_hud.speed_changed.connect(func(speed: int) -> void: _speed = speed)
	_hud.camera_changed.connect(func(index: int) -> void: _followed = index)
	_hud.skip_requested.connect(_skip)
	_hud.setup(sim, _human)
	if GameManager.mode == GameManager.Mode.CHAMPIONSHIP:
		await _restore()
	sim.treasure_picked.connect(_on_picked)
	sim.treasure_stolen.connect(_on_stolen)
	sim.stun_ended.connect(_on_stun_ended)
	sim.finished.connect(_on_finished)
	_ready_to_play = true
	_sync(0.0)
	_camera.reset_smoothing()
	if _tutorial:
		_tutorial.step_changed.connect(_on_tutorial_step)
		_on_tutorial_step(_tutorial.current)
	elif _human >= 0:
		_hud.show_message(tr("MSG_START"))
	if sim.is_finished():
		_on_finished(sim.winner)
	elif sim.ticks > 0:
		# Se retoma en pausa para dar tiempo a ubicarse.
		_pause()


func _physics_process(delta: float) -> void:
	if not _ready_to_play:
		return
	for i in _speed:
		if session.sim.is_finished():
			break
		if _human >= 0:
			session.step(_log.push(_hud.controls.command()))
		else:
			session.step()
	_sync(delta)


func _notification(what: int) -> void:
	# Android: al perder el foco o tocar "atrás" la partida queda en pausa.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _ready_to_play:
			_pause()
			_suspend()


func _sync(delta: float) -> void:
	var sim := session.sim
	for view in _views:
		view.position = view.participant.position
	_update_camera()
	_treasure.position = sim.treasure_position
	if sim.carrier != MatchSim.NOBODY:
		_treasure.position += Vector2(0, -78)
	if _human >= 0:
		_gate_views[_human].highlighted = sim.carrier == _human
	if _tutorial:
		_guide.points = _tutorial.guide()
	_update_sound()
	_hud.refresh(delta)


## Lo que suena depende solo de lo que el jugador puede saber en ese momento.
func _update_sound() -> void:
	var sim := session.sim
	if sim.is_finished():
		return
	if sim.carrier == MatchSim.NOBODY:
		AudioManager.mood = AudioManager.Mood.EXPLORE
	else:
		AudioManager.mood = AudioManager.Mood.HOME if sim.carrier == _human else AudioManager.Mood.CHASE
	if _human < 0:
		return
	var left := ceili(sim.participants[_human].stun_left)
	AudioManager.muffled = left > 0
	if left != _countdown:
		_countdown = left
		if left > 0:
			AudioManager.play_effect("tick", 0.5)


func _update_camera() -> void:
	var target := _human if _human >= 0 else _followed
	if target >= 0:
		_camera.zoom = Vector2.ONE
		_camera.position = session.sim.participants[target].position
		return
	var area := session.maze.pixel_size()
	var view := get_viewport_rect().size
	_camera.zoom = Vector2.ONE * minf(view.x / area.x, (view.y - 150.0) / area.y)
	_camera.position = area * 0.5


## Rehace la partida oficial interrumpida repitiendo los movimientos guardados.
func _restore() -> void:
	_log = GameManager.suspended_log()
	if _log.total_ticks() == 0:
		return
	_hud.set_loading(true)
	while not _log.replay(session, REPLAY_BUDGET_MSEC):
		await get_tree().process_frame
	_hud.set_loading(false)


func _suspend() -> void:
	if GameManager.mode == GameManager.Mode.CHAMPIONSHIP and not session.sim.is_finished():
		GameManager.suspend_match(_log)


func _leave() -> void:
	_suspend()
	_continue(GameManager.go_to.bind("hub" if GameManager.is_official() else "menu"))


## Único lugar donde puede aparecer publicidad: al salir de los resultados de una
## partida que jugó el usuario.
func _continue(next: Callable) -> void:
	if session.sim.is_finished() and _human >= 0 and not _tutorial:
		AdsManager.show_if_due(next)
	else:
		next.call()


func _on_next() -> void:
	if _tutorial:
		GameManager.setup_mode = "championship"
		GameManager.go_to("setup")
	elif GameManager.mode == GameManager.Mode.QUICK:
		_continue(GameManager.start_quick)
	else:
		_continue(GameManager.go_to.bind("hub"))


## Termina la partida observada sin dibujarla, repartida en fotogramas.
func _skip() -> void:
	if session.sim.is_finished() or not _ready_to_play:
		return
	_ready_to_play = false
	_hud.set_loading(true)
	while not session.sim.is_finished():
		var start := Time.get_ticks_msec()
		while not session.sim.is_finished() and Time.get_ticks_msec() - start < REPLAY_BUDGET_MSEC:
			session.step()
		await get_tree().process_frame
	_hud.set_loading(false)
	_ready_to_play = true


func _pause() -> void:
	if get_tree().paused or session.sim.is_finished():
		return
	get_tree().paused = true
	AudioManager.muffled = true
	_hud.show_pause()


func _resume() -> void:
	_hud.close_overlay()
	AudioManager.muffled = false
	get_tree().paused = false


func _on_stepped(p: Participant) -> void:
	if p.index == (_human if _human >= 0 else _followed) and _ready_to_play:
		AudioManager.play_effect("run" if p.running else "step", 0.3 if p.running else 0.2, randf_range(0.88, 1.12))


func _on_stun_ended(index: int) -> void:
	if index == _human:
		AudioManager.play_effect("recover", 0.7)
		AudioManager.vibrate(80)


func _on_tutorial_step(step: TutorialSession.Step) -> void:
	if step != TutorialSession.Step.DONE:
		_hud.show_hint(tr("TUT_" + TutorialSession.Step.keys()[step]).format({"name": _tutorial.thief_name()}))
		if step != TutorialSession.Step.MOVE:
			AudioManager.play_effect("tick", 0.6, 1.5)
	else:
		_hud.show_hint("")


func _on_picked(index: int) -> void:
	# Al saltar al resultado no hay que amontonar los sonidos de toda la partida.
	if _ready_to_play:
		AudioManager.play_effect("pickup", 0.8 if index == _human else 0.35)
	if index == _human:
		AudioManager.vibrate(60)
	if _tutorial:
		return
	if index == _human:
		_hud.show_message(tr("MSG_FOUND") + " " + tr("MSG_RETURN"), 3.0)
	else:
		_show_rival_has(index)


func _on_stolen(thief: int, victim: int) -> void:
	if victim == _human and _human >= 0:
		AudioManager.play_effect("robbed", 0.9)
		AudioManager.play_effect("stun", 0.4)
		AudioManager.vibrate(350)
	elif _ready_to_play:
		AudioManager.play_effect("steal", 0.9 if thief == _human else 0.35)
		if thief == _human:
			AudioManager.vibrate(120)
	if _tutorial:
		return
	if victim == _human:
		_hud.show_message(tr("MSG_ROBBED"), 3.0)
	elif thief == _human:
		var recovered := session.sim.participants[_human].picked_first or session.sim.participants[_human].steals > 1
		_hud.show_message(tr("MSG_RECOVERED" if recovered else "MSG_STOLE") + " " + tr("MSG_RETURN"), 3.0)
	elif _human < 0 or not session.sim.participants[_human].is_stunned():
		_show_rival_has(thief)


func _show_rival_has(index: int) -> void:
	_hud.show_message(tr("MSG_RIVAL_HAS").format({"name": session.sim.participants[index].stats.display_name}))


func _on_finished(winner: int) -> void:
	_views[winner].victorious = true
	var official := GameManager.is_official()
	if official:
		GameManager.complete(GameManager.fixture, MatchResult.from_sim(session.sim))
	if _human >= 0 and not _tutorial:
		AdsManager.register_match()
	AudioManager.play_ending(winner == _human or _human < 0)
	if _human >= 0:
		AudioManager.vibrate(250)
		_hud.show_message(tr("RESULT_VICTORY" if winner == _human else "RESULT_DEFEAT"), RESULT_DELAY)
	else:
		_hud.show_message(tr("RESULT_WINNER").format({"name": session.sim.participants[winner].stats.display_name}), RESULT_DELAY)
	await get_tree().create_timer(RESULT_DELAY).timeout
	if _tutorial:
		GameManager.preferences.tutorial_done = true
		GameManager.save()
		_hud.show_tutorial_end()
	else:
		_hud.show_result(official)
