# Prueba del registro de POIs: reservas, liberación y filtro por rol. Uso:
# godot_console --headless --path . --script res://tests/test_poi_registry.gd
extends SceneTree

const POIRegistry := preload("res://scripts/poi/poi_registry.gd")

var errores := 0
var mapa: Dictionary


func revisar(condicion: bool, mensaje: String) -> void:
	if not condicion:
		errores += 1
		printerr("FALLA: " + mensaje)


func _init() -> void:
	mapa = JSON.parse_string(FileAccess.get_file_as_string("res://data/map.json"))
	probar_tres_reservas_simultaneas()
	probar_filtro_por_rol()
	probar_reservar_y_liberar()
	probar_reproducible()
	print("test_poi_registry: %s" % ("OK" if errores == 0 else "%d fallas" % errores))
	quit(0 if errores == 0 else 1)


# Tres agentes del mismo rol piden POI en el mismo tick, sin liberar entre sí.
func probar_tres_reservas_simultaneas() -> void:
	for semilla in 200:
		var registro := POIRegistry.new(mapa)
		var rng := crear_rng(semilla)
		var reservados: Array[String] = []
		for agente in ["p08", "p09", "p10"]:
			var id := registro.buscar_libre("paciente", rng)
			revisar(not id.is_empty(), "sin POI para " + agente)
			revisar(not id in reservados, "se entregó dos veces " + id)
			revisar(registro.reservar(id, agente), "no se pudo reservar " + id)
			reservados.append(id)
			if semilla == 0:
				print("Reserva: %s -> %s" % [agente, id])
		for i in reservados.size():
			revisar(registro.ocupante(reservados[i]) == ["p08", "p09", "p10"][i],
					"ocupante equivocado en " + reservados[i])

	# Los tres buscan antes de que alguno reserve y coinciden: solo gana el primero.
	var registro := POIRegistry.new(mapa)
	var id := registro.buscar_libre("paciente", crear_rng(1))
	revisar(registro.reservar(id, "p08"), "el primero debía reservar")
	revisar(not registro.reservar(id, "p09"), "el segundo no debía reservar")
	revisar(not registro.reservar(id, "p10"), "el tercero no debía reservar")
	revisar(registro.ocupante(id) == "p08", "cambió el ocupante")


func probar_filtro_por_rol() -> void:
	for rol in ["medico", "enfermeria", "paciente", "intendencia"]:
		var registro := POIRegistry.new(mapa)
		var rng := crear_rng(7)
		var compatibles: Array = []
		for poi: Dictionary in mapa.pois:
			if rol in poi.roles:
				compatibles.append(poi.id)
		# Se reservan todos: deben salir exactamente los compatibles.
		var entregados: Array = []
		var id := registro.buscar_libre(rol, rng)
		while not id.is_empty() and entregados.size() <= mapa.pois.size():
			revisar(registro.reservar(id, "a%d" % entregados.size()), "no reservó " + id)
			entregados.append(id)
			id = registro.buscar_libre(rol, rng)
		compatibles.sort()
		entregados.sort()
		revisar(entregados == compatibles, "POIs incorrectos para " + rol)
		print("Rol %s: %d POIs compatibles" % [rol, entregados.size()])
	revisar(POIRegistry.new(mapa).buscar_libre("visitante", crear_rng(1)) == "",
			"un rol desconocido no debe recibir POI")


func probar_reservar_y_liberar() -> void:
	var registro := POIRegistry.new({"pois": [
		{"id": "cama", "cell": [2.0, 3.0], "roles": ["paciente"],
				"min_ticks": 10.0, "max_ticks": 20.0},
	]})
	var rng := crear_rng(3)
	var poi := registro.obtener("cama")
	revisar(poi.cell == Vector2i(2, 3) and poi.min_ticks == 10 and poi.max_ticks == 20,
			"datos mal convertidos")
	poi.roles.append("medico")
	revisar(registro.buscar_libre("medico", rng) == "", "obtener() no devolvió una copia")

	revisar(not registro.reservar("no_existe", "p01"), "reservó un POI inexistente")
	revisar(not registro.reservar("cama", ""), "reservó sin agente")
	revisar(registro.reservar("cama", "p08"), "no reservó la cama")
	revisar(not registro.reservar("cama", "p08"), "reservó dos veces")
	revisar(registro.buscar_libre("paciente", rng) == "", "entregó un POI ocupado")
	registro.liberar("cama")
	registro.liberar("cama")
	registro.liberar("no_existe")
	revisar(registro.ocupante("cama") == "", "sigue ocupada tras liberar")
	revisar(registro.buscar_libre("paciente", rng) == "cama", "no volvió a estar libre")
	revisar(registro.reservar("cama", "p09"), "no se pudo reservar tras liberar")
	revisar(registro.obtener("no_existe").is_empty(), "datos de un POI inexistente")


func probar_reproducible() -> void:
	var a := elecciones(42)
	revisar(a == elecciones(42), "la misma semilla dio resultados distintos")
	revisar(a != elecciones(43), "otra semilla dio la misma secuencia")


func elecciones(semilla: int) -> Array:
	var registro := POIRegistry.new(mapa)
	var rng := crear_rng(semilla)
	var lista: Array = []
	for i in 20:
		lista.append(registro.buscar_libre("paciente", rng))
	return lista


func crear_rng(semilla: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	return rng
