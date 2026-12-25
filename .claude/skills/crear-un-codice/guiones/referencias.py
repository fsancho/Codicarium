"""referencias.py <salida.json> <dois.json>: los datos de unas referencias, de Crossref, por su DOI. Mirar en la salida que
título, autores y año son los que se querían citar: un DOI equivocado también existe."""
import json,urllib.request as u,urllib.parse as q,concurrent.futures as c,sys,time
D=json.load(open(sys.argv[2],encoding='utf-8'))      # {"id": "DOI"}
def g(kv):
    k,d=kv
    for i in range(5):
        try:
            r=u.Request('https://api.crossref.org/works/'+q.quote(d,safe=''),headers={'User-Agent':'codex-refs/1.0'})
            m=json.load(u.urlopen(r,timeout=40))['message'];break
        except Exception as e:
            err=e; time.sleep(2+3*i)
    else: return k,None,str(err)
    e={'id':k,'type':m['type'],'author':[{x:a[x] for x in('family','given') if x in a} for a in m.get('author',[])],'title':(m['title'] or [''])[0],'container-title':(m.get('container-title') or [''])[0],'volume':m.get('volume',''),'issue':m.get('issue',''),'page':m.get('page',''),'publisher':m.get('publisher',''),'issued':{'date-parts':[[m['issued']['date-parts'][0][0]]]},'DOI':d}
    return k,{a:b for a,b in e.items() if b not in('',[])},''
R={}
with c.ThreadPoolExecutor(3) as ex:
    for k,e,err in ex.map(g,D.items()):
        if e: R[k]=e;print(k,[a.get('family') for a in e.get('author',[])],e['title'][:80],'|',e.get('container-title','')[:45],e['issued']['date-parts'][0][0])
        else: print('FALLA',k,err)
json.dump(R,open(sys.argv[1],'w',encoding='utf-8'),ensure_ascii=False,indent=1)
