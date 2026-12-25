#!/bin/bash
# preguntas.sh <códice> <trabajo> registrar|pedir-juez|juez ["quién juzga"]: las preguntas de todos los capítulos, cuatro a la vez.
#   registrar    los cuadernos de <trabajo>/cuad (preguntas.py), y devuelve a cada pregunta sus conceptos si se han perdido
#   pedir-juez   un cuaderno sin soluciones por capítulo, en <trabajo>/juez, para un agente que NO vea las respuestas
#   juez         lo que ha contestado (<trabajo>/juez/<unidad>.resp.md)
D=$1; export W=$2 QUIEN="$4"; K=$(cd "$(dirname "$0")/../../../.." && pwd); export CODICE_LLM_CONFIG=$(cygpath -m "$K/pruebas/sin_modelo.toml")
cd "$D" || exit 1; export AU="julia --startup-file=no --project=. herramientas/asistente/autoevaluacion.jl"
case $3 in
registrar) ls $W/cuad/*.md | xargs -P 4 -I{} bash -c 'c=$(basename {} .md); $AU --capitulo=${c,,} --respuestas={} --modelo=claude-opus-5-6 > $W/cuad/$c.log 2>&1; echo "$c: $(tail -1 $W/cuad/$c.log)"'
  python -X utf8 - "$(cygpath -m "$W")" <<'P'
import json,glob,re,sys
W={}
for f in glob.glob(sys.argv[1]+'/cuad/*.md'):
    for m in re.finditer(r'CONCEPTOS: (.*)\nENUNCIADO:\n(.*)\n',open(f,encoding='utf-8').read()): W[m[2].strip()]=[c.strip() for c in m[1].split(',')]
for f in glob.glob('herramientas/asistente/preguntas/*.json'):
    raw=open(f,encoding='utf-8').read(); d=json.loads(raw); n=0
    def r(o):
        global n
        if isinstance(o,dict):
            if 'enunciado' in o:
                if not o['conceptos'] and o['enunciado'].strip() in W: o['conceptos']=W[o['enunciado'].strip()]; n+=1
            else: [r(v) for v in o.values()]
        elif isinstance(o,list): [r(v) for v in o]
    r(d)
    if n: open(f,'w',encoding='utf-8',newline='\n').write(json.dumps(d,ensure_ascii=False,indent=len(re.search(r'\n( +)"',raw)[1]))+'\n'); print(f,'conceptos devueltos a',n)
P
  ;;
pedir-juez) mkdir -p $W/juez; ls $W/cuad/*.md | xargs -P 4 -I{} bash -c 'c=$(basename {} .md); $AU --capitulo=${c,,} --pedir-juez=$W/juez/${c,,}.md 2>&1 | tail -1' ;;
juez) ls $W/juez/*.resp.md | xargs -P 4 -I{} bash -c 'u=$(basename {} .resp.md); echo "$u: $($AU --capitulo=$u --respuestas-juez={} --juez="$QUIEN" 2>&1 | tail -1)"' ;;
esac
