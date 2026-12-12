#=
Ejemplos.jl — prácticas del capítulo «Librerías y prácticas»

CÓMO USARLO EN VS CODE
  Abre la carpeta del paquete entera (Archivo → Abrir carpeta), para que VS Code use el entorno del códice.
  Cada bloque que empieza con «##» es una CELDA: ponte en ella y pulsa Mayús+Intro para ejecutarla.
=#

## Cargar la librería (ruta relativa desde esta carpeta)
include("../../Librerias/Ejemplo.jl")

## La suma de los primeros números, uno a uno
suma_hasta(10)

## Comprobar el resultado con la fórmula n(n+1)/2
n = 100
suma_hasta(n) == n * (n + 1) ÷ 2

## La media de los n primeros números es (n + 1) / 2
n = 10
media(1:n), (n + 1) / 2

## Un caso en que la media engaña: un valor muy grande la arrastra
#= Compárala con la mediana, cuando la hayas escrito (el ejercicio del capítulo). =#
media([1, 2, 3, 100])
