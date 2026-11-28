#=
Ejemplos.jl — prácticas del capítulo «Medias» (libro de ejemplo)

CÓMO USARLO EN VS CODE
  Cada bloque que empieza con «##» es una CELDA: ponte en ella y pulsa Mayús+Intro para ejecutarla.
=#

## Cargar la librería (ruta relativa desde esta carpeta)
include("{{ruta_librerias}}/Ejemplo.jl")

## La media de los n primeros números es (n + 1) / 2
n = 10
media(1:n), (n + 1) / 2

## Un caso en que la media engaña: un valor muy grande la arrastra
media([1, 2, 3, 100])
