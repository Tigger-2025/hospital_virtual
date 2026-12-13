## Reloj lógico de la simulación (autoload "SimClock").
##
## Emite tick(n) a un ritmo fijo de 10 ticks por segundo de simulación, sin
## depender de los FPS: en cada cuadro mide el tiempo real transcurrido, lo
## multiplica por la velocidad y emite los ticks completos que quepan.
extends Node

## Se emite una vez por cada tick; n es el número de tick desde el inicio.
signal tick(n: int)

const TICKS_POR_SEGUNDO := 10
const TICKS_POR_MINUTO := TICKS_POR_SEGUNDO * 60
const VELOCIDADES: Array[int] = [1, 2, 3]
## Hora lógica del tick 0, en minutos desde la medianoche (07:00).
const MINUTO_INICIAL := 7 * 60

const _USEC_POR_TICK := 1_000_000 / TICKS_POR_SEGUNDO
## Tope por cuadro: si el programa se congela, no se recupera todo de golpe.
const _MAX_USEC_POR_CUADRO := 1_000_000

var tick_actual := 0
var velocidad := 1
var pausado := false

var _acumulado_usec := 0
var _ultimo_usec := 0


func _ready() -> void:
	_ultimo_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	# No se usa _delta: Godot lo recorta cuando los FPS son muy bajos.
	var ahora := Time.get_ticks_usec()
	avanzar(mini(ahora - _ultimo_usec, _MAX_USEC_POR_CUADRO))
	_ultimo_usec = ahora


## Avanza el reloj el tiempo real indicado, en microsegundos.
func avanzar(usec_reales: int) -> void:
	if pausado:
		return
	_acumulado_usec += usec_reales * velocidad
	# Se revisa la pausa en cada vuelta: quien recibe el tick puede pausar.
	while _acumulado_usec >= _USEC_POR_TICK and not pausado:
		_acumulado_usec -= _USEC_POR_TICK
		tick_actual += 1
		tick.emit(tick_actual)


func pausar() -> void:
	pausado = true


func reanudar() -> void:
	pausado = false


func alternar_pausa() -> void:
	pausado = not pausado


## Cambia la velocidad (1, 2 o 3). No quita la pausa.
func cambiar_velocidad(nueva: int) -> void:
	if not VELOCIDADES.has(nueva):
		push_error("Velocidad no válida: %d" % nueva)
		return
	velocidad = nueva


## Parte (0 a 1) ya transcurrida del siguiente tick; la vista la usa para
## interpolar. En pausa se queda fija.
func fraccion_tick() -> float:
	return clampf(float(_acumulado_usec) / _USEC_POR_TICK, 0.0, 1.0)


## Fija el reloj en un tick dado (por ejemplo, al cargar una partida).
func reiniciar(nuevo_tick: int = 0) -> void:
	tick_actual = nuevo_tick
	_acumulado_usec = 0


## Hora lógica en formato HH:MM (reloj de 24 horas).
func hora_texto() -> String:
	var minutos := (MINUTO_INICIAL + tick_actual / TICKS_POR_MINUTO) % (24 * 60)
	return "%02d:%02d" % [minutos / 60, minutos % 60]
