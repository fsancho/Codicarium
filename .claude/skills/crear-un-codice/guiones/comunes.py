"""comunes.py <trabajo> [registro.json]   (desde la raíz de Codicarium): de <trabajo>/comunes.txt a comunes.toml, la lista que lee
portal/motor/conceptos_comunes.jl. Avisa de lo que no existe y de las parejas encontradas que faltan por decidir. Formato:
  @Título del códice nuevo | su carpeta
  m|r|n slug XX unidad.concepto por qué, en pocas palabras     (m, el mismo; r, relacionado; n, no; XX, el otro códice: ver L)
"""
import json,sys
S=sys.argv[1]; cab,T=open(S+'/comunes.txt',encoding='utf8').read().split('\n',1); P,CARP=[x.strip() for x in cab[1:].split('|')]
L=dict(IA='Inteligencia Artificial en Julia',LI='Lógica Informática',FY='Fractales y Procesos Iterados',NL='NetLogo',IC='Introducción a la Inferencia Causal',TC='Teoría de la Computabilidad',PC='Probabilidad con simulación',AL='Algoritmos y complejidad',SD='Sistemas dinámicos y caos',IY='Información y criptografía')
full={c['id'].split('.')[1]:c['id'] for c in json.load(open('../'+CARP+'/Mapa/conceptos.json',encoding='utf8'))['conceptos']}
D={}
for l in T.strip().split('\n'):
    d,a,k,i,*q=l.split(' ',4); 
    D[(full[a],L[k],i)]=({'m':'mismo','r':'relacionado','n':'no'}[d],q[0] if q else '')
R=dict(IA='InteligenciaArtificial',LI='LogicaInformatica',FY='FYPI',NL='NetLogo',IC='IntroInferenciaCausal',TC='TeoriaDeLaComputabilidad',PC='ProbabilidadConSimulacion',AL='AlgoritmosYComplejidad',SD='SistemasDinamicosYCaos',IY='InformacionYCriptografia')
ids={L[k]:{c['id'] for c in json.load(open('../'+R[k]+'/Mapa/conceptos.json',encoding='utf8'))['conceptos']} for k in L}
for a,l,i in D:
    if i not in ids[l]: print('!! no existe',l,i)
d=json.load(open('portal/conceptos_comunes.json' if len(sys.argv)<3 else sys.argv[2],encoding='utf8'))['coincidencias']
for x in d:
    a,b=x['a'],x['b']
    if P in(a['libro'],b['libro']):
        p,t=(a,b) if a['libro']==P else (b,a)
        if (p['id'],t['libro'],t['id']) not in D: print('!! sin decidir',p['id'],t['libro'],t['id'])
q=lambda s: json.dumps(s,ensure_ascii=False); o='[[libro]]\nficha = "'+json.load(open('../'+CARP+'/libro.json',encoding='utf8'))['web'].rstrip('/')+'/libro.json"\n\n'
for (a,l,i),(dec,pq) in D.items(): o+=f'[[pareja]]\na = [{q(P)}, "{a}"]\nb = [{q(l)}, "{i}"]\ndecision = "{dec}"\npor_que = {q(pq)}\n\n'
open(S+'/comunes.toml','w',encoding='utf8').write(o)
import collections; print(len(D),collections.Counter(v[0] for v in D.values()))
