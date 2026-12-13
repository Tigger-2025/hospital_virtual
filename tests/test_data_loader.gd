# Prueba del cargador de datos. Uso:
# godot_console --headless --path . --script res://tests/test_data_loader.gd
# Imprime a propósito un error de "people.json dañado".
extends SceneTree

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
	var cargador := root.get_node_or_null("DataLoader")
	if cargador == null:
		printerr("FALLA: no existe el autoload DataLoader")
		quit(1)
		return
	revisar(cargador.cargado, "no cargó los datos al arrancar")

	# Sin carpeta externa se usa res://data.
	revisar(cargador.cargar("res://no_existe"), "no usó res://data: " + cargador.error)
	revisar(cargador.resumen() == "DataLoader: 1000 celdas, 22 POIs y 15 personas cargadas.",
			"resumen inesperado: " + cargador.resumen())

	# La carpeta externa tiene prioridad; su people.json está dañado en la línea 5.
	revisar(not cargador.cargar("res://tests/fixtures/datos_danados"), "aceptó un archivo dañado")
	revisar(not cargador.cargado and cargador.personas.is_empty(), "quedaron datos a medias")
	revisar("people.json" in cargador.error, "el error no dice el archivo: " + cargador.error)
	revisar("línea 5." in cargador.error, "el error no dice la línea 5: " + cargador.error)

	var ventana: AcceptDialog = cargador.mostrar_error()
	await process_frame
	revisar(ventana.visible, "la ventana de error no se muestra")
	revisar(ventana.dialog_text == cargador.error, "la ventana no muestra el error")
	ventana.free()

	print("test_data_loader: %s" % ("OK" if errores == 0 else "%d fallas" % errores))
	quit(0 if errores == 0 else 1)
