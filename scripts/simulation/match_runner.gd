class_name MatchRunner
extends RefCounted
## Juega una partida completa sin gráficos, con las mismas reglas y los mismos bots.

## Corte de seguridad: ninguna partida probada se acerca, pero evita un bloqueo.
const SAFETY_SECONDS := 1800.0
const MAX_RETRIES := 5


static func run(settings: MatchSettings, balance: BalanceConfig = null) -> MatchSession:
	var session := MatchSession.new(settings, balance)
	finish(session)
	return session


## Completa una partida ya empezada (por ejemplo, al saltar al resultado).
static func finish(session: MatchSession) -> void:
	while not session.sim.is_finished() and session.sim.elapsed() < SAFETY_SECONDS:
		session.step()


## Resultado oficial entre bots. Ante un corte de seguridad prueba con la semilla
## siguiente, siempre en el mismo orden.
static func official_result(settings: MatchSettings) -> MatchResult:
	settings.human_index = -1
	for attempt in MAX_RETRIES:
		var session := run(settings)
		if session.sim.is_finished():
			return MatchResult.from_sim(session.sim)
		settings.seed_value += 1
	push_error("Partida sin resultado: semilla %d" % settings.seed_value)
	return null
