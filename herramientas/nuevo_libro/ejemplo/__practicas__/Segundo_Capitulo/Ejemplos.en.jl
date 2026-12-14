#=
Ejemplos.jl — exercise script for the chapter «Means» (example book)

HOW TO USE IT IN VS CODE
  Each block that starts with «##» is a CELL: put the cursor in it and press Shift+Enter to run it.
=#

## Load the library (relative path from this folder)
include("{{ruta_librerias}}/Ejemplo.jl")

## The mean of the first n numbers is (n + 1) / 2
n = 10
mean(1:n), (n + 1) / 2

## A case where the mean misleads: a very large value drags it along
mean([1, 2, 3, 100])
