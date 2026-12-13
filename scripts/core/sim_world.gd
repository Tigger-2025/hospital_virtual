## Mundo de la simulación: las personas, los POIs y el RNG con semilla. Son
## datos puros; no dibuja nada ni conoce el reloj.
##
## Uso: var mundo := SimWorld.new(DataLoader.mapa, DataLoader.roles,
##              DataLoader.personas)
##      mundo.avanzar_tick()  # una vez por tick
extends RefCounted

const GridLogic := preload("res://scripts/nav/grid_logic.gd")
const Pathfinder := preload("res://scripts/nav/pathfinder.gd")
const Agent := preload("res://scripts/agents/agent.gd")
const AgentBrain := preload("res://scripts/agents/agent_brain.gd")
const POIRegistry := preload("res://scripts/poi/poi_registry.gd")

## Semilla por omisión: con la misma, la simulación se repite igual.
const SEMILLA_INICIAL := 2026
## Celdas por tick si el rol no existe o su "speed" no es mayor que cero.
const VELOCIDAD_POR_OMISION := 0.2

## Semilla con la que se inició el RNG.
var semilla := SEMILLA_INICIAL
var rng := RandomNumberGenerator.new()
var grid: GridLogic
var registro: POIRegistry
## Personas, en el mismo orden que en people.json.
var agentes: Array[Agent] = []

var _cerebro: AgentBrain
## id del rol -> sus datos de roles.json.
var _roles := {}


func _init(mapa: Dictionary, roles: Array, personas: Array,
		nueva_semilla: int = SEMILLA_INICIAL) -> void:
	semilla = nueva_semilla
	rng.seed = semilla
	grid = GridLogic.new(mapa)
	registro = POIRegistry.new(mapa)
	_cerebro = AgentBrain.new(registro, Pathfinder.new(grid), rng)
	for rol: Dictionary in roles:
		_roles[str(rol.get("id", ""))] = rol
	_crear_agentes(personas)


## Actualiza a todas las personas.
func avanzar_tick() -> void:
	for agente in agentes:
		_cerebro.actualizar(agente)


## Color del rol según roles.json; blanco si el rol no existe.
func color_de_rol(id: String) -> Color:
	return Color.from_string(str(_roles.get(id, {}).get("color", "")), Color.WHITE)


## Cada persona empieza en una celda de pasillo elegida al azar, sin repetir
## mientras alcancen.
func _crear_agentes(personas: Array) -> void:
	var libres: Array[Vector2i] = []
	for persona: Dictionary in personas:
		if libres.is_empty():
			libres = _celdas_de_salida()
		if libres.is_empty():
			push_warning("SimWorld: el mapa no tiene celdas caminables.")
			return
		var indice := rng.randi_range(0, libres.size() - 1)
		var rol := str(persona.get("role", ""))
		var agente := Agent.new(libres[indice], _velocidad_de_rol(rol))
		libres.remove_at(indice)
		agente.id = str(persona.get("id", ""))
		agente.nombre = str(persona.get("name", ""))
		agente.rol = rol
		agentes.append(agente)


## Las celdas de pasillo; si el mapa no tiene, cualquiera caminable.
func _celdas_de_salida() -> Array[Vector2i]:
	var pasillos: Array[Vector2i] = []
	var caminables: Array[Vector2i] = []
	for y in grid.alto:
		for x in grid.ancho:
			var celda := Vector2i(x, y)
			if grid.es_caminable(celda):
				caminables.append(celda)
				if grid.tipo(celda) == GridLogic.Tipo.PASILLO:
					pasillos.append(celda)
	return caminables if pasillos.is_empty() else pasillos


func _velocidad_de_rol(id: String) -> float:
	var velocidad := float(_roles.get(id, {}).get("speed", 0.0))
	if velocidad > 0.0:
		return velocidad
	push_warning("SimWorld: el rol \"%s\" no existe o no tiene velocidad válida." % id)
	return VELOCIDAD_POR_OMISION
