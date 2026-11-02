using TestItemRunner

@testmodule PythonServiceFixtures begin
    using PythonServices
    import JSON
    export generate_service, service_document, service_python, run_python

    service_document() = JSON.parsefile(joinpath(@__DIR__, "openapi.json"))
    generate_service(dir; kwargs...) = python_service(service_document(), dir;
        package="ps_service", copyright="2026 Test Holder",
        openapi_url="/openapi", docs_url="/docs", kwargs...)

    include(joinpath(@__DIR__, "python_helpers.jl"))

end
