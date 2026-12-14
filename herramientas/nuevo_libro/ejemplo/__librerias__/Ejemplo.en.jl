#============================================================================

Ejemplo.jl — the library of the example book

The book's libraries live in this folder and are loaded with `include` (from
a page, with no path; from an exercise script, with the relative path):

    include("Ejemplo.jl")
    suma_hasta(10)
    mean([2.0, 4.0, 9.0])

Each function has its docstring: the first indented line is the signature. The
pages' tooltip help comes from there (task «Regenerate the tooltip help index»).

============================================================================#

"""
    suma_hasta(n) -> Int

The sum of the first `n` natural numbers, adding them one by one (and not with
the formula n(n+1)/2: this way the algorithm is visible).
"""
function suma_hasta(n)
    total = 0
    for i in 1:n
        total += i
    end
    return total
end

"""
    mean(xs) -> Float64

The arithmetic mean of the numbers `xs`: their sum divided by how many there are.
"""
function mean(xs)
    total = 0.0
    for x in xs
        total += x
    end
    return total / length(xs)
end
