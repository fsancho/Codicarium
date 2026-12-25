"""recordar.py <fichero de itinerarios.py> <avisos>: pone al día las líneas M (lo que se da por sabido) con los avisos de
`generar.jl --itinerarios`: quita las que sobran y añade lo que hace falta y no se ha leído. Lo demás se arregla a mano."""
import re, sys
L = open(sys.argv[1], encoding='utf8').read().split('\n'); av = open(sys.argv[2], encoding='utf8').read()
def parada(i, n):
    a = next(k for k, l in enumerate(L) if l.startswith('@' + i + '|')); k = a
    while n: k += 1; n -= L[k].startswith('#')
    f = k + 1
    while f < len(L) and L[f] and L[f][0] not in '#@': f += 1
    return k, f
for i, n, que in re.findall(r'itinerarios/([\w-]+)\.toml, parada (\d+) \([^)]*?»\): (.*)', av):
    k, f = parada(i, int(n)); m = next((j for j in range(k, f) if L[j].startswith('M ')), None)
    ids = L[m][2:].split(';') if m else []
    if 'sobra' in que and 'recordar' in que: ids.remove(re.search(r'recordar` (\S+)', que)[1])
    elif 'hace falta' in que: ids += [x for x in re.findall(r'\((\w+\.\w+)\)', que) if x not in ids]
    else: print('a mano:', i, n, que); continue
    if m: L[m:m + 1] = ['M ' + ';'.join(ids)] if ids else []
    elif ids: L.insert(f, 'M ' + ';'.join(ids))
open(sys.argv[1], 'w', encoding='utf8', newline='\n').write('\n'.join(L))
