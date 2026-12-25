"""salidas.py <códice> <capítulo>: lo que imprime cada bloque, para contrastarlo con el texto que lo comenta."""
import json, re, sys
t = open(f'{sys.argv[1]}/Temas/{sys.argv[2]}/index.salidas.js', encoding='utf-8').read()
d = json.loads(t[t.index('{', t.index('=')):t.rindex('}') + 1])
def ver(o, n=0):
    if isinstance(o, dict):
        s = {k: v for k, v in o.items() if k in ('texto', 'salida', 'valor', 'error', 'stdout') and isinstance(v, str) and v.strip()}
        for k, v in s.items(): print(f'[{k}]', re.sub(r'<svg.*?</svg>', '<FIGURA>', v, flags=re.S)[:1500])
        for k, v in o.items():
            if k not in s: ver(v, n + 1)
    elif isinstance(o, list):
        for x in o: ver(x, n + 1)
if isinstance(d, dict): 
    for k, v in d.items():
        print(f'--- {k}'[:60]); ver(v)
