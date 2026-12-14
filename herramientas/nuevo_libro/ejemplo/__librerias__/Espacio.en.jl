#=
Espacio.jl — three-dimensional computations for the chapter «Julia and JavaScript together» of the example codex.

Julia COMPUTES (a trajectory, a surface) and does not draw: the block shares the result with
`share(name, value)` and a JavaScript block draws it with three.js on a live canvas.
=#

"""
    rk4(f, x0, h, steps) -> Matrix{Float64}

Integrates the differential equation `x' = f(x)` from the point `x0` with the fourth-order Runge-Kutta method and
step `h`. Returns the trajectory: a matrix with one ROW per instant (the first one, `x0`) and one column per
coordinate. `f` receives a point (a vector) and returns its derivative.
"""
function rk4(f, x0, h, steps)
    x = collect(float.(x0))
    trajectory = zeros(steps + 1, length(x))
    trajectory[1, :] = x
    for k in 1:steps
        # the four slopes: at the start, twice in the middle and at the end of the step
        k1 = f(x)
        k2 = f(x .+ (h / 2) .* k1)
        k3 = f(x .+ (h / 2) .* k2)
        k4 = f(x .+ h .* k3)
        # the step, with their weighted average
        x = x .+ (h / 6) .* (k1 .+ 2 .* k2 .+ 2 .* k3 .+ k4)
        trajectory[k + 1, :] = x
    end
    return trajectory
end

"""
    lorenz(; σ = 10, ρ = 28, β = 8/3, start = (1.0, 1.0, 1.0), h = 0.01, steps = 8000) -> Matrix{Float64}

The trajectory of the Lorenz system from `start`: `x' = σ(y − x)`, `y' = x(ρ − z) − y`, `z' = xy − βz`. With
Lorenz's values (σ = 10, ρ = 28, β = 8/3), a strange attractor: the trajectory loops around two points without ever
repeating itself. One row per instant: `[x y z]`.
"""
function lorenz(; σ = 10, ρ = 28, β = 8 / 3, start = (1.0, 1.0, 1.0), h = 0.01, steps = 8000)
    field(p) = [σ * (p[2] - p[1]), p[1] * (ρ - p[3]) - p[2], p[1] * p[2] - β * p[3]]
    return rk4(field, start, h, steps)
end

"""
    grid(f, xs, ys) -> NamedTuple

The values `z = f(x, y)` on the grid `xs × ys`: `(x = xs, y = ys, z = Z)`, with `Z[i, j] = f(xs[j], ys[i])`
(one row for each `y`).
"""
grid(f, xs, ys) = (x = collect(xs), y = collect(ys), z = [f(x, y) for y in ys, x in xs])

"""
    fit_polynomial(points, degree) -> Vector{Float64}

The coefficients `[a₀, a₁, …, a_degree]` of the polynomial `a₀ + a₁x + … + a_degree xᵈᵉᵍʳᵉᵉ` that best fits the
`points` (an n×2 matrix, one row `[x y]` per point) by LEAST SQUARES: the row of each point in `A` is
`[1 x x² … xᵈᵉᵍʳᵉᵉ]`, and we look for the `a` that makes `A a` as close as possible to `y`. It is the solution of the
NORMAL EQUATIONS, `(AᵀA) a = Aᵀy`; a tiny `λ` on the diagonal keeps them solvable even with fewer points than
coefficients, or with points sharing the same `x` (then, of all the solutions, one with small coefficients).
"""
function fit_polynomial(points::AbstractMatrix, degree::Integer; λ = 1e-9)
    x, y = points[:, 1], points[:, 2]
    A = [xi^k for xi in x, k in 0:degree]
    regularization = [i == j ? λ : 0.0 for i in 0:degree, j in 0:degree]
    return (A' * A + regularization) \ (A' * y)
end
