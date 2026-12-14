#=
Ejemplos.jl — exercise script for the first chapter (example)

HOW TO USE IT IN VS CODE
  Each block that starts with «##» is a CELL: put the cursor in it and press Shift+Enter to run it.
=#

## Load the library (relative path from this folder)
include("{{ruta_librerias}}/Ejemplo.jl")

## Try it
suma_hasta(10)

## Check the result against the formula
n = 100
suma_hasta(n) == n * (n + 1) ÷ 2
