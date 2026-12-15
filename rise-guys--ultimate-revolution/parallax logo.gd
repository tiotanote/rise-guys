extends Node2D

@export var intensidad_movimiento: float = 20.0
@export var suavizado: float = 5.0

var posicion_inicial: Vector2

func _ready() -> void:
	posicion_inicial = position

func _process(delta: float) -> void:
	var tamano_pantalla = get_viewport().get_visible_rect().size
	if tamano_pantalla == Vector2.ZERO:
		return

	var pos_mouse = get_viewport().get_mouse_position().clamp(Vector2.ZERO, tamano_pantalla)
	var offset_normalizado = (pos_mouse / tamano_pantalla) * 2.0 - Vector2.ONE
	var posicion_objetivo = posicion_inicial - (offset_normalizado * intensidad_movimiento)

	position = position.lerp(posicion_objetivo, suavizado * delta)
