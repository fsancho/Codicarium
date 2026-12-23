# The codex system

*English · [Español](README.es.md)*

> Its name is whatever `nombre` says in [`sistema.toml`](sistema.toml) (the only place where it is written; the folder
> and the GitHub repository carry it too).

A **codex** is a book that can be read in many ways: from beginning to end or jumping through its concept map, with
itineraries and courses made to measure, with code that runs in the page itself and with an assistant for questions.
(Like the historical codex, which replaced the scroll and made it possible to jump from page to page.) This system is
the WORKSHOP where codices are written and kept consistent: chapters in markdeep with code blocks the reader runs, their
own libraries and exercises in Julia, a concept map with its prerequisites, courses as itineraries over the codex, and a
maintenance panel that checks that everything stays up to date (and that nothing a language model proposes is published
without the author's review).

It was born inside the codex *Inteligencia Artificial en Julia* and since 28-11-2026 it lives in this repository, from
which every codex that uses it receives it.

The system speaks Spanish and English: a codex is read in its own language (`[libro] idioma` in `libro.toml`), and the
author works in theirs, whatever the codex's (the 🌐 selector of the Scriptorium). The source code, its comments and the
configuration files are in Spanish.

## What is here

| What | Where |
|---|---|
| The author's APPLICATION, the Scriptorium (not propagated: it is the way in) | `biblioteca/`, `scriptorium.bat`, `scriptorium.sh` |
| The codex PORTAL (not propagated), the system's library of codices: its data (`portal/biblioteca.toml`), the list of cards (`portal/libros.toml`), its tabs (`portal/paginas.toml`; its own, in `portal/paginas/`: everything is edited by hand) and its shared concepts | `portal/` (`julia --project=Julia/Servidor portal/motor/generar.jl`; published by the «Portal» action at https://codicarium.eu/) |
| The ENGINE of the codex libraries (not propagated: each library, in its repository, brings it with its GitHub action): the generator, the template, the common tabs, the shared concepts and the skeleton of a new library | `portal/motor/` (`nueva_biblioteca.jl <folder>`; PLAN.md §9) |
| The SYSTEM (what is propagated to the codices) | what `sistema.toml` lists: `md/`, `Julia/Servidor/`, `herramientas/`, the engine of `Mapa/`, `empaquetar.jl`… |
| The conventions of a codex made with it | [`herramientas/CONVENTIONS.md`](herramientas/CONVENTIONS.md) (in Spanish, [`herramientas/CONVENCIONES.md`](herramientas/CONVENCIONES.md)) |
| The tools and their commands | [`herramientas/README.md`](herramientas/README.md) (in Spanish) |
| The tutorial for other authors | the example codex of this repository (`Temas/`, in Spanish), published at `[portal] tutorial` of `sistema.toml`; the English tutorial, *How a codex is made*, is a codex of its own (in progress) |
| An EXAMPLE BOOK, to test the system right here | `libro.toml`, `index.html`, `Temas/`, `Julia/Librerias`, `Julia/Practicas`, `Mapa/*.json`… (its guide: [`LEEME.md`](LEEME.md), in Spanish) |
| The design documents | [`diseno/`](diseno/) (in Spanish) |
| What is pending | [`PLAN.md`](PLAN.md) (in Spanish) |

The example codex is the test bench: the panel, the server and the tools assume a codex at the root, so a change to the
system is tested here before it is taken to the codices.

## For an author: the Scriptorium

Double-clicking `scriptorium.bat` (Windows; `scriptorium.sh` on Mac and Linux) opens your list of codices in the
browser: create a new one with a form, open its panel, view it, bring it up to date with the system. No terminal and no
VS Code. The button «Create the icon» puts it on the desktop and in the Start menu (or in the Mac or Linux
applications): with it, it opens in its own window, with each panel in a tab, and without the black window
(`biblioteca/ventana.jl`, `biblioteca/ventana.html`). While a panel starts (the first time, minutes: Julia downloads and
compiles), its tab shows what it is doing (`biblioteca/esperando.html`: the steps the panel announces, what Pkg does
inside each of them, the time and some tips) and turns into the panel when it answers. Julia and git are needed: if they
are missing, the launcher offers to install them (on Windows with `winget`; on Mac and Linux, Julia with juliaup and,
for git, it says how). The list is yours, outside git: `~/.libros-vivos/biblioteca.json`. From the panel of each codex
you write («Write»), order its chapters («Contents») and publish («Publish»: GitHub Pages or a server of your own).

## Installing and trying it

    git clone https://github.com/fsancho/Codicarium      (or «Code → Download ZIP» on GitHub)

For an author the ZIP is enough (the portal links to it): the first time, the Scriptorium turns the unzipped folder into
a clone of the repository without touching its files (`biblioteca/aplicacion.jl`; GitHub writes the commit of the zip in
`biblioteca/version_descargada.txt`, `export-subst` of `.gitattributes`; without a connection, a local commit). Later it
announces new versions and brings them with a button («Bring the application up to date»), only if nothing is lost: in the
system's development repository (with changes or commits of its own) it offers nothing.

    julia --project=. -e "using Pkg; Pkg.instantiate()"     (once)
    julia herramientas/panel/panel.jl                      (the panel: http://127.0.0.1:8200)
    julia Julia/Servidor/arrancar.jl                       (the codex server: http://127.0.0.1:8100, or the next free port)

## The codices

Everything is done from THIS repository (with `--project=Julia/Servidor`):

| To… | Command |
|---|---|
| create a new codex | `herramientas/nuevo_libro/nuevo_libro.jl <folder> --titulo "…" --autor "…" [--idioma en] [--git]` |
| bring a codex's copy of the system up to date | `herramientas/nuevo_libro/actualizar_sistema.jl <book> [--aplicar]` |
| bring here a fix to the system made in a codex | `herramientas/nuevo_libro/devolver_al_sistema.jl <book> [--aplicar]` |

A codex does not edit its copy of the system; if it does (an urgent fix while working on it), the fix is brought back
here, committed and propagated to the others. What belongs to each codex inside the system's folders (its panel pieces
and tasks, its tools in `herramientas/libro/`, its registers) is in `excluir` of `sistema.toml` and never travels.

## Licence

Code: MIT ([`LICENSE`](LICENSE)). Texts: CC BY-NC-SA 4.0 ([`LICENCIA.md`](LICENCIA.md)).
