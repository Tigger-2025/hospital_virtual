## Registro de puntos de interés (POIs) y su disponibilidad. Son datos puros;
## no dibuja nada. Cada POI lo puede ocupar un solo agente a la vez.
##
## Uso: POIRegistry.new(DataLoader.mapa)
##      var id := registro.buscar_libre("medico", rng)
##      if not id.is_empty() and registro.reservar(id, agente_id):
##          ...
##          registro.liberar(id)
extends RefCounted

## id -> {id, name, room, cell (Vector2i), roles, min_ticks, max_ticks}.
var _pois := {}
## id del POI -> id del agente que lo tiene reservado. Los libres no aparecen.
var _ocupantes := {}


## "mapa" es el contenido de map.json (usa "pois").
func _init(mapa: Dictionary) -> void:
	for dato: Dictionary in mapa.get("pois", []):
		var poi := dato.duplicate(true)
		poi["cell"] = Vector2i(int(dato["cell"][0]), int(dato["cell"][1]))
		poi["min_ticks"] = int(dato["min_ticks"])
		poi["max_ticks"] = int(dato["max_ticks"])
		_pois[str(dato["id"])] = poi


## Id de un POI libre y compatible con el rol, elegido al azar con "rng".
## Devuelve "" si no hay ninguno. No lo reserva: para eso está reservar().
func buscar_libre(rol: String, rng: RandomNumberGenerator) -> String:
	var candidatos: Array[String] = []
	for id: String in _pois:
		if not _ocupantes.has(id) and rol in _pois[id]["roles"]:
			candidatos.append(id)
	if candidatos.is_empty():
		return ""
	return candidatos[rng.randi_range(0, candidatos.size() - 1)]


## Aparta el POI para el agente. Devuelve false, sin cambiar nada, si el POI no
## existe, si ya está reservado o si el id del agente está vacío.
## No revisa el rol: ese filtro lo hace buscar_libre().
func reservar(id: String, agente: String) -> bool:
	if agente.is_empty() or not _pois.has(id) or _ocupantes.has(id):
		return false
	_ocupantes[id] = agente
	return true


## Deja libre el POI. Si no existe o ya estaba libre, no hace nada.
func liberar(id: String) -> void:
	_ocupantes.erase(id)


## Deja libres todos los POIs (por ejemplo, antes de cargar una partida).
func liberar_todos() -> void:
	_ocupantes.clear()


## Copia de las reservas: id del POI -> id del agente.
func ocupacion() -> Dictionary:
	return _ocupantes.duplicate()


## Id del agente que tiene reservado el POI, o "" si está libre.
func ocupante(id: String) -> String:
	return _ocupantes.get(id, "")


## Datos del POI (celda, duración, etc.), o un diccionario vacío si no existe.
## Es una copia: modificarla no afecta al registro.
func obtener(id: String) -> Dictionary:
	return _pois.get(id, {}).duplicate(true)
