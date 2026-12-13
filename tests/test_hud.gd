# Prueba del HUD y sus atajos sobre la escena principal. Uso:
# godot_console --headless --path . --script res://tests/test_hud.gd
extends SceneTree

const VENTANA := Vector2i(1152, 648)


## Sustituye a SaveManager para contar las llamadas.
class Espia:
	var guardados := 0
	var cargas := 0

	func guardar() -> void:
		guardados += 1

	func cargar() -> void:
		cargas += 1


var errores := 0
var reloj: Node
var hud: CanvasLayer


func revisar(condicion: bool, mensaje: String) -> void:
	if not condicion:
		errores += 1
		printerr("FALLA: " + mensaje)


func _init() -> void:
	probar.call_deferred()


func probar() -> void:
	root.size = VENTANA
	var escena: Node = load("res://main.tscn").instantiate()
	root.add_child(escena)
	await process_frame
	await process_frame
	reloj = root.get_node("SimClock")
	hud = escena.get_node("HUD")
	var guardador := root.get_node_or_null("SaveManager")
	revisar(guardador != null and hud.persistencia == guardador, "el HUD no usa SaveManager")
	revisar(guardador != null and guardador.has_method("guardar")
			and guardador.has_method("cargar"), "a SaveManager le faltan funciones")
	var espia := Espia.new()
	hud.persistencia = espia

	probar_barra()
	probar_atajos(espia)
	probar_clics(escena.get_node("Camera"), espia)
	await probar_hora()
	print("test_hud: %s" % ("OK" if errores == 0 else "%d fallas" % errores))
	quit(0 if errores == 0 else 1)


func probar_barra() -> void:
	var textos := [hud.boton_pausa.text]
	for v in [1, 2, 3]:
		textos.append(hud.botones_velocidad[v].text)
	textos.append_array([hud.boton_guardar.text, hud.boton_cargar.text])
	revisar(textos == ["Pausa", "1x", "2x", "3x", "Guardar", "Cargar"], "botones: %s" % [textos])
	revisar(hud.reloj.text == reloj.hora_texto(), "no muestra la hora")
	var barra: Control = hud.get_node("Barra")
	revisar(Rect2(Vector2.ZERO, VENTANA).encloses(barra.get_global_rect()),
			"la barra se sale de la ventana: %s" % barra.get_global_rect())
	revisar(absf(barra.get_global_rect().get_center().x - VENTANA.x / 2.0) <= 1.0,
			"la barra no está centrada")
	print("barra: %s" % barra.get_global_rect())
	revisar_resaltado(1, false)


## Exactamente un botón de velocidad resaltado, y Pausa solo si está en pausa.
func revisar_resaltado(velocidad: int, pausado: bool) -> void:
	revisar(reloj.velocidad == velocidad,
			"velocidad %d, se esperaba %d" % [reloj.velocidad, velocidad])
	revisar(reloj.pausado == pausado, "pausado = %s, se esperaba %s" % [reloj.pausado, pausado])
	for v in [1, 2, 3]:
		revisar(hud.botones_velocidad[v].button_pressed == (v == velocidad),
				"resaltado incorrecto en %dx con velocidad %d" % [v, velocidad])
	revisar(hud.boton_pausa.button_pressed == pausado, "resaltado incorrecto en Pausa")


func tecla(codigo: Key, eco: bool = false) -> void:
	for presionada: bool in [true, false]:
		var evento := InputEventKey.new()
		evento.keycode = codigo
		evento.pressed = presionada
		evento.echo = eco and presionada
		root.push_input(evento, true)


func probar_atajos(espia: Espia) -> void:
	tecla(KEY_SPACE)
	revisar_resaltado(1, true)
	tecla(KEY_3)
	revisar_resaltado(3, true)
	tecla(KEY_SPACE)
	revisar_resaltado(3, false)
	tecla(KEY_2)
	revisar_resaltado(2, false)
	tecla(KEY_1)
	revisar_resaltado(1, false)
	# La repetición por dejar la tecla presionada no cuenta.
	tecla(KEY_SPACE, true)
	revisar_resaltado(1, false)
	tecla(KEY_F5)
	revisar(espia.guardados == 1 and espia.cargas == 0, "F5 no guardó una sola vez")
	tecla(KEY_F9)
	revisar(espia.guardados == 1 and espia.cargas == 1, "F9 no cargó una sola vez")


## Clic con el ratón en el centro del control.
func clic(control: Control) -> void:
	var punto := control.get_global_rect().get_center()
	var movimiento := InputEventMouseMotion.new()
	movimiento.position = punto
	root.push_input(movimiento, true)
	for presionado: bool in [true, false]:
		var evento := InputEventMouseButton.new()
		evento.button_index = MOUSE_BUTTON_LEFT
		evento.pressed = presionado
		evento.position = punto
		root.push_input(evento, true)


func probar_clics(camara: Camera2D, espia: Espia) -> void:
	var zoom_antes := camara.zoom
	var posicion_antes := camara.position
	for v in [2, 3, 1]:
		clic(hud.botones_velocidad[v])
		revisar_resaltado(v, false)
	# Volver a pulsar la velocidad activa no le quita el resaltado.
	clic(hud.botones_velocidad[1])
	revisar_resaltado(1, false)
	clic(hud.boton_pausa)
	revisar_resaltado(1, true)
	clic(hud.boton_pausa)
	revisar_resaltado(1, false)
	# Tras un clic, Espacio solo alterna la pausa (el botón no toma el foco).
	clic(hud.botones_velocidad[2])
	tecla(KEY_SPACE)
	revisar_resaltado(2, true)
	tecla(KEY_SPACE)
	revisar_resaltado(2, false)
	clic(hud.boton_guardar)
	clic(hud.boton_cargar)
	revisar(espia.guardados == 2 and espia.cargas == 2, "los botones no llaman a guardar/cargar")
	revisar(camara.zoom == zoom_antes and camara.position == posicion_antes,
			"usar la barra movió la cámara")


func probar_hora() -> void:
	reloj.pausar()
	reloj.reiniciar(36_000)
	await process_frame
	await process_frame
	revisar(hud.reloj.text == "08:00", "la hora no se actualiza: %s" % hud.reloj.text)
