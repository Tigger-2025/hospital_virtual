## Rutas A* sobre la cuadrícula lógica, en 4 direcciones. Los muros son sólidos
## y atravesar habitaciones cuesta más, para que se prefieran los pasillos.
##
## Uso: Pathfinder.new(grid).buscar_ruta(origen, destino)
extends RefCounted

const GridLogic := preload("res://scripts/nav/grid_logic.gd")

## Costo de entrar a cada tipo de celda. Los POIs están dentro de habitaciones,
## así que cuestan lo mismo que ellas.
const COSTOS := {
	GridLogic.Tipo.PASILLO: 1.0,
	GridLogic.Tipo.PUERTA: 1.0,
	GridLogic.Tipo.HABITACION: 3.0,
	GridLogic.Tipo.POI: 3.0,
}

var grid: GridLogic
var astar := AStarGrid2D.new()


func _init(cuadricula: GridLogic) -> void:
	grid = cuadricula
	astar.region = Rect2i(0, 0, grid.ancho, grid.alto)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	astar.update()
	for y in grid.alto:
		for x in grid.ancho:
			var celda := Vector2i(x, y)
			if grid.es_caminable(celda):
				astar.set_point_weight_scale(celda, COSTOS[grid.tipo(celda)])
			else:
				astar.set_point_solid(celda)


## Celdas a recorrer, incluidas origen y destino. Devuelve una lista vacía si no
## hay camino o si alguna de las dos celdas es muro o está fuera del mapa.
func buscar_ruta(origen: Vector2i, destino: Vector2i) -> Array[Vector2i]:
	if not grid.es_caminable(origen) or not grid.es_caminable(destino):
		return []
	return astar.get_id_path(origen, destino)
