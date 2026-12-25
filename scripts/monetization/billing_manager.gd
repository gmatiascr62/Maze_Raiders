extends Node
## Compra única que quita la publicidad. Solo Google Play decide si está comprada:
## una respuesta fallida conserva el último estado verificado.

signal updated
signal purchase_failed(cancelled: bool)
## Resultado de una restauración pedida por el usuario.
signal restored(found: bool)

enum Ownership { UNKNOWN = -1, NOT_OWNED, OWNED, PENDING }

const PLUGIN := "MazeMonetization"
const USER_CANCELED := 1

## Precio con la moneda del usuario, o vacío si todavía no se conoce.
var price: String = ""
var pending: bool = false
var _state: MonetizationState
var _backend: Object
var _restoring := false


func _ready() -> void:
	setup(preload("res://data/configuration/monetization.tres"), GameManager.monetization,
			Engine.get_singleton(PLUGIN) if Engine.has_singleton(PLUGIN) else null)


func setup(config: MonetizationConfig, state: MonetizationState, backend: Object) -> void:
	_state = state
	_backend = backend
	if _backend:
		_backend.connect("price_received", _on_price)
		_backend.connect("ownership_received", _on_ownership)
		_backend.connect("purchase_failed", _on_failed)
		_backend.startBilling(config.remove_ads_product, config.license_key)


func _notification(what: int) -> void:
	# Un pago pendiente o hecho en otro dispositivo se detecta al volver al juego.
	if what == NOTIFICATION_APPLICATION_RESUMED and _backend:
		_backend.refreshPurchases()


func is_available() -> bool:
	return _backend != null


func is_owned() -> bool:
	return _state.ads_removed


func buy() -> void:
	if _backend and not is_owned():
		_backend.buy()


func restore() -> void:
	if _backend:
		_restoring = true
		_backend.refreshPurchases()


func _on_price(value: String) -> void:
	price = value
	updated.emit()


func _on_ownership(ownership: int) -> void:
	if ownership != Ownership.UNKNOWN:
		_state.ads_removed = ownership == Ownership.OWNED
		pending = ownership == Ownership.PENDING
	updated.emit()
	if _restoring:
		_restoring = false
		restored.emit(is_owned())


func _on_failed(code: int) -> void:
	purchase_failed.emit(code == USER_CANCELED)
