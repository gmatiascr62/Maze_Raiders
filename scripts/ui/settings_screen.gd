extends Screen
## Idioma, volúmenes y vibración. Cada cambio se aplica y se guarda en el momento.

const LANGUAGES := ["", "es", "en", "it", "pt"]
## Cada idioma se muestra en su propio idioma.
const LANGUAGE_NAMES := ["Español", "English", "Italiano", "Português"]
const VOLUMES := ["VOLUME_OFF", "VOLUME_LOW", "VOLUME_MEDIUM", "VOLUME_HIGH"]


func build() -> void:
	var preferences := GameManager.preferences
	add_header(tr("MENU_SETTINGS"))
	var list := add_scroll(body)
	list.add_theme_constant_override("separation", 14)
	_add(list, "SET_LANGUAGE", [tr("SET_AUTOMATIC")] + LANGUAGE_NAMES, LANGUAGES.find(preferences.language), func(i: int) -> void:
		preferences.language = LANGUAGES[i]
		preferences.apply_language()
		_changed()
		# Se arma de nuevo para mostrar los textos en el idioma elegido.
		GameManager.go_to("settings"))
	_add(list, "SET_MUSIC", VOLUMES.map(tr), preferences.music, func(i: int) -> void:
		preferences.music = i
		_changed())
	_add(list, "SET_EFFECTS", VOLUMES.map(tr), preferences.effects, func(i: int) -> void:
		preferences.effects = i
		_changed()
		AudioManager.play_effect("pickup", 0.8))
	_add(list, "SET_VIBRATION", [tr("SET_NO"), tr("SET_YES")], int(preferences.vibration), func(i: int) -> void:
		preferences.vibration = i == 1
		_changed()
		AudioManager.vibrate(120))
	var config: MonetizationConfig = preload("res://data/configuration/monetization.tres")
	if AdsManager.has_privacy_options():
		_add_link(list, "SET_AD_PRIVACY", AdsManager.show_privacy_options)
	if config.privacy_policy_url != "":
		_add_link(list, "SET_PRIVACY_POLICY", OS.shell_open.bind(config.privacy_policy_url))


func _changed() -> void:
	AudioManager.apply_preferences()
	GameManager.save()


func _add_link(list: Control, key: String, action: Callable) -> void:
	var button := UiKit.button(tr(key), action, UiKit.BUTTON, 24)
	button.custom_minimum_size.y = 66
	list.add_child(button)


func _add(list: Control, key: String, texts: Array, selected: int, on_select: Callable) -> void:
	var title := UiKit.label(tr(key), 24, UiKit.ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	list.add_child(title)
	var row := UiKit.options(texts, selected, on_select, 24)
	for b: Button in row.get_children():
		b.custom_minimum_size.y = 66
	list.add_child(row)
