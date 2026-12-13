## Máquina de estados de las personas. Son datos puros; no dibuja nada.
##
## INACTIVO -> BUSCAR_POI -> CAMINAR -> TRABAJAR(N ticks) -> LIBERAR -> INACTIVO
##
## Si no hay POI libre o no hay ruta, la persona regresa a INACTIVO, espera
## ESPERA_REINTENTO ticks y vuelve a buscar.
##
## Uso: un solo cerebro sirve para todos; actualizar(agente) una vez por tick.
extends RefCounted

const Agent := preload("res://scripts/agents/agent.gd")
const Pathfinder := preload("res://scripts/nav/pathfinder.gd")
const POIRegistry := preload("res://scripts/poi/poi_registry.gd")

const ESPERA_REINTENTO := 20

var _registro: POIRegistry
var _buscador: Pathfinder
var _rng: RandomNumberGenerator


func _init(registro: POIRegistry, buscador: Pathfinder, rng: RandomNumberGenerator) -> void:
	_registro = registro
	_buscador = buscador
	_rng = rng


## Avanza un tick: mueve a la persona y, si toca, la pasa al siguiente estado.
func actualizar(agente: Agent) -> void:
	# Se llama en todos los estados: si está quieta, así la vista no repite
	# el último paso.
	agente.avanzar_tick()
	match agente.estado:
		Agent.Estado.INACTIVO:
			agente.ticks_restantes = maxi(agente.ticks_restantes - 1, 0)
			if agente.ticks_restantes == 0:
				agente.estado = Agent.Estado.BUSCAR_POI
		Agent.Estado.BUSCAR_POI:
			_buscar_poi(agente)
		Agent.Estado.CAMINAR:
			if agente.en_destino():
				_empezar_trabajo(agente)
		Agent.Estado.TRABAJAR:
			agente.ticks_restantes = maxi(agente.ticks_restantes - 1, 0)
			if agente.ticks_restantes == 0:
				agente.estado = Agent.Estado.LIBERAR
		Agent.Estado.LIBERAR:
			_registro.liberar(agente.poi_id)
			agente.poi_id = ""
			agente.estado = Agent.Estado.INACTIVO


## Reserva un POI libre para su rol y traza la ruta hacia él.
func _buscar_poi(agente: Agent) -> void:
	var id := _registro.buscar_libre(agente.rol, _rng)
	if id.is_empty() or not _registro.reservar(id, agente.id):
		_esperar(agente)
		return
	var destino: Vector2i = _registro.obtener(id)["cell"]
	if not agente.asignar_ruta(_buscador.buscar_ruta(agente.celda, destino)):
		_registro.liberar(id)
		_esperar(agente)
		return
	agente.poi_id = id
	agente.estado = Agent.Estado.CAMINAR


func _empezar_trabajo(agente: Agent) -> void:
	var poi := _registro.obtener(agente.poi_id)
	agente.ticks_restantes = _rng.randi_range(poi["min_ticks"], poi["max_ticks"])
	agente.estado = Agent.Estado.TRABAJAR


func _esperar(agente: Agent) -> void:
	agente.ticks_restantes = ESPERA_REINTENTO
	agente.estado = Agent.Estado.INACTIVO
