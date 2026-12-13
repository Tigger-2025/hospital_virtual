## Dibuja el piso en este TileMapLayer: un color por tipo de celda y una marca
## en cada POI. Solo lee los datos; no los modifica.
extends TileMapLayer

const GridLogic := preload("res://scripts/nav/grid_logic.gd")

## Color de fondo de cada tipo de celda (provisionales).
const COLORES := {
	GridLogic.Tipo.MURO: Color("3b3f4a"),
	GridLogic.Tipo.PASILLO: Color("e6dfcc"),
	GridLogic.Tipo.HABITACION: Color("b7d3e6"),
	GridLogic.Tipo.PUERTA: Color("a9744f"),
	GridLogic.Tipo.POI: Color("7fc29b"),
}
## Color del rombo que marca un POI.
const COLOR_MARCA_POI := Color("c0392b")

const _FUENTE := 0

## Área que ocupa el mapa dibujado, en píxeles del mundo.
var area := Rect2()


func _ready() -> void:
	# Si los datos fallaron, DataLoader ya muestra el error.
	if DataLoader.cargado:
		dibujar(DataLoader.mapa)


## Pinta el mapa completo. "mapa" es el contenido de map.json.
func dibujar(mapa: Dictionary) -> void:
	var grid := GridLogic.new(mapa)
	tile_set = _crear_tile_set()
	clear()
	for y in grid.alto:
		for x in grid.ancho:
			var celda := Vector2i(x, y)
			_pintar(celda, grid.tipo(celda))
	# La lista "pois" también manda, aunque en "rows" falte la letra del POI.
	for poi: Dictionary in mapa.get("pois", []):
		var celda := Vector2i(int(poi["cell"][0]), int(poi["cell"][1]))
		if grid.dentro(celda):
			_pintar(celda, GridLogic.Tipo.POI)
	area = Rect2(Vector2.ZERO, Vector2(grid.ancho, grid.alto) * GridLogic.TAM_CELDA)


## En el atlas, la columna de cada tile es el número de su tipo de celda.
func _pintar(celda: Vector2i, tipo: GridLogic.Tipo) -> void:
	set_cell(celda, _FUENTE, Vector2i(tipo, 0))


## Genera en memoria los tiles de color; no requiere archivos de imagen.
func _crear_tile_set() -> TileSet:
	var lado := GridLogic.TAM_CELDA
	var imagen := Image.create_empty(lado * COLORES.size(), lado, false, Image.FORMAT_RGBA8)
	for tipo: int in COLORES:
		var color: Color = COLORES[tipo]
		var origen := Vector2i(tipo * lado, 0)
		# Borde un poco más oscuro para distinguir las celdas.
		imagen.fill_rect(Rect2i(origen, Vector2i(lado, lado)), color.darkened(0.08))
		imagen.fill_rect(Rect2i(origen + Vector2i.ONE, Vector2i(lado - 2, lado - 2)), color)
		if tipo == GridLogic.Tipo.POI:
			_dibujar_rombo(imagen, origen)

	var fuente := TileSetAtlasSource.new()
	fuente.texture = ImageTexture.create_from_image(imagen)
	fuente.texture_region_size = Vector2i(lado, lado)
	for columna in COLORES.size():
		fuente.create_tile(Vector2i(columna, 0))

	var conjunto := TileSet.new()
	conjunto.tile_size = Vector2i(lado, lado)
	conjunto.add_source(fuente, _FUENTE)
	return conjunto


func _dibujar_rombo(imagen: Image, origen: Vector2i) -> void:
	var lado := GridLogic.TAM_CELDA
	var centro := Vector2(lado, lado) / 2.0
	for y in lado:
		for x in lado:
			var distancia := (Vector2(x, y) + Vector2(0.5, 0.5) - centro).abs()
			if distancia.x + distancia.y <= lado * 0.32:
				imagen.set_pixel(origen.x + x, origen.y + y, COLOR_MARCA_POI)
