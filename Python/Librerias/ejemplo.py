"""
ejemplo.py — la librería de Python del libro de ejemplo

La versión en Python de Ejemplo.jl. Las librerías de Python del libro están en
esta carpeta ([codigo.python] librerias de libro.toml) y se cargan con import,
desde una página o desde una práctica:

    import ejemplo
    ejemplo.suma_hasta(10)
    ejemplo.media([2.0, 4.0, 9.0])

Cada función lleva su docstring: de ahí sale la ayuda emergente de las páginas
(tarea «Regenerar el índice de la ayuda emergente»). Si su primera línea es la
firma, la ayuda la muestra como tal; si no, la toma de la definición.
"""


def suma_hasta(n):
    """
    suma_hasta(n) -> int

    La suma de los `n` primeros números naturales, sumándolos uno a uno (y no
    con la fórmula n(n+1)/2: así se ve el algoritmo).
    """
    total = 0
    for i in range(1, n + 1):
        total += i
    return total


def media(xs):
    """La media aritmética de los números `xs`: su suma dividida entre cuántos hay."""
    total = 0.0
    for x in xs:
        total += x
    return total / len(xs)
