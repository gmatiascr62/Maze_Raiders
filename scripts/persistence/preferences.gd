class_name Preferences
extends RefCounted
## Configuración del usuario. Los volúmenes van de 0 (apagado) a 3.

const MAX_LEVEL := 3

## Código de idioma, o "" para usar el del dispositivo.
var language: String = ""
var music: int = MAX_LEVEL
var effects: int = MAX_LEVEL
var vibration: bool = true
var tutorial_done: bool = false


func apply_language() -> void:
	TranslationServer.set_locale(language if language != "" else OS.get_locale())


func to_dict() -> Dictionary:
	return {"language": language, "music": music, "effects": effects, "vibration": vibration, "tutorial_done": tutorial_done}


static func from_dict(data: Dictionary) -> Preferences:
	var p := Preferences.new()
	p.language = data.get("language", "")
	p.music = clampi(int(data.get("music", MAX_LEVEL)), 0, MAX_LEVEL)
	p.effects = clampi(int(data.get("effects", MAX_LEVEL)), 0, MAX_LEVEL)
	p.vibration = data.get("vibration", true)
	p.tutorial_done = data.get("tutorial_done", false)
	return p
