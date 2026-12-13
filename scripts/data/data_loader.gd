## Carga los datos de la simulación (autoload "DataLoader").
##
## Cada JSON se busca primero en <carpeta del .exe>/data y, si no está ahí,
## en res://data. Si alguno está dañado se muestra una ventana con el archivo
## y la línea del error, y al cerrarla termina el programa.
extends Node

const CARPETA_INTERNA := "res://data"
## Archivo -> clave principal que debe contener y su tipo.
const ARCHIVOS := {
	"map.json": ["rows", TYPE_ARRAY],
	"roles.json": ["roles", TYPE_ARRAY],
	"people.json": ["people", TYPE_ARRAY],
}

## Verdadero solo si los tres archivos se cargaron sin errores.
var cargado := false
## Contenido completo de map.json.
var mapa: Dictionary = {}
var roles: Array = []
var personas: Array = []
## Mensaje del último error de carga ("" si no hubo).
var error := ""


func _ready() -> void:
	if cargar(OS.get_executable_path().get_base_dir().path_join("data")):
		print(resumen())
	else:
		mostrar_error()


## Lee los tres archivos. Devuelve false y llena "error" si alguno falla.
func cargar(carpeta_externa: String) -> bool:
	cargado = false
	error = ""
	mapa = {}
	roles = []
	personas = []
	var datos := {}
	for archivo: String in ARCHIVOS:
		var ruta := carpeta_externa.path_join(archivo)
		if not FileAccess.file_exists(ruta):
			ruta = CARPETA_INTERNA.path_join(archivo)
		var contenido := _leer(ruta, ARCHIVOS[archivo][0], ARCHIVOS[archivo][1])
		if not error.is_empty():
			return false
		print("DataLoader: leído %s" % ruta)
		datos[archivo] = contenido
	mapa = datos["map.json"]
	roles = datos["roles.json"]["roles"]
	personas = datos["people.json"]["people"]
	cargado = true
	return true


## Texto con las cantidades cargadas, para la consola.
func resumen() -> String:
	var celdas := 0
	for fila in mapa.get("rows", []):
		celdas += str(fila).length()
	var pois: Array = mapa.get("pois", [])
	return "DataLoader: %d celdas, %d POIs y %d personas cargadas." % [
			celdas, pois.size(), personas.size()]


## Muestra la ventana de error; al cerrarla termina el programa.
func mostrar_error() -> AcceptDialog:
	printerr("DataLoader: " + error)
	var ventana := AcceptDialog.new()
	ventana.title = "Error en los datos"
	ventana.dialog_text = error
	ventana.dialog_autowrap = true
	ventana.min_size = Vector2i(560, 220)
	ventana.ok_button_text = "Cerrar"
	ventana.confirmed.connect(get_tree().quit.bind(1))
	ventana.canceled.connect(get_tree().quit.bind(1))
	add_child(ventana)
	ventana.popup_centered()
	return ventana


func _leer(ruta: String, clave: String, tipo: int) -> Dictionary:
	var texto := FileAccess.get_file_as_string(ruta)
	if FileAccess.get_open_error() != OK:
		error = "No se pudo abrir el archivo:\n%s" % ruta
		return {}
	var json := JSON.new()
	if json.parse(texto) != OK:
		# Godot cuenta las líneas desde 0; los editores de texto, desde 1.
		error = "El archivo %s está dañado en la línea %d.\n\nRuta: %s\nDetalle: %s" % [
				ruta.get_file(), json.get_error_line() + 1, ruta, json.get_error_message()]
		return {}
	if not json.data is Dictionary or typeof(json.data.get(clave)) != tipo:
		error = "El archivo %s no tiene el formato esperado: falta la lista \"%s\".\n\nRuta: %s" % [
				ruta.get_file(), clave, ruta]
		return {}
	return json.data
