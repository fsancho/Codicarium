# bandeja.py ver | aceptar <tipo> [clave…]: la bandeja «Para revisar» del panel PROPIO, en el 8217 (nunca el del autor, 8200).
# Solo si el autor ha delegado la revisión de este códice. Tipos: referencia, resumen, pregunta.
import json,sys,urllib.request as u,re,collections
B='http://127.0.0.1:8217'
K=re.search(r"const CLAVE = '([^']+)'",u.urlopen(B+'/').read().decode())[1]
def api(r,c=None):
    q=u.Request(B+'/api/'+r,json.dumps(c).encode() if c else None,{'X-Panel-Clave':K,'Content-Type':'application/json'})
    return json.loads(u.urlopen(q,timeout=300).read())
e=api('bandeja')['elementos']; print(collections.Counter(x['tipo'] for x in e))
if sys.argv[1]=='ver':
    for x in e:
        if x['tipo'] not in('resumen','pregunta'): print(json.dumps(x,ensure_ascii=False)[:700])
else:
    n=0
    for x in e:
        if x['tipo']==sys.argv[2] and (len(sys.argv)<4 or x['clave'] in sys.argv[3:]):
            r=api('bandeja',{'tipo':x['tipo'],'clave':x['clave'],'accion':'revisado'}); n+=1
            if r.get('ok') is False or 'error' in r: print(x['clave'],str(r)[:200])
    print('aceptados',n)
