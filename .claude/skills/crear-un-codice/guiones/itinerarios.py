"""itinerarios.py <fichero>   (desde la raíz de Codicarium): de un texto a portal/itinerarios/<id>.toml, en los dos idiomas.
  @id|orden
  T título|title      D descripción|description      P para quién|for whom      R qué hay que saber|what to know
  #X título de la parada|title    (X, la letra del códice: ver B)
  Q por qué se para aquí|why      C concepto;concepto     S Carpeta#ancla;…     M lo que se da por sabido     O otra vez
"""
import sys,json
B={'A':'Algoritmos y complejidad','T':'Teoría de la Computabilidad','L':'Lógica Informática','P':'Probabilidad con simulación','I':'Inteligencia Artificial en Julia','F':'Fractales y Procesos Iterados','N':'NetLogo','C':'Introducción a la Inferencia Causal','D':'Sistemas dinámicos y caos','S':'Información y criptografía'}   # (un códice nuevo, aquí)
q=lambda s:json.dumps(s,ensure_ascii=False); ls=lambda s:'['+', '.join(q(x) for x in s.split(';'))+']'
F={};cur=None
for l in open(sys.argv[1],encoding='utf-8'):
    l=l.rstrip('\n')
    if not l: continue
    if l[0]=='@': i,o=l[1:].split('|');cur=F[i]={'orden':o,'p':[]};continue
    if l[0]=='#': a,b=l[3:].split('|');cur['p'].append({'c':B[l[1]],'T':(a,b)});continue
    k,v=l[0],l[2:]; (cur['p'][-1] if cur['p'] else cur)[k]=tuple(v.split('|')) if k in'TDPRQ' else v
for i,d in F.items():
    for x in [d['T'],d['D'],d['P'],d['R']]+[p['Q'] for p in d['p']]: assert len(x)==2,x
    o=f"# portal/itinerarios/{i}.toml — un itinerario entre códices (pestaña Itinera). Qué es cada dato, en\n# portal/motor/itinerarios.jl. Para comprobarlo: julia --project=Julia/Servidor portal/motor/generar.jl --itinerarios\n"
    for n,s in(('titulo','T'),('descripcion','D'),('para','P'),('trae','R')): o+=f"{n} = {q(d[s][0])}\n"
    o+=f"orden = {d['orden']}\n[en]\n"
    for n,s in(('titulo','T'),('descripcion','D'),('para','P'),('trae','R')): o+=f"{n} = {q(d[s][1])}\n"
    for p in d['p']:
        o+=f"\n[[parada]]\ncodice = {q(p['c'])}\ntitulo = {q(p['T'][0])}\nporque = {q(p['Q'][0])}\n"
        for n,s in(('conceptos','C'),('secciones','S'),('otra_vez','O'),('recordar','M')):
            if s=='C' and s in p and 'O' in p: o+=f"conceptos = {ls(p['C']+';'+p['O'])}\n"
            elif s in p: o+=f"{n} = {ls(p[s])}\n"
        o+=f"en = {{titulo = {q(p['T'][1])}, porque = {q(p['Q'][1])}}}\n"
    open(f'portal/itinerarios/{i}.toml','w',encoding='utf-8',newline='\n').write(o)
