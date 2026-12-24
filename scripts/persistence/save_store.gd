class_name SaveStore
extends RefCounted
## Archivo versionado con suma de control. Escribe primero un temporal, conserva la
## versión anterior como respaldo y la usa si el archivo principal está dañado.

const VERSION := 1

var path: String
## Verdadero si la última lectura tuvo que usar el respaldo.
var recovered: bool = false


func _init(p_path: String = "user://save.json") -> void:
	path = p_path


func write(data: Dictionary) -> bool:
	var body := JSON.stringify(data, "", true, true)
	var text := JSON.stringify({"version": VERSION, "checksum": body.sha256_text(), "body": body})
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		push_error("No se pudo guardar: %s" % error_string(FileAccess.get_open_error()))
		return false
	var stored := file.store_string(text)
	file.close()
	if not stored or _read(temporary).is_empty():
		return false
	# Solo se respalda una versión sana: nunca se pisa el respaldo con datos rotos.
	if not _read(path).is_empty():
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(temporary, path) == OK


## Datos guardados, o un diccionario vacío si no hay nada recuperable.
func read() -> Dictionary:
	recovered = false
	var data := _read(path)
	if not data.is_empty():
		return data
	for candidate: String in [path + ".tmp", path + ".bak"]:
		data = _read(candidate)
		if not data.is_empty():
			recovered = true
			return data
	return {}


static func _read(from: String) -> Dictionary:
	if not FileAccess.file_exists(from):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(from)) != OK or not json.data is Dictionary:
		return {}
	var envelope: Dictionary = json.data
	var body: Variant = envelope.get("body")
	if not body is String or (body as String).sha256_text() != envelope.get("checksum"):
		return {}
	if int(envelope.get("version", 0)) > VERSION:
		push_error("El guardado es de una versión más nueva del juego")
		return {}
	var data: Variant = JSON.parse_string(body)
	return data if data is Dictionary else {}
