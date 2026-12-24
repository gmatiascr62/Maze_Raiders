class_name CharacterStats
extends Resource
## Ficha de un personaje. Los atributos físicos rigen igual para humanos y bots.

enum Ears { ROUND, POINTED, LONG, NONE, HORNS, HORN, TUFTS, FLOPPY, BIG }
enum Pattern { NONE, MASK, SPOTS, MUZZLE, MANE, SPIKES, BEAK, SNOUT, SLIT }

@export var id: StringName
@export var display_name: String
@export var animal_key: String
@export var specialty_key: String

@export_group("Atributos físicos")
@export_range(0, 100) var speed: float = 50.0
@export_range(0, 100) var acceleration: float = 50.0
@export_range(0, 100) var stamina: float = 50.0

@export_group("Atributos de IA")
@export_range(0, 100) var orientation: float = 50.0
@export_range(0, 100) var strategy: float = 50.0
@export var personality: BotPersonality

@export_group("Aspecto")
@export var portrait: Texture2D
@export var fur: Color = Color.GRAY
@export var fur_light: Color = Color.WHITE
@export var fur_dark: Color = Color.DIM_GRAY
@export var clothes: Color = Color.RED
@export var ears: Ears = Ears.ROUND
@export var pattern: Pattern = Pattern.NONE


func attribute_total() -> float:
	return speed + acceleration + stamina + orientation + strategy
