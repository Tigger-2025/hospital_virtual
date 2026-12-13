# Prueba de los JSON de datos. Uso:
# godot_console --headless --path . --script res://tests/test_data.gd
extends SceneTree

var errores := 0


func revisar(condicion: bool, mensaje: String) -> void:
	if not condicion:
		errores += 1
		printerr("FALLA: " + mensaje)


func leer(ruta: String) -> Dictionary:
	var json := JSON.new()
	var error := json.parse(FileAccess.get_file_as_string(ruta))
	revisar(error == OK, "%s línea %d: %s" % [ruta, json.get_error_line(), json.get_error_message()])
	if error != OK or not json.data is Dictionary:
		return {}
	revisar(json.data.get("version") == 1.0, ruta + " no tiene version 1")
	return json.data


func _init() -> void:
	var mapa := leer("res://data/map.json")
	var roles := leer("res://data/roles.json")
	var gente := leer("res://data/people.json")
	if errores == 0:
		validar(mapa, roles.roles, gente.people)
	print("test_data: %s" % ("OK" if errores == 0 else "%d fallas" % errores))
	quit(0 if errores == 0 else 1)


func validar(mapa: Dictionary, roles: Array, gente: Array) -> void:
	var ancho := int(mapa.width)
	var alto := int(mapa.height)
	var filas: Array = mapa.rows
	revisar(ancho == 40 and alto == 25, "la cuadrícula no es de 40x25")
	revisar(filas.size() == alto, "número de filas distinto de height")
	for fila: String in filas:
		revisar(fila.length() == ancho, "fila de largo distinto de width")
		for letra in fila:
			revisar(mapa.legend.has(letra), "letra sin leyenda: " + letra)
	if errores > 0:
		return

	var ids_rol := {}
	for rol: Dictionary in roles:
		ids_rol[rol.id] = true
		revisar(Color.html_is_valid(rol.color), "color inválido en " + rol.id)
		revisar(rol.speed > 0.0 and rol.speed <= 1.0, "velocidad inválida en " + rol.id)
	for id in ["medico", "enfermeria", "paciente", "intendencia"]:
		revisar(ids_rol.has(id), "falta el rol " + id)

	var cuartos := {}
	for cuarto: Dictionary in mapa.rooms:
		var r: Array = cuarto.rect
		cuartos[cuarto.id] = Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))
	revisar(cuartos.size() == 6, "no hay 6 habitaciones")

	var pois: Array = mapa.pois
	revisar(pois.size() >= 12, "hay menos de 12 POIs")
	var ids_poi := {}
	var celdas_poi := {}
	for poi: Dictionary in pois:
		var celda := Vector2i(int(poi.cell[0]), int(poi.cell[1]))
		ids_poi[poi.id] = true
		celdas_poi[celda] = true
		revisar(filas[celda.y][celda.x] == "P", "la celda de %s no está marcada con P" % poi.id)
		revisar(cuartos.has(poi.room) and cuartos[poi.room].has_point(celda), "%s está fuera de su habitación" % poi.id)
		revisar(not poi.roles.is_empty(), poi.id + " sin roles")
		for rol in poi.roles:
			revisar(ids_rol.has(rol), "%s usa un rol inexistente" % poi.id)
		revisar(poi.min_ticks > 0 and poi.max_ticks >= poi.min_ticks, "duración inválida en " + poi.id)
	revisar(ids_poi.size() == pois.size(), "ids de POI repetidos")
	revisar(celdas_poi.size() == pois.size(), "dos POIs en la misma celda")
	var marcas := 0
	for fila: String in filas:
		marcas += fila.count("P")
	revisar(marcas == pois.size(), "hay celdas P sin POI")

	revisar(gente.size() == 15, "no hay 15 personas")
	var ids_persona := {}
	for persona: Dictionary in gente:
		ids_persona[persona.id] = true
		revisar(not persona.name.is_empty(), "persona sin nombre")
		revisar(ids_rol.has(persona.role), "rol inexistente en " + persona.id)
	revisar(ids_persona.size() == gente.size(), "ids de persona repetidos")

	# Todas las celdas caminables deben estar conectadas (4 direcciones).
	var caminables := {}
	for y in alto:
		for x in ancho:
			if filas[y][x] != "#":
				caminables[Vector2i(x, y)] = true
	var visitadas := {caminables.keys()[0]: true}
	var pendientes: Array = visitadas.keys()
	while not pendientes.is_empty():
		var actual: Vector2i = pendientes.pop_back()
		for paso in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var vecina: Vector2i = actual + paso
			if caminables.has(vecina) and not visitadas.has(vecina):
				visitadas[vecina] = true
				pendientes.append(vecina)
	revisar(visitadas.size() == caminables.size(), "hay zonas caminables aisladas")
