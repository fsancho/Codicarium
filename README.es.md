# El sistema de códices

*[English](README.md) · Español*

> Su nombre es el que diga `nombre` en [`sistema.toml`](sistema.toml) (el único sitio donde se escribe; también lo
> llevan la carpeta y el repositorio de GitHub).

Un **códice** es un libro que se puede recorrer de muchas formas: de principio a fin o saltando por su mapa de conceptos,
con itinerarios y cursos a medida, con código que se ejecuta en la propia página y con un asistente para las dudas. (Como
el códice histórico, que sustituyó al rollo e hizo posible saltar de página en página.) Este sistema es el TALLER donde
se escriben y se mantienen coherentes: capítulos en markdeep con bloques de código que el lector
ejecuta, librerías y prácticas propias en Julia, un mapa de conceptos con sus requisitos, cursos como itinerarios sobre
el códice y un panel de mantenimiento que vigila que todo siga al día (y que nada de lo que propone un modelo de lenguaje
se publique sin la revisión del autor).

Nació dentro del códice *Inteligencia Artificial en Julia* y desde el 28-11-2026 vive en este repositorio, del que lo
reciben todos los códices que lo usan.

## Qué hay aquí

| Qué | Dónde |
|---|---|
| La APLICACIÓN del autor, el Scriptorium (no se propaga: es la puerta de entrada) | `biblioteca/`, `scriptorium.bat`, `scriptorium.sh` |
| El PORTAL de códices (no se propaga), la biblioteca de códices del sistema: sus datos (`portal/biblioteca.toml`), la lista de fichas (`portal/libros.toml`), sus pestañas (`portal/paginas.toml`; las propias, en `portal/paginas/`: todo se edita a mano) y sus conceptos comunes | `portal/` (`julia --project=Julia/Servidor portal/motor/generar.jl`; lo publica la acción «Portal» en https://codicarium.eu/) |
| El MOTOR de las bibliotecas de códices (no se propaga: cada biblioteca, en su repositorio, lo trae con su acción de GitHub): el generador, la plantilla, las pestañas comunes, los conceptos comunes y el esqueleto de una biblioteca nueva | `portal/motor/` (`nueva_biblioteca.jl <carpeta>`; PLAN.md §9) |
| El SISTEMA (lo que se propaga a los códices) | lo que lista `sistema.toml`: `md/`, `Julia/Servidor/`, `herramientas/`, el motor de `Mapa/`, `empaquetar.jl`… |
| Las convenciones de un códice hecho con él | [`herramientas/CONVENCIONES.md`](herramientas/CONVENCIONES.md) |
| Las herramientas y sus órdenes | [`herramientas/README.md`](herramientas/README.md) |
| El tutorial para otros autores | el códice de ejemplo de este repositorio (`Temas/`), publicado en `[portal] tutorial` de `sistema.toml` |
| Un LIBRO DE EJEMPLO, para probar el sistema aquí mismo | `libro.toml`, `index.html`, `Temas/`, `Julia/Librerias`, `Julia/Practicas`, `Mapa/*.json`… (su guía: [`LEEME.md`](LEEME.md)) |
| Los documentos de diseño | [`diseno/`](diseno/) |
| Lo pendiente | [`PLAN.md`](PLAN.md) |

El códice de ejemplo es el banco de pruebas: el panel, el servidor y las herramientas suponen un códice en la raíz, así
que un cambio del sistema se prueba aquí antes de llevarlo a los códices.

## Para un autor: el Scriptorium

Doble clic en `scriptorium.bat` (Windows; `scriptorium.sh` en Mac y Linux) abre en el navegador la lista de tus códices:
crear uno nuevo con un formulario, abrir su panel, verlo, ponerlo al día con el sistema. Sin terminal ni VS Code.
El botón «Crear el icono» lo deja en el escritorio y en el menú de inicio (o en las aplicaciones de Mac o Linux): con él
se abre en su propia ventana, con cada panel en una pestaña, y sin la ventana negra (`biblioteca/ventana.jl`,
`biblioteca/ventana.html`).
Mientras arranca un panel (la primera vez, minutos: Julia descarga y compila), su pestaña enseña qué está haciendo
(`biblioteca/esperando.html`: los pasos que anuncia el panel, lo que hace Pkg dentro de cada uno, el tiempo y consejos)
y se convierte en el panel cuando responde. Hacen
falta Julia y git: si no están, el lanzador ofrece instalarlos (en Windows con `winget`; en Mac y Linux, Julia con
juliaup y, para git, dice cómo). La lista es tuya, fuera de git: `~/.libros-vivos/biblioteca.json`. Desde el panel de
cada códice se escribe («Escribir»), se ordenan sus capítulos («Contenido») y se publica («Publicar»: GitHub Pages o un
servidor propio).

## Instalarlo y probarlo

    git clone https://github.com/fsancho/Codicarium      (o «Code → Download ZIP» en GitHub)

Para un autor basta el ZIP (el portal lo enlaza): la primera vez, el Scriptorium convierte la carpeta descomprimida en un
clon del repositorio sin tocar sus ficheros (`biblioteca/aplicacion.jl`; el commit del zip lo escribe GitHub en
`biblioteca/version_descargada.txt`, `export-subst` de `.gitattributes`; sin conexión, un commit local). Después avisa de
las versiones nuevas y las trae con un botón («Poner al día la aplicación»), solo si no se pierde nada: en el repositorio
de desarrollo del sistema (con cambios o commits propios) no ofrece nada.

    julia --project=. -e "using Pkg; Pkg.instantiate()"     (una vez)
    julia herramientas/panel/panel.jl                      (el panel: http://127.0.0.1:8200)
    julia Julia/Servidor/arrancar.jl                       (el servidor del códice: http://127.0.0.1:8100, o el siguiente puerto libre)

## Los códices

Todo se hace desde ESTE repositorio (con `--project=Julia/Servidor`):

| Para… | Orden |
|---|---|
| crear un códice nuevo | `herramientas/nuevo_libro/nuevo_libro.jl <carpeta> --titulo "…" --autor "…" [--git]` |
| poner al día el sistema de un códice | `herramientas/nuevo_libro/actualizar_sistema.jl <libro> [--aplicar]` |
| traer aquí un arreglo del sistema hecho en un códice | `herramientas/nuevo_libro/devolver_al_sistema.jl <libro> [--aplicar]` |

Un códice no edita su copia del sistema; si lo hace (un arreglo urgente mientras trabaja en él), se devuelve aquí, se
hace el commit y se propaga a los demás. Lo propio de cada códice dentro de las carpetas del sistema (sus piezas y tareas
del panel, sus herramientas en `herramientas/libro/`, sus registros) está en `excluir` de `sistema.toml` y nunca viaja.

## Licencia

Código: MIT ([`LICENSE`](LICENSE)). Textos: CC BY-NC-SA 4.0 ([`LICENCIA.md`](LICENCIA.md)).
