#!/bin/bash
# cierre.sh <códice> <trabajo> <capítulo> [otro…]: tras escribir uno o varios capítulos (mejor dos cada vez), los registra y
# los comprueba: índice y referencias, resultados de los bloques y ejercicios, prácticas, choques de nombres, lo desfasado y
# cada página en Chrome. Lo común se hace UNA vez (dos a la vez se pisarían); lo de cada capítulo, en paralelo.
# Con SIN_DIA=1, sin poner al día lo demás (es lo más lento: basta con hacerlo en la última tanda).
# Con SOLO_PAGINA=1, solo las páginas (para un retoque de una pieza o de un texto).
# Deja en <trabajo>/<capítulo>.png cada página entera en columnas, para MIRARLA.
D=$1; W=$2; shift 2; P=${PUERTO:-8232}; A=$(cd "$(dirname "$0")" && pwd); K=$(cd "$A/../../../.." && pwd)
export CODICE_LLM_CONFIG=$(cygpath -m "$K/pruebas/sin_modelo.toml") GKSwstype=100
cd "$D" || exit 1; python -X utf8 "$A/capitulos.py" . "$W" || exit 1
T=$W/tmp; mkdir -p $T; J="timeout 280 julia --startup-file=no"
if [ -z "$SOLO_PAGINA" ]; then
  # (las piezas y las citas nuevas no llegan a la página hasta aplicar la configuración y rehacer referencias.js)
  ($J --project=Julia/Servidor herramientas/configuracion/aplicar.jl > $T/aplicar 2>&1; $J --project=Julia/Servidor herramientas/bibliografia/actualizar_bibliografia.jl > $T/citas 2>&1) & Q=$!
  ($J --project=. herramientas/comprobar/choques.jl > $T/choques 2>&1) & Q="$Q $!"
  # (los resultados, en una sola orden: dos a la vez se quitarían el fichero de la ayuda del código)
  (timeout 500 julia --startup-file=no --project=. Julia/Servidor/guardar_resultados.jl $(printf 'Temas/%s/index.html ' "$@") > $T/resultados 2>&1) & Q="$Q $!"
  for C in "$@"; do
    (for f in Julia/Practicas/$C/*.jl; do [ -f "$f" ] && { $J --project=. "$f" > $T/$C.p 2>&1; echo "práctica: $?" >> $T/$C.p; }; done) & Q="$Q $!"
  done
  wait $Q; grep -A3 -E 'rror|FALLA|no pasa|NO pasa|excede|lento|la solución' $T/resultados | grep -v '^--'; grep -A6 -E 'ERRORES \([1-9]|AVISOS \([1-9]' $T/choques; grep -E 'rror' $T/aplicar $T/citas
fi
node "$(cygpath -m "$A/servir.mjs")" "$(cygpath -m "$PWD")" $P > /dev/null 2>&1 & SP=$!
cd "$K"
una() {
  local C=$1 M=$(cygpath -m $T) U=http://127.0.0.1:$P/Temas/$1/index.html
  node pruebas/navegador.mjs $U "@$(cygpath -m "$A/pagina.js")" --espera=4000 --tira=$M/$C > $T/$C.pag 2>&1
  python - "$M/$C" "$(cygpath -m $W)/$C.png" <<'E2'
import sys
from PIL import Image
im = [Image.open(f'{sys.argv[1]}_{k}.png').convert('RGB').crop((240, 0, 1010, 3200)) for k in range(5)]
h = 1500; w = int(im[0].width * h / im[0].height); M = Image.new('RGB', (w * 5, h), 'white')
for i, x in enumerate(im): M.paste(x.resize((w, h), Image.LANCZOS), (i * w, 0))
M.save(sys.argv[2])
E2
}
k=0; Q=; for C in "$@"; do una $C & Q="$Q $!"; k=$((k+1)); [ $((k % 2)) = 0 ] && { wait $Q; Q=; }; done; [ -n "$Q" ] && wait $Q; kill $SP; cd "$D"
if [ -z "$SOLO_PAGINA$SIN_DIA" ]; then $J --project=Julia/Servidor herramientas/panel/poner_al_dia.jl > $T/dia 2>&1; grep -E 'ERRORES \([1-9]|Hecho|rror:' $T/dia; fi
for C in "$@"; do
  echo "######## $C"
  [ -z "$SOLO_PAGINA" ] && { python -X utf8 "$A/salidas.py" . $C | grep -v 'generic function\|^$'; [ -f $T/$C.p ] && { echo "--- práctica"; tail -30 $T/$C.p; }; }
  grep -v '": \[\],\|: 0,' $T/$C.pag
done
