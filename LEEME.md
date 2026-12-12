# Libro de ejemplo

Un códice (el códice de ejemplo del sistema, para probarlo y como modelo): capítulos en markdeep con bloques
de código ejecutables, librerías propias en Julia, mapa de conceptos, cursos como itinerarios y un panel de
mantenimiento que vigila que todo siga al día.

## Primeros pasos

1. **El entorno de Julia** (una vez): `julia --project=. -e "using Pkg; Pkg.instantiate()"`
2. **El panel**: `julia herramientas/panel/panel.jl` (o `herramientas/panel/panel.bat`). Se abre en el navegador, en
   http://127.0.0.1:8200. Empieza por «Estado del códice» y su recorrido «Cómo funciona».
3. **La configuración**: en el panel, página «Configuración»: título, autor, web… (`libro.toml`) y tu modelo de lenguaje
   (`llm.toml`, que es tuyo y no va a git).
4. **El servidor del códice**, para que los bloques `~~~~ Julia live` se ejecuten: `julia Julia/Servidor/arrancar.jl`;
   abre la portada en http://127.0.0.1:8100 (o en el siguiente puerto libre, hasta el 8119). Los bloques
   `~~~~ Python live` (con Pyodide) y `~~~~ JS live` se ejecutan en el navegador, sin servidor.

## Dónde está cada cosa

| Qué | Dónde |
|---|---|
| Configuración del códice | `libro.toml` |
| Portada | `index.html` (su sección «Contenido» se genera desde el índice) |
| Índice: partes y capítulos, en orden | `Temas/indice.json` (en el panel, página «Contenido») |
| Capítulos | `Temas/<Capítulo>/index.html` (con su carpeta `img/`) |
| Librerías | `Julia/Librerias/` |
| Prácticas | `Julia/Practicas/<Capítulo>/` |
| Mapa de conceptos, itinerarios | `Mapa/conceptos.json`, `Mapa/itinerarios.json` |
| Cursos | `Cursos/<curso>/curso.json` (uno nuevo: tarea «Crear un curso nuevo» del panel) |
| Referencias, créditos de las imágenes | `Bibliografia/referencias.json`, `img/creditos.json` |
| Las convenciones del sistema y lo propio de este códice, para Claude Code | `herramientas/CONVENCIONES.md` y `CLAUDE.md` |
| El sistema (no se edita aquí: viene del repositorio del sistema) | `md/`, `Julia/Servidor/`, `herramientas/`, el motor del mapa; la lista exacta, en `sistema.toml` |

## Un capítulo nuevo

1. En el panel, página «Contenido», «＋ Capítulo nuevo»: crea su carpeta, con la cabecera y un esqueleto, y lo pone en
   el índice (los números de los capítulos, la portada, el mapa y los cursos se ponen al día solos).
2. Escríbelo en la página «Escribir» del panel (o en VS Code). Cómo se escribe cada cosa: el capítulo «Escribir un
   capítulo» de este códice, y el Muestrario.
3. En «Estado», «⟳ Poner al día» guarda los resultados de sus bloques ejecutables.
