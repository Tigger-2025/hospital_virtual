# Prueba de la cuadrícula y el pathfinder. Imprime una ruta entre dos POIs. Uso:
# godot_console --headless --path . --script res://tests/test_pathfinder.gd
extends SceneTree

const GridLogic := preload("res://scripts/nav/grid_logic.gd")
const Pathfinder := preload("res://scripts/nav/pathfinder.gd")

var errores := 0


func revisar(condicion: bool, mensaje: String) -> void:
	if not condicion:
		errores += 1
		printerr("FALLA: " + mensaje)


func _init() -> void:
	var mapa: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string("res://data/map.json"))
	probar_cuadricula(mapa)
	probar_ruta_entre_pois(mapa)
	probar_preferencia_por_pasillos()
	probar_inalcanzables()
	print("test_pathfinder: %s" % ("OK" if errores == 0 else "%d fallas" % errores))
	quit(0 if errores == 0 else 1)


func probar_cuadricula(mapa: Dictionary) -> void:
	var grid := GridLogic.new(mapa)
	var buscador := Pathfinder.new(grid)
	revisar(grid.ancho == 40 and grid.alto == 25, "tamaño distinto de 40x25")
	revisar(grid.tipo(Vector2i(0, 0)) == GridLogic.Tipo.MURO, "(0,0) debe ser muro")
	revisar(grid.tipo(Vector2i(1, 1)) == GridLogic.Tipo.HABITACION, "(1,1) debe ser habitación")
	revisar(grid.tipo(Vector2i(6, 10)) == GridLogic.Tipo.PUERTA, "(6,10) debe ser puerta")
	revisar(grid.tipo(Vector2i(1, 11)) == GridLogic.Tipo.PASILLO, "(1,11) debe ser pasillo")
	revisar(grid.tipo(Vector2i(4, 3)) == GridLogic.Tipo.POI, "(4,3) debe ser POI")
	revisar(grid.tipo(Vector2i(-1, 99)) == GridLogic.Tipo.MURO, "fuera del mapa debe ser muro")
	for y in grid.alto:
		for x in grid.ancho:
			var celda := Vector2i(x, y)
			revisar(grid.posicion_a_celda(grid.celda_a_posicion(celda)) == celda,
					"conversión de ida y vuelta en %s" % celda)
			revisar(buscador.astar.is_point_solid(celda) == not grid.es_caminable(celda),
					"solidez incorrecta en %s" % celda)
			if grid.es_caminable(celda):
				var caro := grid.tipo(celda) in [GridLogic.Tipo.HABITACION, GridLogic.Tipo.POI]
				revisar(buscador.astar.get_point_weight_scale(celda) == (3.0 if caro else 1.0),
						"costo incorrecto en %s" % celda)

	# Desde cualquier POI se debe poder llegar a todos los demás.
	for a: Dictionary in mapa.pois:
		for b: Dictionary in mapa.pois:
			var ruta := buscador.buscar_ruta(celda_de(a), celda_de(b))
			revisar(not ruta.is_empty(), "sin ruta de %s a %s" % [a.id, b.id])


func probar_ruta_entre_pois(mapa: Dictionary) -> void:
	var grid := GridLogic.new(mapa)
	var pois := {}
	for poi: Dictionary in mapa.pois:
		pois[poi.id] = celda_de(poi)
	var origen: Vector2i = pois["escritorio_consulta"]
	var destino: Vector2i = pois["bodega"]
	var ruta := Pathfinder.new(grid).buscar_ruta(origen, destino)

	print("Ruta de escritorio_consulta %s a bodega %s (%d celdas):" % [
			origen, destino, ruta.size()])
	print(ruta)
	dibujar(mapa.rows, ruta)

	revisar_ruta(grid, ruta, origen, destino)
	var en_pasillo := 0
	for celda in ruta:
		if grid.tipo(celda) == GridLogic.Tipo.PASILLO:
			en_pasillo += 1
		elif grid.tipo(celda) != GridLogic.Tipo.PUERTA:
			# Solo se pisan la habitación de origen y la de destino.
			revisar(Rect2i(1, 1, 12, 9).has_point(celda) or Rect2i(27, 15, 12, 9).has_point(celda),
					"la ruta atraviesa otra habitación en %s" % celda)
	revisar(en_pasillo > ruta.size() / 2, "la ruta casi no usa el pasillo")


func probar_preferencia_por_pasillos() -> void:
	# En línea recta por la habitación son 6 pasos; rodeando por el pasillo, 10.
	var mapa := {
		"legend": {"#": "muro", ".": "pasillo", "h": "habitacion"},
		"rows": [
			".hhhhh.",
			".#####.",
			".......",
		],
	}
	var grid := GridLogic.new(mapa)
	var ruta := Pathfinder.new(grid).buscar_ruta(Vector2i(0, 0), Vector2i(6, 0))
	print("Ruta con atajo por habitación (debe rodear por el pasillo):")
	dibujar(mapa.rows, ruta)
	revisar_ruta(grid, ruta, Vector2i(0, 0), Vector2i(6, 0))
	revisar(ruta.size() == 11, "no rodeó por el pasillo")
	for celda in ruta:
		revisar(grid.tipo(celda) == GridLogic.Tipo.PASILLO, "pisó la habitación en %s" % celda)


func probar_inalcanzables() -> void:
	var grid := GridLogic.new({
		"legend": {"#": "muro", ".": "pasillo"},
		"rows": ["..#.", "..#."],
	})
	var buscador := Pathfinder.new(grid)
	var casos := {
		"zona aislada": [Vector2i(0, 0), Vector2i(3, 0)],
		"destino en muro": [Vector2i(0, 0), Vector2i(2, 0)],
		"origen en muro": [Vector2i(2, 0), Vector2i(0, 0)],
		"destino fuera del mapa": [Vector2i(0, 0), Vector2i(50, 50)],
		"origen fuera del mapa": [Vector2i(-1, 0), Vector2i(0, 0)],
	}
	for nombre: String in casos:
		var ruta := buscador.buscar_ruta(casos[nombre][0], casos[nombre][1])
		print("Inalcanzable (%s): %s" % [nombre, ruta])
		revisar(ruta.is_empty(), "debía ser vacía: " + nombre)
	revisar(buscador.buscar_ruta(Vector2i(0, 0), Vector2i(1, 1)).size() == 3,
			"dejó de funcionar tras pedir rutas imposibles")


func revisar_ruta(grid: GridLogic, ruta: Array[Vector2i], origen: Vector2i, destino: Vector2i) -> void:
	revisar(not ruta.is_empty(), "ruta vacía")
	if ruta.is_empty():
		return
	revisar(ruta[0] == origen and ruta[-1] == destino, "no une origen y destino")
	for i in ruta.size():
		revisar(grid.es_caminable(ruta[i]), "pasa por un muro en %s" % ruta[i])
		if i > 0:
			var paso := (ruta[i] - ruta[i - 1]).abs()
			revisar(paso.x + paso.y == 1, "salto o diagonal en %s" % ruta[i])


func celda_de(poi: Dictionary) -> Vector2i:
	return Vector2i(int(poi.cell[0]), int(poi.cell[1]))


# Imprime el mapa marcando la ruta: O = origen, X = destino, * = camino.
func dibujar(filas: Array, ruta: Array[Vector2i]) -> void:
	var lineas: Array = filas.duplicate()
	for i in ruta.size():
		var celda := ruta[i]
		var marca := "O" if i == 0 else ("X" if i == ruta.size() - 1 else "*")
		var linea: String = lineas[celda.y]
		lineas[celda.y] = linea.left(celda.x) + marca + linea.substr(celda.x + 1)
	print("\n".join(lineas))
