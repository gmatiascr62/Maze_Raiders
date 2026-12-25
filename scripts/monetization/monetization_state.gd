class_name MonetizationState
extends RefCounted
## Lo que se guarda de publicidad y compras. `ads_removed` es la última respuesta
## verificada de Google Play, así que vale también sin conexión.

signal changed

## Partidas jugadas desde el último anuncio.
var matches: int = 0:
	set(value):
		if matches != value:
			matches = value
			changed.emit()
var ads_removed: bool = false:
	set(value):
		if ads_removed != value:
			ads_removed = value
			changed.emit()


func to_dict() -> Dictionary:
	return {"matches": matches, "ads_removed": ads_removed}


static func from_dict(data: Dictionary) -> MonetizationState:
	var state := MonetizationState.new()
	state.matches = maxi(0, int(data.get("matches", 0)))
	state.ads_removed = data.get("ads_removed", false)
	return state
