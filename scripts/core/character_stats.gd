class_name CharacterStats
extends Resource
## Ficha de un personaje. Los atributos físicos rigen igual para humanos y bots.

@export var id: StringName
@export var display_name: String
@export var animal_key: String
## Para los textos que cambian según el género.
@export var feminine: bool = false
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
## Color de la ropa: tiñe el fondo del retrato.
@export var clothes: Color = Color.RED


func attribute_total() -> float:
	return speed + acceleration + stamina + orientation + strategy
