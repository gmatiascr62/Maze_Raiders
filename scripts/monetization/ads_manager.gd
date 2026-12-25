extends Node
## Decide cuándo corresponde un anuncio. Nunca bloquea: si no hay plugin, conexión,
## consentimiento o anuncio cargado, el juego sigue de inmediato.

const PLUGIN := "MazeMonetization"

var _config: MonetizationConfig
var _state: MonetizationState
## Plugin de Android, o null en PC.
var _backend: Object
var _starting := false
var _allowed := false
## Lo que sigue cuando se cierre el anuncio en pantalla.
var _next := Callable()


func _ready() -> void:
	setup(preload("res://data/configuration/monetization.tres"), GameManager.monetization,
			Engine.get_singleton(PLUGIN) if Engine.has_singleton(PLUGIN) else null)


func setup(config: MonetizationConfig, state: MonetizationState, backend: Object) -> void:
	_config = config
	_state = state
	_backend = backend
	if _backend:
		_backend.connect("consent_finished", _on_consent)
		_backend.connect("interstitial_closed", _on_closed)
		_backend.connect("interstitial_failed", func(reason: String) -> void: print("Anuncio no disponible: ", reason))


## Pide el consentimiento e inicia los anuncios. Se llama desde el menú, y se vuelve
## a intentar en cada visita si antes no se pudo (por ejemplo, sin conexión).
func start() -> void:
	if _backend and not _state.ads_removed and not _starting and not _allowed:
		_starting = true
		_backend.startAds(_config.child_directed)


## Cuenta una partida terminada que jugó el usuario.
func register_match() -> void:
	if _state.ads_removed:
		return
	_state.matches += 1
	_load()


func is_due() -> bool:
	return not _state.ads_removed and _state.matches >= _config.matches_per_ad


## Muestra un anuncio si corresponde y después llama a `next`. Si no se puede
## mostrar, `next` se llama ya y el anuncio queda para la próxima transición.
func show_if_due(next: Callable) -> void:
	if _next.is_valid():
		return
	if _backend == null or not is_due() or not _backend.isInterstitialReady():
		next.call()
		return
	_state.matches = 0
	_next = next
	_backend.showInterstitial()


func has_privacy_options() -> bool:
	return _backend != null and _backend.isPrivacyOptionsRequired()


func show_privacy_options() -> void:
	_backend.showPrivacyOptions()


func _load() -> void:
	if _allowed and not _state.ads_removed:
		_backend.loadInterstitial(_config.ad_unit())


func _on_consent(allowed: bool) -> void:
	_starting = false
	_allowed = allowed
	_load()


func _on_closed() -> void:
	var next := _next
	_next = Callable()
	_load()
	if next.is_valid():
		next.call()
