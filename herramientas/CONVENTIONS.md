# Conventions of a codex made with this system

*English translation of [`CONVENCIONES.md`](CONVENCIONES.md), which is the reference: if they ever disagree, the
Spanish one rules. File names, configuration keys and function names are the real ones, in Spanish; where an English
alias exists (block types, widgets, the API of the code blocks), it is given.*

This document belongs to the SYSTEM (it travels with `sistema.toml`: `nuevo_libro.jl` copies it to every new codex and
`actualizar_sistema.jl` keeps it up to date). It gathers the RULES and the PITFALLS of a codex: what was learnt while
making the first ones. How each thing works, with examples, is told by the system's TUTORIAL (`[portal] tutorial` of
`sistema.toml`, in English under `en/tutorial/`; in the panel, «Help» → Tutorial); the commands of each tool, by
`herramientas/README.en.md`; and the details of each part, by the header of the file cited here. What is specific to
each codex (its subject, its chapters, its decisions) goes in the codex's `CLAUDE.md`, which imports this file. If a
convention changes, it is changed HERE, in the SYSTEM REPOSITORY (in both `CONVENCIONES.md` and this translation), and
propagated to the codices.

## 1. System and content

- **Content** (of each codex): `libro.toml` (title, author, website, code folders, language models),
  `Temas/<Chapter>/index.html` (+ its `img/`), `Temas/indice.json`, the code in `Julia/` (in the folders `libro.toml`
  says), `Mapa/*.json`, `Cursos/`, `Bibliografia/referencias.json`, `img/creditos.json` and what the codex adds to
  the panel (`herramientas/panel/piezas_libro.json`, `tareas_libro.json`).
- **System** (what `sistema.toml` lists): `md/`, `Julia/Servidor/`, the engine of `Mapa/`, the panel and
  `herramientas/`. It lives in its OWN REPOSITORY and is propagated to each codex with
  `julia --project=Julia/Servidor herramientas/nuevo_libro/actualizar_sistema.jl <book> [--aplicar]` (if both changed
  a file, it leaves the new version next to it, `*.sistema-nuevo`). A system fix made in a codex is taken back to the
  system with `devolver_al_sistema.jl <book> [--aplicar]`, from there, and propagated to the others.
- **Never** write anything specific to a codex in a system file (paths like `Julia/IALib`, the title, the author…): it
  is read from `libro.toml` (`carpeta_codigo`, `dato`; in the browser, `window.LIBRO` of `md/tema.js`, which
  `herramientas/configuracion/aplicar.jl` writes; in `piezas.json`, `{librerias}`, `{practicas}`, `{proyectos}`).
- A file belongs to the system or to the codex, never to both. If a codex needs to edit a system file to be different,
  a customisation point is missing: it is added to the system. Those there are:
  - what is specific to its pages (styles, scripts, widgets from another project), in `md/libro/` (the system does not
    touch it; never loose in `md/`); `[web] scripts = ["md/libro/x.js"]` loads them in every page after the system's,
    and `[web] estilos = ["md/libro/estilo.css"]` goes AFTER the system's style sheets (it can redefine the `:root`
    variables of `md/newsmag2.css`); the accent colour, in `[estilo] acento` and `acento_suave`. That is why the
    system's CSS carries no fixed colours: `var(--acento)`, `var(--color-enlace)`. What is changed in `libro.toml`
    does not reach the pages until «Apply the codex settings» (it is what writes `window.LIBRO`);
  - a COMPANION SERVER (another program that computes for its pages), in `[[servidores]]`: the codex server starts
    and stops it, never waiting for it (`Julia/Servidor/src/acompanantes.jl`). Never a fixed port: a range,
    `puertos = [first, last]`, with `{puerto}` and `reconocer`, and its pages look for it in that range.
- `CITATION.cff` is written by «Apply the codex settings» from `[cita]` of `libro.toml` (the DOI, Zenodo's one that is
  valid for all versions): it is not edited by hand.
- The PDF and EPUB (`[web] edicion`, in `descargas/`, outside git) come from the chapters with their PRINT style: what
  a page does not want on paper, it hides with `@media print`. By default they are neither made nor offered
  (`edicion = []`): they lose what makes a codex a codex. They are not suggested; only if its author asks for them.
- `llm.toml` (server and KEY of the language model) belongs to each person: never into git, never shown or copied.

## 2. The pages: markdeep 2 + markdeep-plus

- A chapter = a folder of `Temas/` with its `index.html`. First line (with the folder `[codigo] librerias` of
  `libro.toml`, where the `include`s of its blocks are looked for):

      <meta charset="utf-8" lang="en"><script>libroLive = {folder: 'Julia/Libreria'};</script><script src="../../md/tema.js" markdeep="2"></script><plaintext>

  Then `# Title` and the sections from `##` on. Options of a single page, before `tema.js`
  (`(window.markdeepOptions ||=[]).push({…})` or `markdeepPlusOptions`).
- **`!!!` blocks**: `definition`, `theorem` (and `lemma`, `proposition`, `corollary`, `principle`), `remark`,
  `algorithm`, `example`, `exercise`, `proof`, `note`, `warn`, `att`, `code`, `advanced`, `side` (a margin note); in
  Spanish, `def`, `teorema`, `lema`, `proposicion`, `corolario`, `principio`, `observacion`, `alg`, `ejemplo`,
  `ejercicio`, `demo` and `avanzado`. With `#` they are NUMBERED by themselves, each type with its own counter
  (`!!!definition:# Title`, `!!!exercise:#label Title`, `!!!code:# Julia`, «Code N»); without `#`, they are not
  numbered. NEVER numbers by hand: cite by label, `[[#label]]` («Definition 4») or `[[##label]]` («4»); markdeep's
  native captions too (`[Listing [x]: …]`, `Figure`, `Table`).
- **Language** (`[libro] idioma`, and the `lang` of the first line): what the system puts in the pages comes out in
  that language; in English, the English names are valid (above; `{advanced}`, `:::tabs synced`,
  `~~~~ Julia live interactive`), and in any codex, the Spanish ones.
- **Margin notes**: `text ^[the note, with $formulas$ and [links](url)]`, also in the title of a block or a section;
  or `!!!side:#` with its call `$^#$` (or `!!!side:#lab` + `$^{#lab}$`).
- **Tabs**: `:::tabs` and `:::tab:Title`, with the content indented (they work inside a `!!!` block, with its
  indentation, and with runnable blocks). `:::tabs synced`: choosing a tab chooses the one with the same title in the
  others (and in other pages): only with meaningful titles (`Python`, `Julia`), not generic ones.
- **Presentations**: `Temas/<Chapter>/presentacion.html` (or `presentacion-<something>.html`), written like the
  chapter, with `presentacion = true` in the first line. The cover is the `#`; each `##`, a slide; `---` (with a blank
  line before it), another one without a title; `!!!notas`, for the speaker; `. . .` alone, a pause;
  `## Title {pasos}`, each point and each block one at a time. What does not fit shrinks by itself: nothing is
  measured; if it still does not fit, it is split. Skill `codice-presentaciones`.
- **Bring, do not copy**: a line alone `[[> #label]]` (or `[[> Other_Chapter#label]]`) puts the block, figure, table or
  listing with that label, with its number from there (it arrives without `live`).
- **Figures to play with** (`:::widget` widgets, JavaScript canvases, Julia figures, embedded pages): skill
  `codice-figuras-y-piezas`, `md/piezas/GUIA.en.md` and `md/incrustados.js`. A widget, a line alone; an embedded page,
  a `<div class="incrustado" …>` on ONE line. After adding or changing widgets, task «Check the interactive widgets». A
  codex's OWN widget, in `md/libro/piezas/` (with `libroPiezas.crear`), declared in `[web] scripts`: it is downloaded only
  in the pages that use it (the rest of `[web] scripts`, in all of them).
- **Citations**: `[@id]` → «(Author, year)»; `[@id, ch. 7]`; `[@a; @b]`; `{@id}` → «Author (year)». At the end of
  the chapter, `## References` and `<div class="referencias" data-lecturas="id1,id2"></div>` (readings not cited).
- **Pitfalls of markdeep 2.01**:
  - a fence `~~~~Julia ` with a space at the end is NOT recognised;
  - a block without a language that looks like a drawing becomes a diagram (use ` ```none `); diagrams, only in
    ` ```diagram `;
  - no `<h1>`–`<h6>` inside your own HTML (it takes them as sections and breaks the layout);
  - the anchors of a subsection are `#parent_section/subsection` (lower case, `_` for spaces, accents encoded,
    `%C3%B3`; in English, without a leading article: `## A function…` gives `#function…`): check them in the browser;
  - it processes `~~~~` fences even inside a quote: to SHOW a runnable block, an outer fence `~~~~none` and an inner one
    with backticks;
  - it REMOVES a number written by hand at the start of a title (`#### 2. Identify…`): to keep it, U+2060 (word
    joiner) between the full stop and the space;
  - inside a formula, `<` and `>` ALWAYS with a space on each side (`$0 < r < 1$`): stuck to a letter, they break the
    formula and sometimes the paragraph;
  - an INDENTED quote (`> text`), inside a `!!!` block or a list, is not recognised (without indentation it is, also of
    a single line: markdeep-plus);
  - (paragraphs that look like a schedule —a year and then «: »— are already avoided by markdeep-plus).
- markdeep 2 calls only ONE `postRenderCallback`: the scripts of `md/` share `window.libroTrasDibujar`; never register
  another.
- The scripts of the pages are loaded by `md/tema.js` WITHOUT STOPPING THE PAGE (one that does not arrive in time is left
  behind): no `document.write` in them, nor assuming that the document is still being read; their work, in
  `libroTrasDibujar`, which also works if they arrive late. A new one of the system, in `SCRIPTS_SISTEMA` or
  `SCRIPTS_LECTOR` of `tema.js`; when publishing, each list is joined into one file (`publicar.jl`).
- What a page SAVES FOR THE READER goes in `window.libroAlmacen` (`md/almacen.js`), never directly in `localStorage`.
  One more button in the selection bubble, with `window.libroAccionesSeleccion` (`md/asistente.js`), never another
  bubble; the selected text with its formulas, with `window.libroTextoConFormulas(range)`.

## 3. Runnable blocks

- `~~~~ Julia live` (or with backticks); `~~~~ Julia live repl` (like the console); `~~~~ Julia live interactive`
  (plotly: only for 3D or dense figures, which are heavy). The language is the first word: `Julia`, `Python`, `JS`.
  Each language has its own session per page, in order and WITHOUT CASCADING UPDATES (like Jupyter).
- **Who runs them**: Julia, the codex server (`julia Julia/Servidor/arrancar.jl`, first free port between 8100 and
  8119; the pages find it with `md/servidor.js`: never a fixed port). JavaScript, the browser
  (`md/ejecutor_javascript.js`). Python, the browser with Pyodide (`md/ejecutor_python.js`), or the server's kernel if
  there is uv (`Julia/Servidor/src/python.jl`, with the `[codigo.python] paquetes`). Pyodide does NOT support packages
  with native code and no WebAssembly version (PyTorch, TensorFlow, numba, cvxpy…): those modules go in
  `[codigo.python] solo_servidor`, with the name they are IMPORTED by. A codex with more than one language declares it
  in `libro.toml` (`[codigo.python]`, `[codigo.javascript]`; undeclared, `Python/Librerias`, `Javascript/Practicas`…).
  One whose code is ONLY JavaScript (`[codigo] lenguaje = "javascript"`, no others) has no exercise package: it is
  neither built nor published.
- Without a server, the result saved in `index.salidas.js` is shown
  (`julia --project=. Julia/Servidor/guardar_resultados.jl Temas/<Chapter>/index.html`; the panel warns when it is out
  of date).
- Criteria: blocks of under ~15 s (limit 60 s), with a SEED if there is randomness, without absolute paths (the server
  runs in a temporary folder: data, with `joinpath(@__DIR__, …)`). USAGE examples with hand-written output become
  runnable blocks (without the hand-written output); listings of the libraries' internal code do not.
- **JavaScript**: its libraries, with `load("x.js")` (once per session); a block with animation or events goes BETWEEN
  BRACES, `{ … }` (blocks share the global space: if another one redefines `g`, the animation would draw on its
  canvas).
- **Between languages**: a block leaves a value with `share(name, value)` (in JavaScript, `share("name", value)`), and
  those of another language read it in `shared.name` (JavaScript) or `shared["name"]` (Python). It travels as data: a
  matrix, as a list of ROWS; `NaN`s, as `null`; a `struct`, its fields; up to 2 million numbers. What Julia shares is
  saved with its result: without a server, JavaScript draws with it. A block that depends on another language must not
  FAIL if what is shared is missing (it would cut the following blocks of its language): it says so.
- **The other way round**, `julia(code, variables)` from JavaScript (a promise; with `slider` and `button` on the
  canvas) or `await julia(code, variables)` from Python (the variables, a dictionary; an error, `JuliaError`). THIS
  NEEDS THE SERVER: the block must look right without it. In Spanish, `compartir`, `compartido`, `lienzo`,
  `deslizador`, `boton`, `cargar`, `figura`, `ErrorDeJulia`.
- The blocks of a page are ALWAYS recognised by `bloques_de_pagina` (`Julia/Servidor/src/bloques.jl`) and, in the
  page, by `md/markdeep-plus.js`: never another regular expression of your own.
- **Self-checking exercises**: `~~~~ Julia live exercise` and, RIGHT AFTER IT, `~~~~ Julia tests` (and if wanted,
  `~~~~ Julia solution`; in Spanish, `ejercicio`, `pruebas`, `solucion`; the same in Python and JavaScript); the tests
  and the solution are not shown in the page. Each line of the tests has to give `true` (those starting with spaces,
  `end`, `)`, `]` or `}` continue the previous one; the final comment is its name); better COMPARISONS
  (`f(3) == 14`, `≈`). Julia's need the server; Python's and JavaScript's do not. They are in the source: no use for
  an exam. `guardar_resultados.jl` checks that each solution passes its tests (JavaScript's, with Node: no canvas, no
  `julia(…)`). Details: `Julia/Servidor/src/ejercicios.jl`.
- Blocks with a language model use `ModeloGrabado("<name>")`: changing the text of a prompt means recording again
  (`CODICE_LLM_GRABAR=1`).

## 4. The code: libraries, exercise scripts and projects

- **Library + exercise scripts**: the libraries in `[codigo] librerias` (they load each other without a path:
  `include("Other.jl")`); the exercise scripts in `<practicas>/<chapter folder>/` (SAME name as in `Temas/`), with a
  relative path (`include("../../Libreria/Search.jl")`).
- **Libraries in subfolders** (e.g. a package from another project): on top, an ENTRY file (`Libreria/Package.jl` with
  `include(joinpath(@__DIR__, "Package", "src", "Package.jl"))` and `using .Package`). The tools only follow
  `include("x.jl")` and `include(joinpath(@__DIR__, …))`: other forms are not seen. If it is a COPY from another
  project, a `copias` part in `piezas_libro.json` and a task with `herramientas/comprobar/copiar.jl`.
- **Principles** (those of the system's author; a codex's `CLAUDE.md` may change them): Julia as pure as possible,
  minimal dependencies (ask before adding a package); understanding before efficiency: expressive names in the codex's
  language, explicit steps that mirror the pseudocode of the text, teaching comments that connect with the theory;
  FUNCTIONS AS ARGUMENTS (neighbours, heuristic, energy…); compatible with Julia 1.10.
- **Docstrings**: the first indented line is the SIGNATURE (`    f(x, y; k) -> Type`); the pop-up help comes from
  them. In Python, the docstring of each TOP-LEVEL function and class (with the signature, if wanted, in its first
  line: `mean(xs) -> float`); in JavaScript, JSDoc (`@param`, `@returns`) right before each `function`, `class` or
  `const f = (…) =>`. What starts with `_` is left out.
- A library does not assume it is loaded in `Main` (it uses `@__MODULE__`).
- **Name clashes** (the libraries are loaded together): no module unless the library is large or has a TYPE that
  would clash and cannot be renamed naturally. What clashes: types with the same name (or a type and a function) and
  methods with the SAME signature, internal ones with `_` too; on a clash, RENAME first. When creating or extending a
  library, task «Look for name clashes between libraries».
- **Julia exercise scripts**: VS Code scripts with `##` cells, explanations in `#= … =#` and the header «HOW TO USE IT
  IN VS CODE». Pitfalls: a line starting with `##` is a new cell (beware of boards written as text); a lone string
  right before another line is a DOCSTRING; `@which` and friends need `using InteractiveUtils`. Python's, with `# %%`
  cells and the libraries in `sys.path` (relative); JavaScript's, Node scripts (the library ends with
  `if (typeof module !== "undefined") module.exports = {…}`).
- When touching a library: its exercise scripts («Run all exercise scripts») and the blocks that use it (the panel
  marks them by the fingerprint of the code without comments).

## 5. Rules of the text

- **Chapters by their name**, with a link, never by number (numbers change when reordering).
- **Forward dependencies**: a chapter does not take for granted what comes in a later one; a preview goes in the
  future tense («we will see in…»). If a section NEEDS a later chapter: at its start, `!!!advanced: ⏭ Requires the
  chapter on <Name>`, and in the later one, `!!!note: ⏮ Now you can go back to…` with the link.
- **Advanced sections** (skippable on a first reading): `{advanced}` at the end of the title (`## Title {advanced}`);
  it does not change the anchor, it reaches `Mapa/secciones.json` (`"avanzada": true`) and courses can leave them out
  (`sin` of `curso.json`). Not to be confused with the `!!!advanced` block.
- **References**: none from memory without checking (task «Verify all references»); better DOI/ISBN and open access;
  nothing is attributed to a source it does not come from.
- **Images**: each one in `img/creditos.json` (origin, author, licence); better your own REPRODUCIBLE figures (an
  `img/figuras.jl` per chapter); other people's, with a checked licence.

## 6. The index, the concept map and the courses

- **Index**: `Temas/indice.json`; the front page's «Contents» is generated from it (not edited by hand). A new
  chapter, in the panel's «Contents» page (or, if the folder is created by hand, it shows up there «outside the
  index»); renaming its folder or retiring it, there too, NEVER by hand (that way its paths change across the whole
  codex). `"numerado": false`, no number; `"letra": "A"`, an appendix. The OTHER pages of the codex (the front page,
  those of «Resources», those of the courses: the markdeep pages outside `Temas/`) are written the same way, from
  «Other pages» on that same panel page.
- **Concept map** (`Mapa/conceptos.json`): a concept is a named idea the codex EXPLAINS, in ONE section; if another one
  uses it, it is an APPEARANCE. Only DIRECT prerequisites, with their strength (`necesario` or `recomendable`) and
  their why; when reviewing, look above all at the prerequisites. Criteria: `herramientas/mapa/README.md` (in
  Spanish). The name and aliases are the terms of the pop-up GLOSSARY: better concrete aliases (a generic one would be
  marked where it does not belong; `[web] glosario = "no"` removes it). Where a term does NOT have the concept's
  meaning, `<span class="sin-glosario">…</span>` (in «Write», right click → «Not the glossary term»): it is not marked
  there, nor later in that section.
- **Courses**: one itinerary over the codex per subject (`Cursos/<id>/curso.json`), in the panel's «Courses» page.
- **Itineraries across codices**: they belong not to the codex but to a library (its Itinera tab). `md/itinera.js` gives
  whoever arrives from one a bar at the foot of the page, only if the library is one of the codex's (`[portal]
  bibliotecas`; without it, the system's). They link the concepts of the map: if one is removed, the library warns.

## 7. The panel and maintenance

- `julia herramientas/panel/panel.jl` (or `panel.bat`): `http://127.0.0.1:8200`. «Status» and «⟳ Bring up to date»
  redo what is out of date, in order (without the panel, `herramientas/panel/poner_al_dia.jl [--ver] [--llm]`);
  «Review» gathers what waits for the author; «Publish», the commit, the push and the website.
- What to redo after each change (the panel says it; this is the rule): text of a chapter → sections and anchors (task
  «Update the map») and what depends on them; runnable blocks or libraries → their outputs; libraries → the help and
  the exercise scripts; registries (references, credits, courses, index) → their update task.
- **What a language model proposes** (summaries, concepts, questions, exercises, slides, widgets, exercise scripts,
  docstrings, translations, the critical review, the «Write» assistant…) is checked by itself and WAITS FOR THE
  AUTHOR: nothing enters the codex without being accepted. Without a model through the API, the request is copied for
  any chat and the pasted answer is checked the same way.
- **Tasks**: a new tool is declared in `herramientas/panel/tareas.json` (or `tareas_libro.json`) and, if it generates
  something, its part in `piezas.json` (or `piezas_libro.json`): the panel does not run free commands. A tool SPECIFIC
  to one codex goes in `herramientas/libro/` (it is not propagated).
- **The system's tools, in JULIA**: one `.jl` per tool in `herramientas/<folder>/`, a MODULE on top of
  `herramientas/comun/Comun.jl`, run in the SYSTEM's environment (`julia --project=Julia/Servidor …`; in the panel,
  `julia_sistema` tasks). Only a few Node scripts, optional, remain outside.
- **Saving a registry**: into `x.tmp` and then `reemplazar_fichero(tmp, x)` (`herramientas/comun/reemplazar.jl`).
  Exported by `Comun`, and it only uses Base: scripts that do not load `Comun` can include it too. NEVER
  `mv(tmp, x; force = true)`: on Windows, if another program has it open, `mv` DELETES the registry.
- **The look of what the READER sees** (buttons, windows, bubbles): sober, like the text. Icons are line drawings, with
  `libroIcono('cuaderno')` (`md/iconos.js`: if one is missing, it is drawn there), never emojis; colours, corners and
  typeface come from the `--lector-…` variables of `md/newsmag2.css`, never fixed. A codex can redefine them in its sheet.
- **Texts for the READER** (what the system puts in the pages): every visible text with `t("…")` (or
  `tn(n, "one", "several")`) of `md/idioma.js`, the key in Spanish and always LITERAL (data saved in Spanish, with a
  map of literals, never `t(variable)`); its translation, in `md/idiomas/<code>.js`. In the server,
  `t("…"; hole = value)` of `Julia/Servidor/src/idioma.jl`; in fixed HTML, `data-t` (and `data-t-title`…). A tool that
  WRITES into the codex (a new chapter, with the codex's `lang`; credits, citations, notes), with
  `using Main.Comun.Idioma: t` and `Idioma.cargar!(raiz)`; in the skeleton of a new codex, `{{t:text}}`. The reader
  assistant's instructions to its model, in `md/idiomas/asistente_<code>.js` (translation of
  `md/asistente_instrucciones.js`, with the same keys).
- **Texts for the AUTHOR** (panel, tools, Scriptorium), in the AUTHOR'S LANGUAGE, which is theirs and not the codex's
  (`CODICE_IDIOMA_AUTOR=en` forces it for testing): in the panel's pages, `t()` with the catalogue
  `herramientas/idiomas/<code>.js`; in Julia, `ta("…")` and `tna(…)` of `Comun`, never `t`. The texts of some data
  (`tareas.json`, `piezas.json`, the «Configuration» schema) are translated when sent to the page, with `ta_dato`; in
  a Julia table, they are marked with `ta_luego("…")` so that the check finds them. The Scriptorium, with its
  catalogue, `biblioteca/idiomas/`.
- **Instructions to a model** that proposes something FOR THE CODEX, in the codex's language:
  `instrucciones_modelo("name", raw"""…""")` (the translations, in `herramientas/idiomas/modelos_<code>.toml`); also
  the warnings sent back to it on retries (`LLM.pedir_json`, entries `llm.…`).
- What is missing a translation: `julia --project=Julia/Servidor herramientas/idiomas/traducciones.jl` («Translations»
  part of the panel); a model can propose the missing translations.

## 8. Working with Claude Code on a codex

- **The system's skills** (`.claude/skills/codice-*`, which travel with it): `codice-presentaciones` and
  `codice-figuras-y-piezas`; they are used by themselves when the task is theirs, and in a codex in English, their
  `SKILL.en.md`. A codex's OWN skill, with a name without `codice-`.
- Commit and push only when the author asks.
- Before deleting or overwriting something, look at it; what is retired goes to `_antiguos/`.
- Long processes against a model survive interruptions: if they are cut, they are relaunched and carry on.
- When a change is finished: check it (the page in the browser, the exercise script by running it, the panel's status)
  before considering it done.
