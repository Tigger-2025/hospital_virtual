## Crea una vista (AgentView) por cada persona del mundo, con el color de su
## rol. Solo lee el estado de la simulación.
extends Node2D

const AgentView := preload("res://scripts/view/agent_view.gd")
const Simulacion := preload("res://scripts/core/simulacion.gd")

## Debe estar antes que este nodo en la escena, para que ya tenga su mundo.
@export var simulacion: Simulacion


func _ready() -> void:
	if simulacion == null or simulacion.mundo == null:
		return
	for agente in simulacion.mundo.agentes:
		var vista := AgentView.new()
		vista.name = agente.id.validate_node_name()
		vista.configurar(agente, simulacion.mundo.color_de_rol(agente.rol))
		add_child(vista)
