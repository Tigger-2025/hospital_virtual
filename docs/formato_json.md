# Formato de los archivos JSON

Este documento describe cada campo de los cuatro archivos que lee o escribe la simulación:

| Archivo | Quién lo lee o escribe | Para qué sirve |
|---|---|---|
| `data/map.json` | `DataLoader` y `GridLogic`/`POIRegistry` | Plano del piso, habitaciones y puntos de interés (POI) |
| `data/roles.json` | `DataLoader` y `SimWorld` | Roles: color y velocidad |
| `data/people.json` | `DataLoader` y `SimWorld` | Personas ficticias y su rol |
| `user://saves/partida.json` | `SaveManager` | Estado guardado de la simulación |

Los archivos de `data/` se buscan primero junto al `.exe` (en la carpeta `data`) y, si no existen ahí, se usan los de `res://data`. Ver [README](../README.md#dónde-se-guardan-las-partidas).

> **Aviso:** usa solo datos ficticios. No cargues datos reales de pacientes.

## Convenciones generales

- **Coordenadas:** `[x, y]`, con `x` de izquierda a derecha y `y` de arriba a abajo, empezando en `0`. Cada celda mide 32 px en el mundo.
- **Ids:** son texto y deben ser únicos dentro de su lista. Los demás archivos los usan para referirse a ellos.
- **Tiempo:** la simulación corre a **10 ticks por segundo** a velocidad 1×. Un "tick" es la unidad de tiempo de la simulación. Un minuto lógico equivale a 600 ticks, así que a 1× el reloj avanza un minuto cada 60 segundos reales. La hora empieza a las **07:00**.
- **Campo `version`:** todos los archivos de datos tienen `"version": 1`. Hoy el cargador no la valida; la partida sí (ver más abajo).
- **Errores de formato:** si un archivo de `data/` no es JSON válido, la aplicación muestra una ventana con el archivo, la línea y el detalle, y se cierra. Si falta la lista principal (`rows`, `roles` o `people`), también muestra una ventana con el archivo que falla.
- **Campos sin validar:** el cargador solo revisa la lista principal de cada archivo. Los demás campos los usa el código directamente. Si falta uno obligatorio, el programa puede fallar o usar un valor por omisión, como se indica en cada sección.

---

## `data/map.json`

Describe el plano del piso y sus puntos de interés. El ejemplo está abreviado: la línea `...` representa las filas que faltan, así que no es un archivo completo.

```json
{
  "version": 1,
  "width": 40,
  "height": 25,
  "legend": {"#": "muro", ".": "pasillo", "h": "habitacion", "D": "puerta", "P": "poi"},
  "rows": [
    "########################################",
    "#hhhhhhhhhhhh#hhhhhhhhhhhh#hhhhhhhhhhhh#",
    "...",
    "########################################"
  ],
  "rooms": [
    {"id": "consultorio", "name": "Consultorio", "type": "consultorio", "rect": [1, 1, 12, 9]}
  ],
  "pois": [
    {"id": "escritorio_consulta", "name": "Escritorio de consulta", "room": "consultorio",
     "cell": [4, 3], "roles": ["medico"], "min_ticks": 150, "max_ticks": 300}
  ]
}
```

| Campo | Tipo | Obligatorio | Descripción |
|---|---|---|---|
| `version` | número | sí | Versión del formato. Actualmente `1`. |
| `width` | número | no | Ancho del mapa en celdas. **Informativo:** el programa toma el tamaño de `rows`. |
| `height` | número | no | Alto del mapa en celdas. **Informativo:** el programa toma el tamaño de `rows`. |
| `legend` | objeto | sí | Asigna cada letra de `rows` a un tipo de celda (ver tabla siguiente). |
| `rows` | lista de textos | **sí** | Una cadena por fila, de arriba a abajo. Cada carácter es una celda. |
| `rooms` | lista | no | Habitaciones. **Informativo:** hoy el código no lo lee. |
| `pois` | lista | sí | Puntos de interés donde las personas trabajan o esperan. Puede ir vacía, pero entonces nadie tendrá dónde ir. |

### Tipos de celda (`legend`)

| Nombre en `legend` | Caminable | Costo de A* | Uso |
|---|---|---|---|
| `muro` | no | — | Pared. Nadie la atraviesa. |
| `pasillo` | sí | 1 | Pasillos. Son el camino preferido. |
| `puerta` | sí | 1 | Puerta entre pasillo y habitación. |
| `habitacion` | sí | 3 | Interior de las habitaciones. |
| `poi` | sí | 3 | Celda de un POI (en `rows` se marca con `P`). |

Reglas:

- Una letra que no está en `legend` se trata como **muro**.
- Una fila más corta que las demás se rellena con **muro** al final.
- Para que el POI se vea y se cuente como POI, su celda en `rows` debe ser `P`. El código **no** lo comprueba: si no coincide, la persona igual llega a la celda indicada.

### Campos de cada `rooms[]` (informativo)

| Campo | Tipo | Descripción |
|---|---|---|
| `id` | texto | Identificador de la habitación. |
| `name` | texto | Nombre para mostrar. |
| `type` | texto | Tipo de habitación, por ejemplo `consultorio` o `hospitalizacion`. |
| `rect` | `[x, y, ancho, alto]` | Rectángulo que ocupa, en celdas. |

### Campos de cada `pois[]`

| Campo | Tipo | Obligatorio | Descripción |
|---|---|---|---|
| `id` | texto | sí | Identificador único del POI. Lo usan las partidas guardadas. |
| `name` | texto | no | Nombre para mostrar. |
| `room` | texto | no | `id` de la habitación donde está. **Informativo.** |
| `cell` | `[x, y]` | sí | Celda del POI. Debe ser caminable; lo ideal es que sea una `P` en `rows`. |
| `roles` | lista de textos | sí | Ids de roles que pueden usar este POI. Si ningún POI sirve para un rol, esas personas nunca encuentran lugar. |
| `min_ticks` | entero | sí | Duración mínima del trabajo en este POI, en ticks. |
| `max_ticks` | entero | sí | Duración máxima, en ticks. Cada vez se elige un valor al azar entre `min_ticks` y `max_ticks`, ambos incluidos. |

Ejemplo: `"min_ticks": 150, "max_ticks": 300` significa entre 15 y 30 segundos simulados a 1×.

---

## `data/roles.json`

Define los roles de las personas.

```json
{
  "version": 1,
  "roles": [
    {"id": "medico", "name": "Médico", "color": "#2E7DD1", "speed": 0.2},
    {"id": "enfermeria", "name": "Enfermería", "color": "#2FA66A", "speed": 0.25},
    {"id": "paciente", "name": "Paciente", "color": "#E0A030", "speed": 0.1},
    {"id": "intendencia", "name": "Intendencia", "color": "#8E5BC0", "speed": 0.15}
  ]
}
```

| Campo | Tipo | Obligatorio | Descripción |
|---|---|---|---|
| `version` | número | sí | Versión del formato. Actualmente `1`. |
| `roles` | lista | **sí** | Lista de roles. Si falta, la aplicación muestra un error. |
| `roles[].id` | texto | sí | Identificador del rol. `people.json` y `map.json` lo usan. |
| `roles[].name` | texto | no | Nombre para mostrar. **Informativo.** |
| `roles[].color` | texto `#RRGGBB` | sí | Color de la persona en el mapa. Si el color no es válido, se usa blanco. |
| `roles[].speed` | número | sí | **Celdas que avanza por tick.** Debe ser mayor que `0`. Si no lo es, se usa `0.2` y se escribe una advertencia. |

Equivalencias a 1× (10 ticks por segundo):

| `speed` | Ticks por celda | Celdas por segundo real |
|---|---|---|
| `0.1` | 10 | 1 |
| `0.15` | 6.7 | 1.5 |
| `0.2` | 5 | 2 |
| `0.25` | 4 | 2.5 |

Si una persona tiene un rol que no existe en esta lista, usa la velocidad `0.2` y no encontrará POIs (porque ningún POI lista ese rol).

---

## `data/people.json`

Lista de personas de la simulación. **Todos los datos deben ser ficticios.**

```json
{
  "version": 1,
  "people": [
    {"id": "p01", "name": "Valeria Montes", "role": "medico"},
    {"id": "p08", "name": "Ernesto Lozano", "role": "paciente"}
  ]
}
```

| Campo | Tipo | Obligatorio | Descripción |
|---|---|---|---|
| `version` | número | sí | Versión del formato. Actualmente `1`. |
| `people` | lista | **sí** | Personas de la simulación. Si falta, la aplicación muestra un error. |
| `people[].id` | texto | sí | Identificador único. La partida guardada lo usa para ligar cada persona con su estado. |
| `people[].name` | texto | no | Nombre ficticio. Se guarda en la simulación, pero hoy no se muestra en pantalla. |
| `people[].role` | texto | sí | Id de un rol de `roles.json`. |

Notas:

- El primer entregable usa **10 a 20** personas (hoy hay 15).
- Si cambias la lista de personas, las partidas guardadas **dejan de cargarse** (ver la sección de partidas).

---

## `user://saves/partida.json` (archivo de partida)

Lo escribe F5 o el botón **Guardar**, y lo lee F9 o **Cargar**. La ruta real en Windows es `%APPDATA%\HospitalVirtual\saves\partida.json`. Ver [README](../README.md#dónde-se-guardan-las-partidas).

No se edita a mano. Si lo modificas y algo no cuadra, al cargar aparece un aviso y la simulación **no cambia**.

Ejemplo ilustrativo, con solo 3 de las 15 personas (un archivo real trae a todas):

```json
{
  "version": 1,
  "rng": {"semilla": "2026", "estado": "1234567890123456789"},
  "tick": 4200,
  "hora": "07:07",
  "agentes": [
    {
      "id": "p01",
      "celda": [4, 4],
      "estado": "INACTIVO",
      "poi": "",
      "ticks_restantes": 12,
      "destino": [4, 4],
      "ruta": [[4, 4]],
      "progreso": 0.0
    },
    {
      "id": "p03",
      "celda": [4, 3],
      "estado": "TRABAJAR",
      "poi": "escritorio_consulta",
      "ticks_restantes": 87,
      "destino": [4, 3],
      "ruta": [[4, 3]],
      "progreso": 0.0
    },
    {
      "id": "p11",
      "celda": [19, 15],
      "estado": "CAMINAR",
      "poi": "asiento_2",
      "ticks_restantes": 0,
      "destino": [19, 21],
      "ruta": [[19, 15], [19, 16], [19, 17], [19, 18], [19, 19], [19, 20], [19, 21]],
      "progreso": 0.4
    }
  ],
  "pois": {
    "escritorio_consulta": "p03",
    "asiento_2": "p11"
  }
}
```

| Campo | Tipo | Descripción |
|---|---|---|
| `version` | número | Versión del formato. Debe ser `1`; si no, la partida no se carga y se avisa. |
| `rng.semilla` | texto (entero) | Semilla con la que empezó el generador de azar. Va como texto porque son enteros de 64 bits. |
| `rng.estado` | texto (entero) | Estado actual del generador de azar. Va como texto por la misma razón. |
| `tick` | entero ≥ 0 | Número de ticks desde el inicio. Determina el reloj al cargar. |
| `hora` | texto `HH:MM` | Hora lógica. **Informativo:** al cargar se recalcula desde `tick`. |
| `agentes` | lista | Una entrada por persona de `people.json`, con los mismos `id`. |
| `agentes[].id` | texto | Id de la persona. |
| `agentes[].celda` | `[x, y]` | Celda donde está ahora. **Debe ser igual a `ruta[0]`.** |
| `agentes[].estado` | texto | Uno de: `INACTIVO`, `BUSCAR_POI`, `CAMINAR`, `TRABAJAR`, `LIBERAR`. |
| `agentes[].poi` | texto | Id del POI reservado, o `""` si no tiene. Debe tenerlo en `CAMINAR`, `TRABAJAR` y `LIBERAR`, y no tenerlo en los demás estados. |
| `agentes[].ticks_restantes` | entero ≥ 0 | Ticks que faltan para terminar la espera (`INACTIVO`) o el trabajo (`TRABAJAR`). |
| `agentes[].destino` | `[x, y]` | Última celda de `ruta`. Si tiene POI, debe ser la celda del POI en `map.json`. |
| `agentes[].ruta` | lista de `[x, y]` | Celdas que faltan por recorrer, desde la actual hasta el destino. Cada paso debe ser a una celda vecina (arriba, abajo, izquierda o derecha) y ninguna puede ser muro. |
| `agentes[].progreso` | número, `0 ≤ x < 1` | Avance dentro del paso hacia la siguiente celda. |
| `pois` | objeto | Mapa de `id_del_POI` → `id_de_la_persona`. Debe coincidir exactamente con las reservas de `agentes[].poi`. |

### Qué causa un aviso al cargar

La partida **no** se carga, y la simulación queda como estaba, si:

- `version` no es `1`.
- El archivo está dañado (JSON inválido).
- Faltan o sobran personas comparado con `people.json`.
- Un POI ya no existe en `map.json`, o cambió de celda.
- Una ruta pasa por un muro o tiene saltos.
- La ocupación de `pois` no coincide con las personas.

La pausa y la velocidad **no** se guardan; al cargar siguen como estaban.
