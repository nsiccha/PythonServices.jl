using TestItemRunner

@testitem "JAX fit initializes from the request's prepared layout" tags=[:unit] begin
    using PythonServices
    python = something(Sys.which("python3"), Sys.which("python"))
    mktempdir() do dir
        runtime = joinpath(dir, "jax_model.py")
        write(runtime, PythonServices._PY_JAX_RUNTIME)
        script = joinpath(@__DIR__, "support", "jax_dynamic_layout.py")
        @test success(`$python $script $runtime`)
    end
end
