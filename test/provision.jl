# A separate environment for all three optional package extensions.
# Keep checkouts outside this repository so TestItemRunner cannot scan them.
using Pkg

length(ARGS) == 1 || error("Usage: julia test/provision.jl /path/to/test-env")
environment = abspath(only(ARGS))
checkout_root = joinpath(environment, "checkouts")
mkpath(checkout_root)
# Published maintained lines, checked 2026-12-02. Refresh the complete closure
# together; these revisions record a reproducible update, not a version freeze.
sources = [
    ("HTMXObjects.jl", "09a8640b9dd0dddedf9bd99b3bbd1a43e6ff89a2"), # devibe
    ("HTMX.jl", "4b0605eacd7596c50bfc4349690e2503c9fa5189"), # dev; OrderedCollections 2
    ("DynamicObjects.jl", "1d4418c3e7b18074001fee8396797301dc3faa5c"), # pre-inference
    ("OutputSignatures.jl", "f971381f760e91986b3a728a719341e7e7761f55"),
    ("Treebars.jl", "99497076ee5ab0adbc97b0447f380ccffe681540"), # main
    ("ReactiveKernels.jl", "e507cb3542f4f04ace880926a24c82cb17e10a9d"), # main
    ("MutatingFunctions.jl", "78b9162896f1ad5cb88e7600cd99540cb2926a8f"), # main
    ("StanBlocks.jl", "0b3c9b43c977add3e7de779fd3ca230f61432938"), # devibe
]
specs = [PackageSpec(path=dirname(@__DIR__))]
for (repository, revision) in sources
    path = joinpath(checkout_root, repository)
    run(`git init --quiet $path`)
    run(`git -C $path fetch --quiet --depth=1 https://github.com/nsiccha/$repository $revision`)
    run(`git -C $path checkout --quiet --detach FETCH_HEAD`)
    push!(specs, PackageSpec(path=path))
end
for package in ("ReactiveKernelsDistributionKernels", "ReactiveKernelsPPL")
    push!(specs, PackageSpec(path=joinpath(checkout_root, "ReactiveKernels.jl", "packages", package)))
end
Pkg.activate(environment)
Pkg.develop(specs)
Pkg.add(["Test", "TestItemRunner", "JSON", "Dates"])
# Pkg honors JULIA_PKG_PRECOMPILE_AUTO=0 for dependency-only preparation.
Pkg.instantiate()
