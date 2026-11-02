# A separate environment for all three optional package extensions.
# Keep checkouts outside this repository so TestItemRunner cannot scan them.
using Pkg

length(ARGS) == 1 || error("Usage: julia test/provision.jl /path/to/test-env")
environment = abspath(only(ARGS))
checkout_root = joinpath(environment, "checkouts")
mkpath(checkout_root)
sources = [
    ("HTMXObjects.jl", "d2a86956a221035c4f1b9ac629836e90ae77a2b5"),
    ("HTMX.jl", "0b8dc2f94e879bf31237bd28e751cf2ebc8d95f6"),
    ("DynamicObjects.jl", "bc23860cd85ee06ca39bc862c14b6ca9b0a55f08"),
    ("OutputSignatures.jl", "f971381f760e91986b3a728a719341e7e7761f55"),
    ("Treebars.jl", "a5a4907cab983362753d47bef3323926eb0d010c"),
    ("ReactiveKernels.jl", "435b918891cf8d2f40883ac2e568d1381ce7cc21"),
    ("StanBlocks.jl", "1ff04cf33e3508b28332e79d4894d9ab85d200f7"),
]
specs = [PackageSpec(path=dirname(@__DIR__))]
for (repository, revision) in sources
    path = joinpath(checkout_root, repository)
    run(`git clone --quiet https://github.com/nsiccha/$repository $path`)
    run(`git -C $path checkout --quiet $revision`)
    push!(specs, PackageSpec(path=path))
end
for package in ("ReactiveKernelsDistributionKernels", "ReactiveKernelsPPL")
    push!(specs, PackageSpec(path=joinpath(checkout_root, "ReactiveKernels.jl", "packages", package)))
end
Pkg.activate(environment)
Pkg.develop(specs)
Pkg.add(["Test", "TestItemRunner", "JSON", "Dates"])
Pkg.precompile()
