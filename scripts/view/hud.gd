## Barra de controles: Pausa, 1x, 2x, 3x, Guardar, Cargar y la hora lógica.
## Atajos: Espacio, 1, 2, 3, F5 y F9.
extends CanvasLayer

const COLOR_ACTIVO := Color("f2b134")
const COLOR_TEXTO_ACTIVO := Color("1d1f26")

## Quien guarda y carga; las pruebas pueden sustituirlo.
var persistencia: Object

var boton_pausa: Button
## Botón de cada velocidad: { 1: Button, 2: Button, 3: Button }.
var botones_velocidad := {}
var boton_guardar: Button
var boton_cargar: Button
var reloj: Label


func _ready() -> void:
	if persistencia == null:
		persistencia = SaveManager
	_construir()
	actualizar()


# El reloj y la velocidad pueden cambiar desde fuera (por ejemplo, al cargar).
func _process(_delta: float) -> void:
	actualizar()


func _unhandled_key_input(evento: InputEvent) -> void:
	var tecla := evento as InputEventKey
	if tecla == null or not tecla.pressed or tecla.echo:
		return
	if tecla.ctrl_pressed or tecla.alt_pressed or tecla.meta_pressed:
		return
	match tecla.keycode:
		KEY_SPACE:
			_alternar_pausa()
		KEY_1:
			_cambiar_velocidad(1)
		KEY_2:
			_cambiar_velocidad(2)
		KEY_3:
			_cambiar_velocidad(3)
		KEY_F5:
			_guardar()
		KEY_F9:
			_cargar()
		_:
			return
	get_viewport().set_input_as_handled()


## Refleja en la barra el estado actual de SimClock.
func actualizar() -> void:
	boton_pausa.set_pressed_no_signal(SimClock.pausado)
	for v: int in botones_velocidad:
		botones_velocidad[v].set_pressed_no_signal(v == SimClock.velocidad)
	reloj.text = SimClock.hora_texto()


func _alternar_pausa() -> void:
	SimClock.alternar_pausa()
	actualizar()


## Elegir una velocidad no quita la pausa.
func _cambiar_velocidad(velocidad: int) -> void:
	SimClock.cambiar_velocidad(velocidad)
	actualizar()


func _guardar() -> void:
	persistencia.guardar()


func _cargar() -> void:
	persistencia.cargar()
	actualizar()


## Arma la barra, centrada en la parte superior de la ventana.
func _construir() -> void:
	var panel := PanelContainer.new()
	panel.name = "Barra"
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH

	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	panel.add_child(fila)

	boton_pausa = _crear_boton(fila, "Pausa", "Pausar o reanudar (Espacio)", _alternar_pausa)
	boton_pausa.toggle_mode = true
	fila.add_child(VSeparator.new())
	for v: int in SimClock.VELOCIDADES:
		var boton := _crear_boton(fila, "%dx" % v, "Velocidad %dx (tecla %d)" % [v, v],
				_cambiar_velocidad.bind(v))
		boton.toggle_mode = true
		botones_velocidad[v] = boton
	fila.add_child(VSeparator.new())
	boton_guardar = _crear_boton(fila, "Guardar", "Guardar la partida (F5)", _guardar)
	boton_cargar = _crear_boton(fila, "Cargar", "Cargar la partida (F9)", _cargar)
	fila.add_child(VSeparator.new())

	reloj = Label.new()
	reloj.custom_minimum_size.x = 56
	reloj.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reloj.tooltip_text = "Hora de la simulación"
	reloj.mouse_filter = Control.MOUSE_FILTER_PASS
	fila.add_child(reloj)


func _crear_boton(padre: Control, texto: String, ayuda: String, accion: Callable) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.tooltip_text = ayuda
	boton.custom_minimum_size.x = 44
	# Sin foco: así Espacio no vuelve a "presionar" el último botón usado.
	boton.focus_mode = Control.FOCUS_NONE
	# El resaltado solo se ve en los botones que se quedan presionados.
	var resaltado := StyleBoxFlat.new()
	resaltado.bg_color = COLOR_ACTIVO
	resaltado.set_corner_radius_all(3)
	resaltado.set_content_margin_all(4)
	boton.add_theme_stylebox_override("pressed", resaltado)
	boton.add_theme_stylebox_override("hover_pressed", resaltado)
	boton.add_theme_color_override("font_pressed_color", COLOR_TEXTO_ACTIVO)
	boton.add_theme_color_override("font_hover_pressed_color", COLOR_TEXTO_ACTIVO)
	boton.pressed.connect(accion)
	padre.add_child(boton)
	return boton
