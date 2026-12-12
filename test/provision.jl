# A separate test environment; --core omits the optional package extensions.
# Keep checkouts outside this repository so TestItemRunner cannot scan them.
using Pkg

length(ARGS) in (1, 2) && (length(ARGS) == 1 || ARGS[2] == "--core") ||
    error("Usage: julia test/provision.jl /path/to/test-env [--core]")
integrations = length(ARGS) == 1
environment = abspath(first(ARGS))
checkout_root = joinpath(environment, "checkouts")
mkpath(checkout_root)
# Published maintained lines, checked 2026-12-02. Refresh the complete closure
# together; these revisions record a reproducible update, not a version freeze.
sources = [
    # Current 1.4.0 with the published Julia 1.10/1.11 compatibility extension.
    ("PrecompileTools.jl", "e1198b45970f68eb507df5088696ce49684c7eff"), # dogfood
]
integrations && append!(sources, [
    ("HTMXObjects.jl", "09a8640b9dd0dddedf9bd99b3bbd1a43e6ff89a2"), # devibe
    ("HTMX.jl", "4b0605eacd7596c50bfc4349690e2503c9fa5189"), # dev; OrderedCollections 2
    ("DynamicObjects.jl", "1d4418c3e7b18074001fee8396797301dc3faa5c"), # pre-inference
    ("OutputSignatures.jl", "f971381f760e91986b3a728a719341e7e7761f55"),
    ("Treebars.jl", "ca6bc934c109ce6329a39cbaff99ec6e434e92ea"), # main; OrderedCollections 2
    ("ReactiveKernels.jl", "e507cb3542f4f04ace880926a24c82cb17e10a9d"), # main
    ("MutatingFunctions.jl", "78b9162896f1ad5cb88e7600cd99540cb2926a8f"), # main
    ("StanBlocks.jl", "424e474104683df21a99f0fb50aebfc8e70a4ce7"), # devibe; stanblocks-interface/2
])
specs = [PackageSpec(path=dirname(@__DIR__))]
for (repository, revision) in sources
    path = joinpath(checkout_root, repository)
    run(`git init --quiet $path`)
    run(`git -C $path fetch --quiet --depth=1 https://github.com/nsiccha/$repository $revision`)
    run(`git -C $path checkout --quiet --detach FETCH_HEAD`)
    push!(specs, PackageSpec(path=path))
end
if integrations
    for package in ("ReactiveKernelsDistributionKernels", "ReactiveKernelsPPL")
        push!(specs, PackageSpec(path=joinpath(checkout_root, "ReactiveKernels.jl", "packages", package)))
    end
end
Pkg.activate(environment)
withenv("JULIA_PKG_PRECOMPILE_AUTO" => "0") do
    Pkg.develop(specs)
    Pkg.add(["Test", "TestItemRunner", "JSON", "Dates", "TOML", "SHA"])
    # Reused environments must refresh indirect registered dependencies too.
    # The developed checkouts retain the exact source revisions above.
    Pkg.update(; mode=Pkg.PKGMODE_MANIFEST)
end
# Pkg honors JULIA_PKG_PRECOMPILE_AUTO=0 for dependency-only preparation.
Pkg.instantiate()
