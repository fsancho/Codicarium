"""resumenes.py <trabajo>: junta <trabajo>/res.txt («slug: resumen», de 50 a 150 palabras, uno por línea) con el cuaderno
<trabajo>/res.md (resumenes.jl … --pedir) y deja en res2.md el cuaderno contestado, para resumenes.jl … --respuestas."""
import re,sys
S=sys.argv[1]; R={}
for l in open(S+'/res.txt',encoding='utf-8'):
    if l.strip(): k,v=l.rstrip('\n').split(': ',1); R[k]=v; n=len(v.split()); (50<=n<=150) or print('largo',k,n)
t=open(S+'/res.md',encoding='utf-8').read()
bl=re.split(r'(?m)^(?=HUELLA: )',t); usados=set()
for i,b in enumerate(bl[1:],1):
    ids=re.findall(r'(?m)^  (\d+)\. .*?\(\w+\.(\w+)\):',b.split('TEXTO DE LA')[0])
    r='\n'.join(f'=== RESUMEN {n} ===\n{R[k]}\n' for n,k in ids); usados|={k for _,k in ids}
    j=b.rindex('RESPUESTA:')+len('RESPUESTA:'); bl[i]=b[:j]+'\n'+r+b[j:]
open(S+'/res2.md','w',encoding='utf-8').write(''.join(bl)); print('sobran',set(R)-usados)
