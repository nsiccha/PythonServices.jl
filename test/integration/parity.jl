using TestItemRunner

@testitem "App-type and document inputs generate the same service" setup=[HTMXServiceFixtures] tags=[:htmx] begin
    import HTMXObjects, PythonServices, JSON
    olddir, newdir = mktempdir(), mktempdir()
    kwargs = (; package="ps_service", copyright="2026 Test Holder", title="PS service", version="1.2.0")
    document = HTMXObjects.openapi(PSApp; title=kwargs.title, version=kwargs.version)
    old = PythonServices.python_service(document, olddir; package=kwargs.package,
        copyright=kwargs.copyright, openapi_url="/openapi", docs_url="/docs")
    new = PythonServices.python_service(PSApp, newdir; kwargs...)
    @test sort(relpath.(old, olddir)) == sort(relpath.(new, newdir))
    for file in old
        relative = relpath(file, olddir)
        previous, moved = read(file, String), read(joinpath(newdir, relative), String)
        if endswith(file, ".json")
            @test JSON.parse(previous) == JSON.parse(moved)
        else
            @test previous == moved
        end
    end
end
