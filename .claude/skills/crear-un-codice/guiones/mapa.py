"""mapa.py <trabajo> [--escribe]   (desde la carpeta del códice, con Mapa/secciones.json al día)
El mapa de conceptos, escrito a mano en <trabajo>/mapa.txt, a Mapa/conceptos.json. Sin --escribe, solo comprueba. Formato:
  @Carpeta_del_Capitulo
  slug | Nombre | tipo | comienzo del título de su sección | alias; alias | funcion, funcion | descripción en una frase
  > slug_del_requisito : por qué hace falta        (> slug* : … si solo es recomendable)
  ~ [Capitulo§]sección : qué hace allí             (otra sección donde aparece)
"""
import json,sys,re
from urllib.parse import unquote
S=sys.argv[1]
sec=json.load(open('Mapa/secciones.json',encoding='utf-8')); sec=sec.get('secciones',sec)
import glob
lib={}
for f in glob.glob('Julia/Librerias/*.jl'):
    for m in re.finditer(r'^(?:function )?([\w]+!?)\(',open(f,encoding='utf-8').read(),re.M):
        if m[1]!='include': lib.setdefault(m[1],f.replace('\\','/'))
orden=[u['pagina'].split('/')[0] for u in json.load(open('Mapa/conceptos.json',encoding='utf-8'))['unidades']]
def busca(cap,frag):
    r=[s for s in sec[cap+'/index.html'] if s.get('nivel',9)>1 and s['titulo'].replace('¿','').replace('…','').replace('**','').startswith(frag)]
    if len(r)!=1: print('!! sección',cap,frag,[x['titulo'] for x in r]); return None
    return {'unidad':cap.lower(),'seccion':r[0]['titulo'],'ancla':r[0]['ancla']}
C=[];cap=None
for l in open(S+'/mapa.txt',encoding='utf-8'):
    l=l.rstrip()
    if not l: continue
    if l[0]=='@': cap=l[1:]; continue
    if l[0]=='>':
        a,b=l[2:].split(' : ',1); f='recomendable' if a.endswith('*') else 'necesario'
        C[-1]['requisitos'].append({'fuerza':f,'id':a.rstrip('*'),'por_que':b}); continue
    if l[0]=='~':
        a,b=l[2:].rsplit(' : ',1); k,s=a.split('§') if '§' in a else (cap,a)
        d=busca(k,s)
        if d: d['rol']=b; C[-1]['aparece_en'].append(d)
        continue
    p=[x.strip() for x in l.split(' | ')] if l.count(' | ')==6 else [x.strip() for x in l.split('|')]
    if len(p)!=7: print('!! campos',len(p),l[:80]); continue
    slug,n,t,s,al,co,de=p
    cods=[]
    for c in filter(None,(x.strip() for x in co.split(','))):
        if c not in lib: print('!! función',c)
        else: cods.append(f'{lib[c]}: {c}')
    C.append({'id':slug,'nombre':n,'tipo':t,'unidad':cap.lower(),'descripcion':de,'alias':[x.strip() for x in al.split(';') if x.strip()],'codigo':cods,'definido_en':busca(cap,s),'aparece_en':[],'requisitos':[],'_c':cap})
ids={}
for c in C:
    if c['id'] in ids: print('!! repetido',c['id'])
    ids[c['id']]=c
pos={c['id']:(orden.index(c['_c']),i) for i,c in enumerate(C)}
for c in C:
    for r in c['requisitos']:
        if r['id'] not in ids: print('!! req',c['id'],r['id']); continue
        if pos[r['id']][0]>pos[c['id']][0]: print('!! adelante',c['id'],r['id'])
full={k:v['unidad']+'.'+k for k,v in ids.items()}
usados={r['id'] for c in C for r in c['requisitos']}
for c in C:
    c['id']=full[c['id']]; c.pop('_c')
    for r in c['requisitos']: r['id']=full.get(r['id'],r['id'])
d=json.load(open('Mapa/conceptos.json',encoding='utf-8')); d['conceptos']=C
if '--escribe' in sys.argv:
    b=json.dumps(d,ensure_ascii=False,indent=1).replace('\n','\r\n'); open('Mapa/conceptos.json','wb').write(b.encode('utf-8'))
print(len(C),'conceptos',sum(len(c['requisitos']) for c in C),'requisitos',len(usados),'son requisito de otro')
