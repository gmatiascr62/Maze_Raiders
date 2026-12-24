class_name BalanceConfig
extends Resource
## Parámetros de equilibrio centralizados. Se editan en data/configuration/balance.tres.

const DEFAULT_PATH := "res://data/configuration/balance.tres"

@export_group("Movimiento")
@export var walk_speed: float = 230.0
@export var run_speed: float = 350.0
## Aceleración base en px/s².
@export var acceleration: float = 1500.0
@export var carrier_speed_factor: float = 0.85
## Variación máxima (±) que un atributo 0-100 aplica sobre el valor base.
@export var attribute_spread: float = 0.12

@export_group("Resistencia")
@export var stamina_max: float = 100.0
@export var stamina_drain: float = 26.0
@export var stamina_regen: float = 16.0
## Tras agotarse, hay que recuperar esta fracción antes de volver a correr.
@export var stamina_recover_threshold: float = 0.25

@export_group("Tesoro")
@export var body_radius: float = 28.0
@export var pickup_distance: float = 46.0
@export var contact_distance: float = 56.0
## Distancia que debe superarse para que un contacto cuente como nuevo.
@export var separation_distance: float = 66.0
@export var delivery_distance: float = 44.0
@export var immunity_seconds: float = 3.0
@export var stun_seconds: float = 3.0

@export_group("Antibloqueo")
## Robos sin efecto extra. Después, cada robo alivia al portador para que dos
## rivales no puedan quitarse el tesoro en un ciclo sin fin.
@export var stalemate_free_steals: int = 6
@export var stalemate_speed_step: float = 0.03
@export var stalemate_max_factor: float = 1.1


static func load_default() -> BalanceConfig:
	return load(DEFAULT_PATH) as BalanceConfig


## Multiplicador de un atributo 0-100, donde 50 equivale a 1.0.
func attribute_factor(value: float) -> float:
	return 1.0 + (clampf(value, 0.0, 100.0) - 50.0) / 50.0 * attribute_spread


## Factor de velocidad del portador según los robos ocurridos en la partida.
func carrier_factor(transfers: int) -> float:
	var extra := maxi(0, transfers - stalemate_free_steals) * stalemate_speed_step
	return minf(carrier_speed_factor + extra, stalemate_max_factor)
