"""
ejemplos.py — prácticas del capítulo «Librerías y prácticas», en Python

CÓMO USARLO EN VS CODE
  Abre la carpeta del paquete entera (Archivo → Abrir carpeta), con la extensión de Python instalada.
  Cada bloque que empieza con «# %%» es una CELDA: ponte en ella y pulsa Mayús+Intro para ejecutarla.
"""

# %% Cargar la librería (su carpeta, relativa a esta)
import sys
sys.path.insert(0, "../../Librerias")
import ejemplo

# %% La suma de los primeros números, uno a uno
ejemplo.suma_hasta(10)

# %% Comprobar el resultado con la fórmula n(n+1)/2
n = 100
assert ejemplo.suma_hasta(n) == n * (n + 1) // 2

# %% La media de los n primeros números es (n + 1) / 2
n = 10
print(ejemplo.media(range(1, n + 1)), (n + 1) / 2)
