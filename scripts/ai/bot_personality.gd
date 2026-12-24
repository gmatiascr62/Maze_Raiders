class_name BotPersonality
extends Resource
## Estilo de juego de un bot. Cambia preferencias, nunca capacidades físicas ni
## información disponible. Los valores 1.0 equivalen a un bot equilibrado.

## Multiplica la probabilidad de emboscar en lugar de perseguir directamente.
@export var intercept_bias: float = 1.0
## Multiplica la resistencia que guarda antes de volver a correr.
@export var stamina_caution: float = 1.0
## Mayor que 1 desconfía de caminos nuevos; menor que 1 los busca.
@export var unknown_distrust: float = 1.0
## Multiplica cuánto tarda en olvidar pasillos.
@export var memory_bias: float = 1.0
## Distancia, en celdas, a la que esquiva rivales cuando lleva el tesoro.
@export var evade_range: int = 3
