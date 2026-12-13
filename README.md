# Hospital Virtual

Simulación 2D de un piso de hospital en la que personas ficticias caminan entre puntos de interés (consultorio, camillas, enfermería, sala de espera, etc.). Sirve como base técnica para otros proyectos: todos sus datos están en archivos JSON editables.

> **Aviso importante: no cargues datos reales de pacientes.**
> Este proyecto solo debe usarse con datos ficticios. No tiene cifrado ni controles de privacidad. Las personas de `data/people.json` y las partidas guardadas no deben contener información real de nadie.

## Requisitos

- **Sistema:** Windows 10 u 11. El soporte es solo para Windows por ahora.
- **Godot 4.8 (stable)**. El proyecto está fijado en esta versión: versiones anteriores no lo abren bien (por ejemplo, no entienden los archivos `.gd.uid`).

## Abrir el proyecto en Godot

1. Abre Godot 4.8.
2. Pulsa **Importar** y selecciona el archivo `project.godot` de esta carpeta.
3. Pulsa **Importar y editar** y luego el botón de ejecutar (▶) o **F5** del editor.

Notas:

- Dentro del editor, **F5 ejecuta el proyecto**. Una vez abierta la simulación, **F5 guarda la partida**.
- Al ejecutar desde el editor, los JSON se leen de `res://data` (dentro del proyecto), porque el ejecutable es el de Godot.

## Instalar desde Releases

1. Entra a la sección **Releases** del repositorio en GitHub.
2. En la versión más reciente, descarga el archivo `.exe` del instalador.
3. Ejecútalo y sigue los pasos del asistente.
4. Abre **Hospital Virtual** desde el menú Inicio.

### Avisos de Windows: el instalador no está firmado

La firma de código está fuera del alcance del proyecto, así que Windows puede desconfiar del instalador:

- **SmartScreen** puede mostrar «Windows protegió su PC». Si descargaste el archivo de la sección Releases de este repositorio, pulsa **Más información** y luego **Ejecutar de todas formas**.
- El **Control inteligente de aplicaciones** (Windows 11), cuando está activado, bloquea programas sin firma y no permite hacer una excepción para uno solo. En una PC así el instalador no se puede usar; como alternativa, abre el proyecto desde Godot.

**Estado de las pruebas (versión 0.1.0):** la exportación y la compilación del instalador se probaron, y la aplicación exportada abre con doble clic. El instalador se ejecutó en la PC de desarrollo: dejó `HospitalVirtual.exe`, `HospitalVirtual.pck`, `data\*.json`, `unins000.exe` y el acceso del menú Inicio en `%LOCALAPPDATA%\Programs\HospitalVirtual`, y la aplicación instalada arrancó con ventana (renderizador Vulkan) y leyó los JSON de esa carpeta, sin errores en `%APPDATA%\HospitalVirtual\logs\`. **Limitación conocida:** la desinstalación con `unins000.exe` no se ha probado, porque la PC de desarrollo tiene activado el Control inteligente de aplicaciones, que bloquea programas sin firma.

Si la sección de Releases está vacía, todavía no hay una versión publicada: úsalo desde el editor de Godot como se explica arriba.

Los archivos de `data/` se buscan primero junto al `.exe`, en una carpeta `data`. Si no existe, el programa usa los que vienen dentro. Así puedes cambiar los datos sin recompilar.

## Compilar el instalador

Necesitas:

- Godot 4.8 con las **plantillas de exportación 4.8.stable**, exactamente de la misma versión que el editor. Se instalan en **Editor > Administrar plantillas de exportación**.
- [Inno Setup 6.3](https://jrsoftware.org/isdl.php) o superior.

Desde la carpeta del proyecto:

```
powershell -ExecutionPolicy Bypass -File installer\build.ps1 -Version 0.1.0
```

El instalador queda en `build\instalador\`. Se instala solo para el usuario actual (sin permisos de administrador) en `%LOCALAPPDATA%\Programs\HospitalVirtual`, con accesos en el menú Inicio y el escritorio. Si el script no encuentra Godot o Inno Setup, indica sus rutas con `-Godot` e `-Iscc`.

### Publicación automática en GitHub Releases

El flujo `.github/workflows/release.yml` compila el instalador en GitHub Actions y lo adjunta a un Release al subir una etiqueta `v*`. La etiqueta define la versión:

```
git tag v0.1.0-rc1
git push origin v0.1.0-rc1
```

El Release tendrá el archivo `HospitalVirtual_Setup_0.1.0-rc1.exe`. Las etiquetas con sufijo (como `-rc1`) se publican como versión preliminar. El commit etiquetado debe incluir el flujo, y la rama debe estar subida al repositorio de GitHub.

Al reinstalar o actualizar se reemplazan los JSON de la carpeta `data` instalada, y al desinstalar se borran: respalda antes tus cambios. Las partidas guardadas se conservan.

## Controles

| Control | Acción |
|---|---|
| `Espacio` o botón **Pausa** | Pausa o reanuda la simulación. |
| `1`, `2`, `3` o botones **1x**, **2x**, **3x** | Cambia la velocidad. Elegir una velocidad no quita la pausa. |
| `F5` o botón **Guardar** | Guarda la partida. |
| `F9` o botón **Cargar** | Carga la última partida guardada. |
| Rueda del ratón | Acerca o aleja el mapa, hacia donde está el cursor. |
| Arrastrar con clic medio o izquierdo | Mueve el mapa. |

La barra superior muestra la hora lógica de la simulación, que empieza a las 07:00.

Al cargar una partida, la pausa y la velocidad **no** cambian: se quedan como estén en ese momento.

## Arquitectura por capas

En el núcleo, `SimWorld` y los objetos que contiene (cuadrícula, rutas, personas, máquina de estados y registro de POIs) son `RefCounted`: no dependen del árbol de escenas. En cambio, `sim_clock.gd` y `simulacion.gd` son `Node`, igual que `data_loader.gd` y `save_manager.gd`.

La presentación dibuja el estado de la simulación; la barra de controles y los atajos solo envían las acciones del usuario a `SimClock` (pausa y velocidad) y a `SaveManager` (guardar y cargar). Como el mundo no depende de los nodos visuales, más adelante podría correr sin pantalla.

| Capa | Archivos | Responsabilidad |
|---|---|---|
| **Datos** | `data/map.json`, `data/roles.json`, `data/people.json`, `scripts/data/data_loader.gd` | Plano, POIs, roles y personas en JSON. El cargador busca primero junto al `.exe` y si hay error muestra el archivo y la línea. |
| **Núcleo** | `scripts/core/sim_clock.gd`, `scripts/core/sim_world.gd`, `scripts/core/simulacion.gd` | Reloj lógico de 10 ticks por segundo independiente de los FPS, con pausa y velocidades. El mundo tiene las personas, los POIs y el generador de azar con semilla. |
| **Espacial** | `scripts/nav/grid_logic.gd`, `scripts/nav/pathfinder.gd` | Cuadrícula de celdas (muro, pasillo, habitación, puerta, POI) y rutas A*. Los pasillos cuestan menos que las habitaciones. |
| **Agentes** | `scripts/agents/agent.gd`, `scripts/agents/agent_brain.gd`, `scripts/poi/poi_registry.gd` | Datos de cada persona, su máquina de estados (`INACTIVO → BUSCAR_POI → CAMINAR → TRABAJAR → LIBERAR`) y la reserva de POIs. |
| **Persistencia** | `scripts/persistence/save_manager.gd` | Guarda y carga la partida. Revisa todo el archivo antes de aplicarlo. |
| **Presentación** | `scripts/view/map_view.gd`, `scripts/view/people_view.gd`, `scripts/view/agent_view.gd`, `scripts/view/camera_controller.gd`, `scripts/view/hud.gd` | Dibuja el mapa, las personas, la cámara y la barra de controles. La barra y los atajos envían las acciones del usuario a `SimClock` y `SaveManager`. |

En la sección [Pruebas](#pruebas) se indica qué módulos cubre cada prueba.

## Dónde se guardan las partidas

Las partidas se guardan en la carpeta de datos del usuario, no en la carpeta del programa:

```
%APPDATA%\HospitalVirtual\saves\partida.json
```

Al guardar, primero se escribe un archivo temporal `partida.json.tmp` y luego se reemplaza el anterior, así que una falla a la mitad no daña la partida previa.

Si la partida es de otra versión, está dañada o ya no coincide con los JSON (cambió la lista de personas, de POIs o de muros), la aplicación muestra un aviso y **no cambia nada**.

El formato de cada archivo está documentado en [docs/formato_json.md](docs/formato_json.md).

## Editar los datos

Para cambiar el piso, los roles o las personas, edita los JSON de `data/` (o la copia junto al `.exe`). Consulta [docs/formato_json.md](docs/formato_json.md) para ver qué significa cada campo y ver ejemplos.

Después de cambiar la lista de personas o los POIs, las partidas guardadas anteriores dejarán de cargarse. Es esperado: se avisa y no se pierde nada del estado actual.

## Estructura de carpetas

```
data/            JSON editables: mapa, roles y personas
docs/            Documentación del formato de los JSON
installer/       Script de compilación e instalador de Inno Setup
scripts/         Código GDScript, organizado por capa
tests/           Pruebas por consola de cada módulo
main.tscn        Escena principal
project.godot    Configuración del proyecto Godot
```

## Pruebas

Cada prueba se ejecuta por consola, sin abrir la ventana, con el ejecutable de Godot 4.8 (en los ejemplos se llama `godot_console`):

```
godot_console --headless --path . --script res://tests/test_save_manager.gd
```

Para comprobar que el proyecto abre sin errores:

```
godot_console --headless --path . --quit
```

Las pruebas están en `tests/`; el comando para correr cada una está en los comentarios del inicio del archivo. Algunas cubren varios módulos:

| Prueba | Qué revisa |
|---|---|
| `test_data.gd` | Los tres JSON de `data/`. |
| `test_data_loader.gd` | `data_loader.gd`. |
| `test_sim_clock.gd` | `sim_clock.gd` (tarda unos 40 segundos). |
| `test_sim_world.gd` | `sim_world.gd` y la máquina de estados. |
| `test_pathfinder.gd` | `grid_logic.gd` y `pathfinder.gd`. |
| `test_agent.gd` | Una persona que sigue una ruta A* y su vista. |
| `test_poi_registry.gd` | `poi_registry.gd`. |
| `test_save_manager.gd` | `save_manager.gd`, sobre la escena principal. |
| `test_map_view.gd` | La vista del mapa y la cámara. |
| `test_hud.gd` | La barra de controles y los atajos. |
