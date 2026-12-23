# Maintenance tools of the codex

*English translation of [`README.md`](README.md), which is the reference: if they ever disagree, the Spanish one rules.
Commands, file names, options, environment variables and configuration keys are the real ones, in Spanish.*

Everything needed to maintain the site can be launched from the **maintenance panel**:

    julia herramientas/panel/panel.jl [puerto]   (or double-click herramientas/panel/panel.bat; with CODICE_NO_NAVEGADOR=1 it does not open the browser)

It opens `http://127.0.0.1:8200` in the browser (or the first free port up to 8219: see «Several codices», below). All its pages carry the same bar (`panel/nav.js`), with the TITLE OF THE
BOOK above the page's title and its code name in the browser tab (from `libro.toml`; panel.jl puts it in nav.js when
serving it): with several codices open, you can tell which one each panel belongs to.

The system's ENVIRONMENT VARIABLES start with `CODICE_` (`CODICE_NO_NAVEGADOR`, `CODICE_LLM_CONFIG`,
`CODICE_LLM_GRABAR`, `CODICE_SIN_ACOMPANANTES`…). Until 09-12-2026 they were called `IAJ_*`: the old ones still
work (the panel, the Scriptorium, the server, `Comun` and `LLM.jl` copy them to `CODICE_*` when starting). The
personal configuration of the language model is looked for in `~/.codice/llm.toml` and, if it is not there, in the old
folder, `~/.iajulia/llm.toml`.

- **Status** (the home page, `estado.html`): the codex as a chain of pieces in four layers (what the author writes,
  what is derived by itself, what an LLM proposes and what is published), with the state of each one, its card (what it
  is, what it depends on, how it is redone), «⟳ Bring up to date», the «Explain each component» mode and the «▶ How it
  works» tour. The pieces and their dependencies are in `panel/piezas.json` (and `piezas_libro.json`): when adding a
  tool that generates something new, add its piece too.
- The bar (`nav.js`) is made of ICONS (its own SVGs, no libraries) with an accessible tooltip: the name and what each
  area is, on mouse hover or when reached with the keyboard (Tab), with the name as text for screen readers and the
  tooltip as its description; it closes with Esc. In the menus, icon, name and what it is. The «First steps» guide
  shows each icon with its name (`window.iconoPanel`), and the title of each page is preceded by its own, at the size of
  the text («Write», the pencil of the ✎).
- **Contents** (`/contenido`, `indice.html`; formerly «Index»), **Review** (`/revisiones`, `revisar.html`), **Courses**,
  **Publish** and **Settings**: the work areas (below, each one). «Write» is not in the bar: it is reached
  from «Contents» (the ✎ of each chapter). The old addresses (`/indice`, `/revisar`, `/herramientas`) still work.
- **Tools ▾**: «Tasks» (`/tareas`, `herramientas.html`, the former panel: each task separately with its data,
  the pages with runnable blocks one by one and the documentation, which opens in VS Code) and the editors of each register
  (paths, self-assessment, references, images).
- **Help ▾**: «First steps» (the card in «Status»: `tutorial/primeros_pasos.jl`; while the codex only has the
  example chapters it is a full welcome that is not hidden), «Presentation», «Tutorial» and «About»
  (`acerca.html`: the system, the version the codex has according to `sistema_instalado.json`, its licences).
- **«Working…»** (`nav.js`, for all pages): if a request to the panel takes a while (the first time each
  part is used, Julia compiles it), a moving line at the top and a notice with what the page is asking for and how long it
  has taken (screen readers hear only what it is doing, when it changes). The panel announces the STEPS OF ITS STARTUP in its output
  (`paso_arranque`, lines «· …»), and before saying «Panel ready» it makes the first request to itself, the one that compiles.
- **View ●** (formerly «Book ●», 26-11-2026): the BOOK SERVER (`Julia/Servidor/arrancar.jl`, on the first free port from 8100) launched from the panel, to
  see the codex with its runnable blocks (and the assistant) while maintaining it, without another window: «▶ Start» (with its
  output live while it starts), «Open the codex ↗», «⟳ Restart» (needed if the code of the server itself changes;
  libraries and what is regenerated are seen by reloading the page) and «■ Stop». The light: green running, amber starting, grey
  stopped. It is a child process of the panel (`CODICE_PANEL=1`): it is stopped in an orderly way, with its worker process, and it stops by itself if the
  panel closes (even if forcibly: its input runs out). If a server of THIS codex is already running outside
  the panel, that one is used (it cannot be stopped from here). While it is running, the panel's links to its
  read-only copy (`/libro/…`) open in it. API `GET/POST /api/libro`; fixed port: `CODICE_PUERTO_LIBRO`.
- **Several codices on the same computer** (26-11-2026): each panel and each codex server use a free port. They
  are recognised by an identifier of the codex folder (`identificador_libro`, in `Julia/Servidor/src/configuracion.jl`;
  it does not reveal the path), which the panel gives at `/quien` and the server at `/api/salud`. When a panel starts without a port: if the one of
  THIS codex is already open (between 8200 and 8219), it opens that one and ends; if not, it takes the first free port (the panel of
  another codex is not touched). The codex server, likewise between 8100 and 8119. Free ports are checked by trying to listen
  on them (immediate); only the busy ones are asked. A panel or server OLDER than this does not say which book it belongs to: it
  is treated as another codex's.

THE PANEL'S TASKS (24-11-2026) are data: `herramientas/panel/tareas.json` (program, script, arguments and
parameters with their validation pattern), interpreted by `tareas.jl`. To add a tool to the panel, it is added
there (the panel validates the file when starting and does not start if something is wrong). The STATE of each piece is computed by
`reglas.jl` with the `regla` the piece declares in `piezas.json`. The REVIEW TRAY (`http://127.0.0.1:8200/revisar`) gathers
everything pending review from the five registers (questions, summaries, link texts, references, images);
to edit something, it opens the page of its register at that item. «⟳ Bring up to date» (on the home page, «Status») redoes, in order, what is
out of date.

THE SAME WITHOUT OPENING THE PANEL (10-12-2026), from a terminal or by asking Claude Code («bring the codex up to date»):

    julia --project=Julia/Servidor herramientas/panel/poner_al_dia.jl [<carpeta del códice>] [--ver] [--llm]

It asks the codex's panel for the plan (the one that is open or, if there is none, one it starts without a browser and closes when
done), runs its steps in order with their output and asks again until nothing is left (a step can put
another piece out of date). It does exactly what the button does, fingerprints included. `--ver`: only the plan; `--llm`: also the steps with
a language model (without it, they are mentioned and skipped). At the end it says what is left to do by hand (save, publish) and what
awaits review. From the system repository it works for any codex, given its folder.

THE BOOK'S CONFIGURATION (25-11-2026) is in `libro.toml` (root): title, author, website, origins, code folders and
the model of each tool; no keys (the server and the key of the LLM, in `llm.toml`). After changing it, the task
«Apply the codex settings» (`julia --project=Julia/Servidor herramientas/configuracion/aplicar.jl`) writes the title and the author in
the pages (and the codex's own scripts, `[web] scripts`, which `md/tema.js` loads in all of them); the rest reads it by itself. It is edited in the panel's «Settings» page (`/configuracion`), which also
creates, changes and tests your `llm.toml` without ever showing the key (`herramientas/configuracion/editar.jl` and `llm.jl`).

The panel only listens on this computer, only runs the tasks in its list (with validated parameters) and requires a key generated when it starts. It is not part of the students' package (which does not carry `herramientas/`). It uses the environment of the codex server (`Julia/Servidor`: HTTP and JSON).

## The tasks, and the command of each one (from the root)

| Section | Task | Command | When |
|---|---|---|---|
| Pages | Regenerate a page's outputs | `julia --project=. Julia/Servidor/guardar_resultados.jl <pág.html>` (with `CODICE_LLM_GRABAR=1` to record new LLM answers; `--ejercicios=f.json`: only checks the exercises and writes to `f.json` what each one gives, without touching its outputs) | when its blocks change, or a library they use |
| Pages | … the out-of-date ones / all | the same, with several pages | after changing libraries |
| Pages | Run all exercise scripts | `julia --project=. herramientas/comprobar/ejecutar_practicas.jl [filtro]` (also the Python ones, with uv, and the JavaScript ones, with Node) | after touching a library |
| Pages | Mechanical text checks | `julia --project=Julia/Servidor herramientas/comprobar/revision_texto.jl [filtro]` | before a thorough review: candidates (it does not correct): figures in the text that appear neither in the outputs nor in the code (rounded), cited functions that do not exist, chapters by number, decimal point, «satisfacible» |
| Pages | Check the pages in the browser | `julia --project=Julia/Servidor herramientas/comprobar/paginas.jl [carpeta]` (Node 22+ and Chrome; `paginas.mjs` does the work) | after importing from LaTeX or a big change: opens each RENDERED page in headless Chrome and warns of images that do not load, unresolved references (`??etiqueta`, `\ref` with «???») and citations, broken links (anchors on the same page or on another checked one, pages that do not exist), formulas MathJax does not understand (in red, with the command), unconverted markup in the visible text (`!!!`, LaTeX commands, `^[`, fences) and console errors and exceptions; it corrects nothing; exit code 1 if there are warnings |
| Pages | Propose the slides of a chapter (LLM) | `julia --project=Julia/Servidor herramientas/presentaciones/proponer_diapositivas.jl --capitulo=<carpeta o id> [--seccion=texto] [--desfasadas] [--forzar] [--limite=N] [--modelo=…]` (without an API, a notebook: `--pedir=f.md` and, once answered, `--respuestas=f.md --modelo=<quién responde>`) | a model proposes, for each «##» section (with its subsections) and the introduction, its slides in the format of a presentation (brief points, `[[> #etiqueta]]` to bring in the chapter's blocks, `!!!notas` for the speaker), and they are checked (labels that exist; images, citations and code that are in the section) → register `herramientas/presentaciones/propuestas/<carpeta>.json` (it is not system and is not published). They are reviewed in the tray of «Review» (they can be retouched in the card); when accepted they go to `Temas/<carpeta>/presentacion.html` (created if missing), in the order of the sections, and «undo» takes them out. Resumable after interruptions |
| Pages | Look for name clashes between libraries | `julia herramientas/comprobar/choques.jl` | when creating or extending a library: repeated types, methods with the same signature and what the modules export (functions with the same name and different arguments do not clash); exit code 1 if there are errors |
| Help | Regenerate the tooltip help index | `julia --project=. herramientas/ayuda/generar_ayuda.jl` (`--faltan`: what has no docstring, and the Julia functions whose docstring does not start with their signature; it also reads, without running them, the Python and JavaScript libraries) | when changing docstrings (guardar_resultados and empaquetar do it by themselves) |
| Help | Propose the missing docstrings (LLM) | `julia --project=Julia/Servidor herramientas/ayuda/proponer_docstrings.jl [--libreria=…] [--lenguaje=julia\|python\|javascript] [--nombre=…] [--forzar] [--limite=N] [--modelo=…] [--pedir=f \| --respuestas=f --modelo=…]`: a model writes the docstring of whatever lacks one (and the signature of the Julia ones without it), in the style of the library; they are checked automatically (the signature and the `@param`, against the definition; the file, still valid with it) and wait in the tray (`docstrings_propuestos.json`); when accepted they go to their place in the file, and “undo” leaves it as it was | after adding functions to a library |
| Map | Update the map | `julia --project=Julia/Servidor herramientas/mapa/actualizar_mapa.jl` (`--sin-anclas`: without Chrome) | when adding or renaming chapters or sections; criteria in `mapa/README.md`. At the end it also regenerates `Mapa/secciones.json/.js` (the text of the chapters by sections, with `mapa/secciones.jl`), which `Mapa/curso.html` uses to build courses from paths: repeat it if the TEXT of a chapter changes |
| Map | Generate a path's glue text (LLM) | `julia --project=. herramientas/mapa/pegamento.jl "o=id1,id2"` (`--catalogo`: those of the catalog `Mapa/itinerarios.json` without glue text, `--forzar` to redo them; `--pruebas`; `--elegir`; `--modelo=` (default gemma4:31b); `--perfil=`; `--solo-entrada`) | introduction, transitions and closing of a path's course with the LLM of `llm.toml` → `Mapa/pegamentos.json/.js` (one version per model; `curso.html#…&m=modelo` chooses). Evaluation of models in `mapa/evaluacion_pegamento/EVALUACION.md`. Review before publishing |
| Map | Manage the paths | the panel's **Paths** page (`/itinerarios`) | the catalog (`Mapa/itinerarios.json`: add, edit, sort, remove) and its link texts (generate, choose the published version, retouch and mark as reviewed; `revisado` in `pegamentos.json`, which `pegamento.jl` removes if it regenerates the published one). Written by `mapa/editar_itinerarios.jl` (keeps the format). The panel serves the codex read-only at `/libro/…` to open the course and the map (in author mode) of each path |
| Map | Fetch the links to other codices | `julia --project=Julia/Servidor herramientas/mapa/otros_codices.jl` (`--desde=<dirección o fichero>`: another index; `--como=<web>`: act as if the codex had that website, for testing) | downloads from each library of codices of the codex (`[portal] bibliotecas` of `libro.toml`; without it, `[portal] web` of `sistema.toml`) its concept index, `conceptos.json`, and keeps the links of this codex with others («the same concept», «related»; decided by the portal's author on the Scriptorium's «Shared concepts» page) → `Mapa/otros_codices.json/.js`, which the map shows in the card of each concept. It only rewrites if they change; the panel warns after two weeks without checking |
| Map | Generate the level-2 summaries (LLM) | `julia --project=. herramientas/mapa/resumenes.jl [ids…]` (`--capitulo=csp,busqueda` = by blocks: all the requirements of those chapters; `--desfasados`, `--forzar`, `--limite=N`, `--modelo=`; default DeepSeek V4.1 Flash, fallback `gemma4:31b`: see `herramientas/mapa/evaluacion_resumenes/EVALUACION.md`; without an API, a notebook: `--pedir=f.md` and, once answered, the same arguments with `--respuestas=f.md --modelo=<quién responde>`) | «the minimum needed to use» the concepts that the catalog recalls in summary (by default) → `Mapa/resumenes.json/.js`; one request per section, with its text as the source. If interrupted, relaunch it: it continues where it left off (it retries and stops if LLAMUS goes down). They are reviewed on the Paths page |
| Courses | Update the courses and the codex manifest | `julia --project=Julia/Servidor herramientas/cursos/actualizar_cursos.jl` | after editing a `curso.json`, or a new chapter |
| Courses | Create a new course | `julia --project=Julia/Servidor herramientas/cursos/nuevo_curso.jl <id> "Título" "CORTO"` | — (see `Cursos/README.md`) |
| Help | Regenerate the reader's assistant index | `julia --project=Julia/Servidor herramientas/asistente/indice.jl` | «Ask the book» (`md/asistente.js`, phase 1 of `PLAN_ASISTENTE.md`): writes `md/asistente_indice.js` with the concepts (and their summaries and requirements), the text of the sections, the functions of the libraries and the statements of exercises and projects WITHOUT the hints; `herramientas/mapa/secciones.jl` calls it by itself; by hand after regenerating the help |
| Help | Generate the uses of functions and concepts for the assistant (LLM) | `julia --project=. herramientas/asistente/usos.jl [--desfasados] [--forzar] [--solo=f o c]` (without an API, a notebook: `--pedir=f.md` and, once answered, the same arguments with `--respuestas=f.md --modelo=<quién responde>`) | a few lines per library function and per concept (algorithm, technique, model, problem, tool, metric) with the problems in which they are used, in everyday words, so that the search finds things by the problem and not only by the method → `herramientas/asistente/usos.json` (with the fingerprint of what it was given: out of date if the docstring or the description changes); DeepSeek V4.1 Flash by default; resumable after interruptions; when done it regenerates the index |
| Help | Evaluate the reader's assistant | `node herramientas/asistente/evaluar.mjs [--servidor=http://127.0.0.1:8100 --etiqueta=nombre]` | with the bank `herramientas/asistente/banco.json` (63 questions; the 15 «reserved» ones of the posing type were written BEFORE generating the uses and measure whether the improvement generalises): the search (is what was expected among the fragments?) and, with `--servidor` (the running codex server, with llm.toml), the model's answers → `herramientas/asistente/evaluacion/<etiqueta>.json` to review them by hand |
| Help | Generate self-assessment questions (LLM) | `julia --project=. herramientas/asistente/autoevaluacion.jl --capitulo=mdp [--seccion=texto] [--desfasados] [--forzar] [--comprobar]` (without an API, two notebooks: `--pedir=f.md` / `--respuestas=f.md --modelo=…`, which runs the code when registering them and leaves the multiple-choice ones «not checked»; and the judge's, which must be answered by ANOTHER model without seeing the solutions, `--pedir-juez=j.md` / `--respuestas-juez=j.md --juez=…`) | the «Got it?» questions at the end of each section (phase 5 of `PLAN_ASISTENTE.md`): DeepSeek V4.1 Flash writes them from the text; the numerical and code ones are RUN with the chapter's library (`comprobar_codigo.jl`, in another process with a time limit; if they fail, the model corrects them once) and the multiple-choice ones are answered by gemma4:31b without seeing the solution → register `herramientas/asistente/preguntas/<carpeta>.json` (not published); `preguntas.jl` writes the draft `.js` (page in author mode, `?autor`) and `Temas/<carpeta>/index.preguntas.js` with ONLY the reviewed ones. They are reviewed on the panel's Self-assessment page; `--comprobar` (without a model) runs the code of the edited ones again |
| Package | Generate the exercise package | `julia empaquetar.jl` | when libraries, exercise scripts or data change; then, publish `descargas/` |
| Package | Test the exercise package (as a student) | `julia --project=Julia/Servidor herramientas/publicacion/probar_paquete.jl [<códice>] [--local] [--julia=1.10] [--depot-limpio]` | downloads the published package (or the one in `descargas/`, `--local`), starts it in a temporary folder and checks that the server answers with its version, accepts the website's requests, runs code and that its companions answer; if something fails, it shows the startup output. `--julia`: another juliaup version (installed); `--depot-limpio`: without Julia packages, like a new computer. Also in the Scriptorium's «Maintenance», for several at once |
| Package | Prepare the codex for publishing | `julia --project=Julia/Servidor herramientas/publicacion/publicar.jl [--zip]` | before uploading the codex to the web: copies to `publicar/` (in .gitignore; it is rebuilt entirely) only what is in git, without tools, exams, `_antiguos`, working documents or environment (never `llm.toml`), plus `descargas/`; warns of uncommitted changes and, if the exercise package is missing or out of date, rebuilds it first (`empaquetar.jl`); `--zip`: also `publicar.zip`. What is uploaded is the CONTENTS of `publicar/` |
| Pages | Propose an interactive widget (LLM) | `julia --project=Julia/Servidor herramientas/piezas/proponer_pieza.jl --capitulo=<carpeta o id> --que="lo que tiene que ver el lector" [--a_partir="de qué"] [--seccion=texto] [--modelo=…]` (without an API, a notebook: `--pedir=f.md` and, once answered, `--respuestas=f.md --modelo=<quién responde>`) | a model, with `md/piezas/GUIA.md` and the text of the section, proposes a system widget with its parameters (a `:::pieza` line) or one of its own (its code with `libroPiezas.crear`); it is checked with `comprobar_piezas.jl` and what fails goes back to the model (up to twice) → `herramientas/piezas/propuestas/<id>.json` (+ `.js`, `.png`; it is not system and is not published). In the tray it is seen working (isolated), retouched and tested; when accepted, the line goes to the end of its section and, if it is its own, its code to `md/libro/piezas/<nombre>.js`, in `[web] scripts`; «undo» removes it all |
| Pages | Propose self-checking exercises (LLM) | `julia --project=Julia/Servidor herramientas/ejercicios/proponer_ejercicios.jl --capitulo=<carpeta o id> [--lenguaje=julia\|python\|javascript] [--seccion=texto] [--desfasadas] [--forzar] [--limite=N] [--modelo=…] [--comprobar]` (without an API, a notebook: `--pedir=f.md` and, once answered, `--respuestas=f.md --modelo=<quién responde>`) | a model proposes, for each «##» section (with its subsections), 1 or 2 exercises in the requested language (by default, the main one): a `!!!ejercicio` statement, starting code, tests and solution; with the code of the earlier blocks of the chapter (or NONE, if the section gives nothing to practise). The form is checked and, in a provisional page (the chapter up to the end of the section with the exercise after it), that THE SOLUTION PASSES ITS TESTS, with `guardar_resultados.jl --ejercicios` in the codex's environment (all at once); those that do not are sent back once to be fixed → register `herramientas/ejercicios/propuestas/<carpeta>.json` (it is not system and is not published). They are reviewed in the tray (they can be retouched in the card); when accepted they go to the end of their section, and «undo» takes them out. `--comprobar` checks the pending ones again. Resumable after interruptions |
| Pages | Propose the exercise script of a chapter (LLM) | `julia --project=Julia/Servidor herramientas/practicas/proponer_practica.jl --capitulo=<folder or id> [--lenguaje=julia\|python\|javascript] [--sin-modelo] [--sin-ejecutar] [--modelo=…]` (without an API, a notebook: `--pedir=f.md` and, once answered, `--respuestas=f.md --modelo=<who answers>`) | builds the exercise script of the chapter from its blocks (Julia, Python or JavaScript, a Node script): one cell per block, in their order, with the paths of the libraries relative to `<practicas>/<folder>/`, the «HOW TO USE IT IN VS CODE» header, the exercises, what uses data from another language and, in JavaScript, what only exists on the page (the canvas, `figure`, the controls, `import(…)`) left out (with a note), what fails on purpose (its saved result is an error) in a `try` and a `compartir` that does nothing if needed; in JavaScript, also a `cargar` that loads each library once in the global scope, the value of the last line in a `console.log` (the page shows it by itself) and, if a block declares again with `const` what another one declared, the first declaration becomes `let` and the others assignments. A model only writes the header and the title and explanation of each cell (12 at a time); with `--sin-modelo`, the title of its section. The form is checked and, above all, it is RUN with `ejecutar_practicas.jl` from its folder → register `herramientas/practicas/practicas_propuestas.json` (not system, not published). It is reviewed in the tray (editable); when accepted it goes to `<practicas>/<folder>/practica.jl` (or `practica_2.jl`…, if it exists), and «undo» deletes it if nobody has touched it |
| Pages | Critical review of a chapter (LLM) | `julia --project=Julia/Servidor herramientas/revision/revision_critica.jl --capitulo=<carpeta o id> [--seccion=texto] [--desfasadas] [--forzar] [--limite=N] [--modelo=…]` (without an API, a notebook: `--pedir=f.md` and, once answered, `--respuestas=f.md --modelo=<quién responde>`) | a model reads each section like a demanding colleague, with the concepts of the map explained before and after it and the saved results of its blocks, and answers a JSON of observations (lens: `lector`, `adelante`, `error`, `coherencia`, `resultados`, `cita`; the LITERAL piece of text, the problem and a suggestion). One that quotes something not in the section is discarded → `herramientas/revision/observaciones/<carpeta>.json` (it is not system and is not published; it keeps what was dealt with and what was discarded). In the tray: «✓ Dealt with» or «Remove», with «Fix it in “Write” →»; one whose quote is no longer in the text is marked. `--desfasadas` reviews again the sections that have changed. It does not change the text |
| Pages | Check the interactive widgets | `julia --project=Julia/Servidor herramientas/piezas/comprobar_piezas.jl [--linea=':::pieza …' [--codigo=pieza.js] [--carpeta=Temas/X]] [--capturas=carpeta] [--json=f.json]` (Node 22+ and Chrome; `piezas/comprobar.mjs` does the work) | without options, each `:::pieza` of the chapters and the presentations, mounted alone in headless Chrome: whether it mounts, whether it says something in red, JavaScript errors, whether it draws something besides the axes, each slider at its ends (whether the drawing changes, whether it is slow) and the steps of those that tell an algorithm; with `--codigo`, it also reviews the code of an own widget (only what `md/piezas/GUIA.md` §4 allows, free name) before opening it; exit code 1 if any has an error |
| Package | Prepare the PDF and EPUB of the codex | `julia --project=Julia/Servidor herramientas/edicion/edicion.jl [--pdf] [--epub] [--capitulos=A,B]` | the whole codex in `descargas/<clave>.pdf` and `.epub`, as the reader sees it: opens each chapter of the index in Chrome (`edicion/navegador.mjs`, with Node) and keeps what it would print, with the formulas in SVG; without options, those asked for by `[web] edicion` of `libro.toml`. Publishing redoes them if they are out of date |
| Package | Prepare the codex on a USB drive | `julia --project=Julia/Servidor herramientas/usb/preparar_usb.jl <carpeta> [--paginas]` | to use the codex on someone else's computer (a classroom) without installing anything: the exercise package (with the companions), a copy of this Julia in `julia-portable/` and the packages in `depot/`, installed and precompiled for any processor, with its `arrancar.bat` (relative paths, offline) and `julia.bat`; `--paginas`: also the pages (without internet). Windows only; folder outside Nextcloud (a few gigabytes); needs internet when preparing it |
| LLM | Test the connection with the model | (uses `llm.toml`; does not show the key) | when changing the configuration |
| Tools | Build the VS Code extension | `julia herramientas/vscode-markdeep/construir.jl` | when changing it |
| Bibliography | Update the bibliography | `julia --project=Julia/Servidor herramientas/bibliografia/actualizar_bibliografia.jl` | after editing `Bibliografia/referencias.json` or the citations of a chapter (saving on the References page does it by itself) |
| Bibliography | Verify all references | `julia --project=Julia/Servidor herramientas/bibliografia/verificar.jl [ids…] [--completar]` | after adding references; `--completar` fills in from Crossref what is missing in those that have a DOI |
| Git | See the status | `git status --short --branch` | before a commit (commit and push, from the terminal; see `GIT_LEEME.md`) |

## Images and their credits

`img/creditos.json` is the register of the images the pages use (one entry per image: pages, context, type, origin, author, source, licence, action, note, the proposal of an automatic pre-classification and whether the author has reviewed it). It is reviewed from the panel's **Images** page (thumbnails, filters, «Save as reviewed»).

- `julia --project=Julia/Servidor herramientas/imagenes/inventario.jl`: adds the new images to the register (without touching what is classified) and marks those no longer used; the «at a glance» infographics enter as own images. It does not count images written as code (examples between fences or in `…`) nor those of pages the codex does not publish (`[web] excluir`).
- `julia --project=Julia/Servidor herramientas/imagenes/fusionar_propuestas.jl`: incorporates the proposals of a pre-classification (`herramientas/imagenes/propuestas_*.json`).
- `herramientas/imagenes/editar.jl`: used by the panel to save (keeps the order and format of the file).
- `node herramientas/imagenes/portada/pintar.mjs herramientas/imagenes/portada/portada.html img/portada.jpg "siglas=…&l1=…&l2=…&l3=…&autor=…&anio=…" 300`:
  a COVER like an old codex (parchment, frame, illuminated initial with the acronym, period lettering), with
  Chrome, for the codex's card in the portal: the reduced one is published (300×400 JPEG, about 20 KB) and the original
  (without the width: 900×1200 PNG, `img/portada_original.png`) is kept unpublished (`[web] excluir`). Both, as
  own images in `img/creditos.json`, with the parameters in their note (so they can be redone).
- `julia --project=Julia/Servidor herramientas/imagenes/aplicar_cambios.jl`: after replacing images, runs the inventory and applies the `herramientas/imagenes/cambios_*.json` (new own images, attributions of free third-party ones); the applied ones are left in `imagenes/aplicados/`.
- `julia --project=Julia/Servidor herramientas/imagenes/generar_creditos.jl`: the VISIBLE credits of third-party images (those with action «attribute»): `img/creditos.js`, which `md/creditos.js` reads on each page to put «Image: author · licence» under the image (or in its caption), and the list in `LICENCIA.md` (between the markers `<!-- creditos:... -->`). `editar.jl` (the panel) and `aplicar_cambios.jl` call it by themselves.
- The own figures of each chapter are generated with its `Temas/<Tema>/img/figuras.jl` (`julia --project=. Temas/<Tema>/img/figuras.jl`): repeat it if a library it uses changes.

## Bibliographic references

`Bibliografia/referencias.json` is the register of the codex's references, in **CSL-JSON** (the format of Zotero, Pandoc and Quarto), with fields of its own: `acceso` (abierto | pago), `url_abierta` (free legal version), `nota` (for the reader, in «Further reading»; `notas_por_capitulo` = {chapter folder: note} changes it in a specific chapter) and, from the review, `revisado` and `nota_revision` (not published). In the chapters, citations are in **author-year** style: `[@id]`, `[@id, cap. 7]`, `[@a; @b]` (in parentheses) and `{@id}`, `{@id, loc}` (in the text); at the end of each chapter, `## Referencias` + `<div class="referencias" data-lecturas="id1,id2"></div>` (the recommended readings). `md/markdeep-plus.js` marks the citations and `md/referencias.js` writes the text, the links and the lists («Sources» = what is cited; «Further reading» = the readings that are not cited).

- `julia --project=Julia/Servidor herramientas/bibliografia/actualizar_bibliografia.jl`: validates the register, finds where each reference is used and writes `Bibliografia/referencias.js` (what the pages read; also the readings of each page, for the reference list of the path courses) and, with `fuentes_mapa.jl`, `Mapa/fuentes.js` (the references cited in the section of each concept: «Sources» in its card on the map; `herramientas/mapa/secciones.jl` also calls it). Errors: malformed or repeated ids, citations to ids that do not exist.
- `julia --project=Julia/Servidor herramientas/bibliografia/verificar.jl`: compares each reference with Crossref (DOI), arXiv or OpenLibrary (ISBN or title) and, if none finds it, with Semantic Scholar (which covers articles without a DOI, proceedings and preprints, and SUGGESTS the missing DOI or an open PDF; without a key it uses the public API, with a shared limit: with a free key in `CODICE_S2_CLAVE` the limit is your own); it also checks their links → `Bibliografia/verificacion.json`. With `--completar`, it fills in from Crossref what is missing (putting the DOI is enough): this way authors and pages are not written from memory.
- `herramientas/bibliografia/editar.jl`: used by the panel to save.
- `herramientas/bibliografia/bibtex.jl`: converts BibTeX (Google Scholar, DBLP, ACM, arXiv, the publishers) into CSL-JSON (LaTeX accents, surname particles, arXiv, DOI as URL). In the panel: «Paste BibTeX» in each reference (replaces its bibliographic data and keeps access, notes and review) and in «＋ New reference» (proposed id: surname + year). Useful above all for those the verification does not find.
- The **manual review** is done on the panel's **References** page: register versus what was found, field by field; links and their HTTP code; search shortcuts (Scholar, doi.org, WorldCat, OpenLibrary); «✓ Reviewed» with a note, «↻ Verify», «Complete from the DOI», «✎ Edit» and «＋ New reference». NO reference should be published without review.

## The folders

- `panel/`: the panel (`panel.jl`, its pages `*.html` with the bar `nav.js`, and `panel.bat`).
- `ayuda/`: the index of the libraries' tooltip help (`md/ayuda_julia.js`) and the docstrings proposed by a model
  (`proponer_docstrings.jl`).
- `mapa/`: the maintenance of the concept map (Julia; Node and Chrome to read the anchors, optional).
- `cursos/`: the course register and the codex manifest, and the skeleton of a new course.
- THE SYSTEM'S TOOLS ARE IN JULIA (PLAN_SISTEMA_JULIA.md, finished on 26-11-2026): each one, in the environment
  of the system (`julia --project=Julia/Servidor …`); the system NO LONGER needs Python (the old versions, in
  `herramientas/_antiguos/python/`, with the test bench of the migration). Already in Julia (F1): configuration
  (`aplicar.jl`, `editar.jl`, `llm.jl`), index (`indice.jl`), copies (`comprobar/copiar.jl`) and courses
  (`actualizar_cursos.jl`, `nuevo_curso.jl`, `editar_curso.jl`); the panel loads them in its process.
- `comun/`: the common base of the system's tools in Julia (`Comun.jl`: configuration, JSON identical to Python's,
  text with its line ending, wildcards, HTML). PLAN_SISTEMA_JULIA.md. And `secciones_capitulo.jl`: what the tools in which a
  model works section by section on a chapter share (its units, their lines in the source, the notebook and the register).
- `comprobar/`: run all exercise scripts, the mechanical text checks, the name clashes and the
  pages rendered in the browser (`paginas.jl` + `paginas.mjs`). `comprobar/equivalencia/`: the test bench of the migration to Julia
  (`equivalencia.jl <casos.json>`: the new tool does the same as the old one on three test books).
- `piezas/`: check the interactive widgets in Chrome (`comprobar_piezas.jl` + `comprobar.mjs`) and have a model
  propose one (`proponer_pieza.jl`; its proposals, in `piezas/propuestas/`); PLAN.md §10.12.
- `ejercicios/`: have a model propose self-checking exercises, checked by running them (`proponer_ejercicios.jl`; its
  proposals, in `ejercicios/propuestas/`); PLAN.md §10.13.
- `practicas/`: build the exercise script of a chapter from its blocks, with a model's explanations and checked by running it
  (`proponer_practica.jl`; its proposals, in `practicas/practicas_propuestas.json`); PLAN.md §10.13.
- `buscar/`: the panel's «Search» page (`buscar.jl`): concepts, functions and text, without a model; and a free question
  to the author's model, with its sources; PLAN.md §10.13.
- `revision/`: the critical review of a chapter by a model (`revision_critica.jl`; its observations, in
  `revision/observaciones/`); PLAN.md §10.13.
- `imagenes/`: the register of image credits.
- `bibliografia/`: the register of bibliographic references, its verification and its validation.
- `vscode-markdeep/`: the VS Code extension for editing the pages.
- `editor/`: the chapter editor of the panel's «Write» page (from «Contents», the ✎ of each chapter) (read, save carefully, check) and its assistant (`asistente_escribir.jl`).
- `configuracion/`: libro.toml (read it, edit it and apply the static part) and llm.toml (the «Settings» page).
- `nuevo_libro/`: create a new codex with this system (`nuevo_libro.jl`, its `esqueleto/` and, with `--ejemplo`, the example
  codex in `ejemplo/`), bring its system up to date (`actualizar_sistema.jl`) and bring back from it the fixes to the system
  (`devolver_al_sistema.jl`).
- `idiomas/`: the system's texts in other languages (diseno/PLAN_IDIOMAS.md): `traducciones.jl` checks, per language,
  which texts of the system's `t('…')` (the scripts of `md/`, the server, the map, the tools that write pages
  and the `{{t:…}}` of the skeleton) are missing from its catalog (`md/idiomas/<código>.js`) and which are left over (`--estricto`: exits
  with 1 if something is missing), and with `--fusionar <idioma> <fragmento.json>…` adds translations to the catalog (in the order of the
  code). In the panel, the «Translations» piece (the same, on the «Status» page) and its task. It looks at three SETS,
  each with its catalog: what the reader sees (`md/idiomas/`), the panel and the tools (`herramientas/idiomas/`:
  `t()` of the panel pages, `ta()`/`tna()`/`ta_luego()` of Julia and the texts of `tareas.json` and `piezas.json`) and
  the Scriptorium (`biblioteca/idiomas/`, only in the system repository): `--fusionar [autor|scriptorium] <idioma>
  [--sin-huerfanas] <fragmento.json>…`. And the instructions to the models for each language
  (`herramientas/idiomas/modelos_<código>.toml`, which `Comun.instrucciones_modelo` reads). The missing ones are PROPOSED by a
  model (`proponer_traducciones.jl [--conjunto=…] [--idioma=…] [--limite=N] [--modelo=…]`; in the panel, «Propose them
  (LLM)» in the «Translations» piece): in batches, with a glossary of the existing ones, resumable after interruptions; they wait in
  `herramientas/idiomas/propuestas.json` (not system) and are accepted, retouched if needed, in the tray of «Review».
- `importar/`: bring in material made in LaTeX (`latex.jl`, and `tikz.mjs` for the TikZ drawings).
- `tutorial/`: the tutorial for other authors (`index.html`: making a codex with this system, with the example codex) and
  the «First steps» of the panel's «Status» page (`primeros_pasos.jl`: each step is ticked by itself, from what the codex
  already has).
- `CONVENCIONES.md`: the general conventions of a codex made with this system (imported by the `CLAUDE.md` of each
  new codex; when a general convention changes, it is changed here). Its English translation: [`CONVENTIONS.md`](CONVENTIONS.md).

## Publishing, the repository and the courses

The panel's «Publish» page (`/publicar`) gathers the checklist, SAVING to the repository (commit + push, with
`herramientas/repositorio/repositorio.jl`: it shows the files, blocks those that seem to carry keys and stops if there are
commits from the other computer; «Pull from the other computer» is the `git al-dia` of GIT_LEEME.md) and PUBLISHING, to one of
these destinations:
- **GitHub Pages** (task «github_pages», `herramientas/publicacion/github_pages.jl`): 

  contents to the `gh-pages` branch of the codex's repository (with a temporary git repository: the codex's one is not touched;
  it only uploads what has changed). The website is at `https://<usuario>.github.io/<repositorio>/`; the first time you have to
  enable GitHub Pages in the repository (it says so, with the link). If the website in `libro.toml` is not that one, the page offers
  to set it.
- **Your own server**: prepares `publicar/` (and its zip, which is downloaded from the page) to upload it by hand.
- **The libraries** of codices (no accounts): the «Publish» page says whether the codex's card (`libro.json`, on its website) can be
  read and whether the codex is already in each of its libraries (`[portal] bibliotecas` of `libro.toml`; without it, the system's
  portal, `[portal]` of `sistema.toml`); if not, it leaves the request to enter the repository of each one filled in
  (`publicacion/portal.jl`). Each library is generated with the engine of the system repository (`portal/motor/`).

The «Courses» area (`/cursos`) edits the data and the path of each course (`herramientas/cursos/editar_curso.jl`)
and creates new courses; when saving, it updates the register and the manifest.

## Writing the chapters (without VS Code)

The panel's «Write» page (`/escribir`; from «Contents», the ✎ of each chapter) edits the text of a chapter with the
PREVIEW beside it (the page as the reader will see it, rendered by markdeep in an iframe with the draft: route
`/vista/…` of the panel; the runnable blocks use the codex server if it is running and, if not, their saved
results). The technical first line of the chapter is not shown: it is put back when saving. Buttons to insert
sections, `!!!` blocks (numbered or not), runnable code, margin notes, citations (from `Bibliografia/referencias.json`)
and references to the chapter's labels. While writing and when saving, the WARNINGS: markdeep pitfalls (fence with a
space at the end, `<h1>`…`<h6>`, unclosed fence), citations that are not in the references and labels that do not exist.
Saving does not overwrite a chapter that another program has changed in the meantime. «Save version» is a LOCAL commit of the whole
codex (without uploading anything; with the secret checks of «Publish») and «History», the versions of the chapter, to
see one and recover it. Inside: `herramientas/editor/editor.jl` (and, for the versions, `repositorio.jl`).
Both bars are made of ICONS (as in the usual editors; their own strokes, like those of the panel in `nav.js`): the
name of each button (the one used in this help: «Image», «LaTeX…», «Advanced»…) appears on mouse hover. In
`escribir.html`, each button carries its name and `data-ico`; `ponerIconos()` replaces it with the icon on loading.

Two modes: «Text and preview» (the full text and the page beside it: for writing and creating pages) and «On the page»
(only the page; double-clicking a paragraph, heading, list or block opens its source in a box on top of it: for retouching; the
«＋» that appears when hovering over a block, at its bottom-left corner, adds a new paragraph after it). The
second asks for the preview with `?marcas=1`: each block carries an invisible mark with its line (`Editor.marcar`), only where
it does not change what is seen (checked with all the chapters of two codices).

«Image»: uploads an image to `Temas/<capítulo>/img/` and records it in `img/creditos.json` with what the author says (their own, or
third-party with author, source and licence, mandatory), as reviewed; or inserts one the chapter already has
(`herramientas/imagenes/subir.jl`).

«Assistant»: on the selected text (or the paragraph at the cursor), the author's model (`[modelos] generar` of
`libro.toml`, or the one in `llm.toml`) clarifies it, proposes an example, revises the wording or the notation, or does
another request. It receives the selection with its section (for the notation, also the headings and the paragraphs with formulas or
blocks of the rest of the chapter) and the concepts
the codex explains later (from the map). The answer is an editable suggestion checked without a model: the
`Editor.comprobar` warnings it would add, the citations, references and labels of the selection that would be lost
(and, when revising the wording, its formulas), an unpaired `$`, `<` or `>` touching something in a formula, an
unindented `!!!` block and the code of its blocks (`codigo_valido`). It only goes into the text with «Put it in the
text» (Ctrl+Z removes it). The request runs in the background, in the panel's process (`/api/asistente`); without a
model through the API, the page gives the request to copy into a chat and checks the pasted answer the same way.
Inside: `herramientas/editor/asistente_escribir.jl`.

    julia --project=Julia/Servidor herramientas/editor/editor.jl comprobar <carpeta>    the warnings of a chapter

## Search the codex

The panel's «Search» page (in the bar, the magnifying glass) finds, WITHOUT A MODEL: the concepts of the map by their
name, their aliases or their description (where they are explained, what they need, which concepts require them and
where they appear); the functions and types of the libraries, from the help index (their signature, their docstring
and who uses them: the sections of the chapters, the exercise scripts and the other libraries); and the sections of the
chapters that have all the words (ignoring case and accents; «in quotes», an exact phrase), with a fragment and the
links to the section and to «Write». For a FREE QUESTION («where do I explain…?», «do I use it before explaining
it?»), the author's model receives the sections most related to it, numbered and with the number of their chapter, and
answers citing them with [n]: the page links each citation to its section and warns about those that are not among the
sources. It runs in the background (`/api/buscar`); without a model through the API, the request is copied for a chat
and the pasted answer is linked the same way. It reads `Mapa/secciones.json` («Update the map» keeps it up to date),
`Mapa/conceptos.json` and `md/ayuda_julia.js`. Inside: `herramientas/buscar/buscar.jl`.

## Material made in LaTeX

The whole route, from a book in LaTeX to a published codex (create the codex, import, check, registers, map,
cover and publishing), with the commands and what was learnt with the first ones, is in
[`importar/DE_LATEX_A_CODICE.md`](importar/DE_LATEX_A_CODICE.md). Here, the importer.

**As a guided process.** Scriptorium → «＋ Create a new codex» → «From a book in LaTeX» creates the codex without
examples, COPIES the sources to `LaTeX/` (the original is not touched), excludes them from the website and saves them in git. Then, in
the panel, «Tools» → «Migration from LaTeX» (`/migracion`; in «Status», while it lasts, a card instead of
the first steps) goes through the steps of the guide. Each step is ticked by itself from what the codex already has; those that are a
decision of the author are confirmed. It has its own actions:
- the analysis of the sources: main document, class, encoding, count, own macros and misleading files;
- the importer's options (document, how to split, prefix, the box macros in `[importar] bloques`);
- «Test» (the conversion without writing anything, with its report) and «Import» (only once);
- «Regenerate», which rewrites the imported chapters with the current importer, even if they have been renamed, and leaves the
  previous texts in `_antiguos/`;
- «Close the regeneration», which is the first manual fix;
- buttons for the tasks that already existed.

The check of ALL the pages is scheduled by itself when finishing. Inside, `importar/migracion.jl` and its register in the
codex, `herramientas/libro/migracion_latex.json`, which is not published. A codex that already had `LaTeX/` can start the
migration from the page.

For anyone who already has notes or a book in LaTeX: `herramientas/importar/latex.jl` converts it to the markdeep of the codices.
It does not aim to leave it perfect, but to carry over the bulk to go over it later in the editor; what it cannot convert it leaves as
it is and says so in a report. It converts the sections (see «Split», below), the statements (theorem, lemma,
proposition, corollary, definition, example, exercise, remark, principle…, and those of `\newtheorem`, by their title; one of
unknown type, as a type of its own with the name of its title) into numbered blocks with their label
(`!!!teorema:#etiqueta`, `!!!lema`, `!!!proposicion`, `!!!corolario`, `!!!principio`, `!!!observacion`, `!!!def`…), `proof` into
`!!!demo`, `algorithm` into `!!!alg` (the pseudocode of algorithm2e, as indented text in Spanish: «**para cada** …
**hacer**»), the formulas (the equations with `\label` are numbered with `\tag` and `\eqref` cites them by their number), the lists,
the figures (with their subfigures: the images side by side and their captions, «(a) …; (b) …», in the figure's) and
the tables (booktabs, `\multicolumn`, `\makecell`, `\parbox`; with their header and the alignment of their columns) with their
caption, the footnotes (in the margin), the citations (`\cite`, `\citep`, `\citet`, with ids of the
register in lower case), `\ref` (to blocks, figures and tables: `[[##etiqueta]]`; to sections: a link with its title and
the anchor markdeep gives it; inside a formula, where a link does not fit, the number), the remarks (`remark`,
`rem`…: `!!!note`, numbered, «Note N», only if they carry `\label`, so that they can be cited),
the `\newcommand` macros, the accents and the quotation marks. The bibliography (`.bib` or `thebibliography`) goes to the register of
references, and the images to their credits, unreviewed. The `tikzpicture` drawings become SVG with `tikz.mjs` (TikZJax
in Chrome, without installing LaTeX; several at once, with a time limit per drawing; it needs Node 22+, Chrome and
internet): their source stays beside them (`img/tikz-N.tex`) and those that do not come out (those with thousands of coordinates, or with pgfplots)
show a box «Unconverted TikZ drawing». When saving each SVG, `letras_tex.mjs` puts each TeX sign in its
slot of the embedded font (TikZJax writes them in Unicode, and the browser drew others: «0▷5» for «0.5», «`» for
`\big(`…); SVGs made before are repaired with `node herramientas/importar/letras_tex.mjs Temas/*/img/tikz-*.svg`.

Also (02-12-2026, when importing a book made with tufte-book in latin9):
- the `.tex` files that are not in UTF-8 are read as latin1 (or latin9, if their `inputenc` says so), and the report warns of it;
- the tufte-book notes (`\marginnote`, `\sidenote`, with all their `[optionals]`, like `\footnote[][-.5cm]{…}`) and
  `\marginpar`, in the margin; a note that carries a box leaves the box in the text; `marginfigure` is a figure
  (its `\linewidth`, that of the margin, in px) and `fullwidth`, its text;
- loose images (`\includegraphics` outside a figure, also in `\centerline{…}` or `\center{…}`), without
  extension in the `.tex` (its own is looked for); `width=4cm` (cm, mm, in, pt) → px; each chapter copies ONLY its images,
  and if in one of them two from different folders have the same name, the second one is prefixed with the name of its folder;
- a book's own **box macros or environments**, as blocks: `--bloque act=actividad` (or, for the panel,
  `[importar] bloques = { act = "actividad" }` in `libro.toml`): `\act{…}` → `!!!actividad:#` («Actividad 3», with its
  counter; a new type needs its style in `md/libro/`); `"note: Actividad"`, without a number;
- `\index`: out of the text, and its terms per chapter, with their levels («control › slider») and the number of times they
  appear, to `Mapa/terminos_importados.json`, by the page of each chapter (`Temas/<carpeta>/index.html`: that way
  «Rename the folder…» also changes it there); it is the seed of the concept map and is not published;
- `\chapter*` (a preface) and what comes before the first `\chapter`: unnumbered chapters in the index;
- a listing or a multi-line formula inside a list or a block keeps the indentation in all its lines;
- a `!!!` block inside a list item (an activity in an `\item`) comes out after the item and the list
  continues with its number (markdeep does not allow blocks in a list: «!!!actividad:#» was shown as text);
- a `\marginnote` (or `\marginpar`) that is a whole paragraph, `!!!side:`: in the margin, without number or call mark, as in
  tufte; inside a sentence, one more inline note;
- bold or italics attached to a letter (`\textbf{R}ed`), `<b>`/`<i>`: markdeep does not recognise `**R**ed`;
- (06-12-2026) a `\vspace{…}` INSIDE a formula (after an `array` table) is removed: MathJax does not know it and
  wrote it in red (found by `comprobar/paginas.jl`).

**Splitting** the document into chapters of the codex (`--dividir`; in the panel, the «Split» option):
- `capitulos` (the usual): one chapter per `\chapter`, with the same hierarchy (`\section` → `##`,
  `\subsection` → `###`…); what comes before the first `\chapter`, another one with the title of the document.
- `secciones`: one chapter per `\section`, and the hierarchy goes up one level (`\subsection` → `##`…). If there are `\chapter`s,
  each one is a new PART of the index (after the chosen one) with its sections, and what it has before its first section,
  a chapter with its title. For long `article` notes, one chapter per section.
- `no`: everything in one chapter (the `\chapter`s, `##`, and the `\section`s one level below).
When splitting, a `\ref` to another chapter is a link to its page, with the number the block will have there
(`../Capitulo/index.html#mdp-etiqueta`); to a section that is a whole chapter, a link to its page with its title.
The folder of each chapter comes from its title, with an optional **prefix** (`--prefijo T1_`; in the panel, «Folders»:
`T1_Introduccion`); if it already exists, or is repeated in the same document (two «Introducción»), it is numbered (`Introduccion_2`) and the
report says so. All are chosen before creating any, and they can be changed later in «Contents» («⋯ → Rename the
folder…», which changes their paths throughout the codex).

From the panel: «LaTeX…» in the bar of «Write» (paste a fragment: it is converted and inserted at the cursor) and «＋ Import
from LaTeX…» in «Contents» (a `.tex`, or a `.zip` with the whole project: new chapters in the chosen part; the
drawings, in the background).

    julia --project=Julia/Servidor herramientas/importar/latex.jl documento.tex [--dividir secciones]                     converts it (to the screen)
    julia --project=Julia/Servidor herramientas/importar/latex.jl documento.tex [--dividir secciones] [--prefijo T1_] [--bloque act=actividad]… --importar <códice>  new chapters in a codex
    julia --project=Julia/Servidor herramientas/importar/latex.jl --tikz <códice> <capítulo>        retries the unconverted drawings

## The index of the codex

The order of the parts and chapters is in `Temas/indice.json`; `julia --project=Julia/Servidor herramientas/indice/indice.jl` writes
from it the «Contents» section of the home page (the cards, with the chapter numbers). The usual way is to change it on the
panel's «Contents» page (by dragging), which saves it, rewrites the home page and brings the map and the courses up to date. A
new chapter (a folder of `Temas/` with its `index.html`) appears there as «Not in the index». From the same page,
«＋ New chapter» creates it (folder proposed from the title, skeleton with the header of the other chapters) and puts it
in a part; the «⋯» menu of each chapter RENAMES its folder (first it shows the plan: the paths that change in the
content files —never in the system's— and the folders of the chapter and of its exercise scripts; the identifier of the
chapter in the map does not change) or WITHDRAWS it (out of the index; its folders, to `_antiguos/`; it says who linked to it and whether it
had concepts in the map). `herramientas/indice/capitulos.jl`. The first and the
last part can be full-width bands (introduction; epilogue and appendices), and a chapter with `"letra"` (A, B…)
is an appendix: it carries its letter instead of a number and does not count in the numbering.

## System and content; a new codex

`sistema.toml` (root) says which files are SYSTEM (what any codex maintains and publishes: `md/`, the server,
the map engine, the panel and these tools) and which ones, inside those folders, belong to THIS codex. What is specific to
this codex in the panel is in `panel/piezas_libro.json` and `panel/tareas_libro.json`. The code folders are read
from libro.toml (`[codigo]`): no tool should write `Julia/IALib` by hand (use `carpeta_codigo`).

    julia --project=Julia/Servidor herramientas/nuevo_libro/nuevo_libro.jl <carpeta vacía> --titulo "…" --autor "…" [--web URL] [--idioma en] [--lenguaje javascript] [--git]

copies the system, puts in the skeleton (home page, a chapter with a runnable block, an example library and exercise
script, empty registers) and applies the configuration. With `--idioma` (by default, `es`), the codex is born in that language:
its `libro.toml`, the `lang` of its pages and the texts of the skeleton marked `{{t:…}}`, translated with the catalogs
of `md/idiomas/` (a new text of the skeleton that the reader sees, also with `{{t:…}}`). A file of the skeleton or
of the example can have its VARIANT in a language beside it (`LEEME.en.md`, `index.en.html`), which is copied with the name of the
original; and the NAMES of the template (the folders of the example chapters, the ids that come from them, the
example libraries and functions) are changed according to `nuevo_libro/nombres.toml` (`Primer_Capitulo` → `First_Chapter`…).
Both things, in `nuevo_libro/plantilla.jl`, which the «First steps» card also uses to recognise the example
chapters. With `--lenguaje javascript`, a codex whose code is ONLY JavaScript: folders `Javascript/…` and, in place of
what the skeleton has of Julia, what is in `esqueleto_javascript/` (the chapter, the library, the exercise script and a
«Start here» that does not ask to install anything). Such a codex (`solo_navegador`, in
`Julia/Servidor/src/configuracion.jl`: that language, no other and no companion servers) has no exercise package: it is
neither built nor published. To MIGRATE an earlier codex (the folder already has its chapters
in `Temas/`): `--carpeta-existente` (overwrites nothing that is there), `--sin-ejemplos` (without an example chapter, library or
exercise script; the index, with the chapters it finds) and `--ignorar "Carpeta1,Carpeta2"` (to `.gitignore`).
First case: «Lógica Computacional» (25-11-2026). To UPDATE the system of a codex already created (from the
system repository):

    julia --project=Julia/Servidor herramientas/nuevo_libro/actualizar_sistema.jl <carpeta del otro códice>            (the list)
    julia --project=Julia/Servidor herramientas/nuevo_libro/actualizar_sistema.jl <carpeta del otro códice> --aplicar  (do it; requires a clean git)

It does not touch the content nor what the author of that codex has changed in the system: if both have changed a file, it leaves
the new version beside it (`*.sistema-nuevo`). Then, in that folder: `julia --project=. -e "using Pkg;
Pkg.instantiate()"` and the panel. The codex server and the tools with a language model use the copy of
LLM.jl in `Julia/Servidor/llm/` (in this codex, the same as the libraries' one: the task «Copiar LLM.jl…»).

The other way round: if something of the system has been fixed while working on a codex, it is RETURNED to the system repository (from it):

    julia --project=Julia/Servidor herramientas/nuevo_libro/devolver_al_sistema.jl <carpeta del códice>            (the list)
    julia --project=Julia/Servidor herramientas/nuevo_libro/devolver_al_sistema.jl <carpeta del códice> --aplicar  (do it)

It brings in the system files that the codex changed and the system did not (those that both changed are left beside, as
`*.del-libro`, to merge them by hand) and records in the codex's register that it has them up to date. Then, commit in the
system repository and `actualizar_sistema.jl` to the other books.
