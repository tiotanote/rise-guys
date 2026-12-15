extends Sprite2D

@export var intensidad_movimiento: float = 20.0
@export var suavizado: float = 5.0

var posicion_inicial: Vector2

func _ready() -> void:
	posicion_inicial = position

func _process(delta: float) -> void:
	# Usamos get_visible_rect().size para obtener el tamaño real de la ventana
	var tamano_pantalla = get_viewport().get_visible_rect().size
	
	# Evitamos divisiones por cero si la ventana aún está cargando
	if tamano_pantalla == Vector2.ZERO:
		return
		
	var pos_mouse = get_viewport().get_mouse_position()
	
	# Limitamos el mouse dentro de los bordes de la ventana
	pos_mouse = pos_mouse.clamp(Vector2.ZERO, tamano_pantalla)
	
	# Calculamos el desplazamiento normalizado (-1.0 a 1.0)
	var offset_normalizado = (pos_mouse / tamano_pantalla) * 2.0 - Vector2.ONE
	
	# Movemos al lado contrario
	var posicion_objetivo = posicion_inicial - (offset_normalizado * intensidad_movimiento)
	
	position = position.lerp(posicion_objetivo, suavizado * delta)
