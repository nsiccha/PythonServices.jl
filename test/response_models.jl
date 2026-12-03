using TestItemRunner

@testitem "Model responses preserve wire values inside containers" setup=[PythonServiceFixtures, SchemaFidelityFixtures] tags=[:unit] begin
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        item = Dict("type" => "object", "properties" => Dict(
            "dict" => Dict("type" => "string"), "optional" => Dict("type" => "string")),
            "required" => ["dict"], "additionalProperties" => Dict("type" => "integer"))
        value = Dict("dict" => "value", "extra" => 2)
        check_schema(python, Dict("type" => "array", "items" => item),
            Any[[value]], Any[[Dict("dict" => "value", "optional" => nothing)]])
        check_schema(python, Dict("type" => "object", "additionalProperties" => item),
            Any[Dict("entry" => value)], Any[Dict("entry" => Dict("dict" => "value", "extra" => []))])
    end
end

@testitem "Returning a model instance still validates the declared response" setup=[PythonServiceFixtures, SchemaFidelityFixtures] tags=[:unit] begin
    using PythonServices
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        schema = Dict("type" => "object", "properties" => Dict("value" => Dict("type" => "string")),
            "required" => ["value"], "additionalProperties" => false)
        dir = mktempdir()
        python_service(schema_document(schema), dir; package="schema_service", copyright="2026 Test")
        write(joinpath(dir, "tests", "test_model_response.py"), raw"""
            from fastapi.testclient import TestClient
            from schema_service.app import create_app
            from schema_service.backend import Backend


            class Invalid(Backend):
                def echo(self, *, request):
                    # Assignment is not validated by these generated models.
                    # Returning one must still pass through response validation.
                    request.value = []
                    return request


            def test_invalid_model_response_is_a_server_error():
                client = TestClient(create_app(Invalid()),
                                    raise_server_exceptions=False)
                response = client.post("/echo", json={"value": "valid request"})
                assert response.status_code == 500, response.text
            """)
        result = run_python(python, dir, "-m", "pytest", "-q", "-p", "no:cacheprovider", "tests")
        @test result.ok
        result.ok || println(result.output)
    end
end
