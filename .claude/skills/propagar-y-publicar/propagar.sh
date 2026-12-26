#!/usr/bin/env bash
# propagar.sh — lleva el sistema de Codicarium a los códices y publica sus webs (skill «propagar-y-publicar»).
#
#   propagar.sh lista                  qué cambiaría en cada códice (no toca nada)
#   propagar.sh aplicar "mensaje"      --aplicar en cada códice con git limpio; commit + push solo si dice «Hecho» sin
#                                      conflictos (el mensaje lleva ya sus líneas finales de autoría)
#   propagar.sh publicar [códice…]     publica la web (GitHub Pages) de los códices que tienen [web] url; sin nombres, todos
#   propagar.sh comprobar "texto" ruta [códice…]
#                                      espera (hasta 5 min) a que la web publicada sirva <ruta> con <texto>
#
# Se ejecuta desde la raíz de Codicarium. La lista de códices es la de CLAUDE.md: si cambia allí, cámbiala aquí.
set -u
RAIZ="$(cd "$(dirname "$0")/../../.." && pwd)"
PADRE="$(dirname "$RAIZ")"
CODICES="InteligenciaArtificial LogicaInformatica FYPI NetLogo IntroInferenciaCausal HowACodexIsMade TeoriaDeLaComputabilidad ProbabilidadConSimulacion AlgoritmosYComplejidad SistemasDinamicosYCaos InformacionYCriptografia"
cd "$RAIZ" || exit 1

web_de() {  # la [web] url del libro.toml del códice (vacía si no tiene web)
    julia --startup-file=no -e 'import TOML; print(get(get(TOML.parsefile(ARGS[1]), "web", Dict()), "url", ""))' "$PADRE/$1/libro.toml"
}

orden="${1:-}"; shift || true
case "$orden" in
lista)
    for l in $CODICES; do
        echo "===== $l"
        julia --startup-file=no --project=Julia/Servidor herramientas/nuevo_libro/actualizar_sistema.jl "../$l" 2>&1 | tail -25
    done ;;
aplicar)
    msg="${1:?falta el mensaje del commit}"
    for l in $CODICES; do
        echo "===== $l"
        if [ -n "$(git -C "$PADRE/$l" status --porcelain)" ]; then
            echo "  SALTADO: tiene cambios sin guardar (se deja para más tarde)"; git -C "$PADRE/$l" status --short | head -5; continue
        fi
        out="$(julia --startup-file=no --project=Julia/Servidor herramientas/nuevo_libro/actualizar_sistema.jl "../$l" --aplicar 2>&1)"
        echo "$out" | tail -8
        if ! echo "$out" | grep -q "^Hecho:"; then echo "  SIN COMMIT: no dice «Hecho»"; continue; fi
        if echo "$out" | grep -q "conflictos"; then echo "  SIN COMMIT: hay conflictos (*.sistema-nuevo): resolverlos a mano"; continue; fi
        if [ -z "$(git -C "$PADRE/$l" status --porcelain)" ]; then echo "  (nada que guardar)"; continue; fi
        git -C "$PADRE/$l" add -A && git -C "$PADRE/$l" commit -q -m "$msg"
        # (push solo si tiene remoto: un códice puede vivir aún solo en el ordenador)
        [ -n "$(git -C "$PADRE/$l" remote)" ] && git -C "$PADRE/$l" push -q 2>&1 | tail -2
        echo "  commit $(git -C "$PADRE/$l" log --oneline -1)"
    done ;;
publicar)
    for l in ${@:-$CODICES}; do
        w="$(web_de "$l")"
        if [ -z "$w" ]; then echo "===== $l: sin web, no se publica"; continue; fi
        if [ -z "$(git -C "$PADRE/$l" remote)" ]; then echo "===== $l: sin repositorio remoto, no se publica"; continue; fi
        # (un códice cuya web va en el portal, codicarium.eu —el tutorial inglés—, lo publica la acción «Portal» de
        #  este repositorio: se lanza una vez, al final, en vez de GitHub Pages en su repositorio)
        case "$w" in https://codicarium.eu/*) echo "===== $l ($w): la publica la acción del portal"; portal=1; continue ;; esac
        echo "===== $l ($w)"
        (cd "$PADRE/$l" && julia --startup-file=no --project=Julia/Servidor herramientas/publicacion/github_pages.jl 2>&1 | tail -4)
    done
    if [ -n "${portal:-}" ]; then gh workflow run portal.yml --ref main && echo "  acción «Portal» lanzada (tarda unos 4 minutos)"; fi ;;
comprobar)
    texto="${1:?falta el texto}"; ruta="${2:?falta la ruta, p. ej. md/tema.js}"; shift 2
    for l in ${@:-$CODICES}; do
        w="$(web_de "$l")"; [ -z "$w" ] && continue; [ -z "$(git -C "$PADRE/$l" remote)" ] && continue
        for i in $(seq 1 20); do curl -s "$w$ruta" | grep -qF "$texto" && break; sleep 15; done
        if curl -s "$w$ruta" | grep -qF "$texto"; then echo "$l: publicada"; else echo "$l: AÚN NO sirve el cambio ($w$ruta)"; fi
    done ;;
*)
    sed -n 2,12p "$0"; exit 1 ;;
esac
