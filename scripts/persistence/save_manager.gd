## Guardado y carga de la partida (autoload "SaveManager").
##
## La partida es un JSON con la versión del formato, la semilla y el estado del
## RNG, el tick y la hora, las personas y la ocupación de los POIs. Antes de
## cargar se revisa el archivo completo: si algo no cuadra, se muestra un aviso
## y la simulación se queda como estaba. La pausa y la velocidad no se guardan.
extends Node

const SimWorld := preload("res://scripts/core/sim_world.gd")
const Agent := preload("res://scripts/agents/agent.gd")

## Versión del formato; súbela si cambia lo que se guarda.
const VERSION := 1
const RUTA_PARTIDA := "user://saves/partida.json"

## Archivo de la partida; las pruebas lo cambian para no pisar la real.
var ruta := RUTA_PARTIDA
## Mundo que se guarda y se carga; lo asigna simulacion.gd.
var mundo: SimWorld
## Texto del último aviso ("" si la última operación salió bien).
var ultimo_aviso := ""

var _ventana: AcceptDialog


## Escribe la partida. Devuelve false, y avisa, si no se pudo.
func guardar() -> bool:
	ultimo_aviso = ""
	if mundo == null:
		return _avisar("No hay ninguna simulación que guardar.")
	var carpeta := ruta.get_base_dir()
	# Se escribe aparte y luego se renombra: si algo falla a la mitad, la
	# partida anterior queda intacta.
	var temporal := ruta + ".tmp"
	if DirAccess.make_dir_recursive_absolute(carpeta) != OK:
		return _avisar("No se pudo crear la carpeta de partidas:\n%s" % carpeta)
	var archivo := FileAccess.open(temporal, FileAccess.WRITE)
	if archivo == null:
		return _avisar("No se pudo escribir la partida:\n%s" % ruta)
	# Con precisión completa, para no redondear el avance entre celdas.
	var escrito := archivo.store_string(JSON.stringify(_estado(), "\t", true, true))
	archivo.close()
	if not escrito or DirAccess.rename_absolute(temporal, ruta) != OK:
		return _avisar("No se pudo escribir la partida:\n%s" % ruta)
	print("SaveManager: partida guardada en %s" % ProjectSettings.globalize_path(ruta))
	return true


## Restaura la partida. Devuelve false, y avisa, sin cambiar nada, si no se pudo.
func cargar() -> bool:
	ultimo_aviso = ""
	if mundo == null:
		return _avisar("No hay ninguna simulación en la cual cargar la partida.")
	if not FileAccess.file_exists(ruta):
		return _avisar("Todavía no hay una partida guardada.\nUsa Guardar (F5) primero.")
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(ruta)) != OK or not json.data is Dictionary:
		return _avisar("El archivo de la partida está dañado y no se cargó:\n%s" % ruta)
	var datos: Dictionary = json.data
	var version: Variant = datos.get("version")
	if not _es_numero(version) or version != VERSION:
		var otra := "desconocida"
		if _es_natural(version):
			otra = str(int(version))
		return _avisar(("La partida es de otra versión (%s) y este programa usa la %d.\n"
				+ "No se cargó.") % [otra, VERSION])
	var problema := _revisar(datos)
	if not problema.is_empty():
		return _avisar("La partida no se cargó: %s." % problema)
	_aplicar(datos)
	print("SaveManager: partida cargada (tick %d)." % SimClock.tick_actual)
	return true


## Todo lo que se guarda, listo para convertirse a JSON.
func _estado() -> Dictionary:
	var agentes := []
	for agente in mundo.agentes:
		# Solo las celdas que faltan, empezando por la actual.
		var pendiente := agente.ruta.slice(agente.indice)
		if pendiente.is_empty():
			pendiente = [agente.celda]
		agentes.append({
			"id": agente.id,
			"celda": _a_par(agente.celda),
			"estado": Agent.Estado.find_key(agente.estado),
			"poi": agente.poi_id,
			"ticks_restantes": agente.ticks_restantes,
			"destino": _a_par(pendiente.back()),
			"ruta": pendiente.map(_a_par),
			"progreso": agente.progreso,
		})
	return {
		"version": VERSION,
		# Como texto: son enteros de 64 bits y JSON perdería precisión.
		"rng": {"semilla": str(mundo.semilla), "estado": str(mundo.rng.state)},
		"tick": SimClock.tick_actual,
		"hora": SimClock.hora_texto(),
		"agentes": agentes,
		"pois": mundo.registro.ocupacion(),
	}


## Devuelve "" si la partida se puede aplicar al mundo actual; si no, el motivo.
func _revisar(datos: Dictionary) -> String:
	var rng: Variant = datos.get("rng")
	if not rng is Dictionary or not _es_entero_en_texto(rng.get("semilla")) \
			or not _es_entero_en_texto(rng.get("estado")):
		return "faltan los datos del azar (RNG)"
	if not _es_natural(datos.get("tick")):
		return "el tick no es válido"
	var agentes: Variant = datos.get("agentes")
	var pois: Variant = datos.get("pois")
	if not agentes is Array or not pois is Dictionary:
		return "faltan las personas o los POIs"

	var faltan := {}
	for agente in mundo.agentes:
		faltan[agente.id] = true
	if agentes.size() != faltan.size():
		return "las personas no son las mismas que en people.json"
	var reservas := {}
	for dato: Variant in agentes:
		if not dato is Dictionary or not faltan.erase(dato.get("id")):
			return "las personas no son las mismas que en people.json"
		var problema := _revisar_agente(dato, reservas)
		if not problema.is_empty():
			return "%s (persona %s)" % [problema, dato["id"]]
	if reservas != pois:
		return "la ocupación de los POIs no coincide con las personas"
	return ""


## Revisa una persona y anota en "reservas" el POI que ocupa.
func _revisar_agente(dato: Dictionary, reservas: Dictionary) -> String:
	var estado: Variant = dato.get("estado")
	var poi: Variant = dato.get("poi")
	if not estado is String or not Agent.Estado.has(estado) or not poi is String:
		return "el estado o el POI no son válidos"
	var progreso: Variant = dato.get("progreso")
	if not _es_natural(dato.get("ticks_restantes")) or not _es_numero(progreso) \
			or progreso < 0.0 or progreso >= 1.0:
		return "los tiempos o el avance no son válidos"

	var ruta_guardada: Variant = dato.get("ruta")
	if not ruta_guardada is Array or ruta_guardada.is_empty():
		return "falta la ruta"
	var anterior := Vector2i.ZERO
	for i in ruta_guardada.size():
		if not _es_celda(ruta_guardada[i]):
			return "la ruta pasa por un muro o fuera del mapa"
		var celda := _a_celda(ruta_guardada[i])
		if i > 0 and (celda - anterior).length_squared() != 1:
			return "la ruta tiene saltos"
		anterior = celda
	if dato.get("celda") != ruta_guardada.front() or dato.get("destino") != ruta_guardada.back():
		return "la ruta no coincide con la celda o el destino"

	var necesita_poi: bool = Agent.Estado[estado] in [
			Agent.Estado.CAMINAR, Agent.Estado.TRABAJAR, Agent.Estado.LIBERAR]
	if necesita_poi == poi.is_empty():
		return "el estado no corresponde con el POI"
	if poi.is_empty():
		return ""
	var datos_poi := mundo.registro.obtener(poi)
	if datos_poi.is_empty():
		return "el POI \"%s\" no existe en map.json" % poi
	if reservas.has(poi):
		return "el POI \"%s\" está reservado dos veces" % poi
	if _a_celda(dato["destino"]) != datos_poi["cell"]:
		return "el POI \"%s\" cambió de lugar" % poi
	reservas[poi] = dato["id"]
	return ""


## Pone en el mundo y en el reloj una partida ya revisada. Las personas se
## modifican sin crearlas de nuevo, así que sus vistas siguen siendo válidas.
func _aplicar(datos: Dictionary) -> void:
	mundo.semilla = str(datos["rng"]["semilla"]).to_int()
	# Primero la semilla: al asignarla se reinicia el estado.
	mundo.rng.seed = mundo.semilla
	mundo.rng.state = str(datos["rng"]["estado"]).to_int()

	var por_id := {}
	for dato: Dictionary in datos["agentes"]:
		por_id[dato["id"]] = dato
	mundo.registro.liberar_todos()
	for agente in mundo.agentes:
		var dato: Dictionary = por_id[agente.id]
		var pendiente: Array[Vector2i] = []
		for par: Array in dato["ruta"]:
			pendiente.append(_a_celda(par))
		agente.celda = pendiente[0]
		agente.ruta = pendiente
		agente.indice = 0
		agente.progreso = float(dato["progreso"])
		# Sin paso anterior: la vista la dibuja justo donde quedó.
		agente.posicion_anterior = agente.posicion()
		agente.estado = Agent.Estado[dato["estado"]]
		agente.ticks_restantes = int(dato["ticks_restantes"])
		agente.poi_id = dato["poi"]
		if not agente.poi_id.is_empty():
			mundo.registro.reservar(agente.poi_id, agente.id)
	SimClock.reiniciar(int(datos["tick"]))


func _a_par(celda: Vector2i) -> Array:
	return [celda.x, celda.y]


func _a_celda(par: Array) -> Vector2i:
	return Vector2i(int(par[0]), int(par[1]))


## Verdadero si es un par [x, y] de una celda caminable del mapa.
func _es_celda(valor: Variant) -> bool:
	return valor is Array and valor.size() == 2 and _es_natural(valor[0]) \
			and _es_natural(valor[1]) and mundo.grid.es_caminable(_a_celda(valor))


func _es_numero(valor: Variant) -> bool:
	return valor is float or valor is int


## Número entero de cero en adelante (JSON los entrega como decimales).
func _es_natural(valor: Variant) -> bool:
	return _es_numero(valor) and valor >= 0 and valor == floorf(valor)


func _es_entero_en_texto(valor: Variant) -> bool:
	return valor is String and valor.is_valid_int()


## Muestra el mensaje en una ventana. Siempre devuelve false.
func _avisar(mensaje: String) -> bool:
	ultimo_aviso = mensaje
	push_warning("SaveManager: " + mensaje)
	if _ventana == null:
		_ventana = AcceptDialog.new()
		_ventana.title = "Partida"
		_ventana.dialog_autowrap = true
		_ventana.min_size = Vector2i(460, 160)
		_ventana.ok_button_text = "Cerrar"
		add_child(_ventana)
	_ventana.dialog_text = mensaje
	_ventana.popup_centered()
	return false
