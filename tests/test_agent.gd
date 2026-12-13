# Prueba del agente que camina por una ruta A* y de su vista. Uso:
# godot_console --headless --path . --script res://tests/test_agent.gd
extends SceneTree

const GridLogic := preload("res://scripts/nav/grid_logic.gd")
const Pathfinder := preload("res://scripts/nav/pathfinder.gd")
const Agent := preload("res://scripts/agents/agent.gd")

var errores := 0


func revisar(condicion: bool, mensaje: String) -> void:
	if not condicion:
		errores += 1
		printerr("FALLA: " + mensaje)


func _initialize() -> void:
	ejecutar()


func ejecutar() -> void:
	# Los autoloads todavía no están en el árbol durante _initialize.
	await process_frame
	var reloj := root.get_node("SimClock")
	reloj.set_process(false)
	reloj.reiniciar()
	probar_recorrido()
	probar_velocidades_de_roles()
	await probar_escena(reloj)
	print("test_agent: %s" % ("OK" if errores == 0 else "%d fallas" % errores))
	quit(0 if errores == 0 else 1)


## Ida y vuelta por la ruta A* real del mapa, tick por tick.
func probar_recorrido() -> void:
	var mapa: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string("res://data/map.json"))
	var grid := GridLogic.new(mapa)
	var origen := Vector2i(4, 3)
	var destino := Vector2i(36, 21)
	var ruta := Pathfinder.new(grid).buscar_ruta(origen, destino)
	revisar(ruta.size() > 1, "no hay ruta de prueba")

	var agente := Agent.new(origen, 0.2)
	agente.ida_y_vuelta = true
	revisar(not agente.asignar_ruta([destino, origen]), "aceptó una ruta que empieza en otra celda")
	revisar(not agente.asignar_ruta([]), "aceptó una ruta vacía")
	revisar(agente.asignar_ruta(ruta), "rechazó la ruta")

	var ticks_por_tramo := (ruta.size() - 1) * 5
	for tramo in 3:
		var esperada := ruta.duplicate()
		if tramo % 2 == 1:
			esperada.reverse()
		var visitadas: Array[Vector2i] = [agente.celda]
		for i in ticks_por_tramo:
			var antes := agente.posicion()
			agente.avanzar_tick()
			revisar(absf(antes.distance_to(agente.posicion()) - 0.2) < 0.001,
					"tramo %d, tick %d: no avanzó 0.2 celdas" % [tramo, i])
			revisar(agente.posicion_anterior == antes, "posicion_anterior incorrecta")
			if agente.celda != visitadas.back():
				visitadas.append(agente.celda)
		revisar(visitadas == esperada, "tramo %d: no siguió la ruta" % tramo)
		revisar(agente.en_destino(), "tramo %d: no llegó a tiempo" % tramo)

	agente = Agent.new(origen, 0.2)
	agente.asignar_ruta(ruta)
	for i in ticks_por_tramo + 20:
		agente.avanzar_tick()
	revisar(agente.celda == destino and agente.posicion_anterior == Vector2(destino),
			"sin ida y vuelta debe quedarse en el destino")


## Con 0.1 celdas por tick, 10 ticks deben completar exactamente una celda.
func probar_velocidades_de_roles() -> void:
	for velocidad: float in [0.1, 0.15, 0.2, 0.25]:
		var agente := Agent.new(Vector2i.ZERO, velocidad)
		var ruta: Array[Vector2i] = []
		for x in 40:
			ruta.append(Vector2i(x, 0))
		agente.asignar_ruta(ruta)
		for i in 100:
			agente.avanzar_tick()
		revisar(absf(agente.posicion().x - 100 * velocidad) < 0.001,
				"a %.2f celdas por tick quedó en %f" % [velocidad, agente.posicion().x])


## La escena principal con el reloj: interpolación, pausa y 3x.
func probar_escena(reloj: Node) -> void:
	var escena: Node = load("res://main.tscn").instantiate()
	root.add_child(escena)
	await process_frame
	# Se toma una persona de la escena y se desconecta la simulación, para que
	# camine sin detenerse por una ruta conocida.
	var simulacion: Node = escena.get_node("Simulacion")
	reloj.tick.disconnect(simulacion._al_tick)
	var mundo: RefCounted = simulacion.mundo
	var agente: Agent = mundo.agentes[0]
	var vista: Node2D = escena.get_node("Personas").get_child(0)
	revisar(vista.agente == agente, "la vista no es de la primera persona")
	var ruta := Pathfinder.new(mundo.grid).buscar_ruta(agente.celda, Vector2i(36, 21))
	revisar(agente.asignar_ruta(ruta), "no hay ruta para la prueba de escena")
	agente.ida_y_vuelta = true
	reloj.tick.connect(func(_n: int) -> void: agente.avanzar_tick())
	vista.actualizar(0.0)

	# A 60 FPS durante 1 s: la vista avanza en pasos pequeños y parejos.
	reloj.reiniciar()
	var paso_maximo := 0.0
	var cuadros_quietos := 0
	for i in 60:
		var antes := vista.position
		reloj.avanzar(16_667)
		vista._process(0.0)
		var paso := vista.position.distance_to(antes)
		paso_maximo = maxf(paso_maximo, paso)
		# El primer tick todavía no llega durante los primeros 6 cuadros.
		if i > 6 and paso < 0.001:
			cuadros_quietos += 1
	var por_cuadro := agente.velocidad * GridLogic.TAM_CELDA / 6.0
	revisar(paso_maximo <= por_cuadro * 1.05, "hay saltos: %f px en un cuadro" % paso_maximo)
	revisar(cuadros_quietos == 0, "la vista se detuvo en %d cuadros" % cuadros_quietos)

	reloj.pausar()
	var logica := agente.posicion()
	var dibujada := vista.position
	for i in 60:
		reloj.avanzar(16_667)
		vista._process(0.0)
	revisar(agente.posicion() == logica and vista.position == dibujada, "en pausa se movió")
	reloj.reanudar()

	var distancias := {}
	for v: int in [1, 3]:
		reloj.cambiar_velocidad(v)
		reloj.reiniciar()
		var recorrido := 0.0
		for i in 60:
			var antes := vista.position
			reloj.avanzar(16_667)
			vista._process(0.0)
			recorrido += vista.position.distance_to(antes)
		distancias[v] = recorrido
	# Se tolera el desfase de la interpolación al inicio de cada medición.
	var razon: float = distancias[3] / distancias[1]
	print("Recorrido en 1 s: %.1f px a 1x, %.1f px a 3x (razón %.2f)" %
			[distancias[1], distancias[3], razon])
	revisar(absf(razon - 3.0) < 0.35, "a 3x no se mueve 3 veces más rápido")
	reloj.cambiar_velocidad(1)
	escena.queue_free()
