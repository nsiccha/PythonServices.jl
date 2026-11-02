using TestItemRunner

@testitem "OpenAPI inputs stay intact and retain their metadata" setup=[PythonServiceFixtures, PythonModelFixtures] begin
    using PythonServices
    import JSON

    document = service_document()
    document["info"]["version"] = "2.3.4"
    document["components"]["securitySchemes"] = Dict("token" => Dict("type" => "http", "scheme" => "bearer"))
    document["x-source"] = ["external", "OpenAPI"]
    before = deepcopy(document)
    dir = mktempdir()
    python_service(document, dir; package="external_api", copyright="2026 Test Holder",
                   models=demo_models(), openapi_url="/openapi", docs_url="/docs")
    @test document == before
    shipped = JSON.parsefile(joinpath(dir, "external_api", "openapi.json"))
    @test shipped["info"] == before["info"]
    @test shipped["x-source"] == before["x-source"]
    @test shipped["components"]["securitySchemes"] == before["components"]["securitySchemes"]
    @test haskey(shipped["paths"], "/models/stanm/fit")
    @test occursin("version = \"2.3.4\"", read(joinpath(dir, "pyproject.toml"), String))

    # Named tuples, as produced by HTMXObjects, need no dependency on it.
    minimal = (openapi="3.1.0", info=(title="Standalone", version="1.0.0"), paths=Dict())
    dir = mktempdir()
    python_service(minimal, dir; package="minimal", copyright="2026 Test Holder")
    @test isempty(JSON.parsefile(joinpath(dir, "minimal", "openapi.json"))["paths"])
    @test !haskey(minimal, :components)
    python_service(minimal, mktempdir(); package="model_api", copyright="2026 Test Holder", models=demo_models())
    @test isempty(minimal.paths)
    symbol_document = Dict(:openapi => "3.1.0", :info => minimal.info, :paths => (;))
    python_service(symbol_document, mktempdir(); package="symbols", copyright="2026 Test Holder")
    @test symbol_document[:paths] == (;)

    # A real operation at a documentation default keeps its endpoint.
    document = service_document()
    document["paths"]["/docs"] = pop!(document["paths"], "/tree")
    dir = mktempdir()
    python_service(document, dir; package="collision", copyright="2026 Test Holder")
    app = read(joinpath(dir, "collision", "app.py"), String)
    @test occursin("DOCS_URL = None", app)
    @test occursin("operation_id=\"tree\"", app)
end

@testitem "Standalone generated service runs without HTMXObjects" setup=[PythonServiceFixtures] begin
    using PythonServices
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to Python with the test requirements installed"
    else
        dir = mktempdir()
        generate_service(dir)
        for args in (("-m", "pycodestyle", "ps_service", "tests"),
                     ("-m", "pytest", "-q", "-p", "no:cacheprovider", "tests"))
            result = run_python(python, dir, args...)
            @test result.ok
            result.ok || println(result.output)
        end
    end
end
