# Prueba del reloj lógico. Tarda unos 40 segundos (mide en tiempo real). Uso:
# godot_console --headless --path . --script res://tests/test_sim_clock.gd
extends SceneTree

const SEGUNDOS_MEDICION := 10.0

var errores := 0
var contador := 0


func revisar(condicion: bool, mensaje: String) -> void:
	if not condicion:
		errores += 1
		printerr("FALLA: " + mensaje)


func _initialize() -> void:
	ejecutar()


func ejecutar() -> void:
	# Los autoloads todavía no están en el árbol durante _initialize.
	await process_frame
	var reloj := root.get_node_or_null("SimClock")
	if reloj == null:
		printerr("FALLA: no existe el autoload SimClock")
		quit(1)
		return
	probar_logica(reloj)
	# Cada velocidad se mide con distintos FPS; 5 FPS es el caso lento.
	for caso in [[1, 60], [1, 5], [2, 30], [3, 144]]:
		await medir(reloj, caso[0], caso[1])
	await medir_pausa(reloj)
	print("test_sim_clock: %s" % ("OK" if errores == 0 else "%d fallas" % errores))
	quit(0 if errores == 0 else 1)


## Comprobaciones exactas, alimentando el reloj con tiempos fijos.
func probar_logica(reloj: Node) -> void:
	reloj.set_process(false)
	reloj.reiniciar()
	var recibidos: Array[int] = []
	var anotar := func(n: int) -> void: recibidos.append(n)
	reloj.tick.connect(anotar)

	for i in 60:
		reloj.avanzar(16_667)
	revisar(recibidos.size() == 10, "1 s a 60 FPS no dio 10 ticks")
	revisar(recibidos == range(1, 11), "los ticks no son consecutivos")

	for v in [1, 2, 3]:
		recibidos.clear()
		reloj.reiniciar()
		reloj.cambiar_velocidad(v)
		reloj.avanzar(1_000_000)
		revisar(recibidos.size() == 10 * v, "1 s en %dx no dio %d ticks" % [v, 10 * v])

	recibidos.clear()
	reloj.pausar()
	reloj.avanzar(5_000_000)
	revisar(recibidos.is_empty(), "en pausa se emitieron ticks")
	reloj.alternar_pausa()
	revisar(not reloj.pausado, "alternar_pausa no reanudó")
	reloj.tick.disconnect(anotar)

	var pausar_al_primero := func(_n: int) -> void: reloj.pausar()
	reloj.tick.connect(pausar_al_primero)
	reloj.reiniciar()
	reloj.avanzar(1_000_000)
	revisar(reloj.tick_actual == 1, "pausar desde un tick no detuvo los siguientes")
	reloj.tick.disconnect(pausar_al_primero)
	reloj.reanudar()

	reloj.cambiar_velocidad(1)
	for caso in [[0, "07:00"], [599, "07:00"], [600, "07:01"], [36_000, "08:00"],
			[17 * 36_000, "00:00"], [24 * 36_000, "07:00"]]:
		reloj.reiniciar(caso[0])
		revisar(reloj.hora_texto() == caso[1],
				"tick %d: hora %s, se esperaba %s" % [caso[0], reloj.hora_texto(), caso[1]])

	reloj.reiniciar()
	reloj.set_process(true)


func contar(_n: int) -> void:
	contador += 1


func esperar(segundos: float) -> int:
	var inicio := Time.get_ticks_usec()
	while Time.get_ticks_usec() - inicio < segundos * 1_000_000:
		await process_frame
	return Time.get_ticks_usec() - inicio


## Cuenta los ticks emitidos por _process durante 10 s reales.
func medir(reloj: Node, velocidad: int, fps: int) -> void:
	Engine.max_fps = fps
	reloj.cambiar_velocidad(velocidad)
	await process_frame
	await process_frame
	contador = 0
	var cuadros := Engine.get_process_frames()
	reloj.tick.connect(contar)
	var usec := await esperar(SEGUNDOS_MEDICION)
	reloj.tick.disconnect(contar)
	cuadros = Engine.get_process_frames() - cuadros
	var segundos := usec / 1_000_000.0
	var esperados := 10.0 * velocidad * segundos
	print("%dx: %d ticks en %.2f s a %.0f FPS reales (esperados %.0f), hora %s" %
			[velocidad, contador, segundos, cuadros / segundos, esperados, reloj.hora_texto()])
	# Margen de un par de cuadros en los extremos de la medición.
	var margen := 2.0 * 10.0 * velocidad / fps + 2.0
	revisar(absf(contador - esperados) <= margen, "ritmo incorrecto en %dx a %d FPS" % [velocidad, fps])


func medir_pausa(reloj: Node) -> void:
	reloj.pausar()
	contador = 0
	reloj.tick.connect(contar)
	await esperar(2.0)
	revisar(contador == 0, "en pausa se emitieron %d ticks" % contador)
	print("pausa: %d ticks en 2 s" % contador)
	# Al reanudar no debe recuperarse el tiempo que estuvo en pausa.
	reloj.reanudar()
	await process_frame
	revisar(contador <= 2, "al reanudar salieron %d ticks de golpe" % contador)
	reloj.tick.disconnect(contar)
