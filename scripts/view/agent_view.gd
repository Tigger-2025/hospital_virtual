## Dibuja un agente como un círculo del color de su rol. Solo lee su estado:
## en cada cuadro interpola entre la posición del tick anterior y la actual.
extends Node2D

const GridLogic := preload("res://scripts/nav/grid_logic.gd")
const Agent := preload("res://scripts/agents/agent.gd")

const RADIO := GridLogic.TAM_CELDA * 0.38

var agente: Agent
var color := Color.WHITE


func configurar(nuevo_agente: Agent, nuevo_color: Color) -> void:
	agente = nuevo_agente
	color = nuevo_color
	actualizar(1.0)
	queue_redraw()


func _process(_delta: float) -> void:
	if agente != null:
		actualizar(SimClock.fraccion_tick())


## Coloca el nodo según la fracción (0 a 1) transcurrida del tick en curso.
func actualizar(fraccion: float) -> void:
	var en_celdas := agente.posicion_anterior.lerp(agente.posicion(), fraccion)
	position = (en_celdas + Vector2(0.5, 0.5)) * GridLogic.TAM_CELDA


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIO, color)
	draw_arc(Vector2.ZERO, RADIO, 0.0, TAU, 32, color.darkened(0.5), 2.0, true)
