class_name UiKit
extends RefCounted
## Estilos compartidos por menú, HUD y resultados.

const PANEL := Color("2b1d58")
const ACCENT := Color("ffc21a")
const BUTTON := Color("5b3fc4")


static func box(fill: Color, radius: int = 18, border: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = border
	style.set_border_width_all(width)
	style.set_content_margin_all(12)
	return style


static func label(text: String, font_size: int, color: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", PlayerColors.INK)
	l.add_theme_constant_override("outline_size", maxi(4, font_size / 5))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func button(text: String, action: Callable, fill: Color = BUTTON, font_size: int = 28) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	paint(b, fill)
	b.pressed.connect(func() -> void: AudioManager.play_effect("click", 0.5))
	b.pressed.connect(action)
	return b


static func paint(b: Button, fill: Color) -> void:
	var dark := fill.get_luminance() < 0.55
	for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(state, Color.WHITE if dark else PlayerColors.INK)
	b.add_theme_stylebox_override("normal", box(fill, 16, PlayerColors.INK, 4))
	b.add_theme_stylebox_override("hover", box(fill.lightened(0.08), 16, PlayerColors.INK, 4))
	b.add_theme_stylebox_override("pressed", box(fill.darkened(0.2), 16, PlayerColors.INK, 4))


## Fila de botones donde siempre hay uno elegido.
static func options(texts: Array, selected: int, on_select: Callable, font_size: int = 18) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var buttons: Array[Button] = []
	for i in texts.size():
		var b := button(texts[i], func() -> void:
			highlight(buttons, i)
			on_select.call(i), BUTTON, font_size)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		buttons.append(b)
	highlight(buttons, selected)
	return row


static func highlight(buttons: Array[Button], selected: int) -> void:
	for i in buttons.size():
		paint(buttons[i], ACCENT if i == selected else BUTTON)


## Aplica a `control` los márgenes de la zona segura (muescas y bordes curvos).
static func apply_safe_area(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not OS.has_feature("mobile"):
		return
	var screen := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var scale := control.get_viewport_rect().size / screen
	control.offset_left = maxf(0.0, safe.position.x) * scale.x
	control.offset_top = maxf(0.0, safe.position.y) * scale.y
	control.offset_right = -maxf(0.0, screen.x - safe.end.x) * scale.x
	control.offset_bottom = -maxf(0.0, screen.y - safe.end.y) * scale.y


static func format_time(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


## Retrato cuadrado de un personaje.
static func portrait(stats: CharacterStats, side: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = stats.portrait
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.mouse_filter = Control.MOUSE_FILTER_PASS
	return rect


static func panel(fill: Color, border: Color = PlayerColors.INK) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(fill, 16, border, 3))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	return p
