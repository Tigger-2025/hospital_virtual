## Cámara del mapa: zoom con la rueda del ratón (hacia el cursor) y paneo
## arrastrando con el clic medio o el izquierdo. Al iniciar muestra el mapa
## completo y centrado.
extends Camera2D

## Cuánto cambia el zoom con cada paso de la rueda.
const PASO_ZOOM := 1.15
## Límites de zoom (1 = un píxel del mundo por píxel de pantalla).
const ZOOM_MINIMO := 0.5
const ZOOM_MAXIMO := 4.0
## Fracción de la ventana que ocupa el mapa al encuadrarlo.
const MARGEN_ENCUADRE := 0.95
const _BOTONES_PANEO := MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_MIDDLE

## Vista del mapa a encuadrar (usa su propiedad "area").
@export var vista_mapa: Node2D

var _area := Rect2()
var _zoom_minimo := ZOOM_MINIMO


func _ready() -> void:
	make_current()
	if vista_mapa != null and vista_mapa.area.has_area():
		encuadrar(vista_mapa.area)


## Centra la cámara en el área y ajusta el zoom para que se vea completa.
func encuadrar(area: Rect2) -> void:
	_area = area
	var proporcion := get_viewport_rect().size / area.size
	var ajuste := minf(minf(proporcion.x, proporcion.y) * MARGEN_ENCUADRE, ZOOM_MAXIMO)
	# Un mapa muy grande puede necesitar alejarse más que el mínimo normal.
	_zoom_minimo = minf(ZOOM_MINIMO, ajuste)
	zoom = Vector2(ajuste, ajuste)
	position = area.get_center()


# Se usa _unhandled_input para que los clics sobre la interfaz no muevan el mapa.
func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMouseButton and evento.pressed:
		if evento.button_index == MOUSE_BUTTON_WHEEL_UP:
			_acercar(PASO_ZOOM, evento.position)
		elif evento.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_acercar(1.0 / PASO_ZOOM, evento.position)
	elif evento is InputEventMouseMotion and evento.button_mask & _BOTONES_PANEO:
		_mover(-evento.relative / zoom.x)


## Multiplica el zoom dejando fijo el punto del mapa que está bajo el cursor.
func _acercar(factor: float, cursor: Vector2) -> void:
	var anterior := zoom.x
	var nuevo := clampf(anterior * factor, _zoom_minimo, ZOOM_MAXIMO)
	zoom = Vector2(nuevo, nuevo)
	var desde_centro := cursor - get_viewport_rect().size / 2.0
	_mover(desde_centro / anterior - desde_centro / nuevo)


## Desplaza la cámara sin que su centro salga del mapa.
func _mover(desplazamiento: Vector2) -> void:
	position += desplazamiento
	if _area.has_area():
		position = position.clamp(_area.position, _area.end)
