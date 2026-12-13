## Nodo que crea el SimWorld con los datos cargados y lo hace avanzar con cada
## tick de SimClock. No dibuja nada.
extends Node

const SimWorld := preload("res://scripts/core/sim_world.gd")

## Queda en null si los datos no se pudieron cargar.
var mundo: SimWorld


func _ready() -> void:
	# Si los datos fallaron, DataLoader ya muestra el error.
	if not DataLoader.cargado:
		return
	mundo = SimWorld.new(DataLoader.mapa, DataLoader.roles, DataLoader.personas)
	SimClock.tick.connect(_al_tick)
	SaveManager.mundo = mundo


func _exit_tree() -> void:
	if mundo != null and SaveManager.mundo == mundo:
		SaveManager.mundo = null


func _al_tick(_n: int) -> void:
	mundo.avanzar_tick()
