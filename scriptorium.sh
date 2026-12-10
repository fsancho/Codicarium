#!/bin/sh
# SCRIPTORIUM: abre la biblioteca en el navegador (biblioteca/biblioteca.jl). En Mac, con doble clic, como scriptorium.command
# (es el mismo fichero: cópialo con ese nombre). Para cerrarla, cierra la ventana de la terminal o pulsa Ctrl+C.
# Si falta Julia, ofrece instalarla (con juliaup, el instalador oficial); si falta git, dice cómo instalarlo.
# (BIBLIOTECA_SOLO_COMPROBAR=1: solo dice dónde están Julia y git, sin abrir nada; para probar este fichero)
cd "$(dirname "$0")" || exit 1
[ -t 1 ] && printf '\033]0;Scriptorium\007'      # (el título de la ventana: cuál cerrar si hay varias)

# Julia: en el PATH o donde la deja juliaup
buscar_julia() {
  JULIA=$(command -v julia 2>/dev/null)
  [ -z "$JULIA" ] && [ -x "$HOME/.juliaup/bin/julia" ] && JULIA="$HOME/.juliaup/bin/julia"
}
buscar_julia
if [ -z "$JULIA" ]; then
  echo "Hace falta Julia (el lenguaje con el que funcionan los códices), y no está en este ordenador."
  printf "¿La instalo ahora con juliaup, el instalador oficial (https://julialang.org/install/)? [s/N] "
  read -r r
  case "$r" in
    s|S|si|sí|Si|Sí) curl -fsSL https://install.julialang.org | sh -s -- --yes ;;
    *) echo "Instálala desde https://julialang.org/install/ y vuelve a abrir este fichero."; exit 1 ;;
  esac
  buscar_julia
  if [ -z "$JULIA" ]; then
    echo "No encuentro Julia. Si acabas de instalarla, cierra esta ventana y vuelve a abrir este fichero."
    exit 1
  fi
fi

# git (en Mac, con las herramientas de Xcode; en Linux, con el gestor de paquetes, que pide la contraseña)
if ! command -v git >/dev/null 2>&1; then
  echo "Hace falta git (guarda las versiones de cada códice), y no está en este ordenador."
  if [ "$(uname)" = "Darwin" ]; then
    echo "Se abre el instalador de las herramientas de Xcode (incluye git): acéptalo y vuelve a abrir este fichero."
    xcode-select --install 2>/dev/null
  else
    echo "Instálalo con el gestor de paquetes de tu sistema, p. ej.:  sudo apt install git   (o sudo dnf install git)"
  fi
  exit 1
fi

if [ "$BIBLIOTECA_SOLO_COMPROBAR" = "1" ]; then
  echo "Julia: $JULIA"; echo "git: $(command -v git)"; exit 0
fi
echo 'Abriendo el Scriptorium… (la primera vez prepara lo que necesita: puede tardar unos minutos)'
exec "$JULIA" --startup-file=no biblioteca/biblioteca.jl
