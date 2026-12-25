#!/bin/bash
# paginas.sh <códice> <trabajo>: todas las páginas en Chrome (tres a la vez): avisos, lo que no se ha resuelto, lo que no cabe y los
# enlaces rotos (pagina.js), y qué ha marcado el glosario (glosario.js: leerlo entero, por si alguna palabra no tiene ese sentido).
D=$1; W=$2; A=$(cd "$(dirname "$0")" && pwd); K=$(cd "$A/../../../.." && pwd); P=${PUERTO:-8231}
export A K P W; mkdir -p $W/pag; node "$(cygpath -m "$A/servir.mjs")" "$(cygpath -m "$D")" $P >/dev/null 2>&1 & SP=$!; cd "$K"
ver() { for q in pagina glosario; do node pruebas/navegador.mjs "http://127.0.0.1:$P/Temas/$1/index.html" "@$(cygpath -m $A)/$q.js" --espera=2500 > $W/pag/$1.$q 2>&1; done; }
export -f ver; ls -d "$D"/Temas/*/ | xargs -n1 basename | xargs -P 3 -I{} bash -c 'ver {}'; kill $SP
python -X utf8 - "$(cygpath -m "$W")" <<'P'
import sys,glob,json,os
for f in sorted(glob.glob(sys.argv[1]+'/pag/*.pagina')):
    t=open(f,encoding='utf8').read()
    try: d=json.loads(t[t.index('{'):t.rindex('}')+1]); print(os.path.basename(f)[:-7],{k:v for k,v in d.items() if v and k not in('piezas','alto')} or 'bien','  ¡ERRORES!' if 'ERRORES' in t else '')
    except Exception: print(f,t[-300:])
for f in sorted(glob.glob(sys.argv[1]+'/pag/*.glosario')): print('##',os.path.basename(f)[:-9]); print('\n'.join(l[:170] for l in open(f,encoding='utf8') if '→' in l))
P
