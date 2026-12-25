class_name Screen
extends Control
## Base de las pantallas de menú: fondo, zona segura, título, botón de volver y
## diálogo de confirmación.

var body := VBoxContainer.new()
var _safe := MarginContainer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = Color("1c1240")
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_safe)
	UiKit.apply_safe_area(_safe)
	for side: String in ["left", "right", "top", "bottom"]:
		_safe.add_theme_constant_override("margin_" + side, 18)
	body.add_theme_constant_override("separation", 10)
	_safe.add_child(body)
	AudioManager.play_theme(theme_music())
	build()


## Cada pantalla arma acá su contenido dentro de `body`.
func build() -> void:
	pass


func theme_music() -> String:
	return "menu"


## Acción del botón de volver y del gesto "atrás" de Android.
func go_back() -> void:
	GameManager.go_to("menu")


func add_header(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.add_child(UiKit.button("<", go_back, UiKit.BUTTON, 26))
	var label := UiKit.label(title, 34, UiKit.ACCENT)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(label)
	body.add_child(row)
	return row


func add_scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	return list


func confirm(question: String, accept: String, action: Callable) -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.03, 0.12, 0.75)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := UiKit.panel(UiKit.PANEL, UiKit.ACCENT)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var text := UiKit.label(question, 26)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 560
	box.add_child(text)
	box.add_child(UiKit.button(accept, action, Color("d63b3b")))
	box.add_child(UiKit.button(tr("BTN_CANCEL"), shade.queue_free))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()
