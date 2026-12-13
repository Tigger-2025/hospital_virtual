## Cuadrícula lógica del piso: qué hay en cada celda y cómo convertir entre
## celdas y posiciones. Son datos puros; no dibuja nada.
##
## Uso: GridLogic.new(DataLoader.mapa)
extends RefCounted

enum Tipo { MURO, PASILLO, HABITACION, PUERTA, POI }

## Lado de una celda, en píxeles del mundo.
const TAM_CELDA := 32
## Nombre usado en "legend" de map.json -> tipo de celda.
const TIPOS_POR_NOMBRE := {
	"muro": Tipo.MURO,
	"pasillo": Tipo.PASILLO,
	"habitacion": Tipo.HABITACION,
	"puerta": Tipo.PUERTA,
	"poi": Tipo.POI,
}

var ancho := 0
var alto := 0

## Tipos fila por fila: la celda (x, y) está en y * ancho + x.
var _celdas := PackedByteArray()


## "mapa" es el contenido de map.json (usa "rows" y "legend"). Las filas cortas
## y las letras que no estén en la leyenda se toman como muro.
func _init(mapa: Dictionary) -> void:
	var filas: Array = mapa.get("rows", [])
	var leyenda: Dictionary = mapa.get("legend", {})
	alto = filas.size()
	for fila in filas:
		ancho = maxi(ancho, str(fila).length())
	_celdas.resize(ancho * alto)
	_celdas.fill(Tipo.MURO)
	for y in alto:
		var fila := str(filas[y])
		for x in fila.length():
			var nombre: String = leyenda.get(fila[x], "")
			_celdas[y * ancho + x] = TIPOS_POR_NOMBRE.get(nombre, Tipo.MURO)


func dentro(celda: Vector2i) -> bool:
	return celda.x >= 0 and celda.y >= 0 and celda.x < ancho and celda.y < alto


## Tipo de la celda; fuera del mapa todo es muro.
func tipo(celda: Vector2i) -> Tipo:
	if not dentro(celda):
		return Tipo.MURO
	return _celdas[celda.y * ancho + celda.x] as Tipo


func es_caminable(celda: Vector2i) -> bool:
	return tipo(celda) != Tipo.MURO


## Posición en píxeles del centro de la celda.
func celda_a_posicion(celda: Vector2i) -> Vector2:
	return (Vector2(celda) + Vector2(0.5, 0.5)) * TAM_CELDA


## Celda que contiene la posición dada en píxeles.
func posicion_a_celda(posicion: Vector2) -> Vector2i:
	return Vector2i((posicion / TAM_CELDA).floor())
