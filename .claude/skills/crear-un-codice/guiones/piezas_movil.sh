#!/bin/bash
# piezas_movil.sh <códice> <trabajo>: todas las piezas a 400 px de ancho, en un montaje (<trabajo>/mov/_todas.png), para MIRARLO.
D=$1; W=$2; K=$(cd "$(dirname "$0")/../../../.." && pwd)
node "$(cygpath -m $K/.claude/skills/crear-un-codice/guiones/servir.mjs)" "$(cygpath -m $D)" 8231 >/dev/null 2>&1 & SP=$!
cd $K; mkdir -p $W/mov; k=0
for C in $(cd $D/Temas; grep -l '^:::pieza' */index.html | cut -d/ -f1); do
 node pruebas/navegador.mjs http://127.0.0.1:8231/Temas/$C/index.html "(()=>{const p=[...document.querySelectorAll('.pieza-grafo-info')][0];const b=p&&p.closest('.pieza,.grafo-pieza')||p?.parentElement;b.id='LAPIEZA';return {ancho:innerWidth,cuerpo:document.documentElement.scrollWidth}})()" --ancho=400 --alto=900 --espera=3500 --foto=$(cygpath -m $W/mov)/$C.png --elemento='#LAPIEZA' > $W/mov/$C.txt 2>&1 &
 k=$((k+1)); [ $((k%3)) = 0 ] && wait $(jobs -p | grep -v "^$SP$")
done; wait $(jobs -p | grep -v "^$SP$"); kill $SP
grep -h -A3 "cuerpo\|ERRORES\|AVISO" $W/mov/*.txt | sort | uniq -c
python - "$(cygpath -m $W/mov)" <<'P'
import sys,glob
from PIL import Image,ImageDraw
F=sorted(glob.glob(sys.argv[1]+'/[A-Z]*.png'));I=[Image.open(f).convert('RGB') for f in F]
w=max(i.width for i in I);h=max(i.height for i in I);n=6;M=Image.new('RGB',(n*(w+8),((len(I)+n-1)//n)*(h+20)),'white');d=ImageDraw.Draw(M)
for k,(f,i) in enumerate(zip(F,I)):
    x,y=(k%n)*(w+8),(k//n)*(h+20);M.paste(i,(x,y+14));d.text((x,y),f.replace('\\','/').split('/')[-1],fill='red')
M.save(sys.argv[1]+'/_todas.png');print(M.size)
P
