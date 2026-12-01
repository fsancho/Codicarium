# El sistema de códices

> Su nombre es el que diga `nombre` en [`sistema.toml`](sistema.toml) (el único sitio donde se escribe; también lo
> llevan la carpeta y el repositorio de GitHub).

Un **códice** es un libro que se puede recorrer de muchas formas: de principio a fin o saltando por su mapa de conceptos,
con itinerarios y cursos a medida, con código que se ejecuta en la propia página y con un asistente para las dudas. (Como
el códice histórico, que sustituyó al rollo e hizo posible saltar de página en página.) Este sistema es el TALLER donde
se escriben y se mantienen coherentes: capítulos en markdeep con bloques de código que el lector
ejecuta, librerías y prácticas propias en Julia, un mapa de conceptos con sus requisitos, cursos como itinerarios sobre
el libro y un panel de mantenimiento que vigila que todo siga al día (y que nada de lo que propone un modelo de lenguaje
se publique sin la revisión del autor).

Nació dentro del libro *Inteligencia Artificial en Julia* y desde el 28-11-2026 vive en este repositorio, del que lo
reciben todos los libros que lo usan.

## Qué hay aquí

| Qué | Dónde |
|---|---|
| La APLICACIÓN del autor, «Mis libros» (no se propaga: es la puerta de entrada) | `biblioteca/`, `biblioteca.bat`, `biblioteca.sh` |
| El PORTAL de libros (no se propaga): la lista de fichas (`portal/libros.toml`), las páginas (el marco, `portal/plantilla.html`; el contenido de cada pestaña, `portal/paginas/`; su lista, `portal/paginas.toml`: todo se edita a mano) y su generador | `portal/` (`julia --project=Julia/Servidor portal/generar.jl`; lo publica la acción «Portal» en https://codicarium.eu/) |
| El SISTEMA (lo que se propaga a los libros) | lo que lista `sistema.toml`: `md/`, `Julia/Servidor/`, `herramientas/`, el motor de `Mapa/`, `empaquetar.jl`… |
| Las convenciones de un libro hecho con él | [`herramientas/CONVENCIONES.md`](herramientas/CONVENCIONES.md) |
| Las herramientas y sus órdenes | [`herramientas/README.md`](herramientas/README.md) |
| El tutorial para otros autores | `herramientas/tutorial/index.html` |
| Un LIBRO DE EJEMPLO, para probar el sistema aquí mismo | `libro.toml`, `index.html`, `Temas/`, `Julia/Librerias`, `Julia/Practicas`, `Mapa/*.json`… (su guía: [`LEEME.md`](LEEME.md)) |
| Los documentos de diseño | [`diseno/`](diseno/) |
| Lo pendiente | [`PLAN.md`](PLAN.md) |

El libro de ejemplo es el banco de pruebas: el panel, el servidor y las herramientas suponen un libro en la raíz, así
que un cambio del sistema se prueba aquí antes de llevarlo a los libros.

## Para un autor: «Mis libros»

Doble clic en `biblioteca.bat` (Windows; `biblioteca.sh` en Mac y Linux) abre en el navegador la lista de tus libros:
crear uno nuevo con un formulario, abrir su panel, verlo, ponerlo al día con el sistema. Sin terminal ni VS Code.
Mientras arranca un panel (la primera vez, minutos: Julia descarga y compila), su pestaña enseña qué está haciendo
(`biblioteca/esperando.html`: los pasos que anuncia el panel, lo que hace Pkg dentro de cada uno, el tiempo y consejos)
y se convierte en el panel cuando responde. Hacen
falta Julia y git: si no están, el lanzador ofrece instalarlos (en Windows con `winget`; en Mac y Linux, Julia con
juliaup y, para git, dice cómo). La lista es tuya, fuera de git: `~/.libros-vivos/biblioteca.json`. Desde el panel de
cada libro se escribe («Escribir»), se ordenan sus capítulos («Contenido») y se publica («Publicar»: GitHub Pages o un
servidor propio).

## Instalarlo y probarlo

    git clone https://github.com/fsancho/Codicarium      (o «Code → Download ZIP» en GitHub)

    julia --project=. -e "using Pkg; Pkg.instantiate()"     (una vez)
    julia herramientas/panel/panel.jl                      (el panel: http://127.0.0.1:8200)
    julia Julia/Servidor/arrancar.jl                       (el servidor del libro: http://127.0.0.1:8100)

## Los libros

Todo se hace desde ESTE repositorio (con `--project=Julia/Servidor`):

| Para… | Orden |
|---|---|
| crear un libro nuevo | `herramientas/nuevo_libro/nuevo_libro.jl <carpeta> --titulo "…" --autor "…" [--git]` |
| poner al día el sistema de un libro | `herramientas/nuevo_libro/actualizar_sistema.jl <libro> [--aplicar]` |
| traer aquí un arreglo del sistema hecho en un libro | `herramientas/nuevo_libro/devolver_al_sistema.jl <libro> [--aplicar]` |

Un libro no edita su copia del sistema; si lo hace (un arreglo urgente mientras trabaja en él), se devuelve aquí, se
hace el commit y se propaga a los demás. Lo propio de cada libro dentro de las carpetas del sistema (sus piezas y tareas
del panel, sus herramientas en `herramientas/libro/`, sus registros) está en `excluir` de `sistema.toml` y nunca viaja.

## Licencia

Código: MIT ([`LICENSE`](LICENSE)). Textos: CC BY-NC-SA 4.0 ([`LICENCIA.md`](LICENCIA.md)).
