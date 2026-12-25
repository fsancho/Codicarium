"""capitulos.py <códice> <trabajo>: pone en su sitio lo de los capítulos que YA existen: el índice (Temas/indice.json), las
piezas propias en [web] scripts de libro.toml y las referencias citadas. Se puede repetir cuando se quiera.

Lee en <trabajo>:
  plan.json         {"piezas": ["mesa.js"], "partes": [{"titulo": …, "capitulos": [{"carpeta", "titulo", "descripcion", "pieza"?, "letra"?, "numerado"?}]}]}
  refs_nuevas.json  las referencias ya comprobadas (referencias.py), por su id
  notas.json        {"id": "por qué se cita"}
"""
import glob, json, os, re, sys
D, W = sys.argv[1], sys.argv[2]
leer = lambda f: json.load(open(f, encoding='utf-8'))
def escribir(f, s): open(f, 'w', encoding='utf-8', newline='\n').write(s)
P = leer(W + '/plan.json'); hay = lambda c: os.path.exists(f'{D}/Temas/{c}/index.html')
d = leer(D + '/Temas/indice.json'); d['partes'] = []
for p in P['partes']:
    cs = [{**{k: c[k] for k in ('carpeta', 'titulo', 'descripcion')}, 'numerado': c.get('numerado', True), **({'letra': c['letra']} if 'letra' in c else {})} for c in p['capitulos'] if hay(c['carpeta'])]
    if cs: d['partes'].append({**{k: v for k, v in p.items() if k != 'capitulos'}, 'capitulos': cs})
escribir(D + '/Temas/indice.json', json.dumps(d, ensure_ascii=False, indent=1) + '\n')
js = [f'md/libro/piezas/{x}' for x in P.get('piezas', [])] + [f'md/libro/piezas/{c["pieza"]}.js' for p in P['partes'] for c in p['capitulos'] if c.get('pieza')]
js = [x for x in js if os.path.exists(f'{D}/{x}')]
s = open(D + '/libro.toml', encoding='utf-8').read(); s = re.sub(r'(?m)^scripts = \[.*\]$', lambda _: 'scripts = ' + json.dumps(js), s, count=1); escribir(D + '/libro.toml', s)
N, notas = leer(W + '/refs_nuevas.json'), leer(W + '/notas.json'); R = leer(D + '/Bibliografia/referencias.json'); tengo = {r['id'] for r in R['referencias']}
t = ''.join(open(f, encoding='utf-8').read() for f in glob.glob(D + '/Temas/*/index.html'))
for k in sorted({x for m in re.findall(r'[\[{;]\s*@([\w-]+)', t) for x in [m]} | {x.strip() for m in re.findall(r'data-lecturas="([^"]*)"', t) for x in m.split(',') if x.strip()}):
    if k in tengo: continue
    if k not in N: print('!! referencia sin datos:', k); continue
    R['referencias'].append({'acceso': 'pago', **N[k], 'nota': notas.get(k, ''), 'revisado': False}); print('referencia nueva:', k, '' if k in notas else '(sin nota)')
R['referencias'].sort(key=lambda r: r['id']); escribir(D + '/Bibliografia/referencias.json', json.dumps(R, ensure_ascii=False, indent=1) + '\n')
