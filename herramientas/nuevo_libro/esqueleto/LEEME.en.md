# {{titulo}}

A codex, made with {{sistema}}: chapters in markdeep with executable code
blocks, its own {{lenguaje_nombre}} libraries, a concept map, courses as reading paths and a maintenance
panel that keeps an eye on everything staying up to date.

## Getting started

1. **The Julia environment** (once): `julia --project=. -e "using Pkg; Pkg.instantiate()"`
2. **The panel**: `julia herramientas/panel/panel.jl` (or `herramientas/panel/panel.bat`). It opens in the browser, at
   http://127.0.0.1:8200. Start with «Codex status» and its «How it works» tour.
3. **The settings**: in the panel, «Settings» page: title, author, website… (`libro.toml`) and your language model
   (`llm.toml`, which is yours and does not go into git).
4. **The codex server**, so that `~~~~ Julia live` blocks can run: `julia Julia/Servidor/arrancar.jl`;
   it opens the front page at http://127.0.0.1:8100 (or at the next free port, up to 8119). The
   `~~~~ Python live` blocks (with Pyodide) and `~~~~ JS live` blocks run in the browser, with no server.

## Where everything is

| What | Where |
|---|---|
| Codex settings | `libro.toml` |
| Front page | `index.html` (its «Contents» section is generated from the index) |
| Index: parts and chapters, in order | `Temas/indice.json` (in the panel, «Contents» page) |
| Chapters | `Temas/<Chapter>/index.html` (with its `img/` folder) |
| Libraries | `{{librerias}}/` |
| Exercise scripts | `{{practicas}}/<Chapter>/` |
| Concept map, reading paths | `Mapa/conceptos.json`, `Mapa/itinerarios.json` |
| Courses | `Cursos/<course>/curso.json` (a new one: panel task «Create a new course») |
| References, image credits | `Bibliografia/referencias.json`, `img/creditos.json` |
| The system's conventions and what is specific to this codex, for Claude Code | `herramientas/CONVENTIONS.md` (in Spanish, `CONVENCIONES.md`) and `CLAUDE.md` |
| The system (not edited here: it comes from the system's repository) | `md/`, `Julia/Servidor/`, `herramientas/`, the map engine; the exact list, in `sistema.toml` |

## A new chapter

1. Copy `Temas/Primer_Capitulo/` under another name and write it.
2. In the panel, «Contents» page: it shows up among the folders outside the index; drag it to its part and save (the
   chapter numbers, the front page, the map and the courses update themselves).
3. Then «Regenerate a page's outputs» for its executable blocks.
