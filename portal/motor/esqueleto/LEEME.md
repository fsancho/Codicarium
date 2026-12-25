# {{nueva:titulo}}

Una **biblioteca de códices**: una web que reúne códices hechos con {{nueva:sistema}} ({{nueva:repositorio_sistema_web}}),
con su portada (la pestaña *Bibliotheca*: un buscador de ideas, unas piezas que se tocan y los códices) y el índice de los conceptos de todos ellos (*Index rerum*). La web no
guarda nada de nadie: lee la ficha (`libro.json`) que cada códice publica con su web, y la vuelve a leer cada día.

Este repositorio tiene solo el CONTENIDO de la biblioteca. El motor que hace su web está en el repositorio del sistema;
la acción de GitHub de este repositorio se lo trae cada vez, así que sus mejoras llegan solas.

## Qué hay aquí

| Fichero | Qué es |
|---|---|
| `biblioteca.toml` | Título, descripción, web, repositorio y cabecera de la biblioteca |
| `libros.toml` | Los códices de la biblioteca (la dirección de la ficha de cada uno) |
| `paginas.toml` y `paginas/` | Las pestañas; las que no estén en `paginas/` son las del motor |
| `portada.toml` | Los textos de la portada, los grupos de códices y la frase de cada uno (todo es opcional) |
| `pruebalo.toml` (opcional) | La colección «Pruébalo» de la portada: la crea el Scriptorium («Portal y referencias») al cambiar algo; sin ella, la del motor |
| `itinerarios/` (opcional) | Los itinerarios que cruzan códices, uno por fichero (`<id>.toml`; cómo se escriben, en `portal/motor/itinerarios.jl` del sistema). La pestaña *Itinera* sale en cuanto hay uno |
| `idiomas/` (opcional) | Cambios a los textos del motor en otro idioma (`en.toml`…); una web en varios idiomas se pide con `idiomas` en `biblioteca.toml` |
| `estilo.css` (opcional) | Una hoja de estilo propia, que se carga después de la común |
| `cabecera/` (opcional) | La imagen de la cabecera (se dice en `biblioteca.toml`) |
| `conceptos_comunes.json` | Los conceptos que comparten los códices: se deciden en el Scriptorium, página «Conceptos comunes» |
| `.github/workflows/biblioteca.yml` | La acción que hace la web y la publica en GitHub Pages |
| `.github/ISSUE_TEMPLATE/anadir-libro.yml` | El formulario con el que un autor pide que su códice entre |
| `.github/ISSUE_TEMPLATE/proponer-itinerario.yml` | El formulario con el que cualquiera propone un itinerario |

## Publicarla

1. Sube esta carpeta a un repositorio PÚBLICO de GitHub (el de `repositorio` en `biblioteca.toml`).
2. En GitHub, *Settings → Pages → Build and deployment → Source*: **GitHub Actions**.
3. La acción «Biblioteca» se ejecuta al subir un cambio, cada día y a mano (*Actions → Biblioteca → Run workflow*).
   Si usas un dominio propio, ponlo en *Settings → Pages* y en `web` de `biblioteca.toml`.

## Añadir un códice

El autor pone la web de esta biblioteca en `[portal] bibliotecas` de su `libro.toml` (página «Configuración» de su
panel) y la pide desde la página «Publicar», que abre aquí una solicitud ya rellena. Para aceptarla, se añade a
`libros.toml` su bloque `[[libro]]` con la `ficha` de la solicitud y se cierra.

## Verla antes de publicarla

En el Scriptorium, página «Portal y referencias», «Generarla aquí» y «Ver la generada». O desde la terminal, con el
sistema instalado:

    julia --project=<sistema>/Julia/Servidor <sistema>/portal/motor/generar.jl <esta carpeta>

y se abre `web/index.html`.
