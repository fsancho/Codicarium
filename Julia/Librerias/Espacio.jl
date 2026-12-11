#=
Espacio.jl — cálculos en tres dimensiones para el capítulo «Julia y JavaScript juntos» del códice de ejemplo.

Julia CALCULA (una trayectoria, una superficie) y no dibuja: el bloque comparte el resultado con
`compartir(nombre, valor)` y un bloque de JavaScript lo dibuja con three.js en un lienzo vivo.
=#

"""
    rk4(f, x0, h, pasos) -> Matrix{Float64}

Integra la ecuación diferencial `x' = f(x)` desde el punto `x0` con el método de Runge-Kutta de orden 4 y paso
`h`. Devuelve la trayectoria: una matriz con una FILA por instante (la primera, `x0`) y una columna por coordenada.
`f` recibe un punto (un vector) y devuelve su derivada.
"""
function rk4(f, x0, h, pasos)
    x = collect(float.(x0))
    trayectoria = zeros(pasos + 1, length(x))
    trayectoria[1, :] = x
    for k in 1:pasos
        # las cuatro pendientes: al principio, dos veces en el medio y al final del paso
        k1 = f(x)
        k2 = f(x .+ (h / 2) .* k1)
        k3 = f(x .+ (h / 2) .* k2)
        k4 = f(x .+ h .* k3)
        # el paso, con su media ponderada
        x = x .+ (h / 6) .* (k1 .+ 2 .* k2 .+ 2 .* k3 .+ k4)
        trayectoria[k + 1, :] = x
    end
    return trayectoria
end

"""
    lorenz(; σ = 10, ρ = 28, β = 8/3, inicio = (1.0, 1.0, 1.0), h = 0.01, pasos = 8000) -> Matrix{Float64}

La trayectoria del sistema de Lorenz desde `inicio`: `x' = σ(y − x)`, `y' = x(ρ − z) − y`, `z' = xy − βz`. Con los
valores de Lorenz (σ = 10, ρ = 28, β = 8/3), un atractor extraño: la trayectoria da vueltas sin repetirse
alrededor de dos puntos. Una fila por instante: `[x y z]`.
"""
function lorenz(; σ = 10, ρ = 28, β = 8 / 3, inicio = (1.0, 1.0, 1.0), h = 0.01, pasos = 8000)
    campo(p) = [σ * (p[2] - p[1]), p[1] * (ρ - p[3]) - p[2], p[1] * p[2] - β * p[3]]
    return rk4(campo, inicio, h, pasos)
end

"""
    malla(f, xs, ys) -> NamedTuple

Los valores `z = f(x, y)` en la rejilla `xs × ys`: `(x = xs, y = ys, z = Z)`, con `Z[i, j] = f(xs[j], ys[i])`
(una fila por cada `y`).
"""
malla(f, xs, ys) = (x = collect(xs), y = collect(ys), z = [f(x, y) for y in ys, x in xs])

"""
    ajustar_polinomio(puntos, grado) -> Vector{Float64}

Los coeficientes `[a₀, a₁, …, a_grado]` del polinomio `a₀ + a₁x + … + a_grado xᵍʳᵃᵈᵒ` que mejor se ajusta a los
`puntos` (una matriz n×2, una fila `[x y]` por punto) por MÍNIMOS CUADRADOS: la fila de cada punto en `A` es
`[1 x x² … xᵍʳᵃᵈᵒ]` y se busca el `a` que hace `A a` lo más parecido posible a `y`. Es la solución de las
ECUACIONES NORMALES, `(AᵀA) a = Aᵀy`; un `λ` diminuto en la diagonal las mantiene resolubles aunque haya menos
puntos que coeficientes, o puntos con la misma `x` (entonces, de todas las soluciones, una de coeficientes pequeños).
"""
function ajustar_polinomio(puntos::AbstractMatrix, grado::Integer; λ = 1e-9)
    x, y = puntos[:, 1], puntos[:, 2]
    A = [xi^k for xi in x, k in 0:grado]
    regularizacion = [i == j ? λ : 0.0 for i in 0:grado, j in 0:grado]
    return (A' * A + regularizacion) \ (A' * y)
end
