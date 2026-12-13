## Agente de prueba: la primera persona de people.json va y viene entre dos
## POIs. Es provisional; la máquina de estados (T9) lo sustituye.
extends Node2D

const GridLogic := preload("res://scripts/nav/grid_logic.gd")
const Pathfinder := preload("res://scripts/nav/pathfinder.gd")
const Agent := preload("res://scripts/agents/agent.gd")
const AgentView := preload("res://scripts/view/agent_view.gd")

## Identificadores (en map.json) de los dos extremos del recorrido.
const POI_SALIDA := "escritorio_consulta"
const POI_LLEGADA := "bodega"

var agente: Agent
var vista: AgentView


func _ready() -> void:
	# Si los datos fallaron, DataLoader ya muestra el error.
	if not DataLoader.cargado or DataLoader.personas.is_empty():
		return
	var salida: Variant = _celda_de_poi(POI_SALIDA)
	var llegada: Variant = _celda_de_poi(POI_LLEGADA)
	if salida == null or llegada == null:
		push_warning("Agente de prueba: el mapa no tiene los POIs del recorrido.")
		return
	var persona: Dictionary = DataLoader.personas[0]
	var rol := _rol(persona.get("role", ""))
	agente = Agent.new(salida, float(rol.get("speed", 0.2)))
	agente.id = persona.get("id", "")
	agente.nombre = persona.get("name", "")
	agente.rol = persona.get("role", "")
	agente.ida_y_vuelta = true
	var buscador := Pathfinder.new(GridLogic.new(DataLoader.mapa))
	if not agente.asignar_ruta(buscador.buscar_ruta(salida, llegada)):
		push_warning("Agente de prueba: no hay ruta entre los dos puntos.")
		return
	vista = AgentView.new()
	vista.configurar(agente, Color(str(rol.get("color", "#ffffff"))))
	add_child(vista)
	SimClock.tick.connect(_al_tick)


func _al_tick(_n: int) -> void:
	agente.avanzar_tick()


## Celda del POI con ese id, o null si no existe.
func _celda_de_poi(id: String) -> Variant:
	for poi: Dictionary in DataLoader.mapa.get("pois", []):
		if poi.get("id") == id:
			return Vector2i(int(poi["cell"][0]), int(poi["cell"][1]))
	return null


func _rol(id: String) -> Dictionary:
	for rol: Dictionary in DataLoader.roles:
		if rol.get("id") == id:
			return rol
	return {}
