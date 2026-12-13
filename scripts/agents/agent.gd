## Agente lógico: avanza por las celdas de una ruta, un poco en cada tick.
## Son datos puros; no dibuja nada ni conoce el reloj.
##
## Uso: asignar_ruta(ruta) y luego avanzar_tick() una vez por tick.
extends RefCounted

## Estados del ciclo de una persona; los cambia agent_brain.gd.
enum Estado { INACTIVO, BUSCAR_POI, CAMINAR, TRABAJAR, LIBERAR }

## Tolerancia para que la suma de decimales (10 x 0.1) complete la celda.
const _EPSILON := 0.000001

var id := ""
var nombre := ""
var rol := ""
var estado := Estado.INACTIVO
## Id del POI que tiene reservado, o "" si no tiene ninguno.
var poi_id := ""
## Ticks que faltan para terminar la espera (INACTIVO) o el trabajo (TRABAJAR).
var ticks_restantes := 0
## Celda que ocupa; cambia hasta que termina de llegar a la siguiente.
var celda := Vector2i.ZERO
## Celdas que recorre en cada tick (viene de "speed" en roles.json).
var velocidad := 0.0
## Celdas a recorrer, incluidas la de salida y la de llegada.
var ruta: Array[Vector2i] = []
## Posición en "ruta" de la celda actual.
var indice := 0
## Avance hacia la siguiente celda, de 0 a 1.
var progreso := 0.0
## Si es verdadero, al llegar regresa por la misma ruta, sin fin.
var ida_y_vuelta := false
## Posición (en celdas) antes del último tick; sirve para interpolar la vista.
var posicion_anterior := Vector2.ZERO


func _init(celda_inicial := Vector2i.ZERO, celdas_por_tick := 0.0) -> void:
	celda = celda_inicial
	velocidad = celdas_por_tick
	posicion_anterior = Vector2(celda)


## La ruta debe empezar en la celda actual. Devuelve false si no es así.
func asignar_ruta(nueva: Array[Vector2i]) -> bool:
	if nueva.is_empty() or nueva[0] != celda:
		return false
	ruta = nueva.duplicate()
	indice = 0
	progreso = 0.0
	posicion_anterior = Vector2(celda)
	return true


## Verdadero si no le quedan celdas por recorrer.
func en_destino() -> bool:
	return indice >= ruta.size() - 1


## Posición actual en celdas, incluido el avance parcial.
func posicion() -> Vector2:
	if en_destino():
		return Vector2(celda)
	return Vector2(celda).lerp(Vector2(ruta[indice + 1]), progreso)


## Avanza lo que corresponde a un tick de simulación.
func avanzar_tick() -> void:
	posicion_anterior = posicion()
	if en_destino():
		_dar_vuelta()
		if en_destino():
			return
	progreso += velocidad
	while progreso >= 1.0 - _EPSILON and not en_destino():
		progreso = maxf(progreso - 1.0, 0.0)
		indice += 1
		celda = ruta[indice]
	# Al llegar se descarta el sobrante: la siguiente ruta empieza de cero.
	if en_destino():
		progreso = 0.0


## Invierte la ruta recorrida para regresar al punto de salida.
func _dar_vuelta() -> void:
	if ida_y_vuelta and ruta.size() > 1:
		ruta.reverse()
		indice = 0
