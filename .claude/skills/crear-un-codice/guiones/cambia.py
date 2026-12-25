"""cambia.py <fichero> <cambios.txt>: sustituciones exactas; cada una, «<<<\nviejo\n===\nnuevo\n>>>»; avisa si alguna no casa una sola vez."""
import sys,re
f=sys.argv[1]; t=open(f,encoding='utf-8',newline='').read()
for a,b in re.findall(r'<<<\n(.*?)\n===\n(.*?)\n?>>>',sys.stdin.buffer.read().decode('utf-8') if len(sys.argv)<3 else open(sys.argv[2],encoding='utf-8').read(),re.S):
    n=t.count(a)
    if n!=1: print('!!',n,'veces:',a[:90])
    else: t=t.replace(a,b)
open(f,'w',encoding='utf-8',newline='').write(t)
