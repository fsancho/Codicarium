#============================================================================

Ejemplo.jl — una librería de ejemplo

Las librerías del libro están en esta carpeta y se cargan con `include` (desde
una página, sin ruta; desde una práctica, con la ruta relativa):

    include("Ejemplo.jl")
    suma_hasta(10)

Cada función lleva su docstring: la primera línea sangrada es la firma. De ahí
sale la ayuda emergente de las páginas (tarea «Generar la ayuda»).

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
