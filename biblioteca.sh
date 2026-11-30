#!/bin/sh
# MIS LIBROS: abre la biblioteca en el navegador (biblioteca/biblioteca.jl). En Mac, con doble clic, como biblioteca.command
# (es el mismo fichero: cópialo con ese nombre). Para cerrarla, cierra la ventana de la terminal o pulsa Ctrl+C.
cd "$(dirname "$0")" || exit 1
if ! command -v julia >/dev/null 2>&1; then
  echo "Hace falta Julia, y no está instalada (o no se encuentra). Instálala desde https://julialang.org/install/"
  exit 1
fi
if ! command -v git >/dev/null 2>&1; then
  echo "Hace falta git (guarda las versiones de cada libro). Instálalo desde https://git-scm.com/downloads"
  exit 1
fi
echo 'Abriendo «Mis libros»… (la primera vez puede tardar un poco)'
exec julia --startup-file=no biblioteca/biblioteca.jl
