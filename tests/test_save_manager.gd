# Prueba de guardado y carga sobre la escena principal. Uso:
# godot_console --headless --path . --script res://tests/test_save_manager.gd
extends SceneTree

## Dentro de .godot (ignorada por Git), para no pisar la partida real.
const RUTA_PRUEBA := "res://.godot/prueba_guardado/partida.json"

var errores := 0
var reloj: Node
var guardador: Node
var escena: Node
var mundo: RefCounted


func revisar(condicion: bool, mensaje: String) -> void:
	if not condicion:
		errores += 1
		printerr("FALLA: " + mensaje)


func _initialize() -> void:
	ejecutar()


func ejecutar() -> void:
	# Los autoloads todavía no están en el árbol durante _initialize.
	await process_frame
	reloj = root.get_node("SimClock")
	guardador = root.get_node("SaveManager")
	reloj.set_process(false)
	revisar(guardador.ruta == "user://saves/partida.json", "ruta: " + guardador.ruta)
	revisar(ProjectSettings.globalize_path(guardador.ruta).ends_with(
			"HospitalVirtual/saves/partida.json"), "user:// no es HospitalVirtual")
	guardador.ruta = RUTA_PRUEBA
	DirAccess.remove_absolute(RUTA_PRUEBA)

	await abrir_escena()
	probar_sin_partida()
	probar_contenido()
	probar_continuidad()
	probar_muchos_momentos()
	await probar_programa_reiniciado()
	probar_rechazos()
	await probar_teclas()

	DirAccess.remove_absolute(RUTA_PRUEBA)
	print("test_save_manager: %s" % ("OK" if errores == 0 else "%d fallas" % errores))
	quit(0 if errores == 0 else 1)


func abrir_escena() -> void:
	reloj.reiniciar()
	escena = load("res://main.tscn").instantiate()
	root.add_child(escena)
	await process_frame
	mundo = escena.get_node("Simulacion").mundo
	revisar(guardador.mundo == mundo, "SaveManager no recibió el mundo")


func avanzar(ticks: int) -> void:
	for i in ticks:
		reloj.avanzar(100_000)


## Todo lo que debe regresar al cargar.
func foto() -> Array:
	var todo := [reloj.tick_actual, reloj.hora_texto(), mundo.semilla, mundo.rng.state,
			mundo.registro.ocupacion()]
	for a in mundo.agentes:
		var pendiente: Array = a.ruta.slice(a.indice)
		todo.append([a.id, a.celda, a.posicion(), a.estado, a.poi_id, a.ticks_restantes,
				# El JSON puede cambiar el último decimal; no afecta a la simulación.
				snappedf(a.progreso, 1e-9), pendiente if not pendiente.is_empty() else [a.celda]])
	return todo


func leer() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(RUTA_PRUEBA))


func escribir(texto: String) -> void:
	var archivo := FileAccess.open(RUTA_PRUEBA, FileAccess.WRITE)
	archivo.store_string(texto)
	archivo.close()


func revisar_reservas(cuando: String) -> void:
	var esperado := {}
	for a in mundo.agentes:
		if not a.poi_id.is_empty():
			revisar(not esperado.has(a.poi_id), cuando + ": dos personas en " + a.poi_id)
			esperado[a.poi_id] = a.id
	revisar(mundo.registro.ocupacion() == esperado, cuando + ": reservas inconsistentes")


func probar_sin_partida() -> void:
	var antes := foto()
	revisar(not guardador.cargar(), "cargó sin archivo")
	revisar(not guardador.ultimo_aviso.is_empty(), "no avisó que no hay partida")
	revisar(foto() == antes, "cargar sin archivo cambió el mundo")


func probar_contenido() -> void:
	avanzar(500)
	revisar(guardador.guardar() and guardador.ultimo_aviso.is_empty(), "no guardó")
	var datos := leer()
	revisar(datos.version == 1.0, "sin versión")
	revisar(datos.rng.semilla == str(mundo.semilla)
			and datos.rng.estado == str(mundo.rng.state), "semilla o estado del RNG")
	revisar(datos.tick == 500.0 and datos.hora == reloj.hora_texto(), "tick u hora")
	revisar(datos.agentes.size() == 15, "no están las 15 personas")
	for dato: Dictionary in datos.agentes:
		for clave in ["id", "celda", "estado", "poi", "ticks_restantes", "destino"]:
			revisar(dato.has(clave), "falta " + clave)
	revisar(datos.pois.size() == mundo.registro.ocupacion().size()
			and not datos.pois.is_empty(), "ocupación de POIs")


## Guardar, seguir, cargar y seguir otra vez debe dar exactamente lo mismo.
func probar_continuidad() -> void:
	guardador.guardar()
	var guardada := foto()
	avanzar(2000)
	var despues := foto()
	revisar(guardador.cargar(), "no cargó: " + guardador.ultimo_aviso)
	revisar(foto() == guardada, "no restauró todo")
	revisar_reservas("al cargar")
	for vista in escena.get_node("Personas").get_children():
		vista.actualizar(0.0)
		var esperada: Vector2 = (vista.agente.posicion() + Vector2(0.5, 0.5)) * 32
		revisar(vista.position.is_equal_approx(esperada), vista.agente.id + " mal dibujada")
	avanzar(2000)
	revisar(foto() == despues, "después de cargar la simulación siguió distinto")


## Momentos variados, para atrapar personas a media celda y en todos los estados.
func probar_muchos_momentos() -> void:
	var estados := {}
	var a_media_celda := 0
	for i in 200:
		avanzar(37)
		guardador.guardar()
		var guardada := foto()
		for a in mundo.agentes:
			estados[a.estado] = true
			a_media_celda += int(a.progreso > 0.0)
		avanzar(53)
		var despues := foto()
		revisar(guardador.cargar(), "no cargó: " + guardador.ultimo_aviso)
		revisar(foto() == guardada, "momento %d: no restauró" % i)
		revisar_reservas("momento %d" % i)
		avanzar(53)
		revisar(foto() == despues, "momento %d: continuó distinto" % i)
		if errores > 0:
			break
	revisar(estados.size() == 5, "no se probaron los cinco estados: %s" % [estados.keys()])
	revisar(a_media_celda > 0, "nunca se guardó a alguien a media celda")


## Como cerrar el programa y abrirlo de nuevo.
func probar_programa_reiniciado() -> void:
	avanzar(123)
	guardador.guardar()
	var guardada := foto()
	avanzar(1000)
	var despues := foto()
	escena.free()
	revisar(guardador.mundo == null, "SaveManager se quedó con el mundo anterior")
	await abrir_escena()
	mundo.rng.seed = 1
	revisar(guardador.cargar(), "no cargó tras reiniciar: " + guardador.ultimo_aviso)
	revisar(foto() == guardada, "tras reiniciar no restauró todo")
	avanzar(1000)
	revisar(foto() == despues, "tras reiniciar continuó distinto")


func rechazar(nombre: String, texto: String, aviso: String) -> void:
	escribir(texto)
	var antes := foto()
	revisar(not guardador.cargar(), nombre + ": se cargó")
	revisar(aviso in guardador.ultimo_aviso, "%s: aviso \"%s\"" % [nombre, guardador.ultimo_aviso])
	revisar(foto() == antes, nombre + ": cambió el mundo")


func probar_rechazos() -> void:
	guardador.guardar()
	var buena := leer()
	avanzar(300)
	for version: Variant in [2, 0, 1.5, "1", null]:
		var otra := buena.duplicate(true)
		otra.version = version
		rechazar("versión %s" % version, JSON.stringify(otra), "otra versión")
	var ventanas := guardador.get_children()
	revisar(ventanas.size() == 1 and ventanas[0].visible
			and "otra versión" in ventanas[0].dialog_text, "no se ve el aviso")

	rechazar("archivo roto", "{\"version\": 1,", "dañado")
	rechazar("sin datos", "{\"version\": 1}", "no se cargó")

	var casos := {
		"sin una persona": func(d: Dictionary) -> void: d.agentes.pop_back(),
		"persona repetida": func(d: Dictionary) -> void: d.agentes[1] = d.agentes[0],
		"estado raro": func(d: Dictionary) -> void: d.agentes[0].estado = "VOLAR",
		"muro": func(d: Dictionary) -> void:
			d.agentes[14].merge({"celda": [0, 0], "destino": [0, 0], "ruta": [[0, 0]]}, true),
		"reserva de más": func(d: Dictionary) -> void: d.pois["bodega_falsa"] = "p01",
		"POI duplicado": func(d: Dictionary) -> void:
			var con_poi: Array = d.agentes.filter(func(a: Dictionary) -> bool: return a.poi != "")
			for clave in ["poi", "estado", "celda", "destino", "ruta"]:
				con_poi[1][clave] = con_poi[0][clave],
		"tick negativo": func(d: Dictionary) -> void: d.tick = -5,
	}
	for nombre: String in casos:
		var mala := buena.duplicate(true)
		casos[nombre].call(mala)
		rechazar(nombre, JSON.stringify(mala), "no se cargó")
	guardador.get_child(0).hide()


func tecla(codigo: Key) -> void:
	for presionada: bool in [true, false]:
		var evento := InputEventKey.new()
		evento.keycode = codigo
		evento.pressed = presionada
		root.push_input(evento, true)


func probar_teclas() -> void:
	DirAccess.remove_absolute(RUTA_PRUEBA)
	await process_frame
	reloj.pausar()
	tecla(KEY_F5)
	revisar(FileAccess.file_exists(RUTA_PRUEBA), "F5 no escribió la partida")
	var guardada := foto()
	reloj.reanudar()
	avanzar(400)
	reloj.pausar()
	tecla(KEY_F9)
	revisar(foto() == guardada, "F9 no restauró la partida")
	revisar(reloj.pausado, "cargar quitó la pausa")
	await process_frame
	revisar(escena.get_node("HUD").reloj.text == reloj.hora_texto(), "el HUD no muestra la hora")
