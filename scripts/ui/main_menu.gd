extends Screen
## Menú principal. "Quitar publicidad" aparece solo donde hay tienda y si no se compró.


func build() -> void:
	var art := TextureRect.new()
	art.texture = preload("res://assets/backgrounds/presplash_original.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(art)
	move_child(art, 1)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.anchor_right = 0.62
	_safe.anchor_left = 0.62
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 8)
	# Se destaca lo que conviene tocar primero: el tutorial, la primera vez.
	var active := GameManager.has_active_season()
	var newcomer := not active and not GameManager.preferences.tutorial_done and GameManager.history.seasons_started == 0
	if active:
		_add(tr("MENU_CONTINUE"), GameManager.go_to.bind("hub"), UiKit.ACCENT)
	_add(tr("MENU_NEW_CHAMPIONSHIP"), _open_setup.bind("championship"),
			UiKit.BUTTON if active or newcomer else UiKit.ACCENT)
	_add(tr("MENU_QUICK_MATCH"), _open_setup.bind("quick"))
	_add(tr("MENU_CHARACTERS"), _open_setup.bind("browse"))
	_add(tr("MENU_HISTORY"), GameManager.go_to.bind("history"))
	_add(tr("MENU_TUTORIAL"), GameManager.start_tutorial, UiKit.ACCENT if newcomer else UiKit.BUTTON)
	_add(tr("MENU_SETTINGS"), GameManager.go_to.bind("settings"))
	if BillingManager.is_available() and not BillingManager.is_owned():
		_add(tr("MENU_REMOVE_ADS"), GameManager.go_to.bind("remove_ads"))
	AdsManager.start()


func go_back() -> void:
	get_tree().quit()


func _add(text: String, action: Callable, color: Color = UiKit.BUTTON) -> void:
	var button := UiKit.button(text, action, color, 28)
	button.custom_minimum_size.y = 72
	body.add_child(button)


func _open_setup(mode: String) -> void:
	GameManager.setup_mode = mode
	GameManager.go_to("setup")
