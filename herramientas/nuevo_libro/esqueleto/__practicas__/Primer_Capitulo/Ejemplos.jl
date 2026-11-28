#=
Ejemplos.jl — prácticas del primer capítulo (ejemplo)

CÓMO USARLO EN VS CODE
  Cada bloque que empieza con «##» es una CELDA: ponte en ella y pulsa Mayús+Intro para ejecutarla.
=#

## Cargar la librería (ruta relativa desde esta carpeta)
include("{{ruta_librerias}}/Ejemplo.jl")

## Probarla
suma_hasta(10)

## Comprobar el resultado con la fórmula
n = 100
suma_hasta(n) == n * (n + 1) ÷ 2
