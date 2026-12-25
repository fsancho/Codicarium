"""preguntas.py <trabajo>   (desde la carpeta del códice): de <trabajo>/preg*.txt a un cuaderno por capítulo, cuad/<Capítulo>.md,
para autoevaluacion.jl … --respuestas. Formato:
  @Carpeta_del_Capitulo
  # comienzo del título de una sección (de 150 palabras o más; si es más corta, la pregunta pasa a una vecina, y se dice)
  O|N|C nivel | slug; slug | enunciado          (opciones, numérica, código; nivel: recordar, aplicar, analizar)
  ` una línea de código                          (solo en las de código)
  = la correcta      (en una numérica: valor ~ tolerancia :: expresión de Julia que lo comprueba)
  - una incorrecta // por qué lo es              (tres; el orden lo baraja la herramienta)
  * explicación
"""
import json,re,sys,os
S=sys.argv[1]; os.makedirs(S+'/cuad',exist_ok=True)
sec=json.load(open('Mapa/secciones.json',encoding='utf-8')); sec=sec.get('secciones',sec)
full={c['id'].split('.')[1]:c['id'] for c in json.load(open('Mapa/conceptos.json',encoding='utf-8'))['conceptos']}
Q={};cap=None
import glob
for l in '\n'.join(open(f,encoding='utf-8').read() for f in sorted(glob.glob(S+'/preg*.txt'))).split('\n'):
    if not l.strip(): continue
    m,r=l[0],l[1:].strip() if l[0]!='`' else l[2:]
    if m=='@': cap=r; Q[cap]=[]
    elif m=='#':
        t=[s for s in sec[cap+'/index.html'] if s['titulo'].lstrip('¿').startswith(r)]
        t=[s for s in t if s['nivel']>1]
        t=[s for s in t if s['titulo'].lstrip('¿').rstrip('?')==r] or t
        if len(t)!=1: print('!!',cap,r,len(t)); 
        Q[cap].append([t[0],[]])
    elif m in 'ONC' and re.match(r'(recordar|aplicar|analizar) \|',r):
        n,c,e=[x.strip() for x in r.split(' | ',2)]
        for x in c.split(';'):
            if x.strip() not in full: print('!! concepto',x)
        Q[cap][-1][1].append({'t':m,'n':n,'c':', '.join(full[x.strip()] for x in c.split(';')),'e':e,'cod':[],'mal':[]})
    else:
        q=Q[cap][-1][1][-1]
        if m=='`': q['cod'].append(r)
        elif m=='=': q['ok']=r
        elif m=='-': q['mal'].append(r.split(' // '))
        elif m=='*': q['x']=r
        else: print('!! línea',l[:60])
tot=0
for cap,ss in Q.items():
    el=lambda s: s['nivel']<=4 and len(s['cuerpo'].split())>=150
    dest=[x for x in ss if el(x[0])]
    for i,x in enumerate(ss):
        if not el(x[0]):
            d=next((y for y in ss[i+1:] if el(y[0])),None) or next((y for y in reversed(ss[:i]) if el(y[0])),None)
            print('corta:',cap,x[0]['titulo'],len(x[0]['cuerpo'].split()),'→',d[0]['titulo'] if d else None,[q['t'] for q in x[1]])
            if d: d[1]=d[1]+x[1]
    o=''
    for s,qs in dest:
        o+=f"\n\n##### SECCIÓN {s['ancla']} — «{s['titulo']}»\n\nHUELLA: {s['huella']}\n\nRESPUESTA:\n"
        for i,q in enumerate(qs,1):
            tot+=1
            o+=f"=== PREGUNTA {i} ===\nTIPO: {dict(O='opcion',N='numerica',C='codigo')[q['t']]}\nNIVEL: {q['n']}\nCONCEPTOS: {q['c']}\nENUNCIADO:\n{q['e']}\n"
            if q['t']=='N':
                v,c=q['ok'].split(' :: ',1); v,tol=v.split(' ~ ')
                o+=f"RESPUESTA: {v}\nTOLERANCIA: {tol}\nCOMPROBACION:\n```julia\n{c}\n```\nEXPLICACION:\n{q['x']}\n"
            else:
                if len(q['mal'])!=3: print('!! opciones',q['e'][:50])
                if q['t']=='C': o+="CODIGO:\n```julia\n"+'\n'.join(q['cod'])+"\n```\n"
                o+="OPCIONES:\nA) "+q['ok']+''.join(f"\n{L}) {m[0]}" for L,m in zip('BCD',q['mal']))+"\nCORRECTA: A\nEXPLICACION:\n"+q['x']+"\nERRORES:"+''.join(f"\n{L}) {m[1]}" for L,m in zip('BCD',q['mal']))+"\n"
    open(f'{S}/cuad/{cap}.md','w',encoding='utf-8').write(o)
print(tot,'preguntas',len(Q),'capítulos')
