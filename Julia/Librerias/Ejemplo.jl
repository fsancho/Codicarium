#============================================================================

Ejemplo.jl — la librería del libro de ejemplo

Las librerías del libro están en esta carpeta y se cargan con `include` (desde
una página, sin ruta; desde una práctica, con la ruta relativa):

    include("Ejemplo.jl")
    suma_hasta(10)
    media([2.0, 4.0, 9.0])

Cada función lleva su docstring: la primera línea sangrada es la firma. De ahí
sale la ayuda emergente de las páginas (tarea «Regenerar el índice de la ayuda
emergente»).

============================================================================#

"""
    suma_hasta(n) -> Int

La suma de los `n` primeros números naturales, sumándolos uno a uno (y no con
la fórmula n(n+1)/2: así se ve el algoritmo).
"""
function suma_hasta(n)
    total = 0
    for i in 1:n
        total += i
    end
    return total
end

"""
    media(xs) -> Float64

La media aritmética de los números `xs`: su suma dividida entre cuántos hay.
"""
function media(xs)
    total = 0.0
    for x in xs
        total += x
    end
    return total / length(xs)
end
