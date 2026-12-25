extends Node
## Recorrido automático en un dispositivo Android real o emulado: comprueba que el
## plugin responde, muestra un anuncio de prueba tras tres partidas y sigue el juego.
## Lo usa .github/workflows/device.yml; no forma parte de la app. Escribe "CHECK ...".

const TIMEOUT := 90.0


func _ready() -> void:
	_report("plugin", Engine.has_singleton("MazeMonetization"))
	BillingManager.updated.connect(func() -> void: print("CHECK info tienda respondió"))
	AdsManager.start()
	_report("consentimiento", await _until(func() -> bool: return AdsManager._allowed))
	for i in 3:
		AdsManager.register_match()
	_report("anuncio cargado", await _until(func() -> bool: return AdsManager._backend.isInterstitialReady()))
	var continued := [false]
	print("CHECK info mostrando anuncio")
	AdsManager.show_if_due(func() -> void: continued[0] = true)
	_report("siguió al cerrar el anuncio", await _until(func() -> bool: return continued[0]))
	_report("contador en cero", GameManager.monetization.matches == 0)
	print("CHECK fin")
	GameManager.go_to("menu")


func _until(condition: Callable) -> bool:
	var start := Time.get_ticks_msec()
	while not condition.call():
		if Time.get_ticks_msec() - start > TIMEOUT * 1000.0:
			return false
		await get_tree().create_timer(0.25).timeout
	return true


func _report(what: String, passed: bool) -> void:
	print("CHECK %s %s" % ["ok" if passed else "FALLA", what])
