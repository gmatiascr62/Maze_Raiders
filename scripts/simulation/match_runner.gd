class_name MatchRunner
extends RefCounted
## Juega una partida completa sin gráficos, con las mismas reglas y los mismos bots.

## Corte de seguridad para pruebas; no es una regla del juego.
const SAFETY_SECONDS := 1800.0


static func run(settings: MatchSettings, balance: BalanceConfig = null) -> MatchSession:
	var session := MatchSession.new(settings, balance)
	while not session.sim.is_finished() and session.sim.elapsed() < SAFETY_SECONDS:
		session.step()
	return session
