extends Screen
## Compra y restauración de "quitar publicidad". Solo refleja lo que responde Google.

var _status: Label
var _buy: Button
var _restore: Button


func build() -> void:
	add_header(tr("MENU_REMOVE_ADS"))
	var center := CenterContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(center)
	var panel := UiKit.panel(UiKit.PANEL, UiKit.ACCENT)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)
	box.add_child(_text(tr("STORE_TEXT"), 28))
	_buy = UiKit.button("", BillingManager.buy, UiKit.ACCENT, 32)
	_buy.custom_minimum_size.y = 84
	box.add_child(_buy)
	_restore = UiKit.button(tr("STORE_RESTORE"), BillingManager.restore, UiKit.BUTTON, 24)
	_restore.custom_minimum_size.y = 66
	box.add_child(_restore)
	_status = _text("", 22, UiKit.ACCENT)
	box.add_child(_status)
	BillingManager.updated.connect(_refresh)
	BillingManager.purchase_failed.connect(func(cancelled: bool) -> void:
		_status.text = "" if cancelled else tr("STORE_FAILED"))
	BillingManager.restored.connect(func(found: bool) -> void:
		if not found and BillingManager.price != "":
			_status.text = tr("STORE_NOT_FOUND"))
	_refresh()


func _refresh() -> void:
	var owned := BillingManager.is_owned()
	_buy.visible = not owned
	_restore.visible = not owned
	_buy.disabled = BillingManager.price == "" or BillingManager.pending
	_buy.text = tr("STORE_BUY") + (" · " + BillingManager.price if BillingManager.price != "" else "")
	if owned:
		_status.text = tr("STORE_OWNED")
	elif BillingManager.pending:
		_status.text = tr("STORE_PENDING")
	else:
		_status.text = tr("STORE_UNAVAILABLE") if BillingManager.price == "" else ""


func _text(text: String, size: int, color: Color = Color.WHITE) -> Label:
	var label := UiKit.label(text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 720
	return label
