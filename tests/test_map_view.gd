# Prueba de la vista del mapa y la cámara sobre la escena principal. Uso:
# godot_console --headless --path . --script res://tests/test_map_view.gd
extends SceneTree

const GridLogic := preload("res://scripts/nav/grid_logic.gd")
const VENTANA := Vector2i(1152, 648)

var errores := 0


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
	var vista: TileMapLayer = escena.get_node("MapView")
	var camara: Camera2D = escena.get_node("Camera")
	probar_mapa(vista)
	probar_encuadre(vista, camara)
	probar_zoom(camara)
	probar_paneo(vista, camara)
	print("test_map_view: %s" % ("OK" if errores == 0 else "%d fallas" % errores))
	quit(0 if errores == 0 else 1)


func probar_mapa(vista: TileMapLayer) -> void:
	var mapa: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string("res://data/map.json"))
	var grid := GridLogic.new(mapa)
	revisar(vista.get_used_cells().size() == grid.ancho * grid.alto, "faltan celdas por dibujar")
	for y in grid.alto:
		for x in grid.ancho:
			var celda := Vector2i(x, y)
			revisar(vista.get_cell_atlas_coords(celda) == Vector2i(grid.tipo(celda), 0),
					"tile incorrecto en %s" % celda)
	for poi: Dictionary in mapa.pois:
		var celda := Vector2i(int(poi.cell[0]), int(poi.cell[1]))
		revisar(vista.get_cell_atlas_coords(celda).x == GridLogic.Tipo.POI,
				"POI sin marca: %s" % poi.id)

	# Cada tipo debe tener un color distinto en el atlas.
	var fuente: TileSetAtlasSource = vista.tile_set.get_source(0)
	var imagen := fuente.texture.get_image()
	var colores := {}
	for tipo: int in GridLogic.Tipo.values():
		colores[imagen.get_pixel(tipo * GridLogic.TAM_CELDA + 3, 3).to_html()] = true
	revisar(colores.size() == GridLogic.Tipo.size(), "hay tipos con el mismo color")
	var medio := GridLogic.TAM_CELDA / 2
	var poi_x: int = GridLogic.Tipo.POI * GridLogic.TAM_CELDA
	revisar(imagen.get_pixel(poi_x + medio, medio) != imagen.get_pixel(poi_x + 3, 3),
			"el tile de POI no tiene marca")


func probar_encuadre(vista: TileMapLayer, camara: Camera2D) -> void:
	revisar(camara.is_current(), "la cámara no está activa")
	revisar(camara.position == vista.area.get_center(), "la cámara no está centrada")
	# Las esquinas del mapa caen dentro de la ventana.
	var transformacion := root.get_canvas_transform()
	var pantalla := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	for esquina: Vector2 in [vista.area.position, vista.area.end]:
		revisar(pantalla.has_point(transformacion * esquina), "esquina fuera de pantalla: %s" % esquina)
	revisar((transformacion * vista.area.get_center()).distance_to(pantalla.size / 2.0) < 1.0,
			"el mapa no se ve centrado")


func probar_zoom(camara: Camera2D) -> void:
	var inicial := camara.zoom.x
	var cursor := Vector2(200, 150)
	var antes := punto_bajo(camara, cursor)
	rueda(MOUSE_BUTTON_WHEEL_UP, cursor)
	revisar(camara.zoom.x > inicial, "la rueda arriba no acerca")
	revisar(punto_bajo(camara, cursor).distance_to(antes) < 0.01, "el zoom no sigue al cursor")
	for i in 40:
		rueda(MOUSE_BUTTON_WHEEL_UP, cursor)
	revisar(is_equal_approx(camara.zoom.x, camara.ZOOM_MAXIMO), "no respeta el zoom máximo")
	for i in 60:
		rueda(MOUSE_BUTTON_WHEEL_DOWN, cursor)
	revisar(is_equal_approx(camara.zoom.x, camara.ZOOM_MINIMO), "no respeta el zoom mínimo")


func probar_paneo(vista: TileMapLayer, camara: Camera2D) -> void:
	camara.encuadrar(vista.area)
	for mascara: int in [MOUSE_BUTTON_MASK_MIDDLE, MOUSE_BUTTON_MASK_LEFT]:
		var antes := camara.position
		arrastrar(mascara, Vector2(40, -20))
		revisar(camara.position.is_equal_approx(antes - Vector2(40, -20) / camara.zoom.x),
				"no panea con la máscara %d" % mascara)
	var quieta := camara.position
	arrastrar(0, Vector2(40, 40))
	arrastrar(MOUSE_BUTTON_MASK_RIGHT, Vector2(40, 40))
	revisar(camara.position == quieta, "panea sin clic medio ni izquierdo")
	arrastrar(MOUSE_BUTTON_MASK_MIDDLE, Vector2(100000, 100000))
	revisar(camara.position == vista.area.position, "el mapa se puede perder de vista")


func punto_bajo(camara: Camera2D, cursor: Vector2) -> Vector2:
	return camara.position + (cursor - root.get_visible_rect().size / 2.0) / camara.zoom.x


func rueda(boton: MouseButton, cursor: Vector2) -> void:
	var evento := InputEventMouseButton.new()
	evento.button_index = boton
	evento.pressed = true
	evento.position = cursor
	root.push_input(evento, true)


func arrastrar(mascara: int, relativo: Vector2) -> void:
	var evento := InputEventMouseMotion.new()
	evento.button_mask = mascara
	evento.relative = relativo
	root.push_input(evento, true)
