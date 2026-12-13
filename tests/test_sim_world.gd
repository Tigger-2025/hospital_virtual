# Prueba de SimWorld y la máquina de estados. Uso:
# godot_console --headless --path . --script res://tests/test_sim_world.gd
extends SceneTree

const Agent := preload("res://scripts/agents/agent.gd")

## 60 s lógicos a 10 ticks por segundo.
const MAX_TICKS_SIN_CAMBIO := 600

var SimWorld: GDScript
var errores := 0
var datos := {}


func revisar(condicion: bool, mensaje: String) -> void:
	if not condicion:
		errores += 1
		printerr("FALLA: " + mensaje)


## Vigila un mundo tick por tick: orden de estados, tiempos y reservas.
class Vigia:
	var prueba: SceneTree
	var mundo: RefCounted
	var ticks := 0
	var estados := {}
	var desde := {}
	## Ciclos completos (pasos por LIBERAR) de cada persona.
	var ciclos := {}
	## Estado -> máximo de ticks seguidos que alguien pasó en él.
	var maximo := {}

	func _init(quien: SceneTree, nuevo_mundo: RefCounted) -> void:
		prueba = quien
		mundo = nuevo_mundo
		for a in mundo.agentes:
			estados[a.id] = a.estado
			desde[a.id] = 0
			ciclos[a.id] = 0

	func revisar_tick() -> void:
		ticks += 1
		var ocupados := {}
		for a in mundo.agentes:
			var antes: int = estados[a.id]
			var duracion: int = ticks - desde[a.id]
			maximo[antes] = maxi(maximo.get(antes, 0), duracion)
			if a.estado != antes:
				var validos := [(antes + 1) % 5]
				# Sin POI o sin ruta se regresa a esperar.
				if antes == Agent.Estado.BUSCAR_POI:
					validos.append(Agent.Estado.INACTIVO)
				prueba.revisar(a.estado in validos,
						"%s pasó de %d a %d" % [a.id, antes, a.estado])
				if antes == Agent.Estado.LIBERAR:
					ciclos[a.id] += 1
				estados[a.id] = a.estado
				desde[a.id] = ticks
			if a.poi_id.is_empty():
				prueba.revisar(a.estado in [Agent.Estado.INACTIVO, Agent.Estado.BUSCAR_POI],
						"%s trabaja sin POI" % a.id)
			else:
				prueba.revisar(not ocupados.has(a.poi_id), "dos personas en " + a.poi_id)
				prueba.revisar(mundo.registro.ocupante(a.poi_id) == a.id,
						"reserva inconsistente de " + a.poi_id)
				ocupados[a.poi_id] = true
			if a.estado == Agent.Estado.TRABAJAR:
				prueba.revisar(a.celda == mundo.registro.obtener(a.poi_id)["cell"],
						"%s trabaja fuera de su POI" % a.id)

	## Nadie debe pasar más de 60 s lógicos en un mismo estado.
	func revisar_final(nombre: String) -> void:
		for estado: int in maximo:
			prueba.revisar(maximo[estado] <= MAX_TICKS_SIN_CAMBIO,
					"%s: %d ticks en el estado %d" % [nombre, maximo[estado], estado])
		for id: String in ciclos:
			prueba.revisar(ciclos[id] >= 5,
					"%s: %s solo completó %d ciclos" % [nombre, id, ciclos[id]])
		print("%s: %d ticks, máximo por estado %s, ciclos de %d a %d" % [
				nombre, ticks, maximo, ciclos.values().min(), ciclos.values().max()])


func _initialize() -> void:
	ejecutar()


func ejecutar() -> void:
	# Los autoloads todavía no están en el árbol durante _initialize.
	await process_frame
	SimWorld = load("res://scripts/core/sim_world.gd")
	for archivo: String in ["map", "roles", "people"]:
		datos[archivo] = JSON.parse_string(
				FileAccess.get_file_as_string("res://data/%s.json" % archivo))
	probar_creacion()
	probar_reintento_sin_poi()
	probar_reintento_sin_ruta()
	probar_semilla()
	probar_otras_semillas()
	await probar_escena_5_minutos()
	print("test_sim_world: %s" % ("OK" if errores == 0 else "%d fallas" % errores))
	quit(0 if errores == 0 else 1)


func crear(semilla: int) -> RefCounted:
	return SimWorld.new(datos.map, datos.roles.roles, datos.people.people, semilla)


func probar_creacion() -> void:
	var mundo := crear(7)
	revisar(mundo.semilla == 7 and mundo.rng.seed == 7, "no guarda la semilla")
	revisar(mundo.agentes.size() == 15, "no creó 15 personas")
	var celdas := {}
	for i in mundo.agentes.size():
		var a: Agent = mundo.agentes[i]
		var persona: Dictionary = datos.people.people[i]
		revisar(a.id == persona.id and a.nombre == persona.name and a.rol == persona.role,
				"datos incorrectos en " + persona.id)
		revisar(a.estado == Agent.Estado.INACTIVO, a.id + " no empieza INACTIVO")
		revisar(mundo.grid.es_caminable(a.celda), a.id + " empieza en un muro")
		celdas[a.celda] = true
	revisar(celdas.size() == 15, "dos personas empiezan en la misma celda")
	for rol: Dictionary in datos.roles.roles:
		revisar(mundo.color_de_rol(rol.id) == Color(rol.color), "color incorrecto: " + rol.id)


## Mapa mínimo de una fila con un solo POI, en la columna x_poi.
func mundo_chico(fila: String, x_poi: int, personas: int) -> RefCounted:
	var mapa := {
		"legend": {"#": "muro", ".": "pasillo", "P": "poi"},
		"rows": [fila],
		"pois": [{"id": "unico", "cell": [x_poi, 0], "roles": ["r"],
				"min_ticks": 50, "max_ticks": 50}],
	}
	var gente := []
	for i in personas:
		gente.append({"id": "x%d" % i, "name": "X", "role": "r"})
	return SimWorld.new(mapa, [{"id": "r", "speed": 1.0, "color": "#ff0000"}], gente)


func probar_reintento_sin_poi() -> void:
	var mundo := mundo_chico("...P", 3, 2)
	var primero: Agent = mundo.agentes[0]
	var segundo: Agent = mundo.agentes[1]
	mundo.avanzar_tick()
	mundo.avanzar_tick()
	revisar(primero.poi_id == "unico" and primero.estado == Agent.Estado.CAMINAR,
			"el primero no reservó el POI")
	revisar(segundo.poi_id.is_empty() and segundo.estado == Agent.Estado.INACTIVO
			and segundo.ticks_restantes == 20, "el segundo no se puso a esperar 20 ticks")
	for i in 19:
		mundo.avanzar_tick()
		revisar(segundo.estado == Agent.Estado.INACTIVO, "dejó de esperar antes de 20 ticks")
	mundo.avanzar_tick()
	revisar(segundo.estado == Agent.Estado.BUSCAR_POI, "no reintentó tras 20 ticks")
	var trabajo := false
	for i in 1000:
		mundo.avanzar_tick()
		trabajo = trabajo or segundo.estado == Agent.Estado.TRABAJAR
	revisar(trabajo, "el segundo nunca consiguió el POI")


func probar_reintento_sin_ruta() -> void:
	# El POI está al otro lado de un muro; la persona se pone a la izquierda.
	var mundo := mundo_chico(".#P", 2, 1)
	var a: Agent = mundo.agentes[0]
	a.celda = Vector2i.ZERO
	a.posicion_anterior = Vector2.ZERO
	for intento in 3:
		# Con tope de ticks: si algo falla, la prueba termina en vez de colgarse.
		for i in 100:
			if a.estado == Agent.Estado.BUSCAR_POI:
				break
			mundo.avanzar_tick()
		mundo.avanzar_tick()
		revisar(a.estado == Agent.Estado.INACTIVO and a.ticks_restantes == 20,
				"sin ruta no se puso a esperar")
		revisar(a.poi_id.is_empty() and mundo.registro.ocupante("unico").is_empty(),
				"sin ruta dejó el POI reservado")


func foto(mundo: RefCounted) -> Array:
	var todo := []
	for a in mundo.agentes:
		todo.append([a.celda, a.estado, a.poi_id, a.ticks_restantes])
	return todo


func probar_semilla() -> void:
	var uno := crear(99)
	var dos := crear(99)
	var otro := crear(100)
	for i in 1000:
		uno.avanzar_tick()
		dos.avanzar_tick()
		otro.avanzar_tick()
	revisar(foto(uno) == foto(dos), "la misma semilla no repite la simulación")
	revisar(foto(uno) != foto(otro), "otra semilla da la misma simulación")


func probar_otras_semillas() -> void:
	for semilla: int in [1, 2, 3]:
		var mundo := crear(semilla)
		var vigia := Vigia.new(self, mundo)
		for i in 9000:
			mundo.avanzar_tick()
			vigia.revisar_tick()
		vigia.revisar_final("semilla %d" % semilla)


## La escena real con el reloj: 5 minutos a 3x.
func probar_escena_5_minutos() -> void:
	var reloj := root.get_node("SimClock")
	reloj.set_process(false)
	reloj.reiniciar()
	var escena: Node = load("res://main.tscn").instantiate()
	root.add_child(escena)
	await process_frame
	var mundo: RefCounted = escena.get_node("Simulacion").mundo
	var vistas := escena.get_node("Personas").get_children()
	revisar(vistas.size() == 15, "no hay 15 vistas")
	for vista in vistas:
		revisar(vista.color == mundo.color_de_rol(vista.agente.rol)
				and vista.color != Color.WHITE,
				"color incorrecto en la vista de " + vista.agente.id)

	var vigia := Vigia.new(self, mundo)
	reloj.tick.connect(func(_n: int) -> void: vigia.revisar_tick())
	reloj.cambiar_velocidad(3)
	# 300 s reales en cuadros de 20 ms.
	for i in 15_000:
		reloj.avanzar(20_000)
	revisar(vigia.ticks == 9000, "se esperaban 9000 ticks y hubo %d" % vigia.ticks)
	vigia.revisar_final("escena, 5 min a 3x")

	# Una persona quieta se dibuja fija en su celda (no repite el último paso).
	var quietas := 0
	for vista in vistas:
		if vista.agente.estado == Agent.Estado.TRABAJAR:
			quietas += 1
			vista.actualizar(0.0)
			var inicio: Vector2 = vista.position
			vista.actualizar(0.9)
			revisar(vista.position == inicio, vista.agente.id + " tiembla mientras trabaja")
	revisar(quietas > 0, "no había nadie trabajando para revisar")
	escena.queue_free()
