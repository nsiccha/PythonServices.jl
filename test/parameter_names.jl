using TestItemRunner

@testitem "Request names cannot shadow generated Python bindings" setup=[PythonServiceFixtures] tags=[:unit] begin
    using PythonServices
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to Python with the test requirements installed"
    else
        for (wire, first, second) in (
            ("self", "self_", "self__2"),
            ("backend", "backend_", "backend__2"),
            ("unimplemented", "unimplemented_", "unimplemented__2"),
            ("_backend_response", "backend_response", "backend_response_"),
        )
            # The suffixed wire name is also present. Normalizing or escaping
            # the name must preserve both values independently.
            names = [wire, wire * "_"]
            schema = Dict("type" => "string")
            response = Dict("200" => Dict("description" => "Echoed values", "content" =>
                Dict("application/json" => Dict("schema" =>
                    Dict("type" => "array", "items" => schema)))))
            parameters(location) = [Dict("name" => n, "in" => location,
                "required" => true, "schema" => schema) for n in names]
            document = Dict("openapi" => "3.1.0", "info" => Dict("title" => "Names", "version" => "1.0.0"),
                "paths" => Dict(
                    "/query" => Dict("get" => Dict("operationId" => "query", "parameters" => parameters("query"),
                        "responses" => response)),
                    "/path/{" * names[1] * "}/{" * names[2] * "}" =>
                        Dict("get" => Dict("operationId" => "path", "parameters" => parameters("path"),
                            "responses" => response)),
                    "/form" => Dict("post" => Dict("operationId" => "form", "responses" => response,
                        "requestBody" => Dict("required" => true, "content" =>
                            Dict("application/x-www-form-urlencoded" => Dict("schema" =>
                                Dict("type" => "object", "properties" => Dict(n => schema for n in names),
                                    "required" => names))))))))
            before = deepcopy(document)
            dir = mktempdir()
            python_service(document, dir; package="names_service", copyright="2026 Test Holder")
            @test document == before
            write(joinpath(dir, "tests", "test_names.py"), """
                import inspect

                import pytest
                from fastapi.testclient import TestClient

                from names_service.app import create_app
                from names_service.backend import Backend, CallerFault

                WIRE = "$wire"
                FIRST = "$first"
                SECOND = "$second"


                class EchoBackend(Backend):
                    def query(self, **values):
                        if values[FIRST] == "fault":
                            raise CallerFault(409, "caller fault")
                        return [values[FIRST], values[SECOND]]

                    path = query
                    form = query


                def send(client, operation, first="one"):
                    values = {WIRE: first, WIRE + "_": "two"}
                    if operation == "query":
                        return client.get("/query", params=values)
                    if operation == "path":
                        return client.get(f"/path/{first}/two")
                    return client.post("/form", data=values)


                @pytest.mark.parametrize("operation", ["query", "path", "form"])
                def test_signature_and_aliases(operation):
                    method = getattr(Backend, operation)
                    parameters = inspect.signature(method).parameters
                    assert list(parameters) == ["self", FIRST, SECOND]
                    assert parameters[FIRST].kind is inspect.Parameter.KEYWORD_ONLY
                    response = send(TestClient(create_app(EchoBackend())), operation)
                    assert response.status_code == 200, response.text
                    assert response.json() == ["one", "two"]


                @pytest.mark.parametrize("operation", ["query", "path", "form"])
                def test_default_backend_still_answers_501(operation):
                    response = send(TestClient(create_app(Backend())), operation)
                    assert response.status_code == 501, response.text
                    assert "does not implement" in response.json()["detail"]


                def test_errors_keep_their_contract():
                    client = TestClient(create_app(EchoBackend()))
                    response = send(client, "query", "fault")
                    assert response.status_code == 409
                    assert response.json() == {"detail": "caller fault"}
                    assert client.get("/query").status_code == 422
                """)
            result = run_python(python, dir, "-m", "pytest", "-q", "-p", "no:cacheprovider", "tests")
            @test result.ok
            result.ok || println("wire=$wire\n", result.output)
            style = run_python(python, dir, "-m", "pycodestyle", "names_service")
            @test style.ok
            style.ok || println(style.output)
        end
    end
end

@testitem "Model names cannot hide generated runtime modules or interfaces" tags=[:unit] begin
    using PythonServices
    import PythonServices: _PyModel, _PyModelVar
    # Descriptors only: this test never loads or evaluates a numerical runtime.
    model = _PyModel("stan", Pair{String,String}[], _PyModelVar[], _PyModelVar[],
        0, _PyModelVar[], _PyModelVar[], false, nothing)
    document = Dict("openapi" => "3.1.0", "info" => Dict("title" => "Names", "version" => "1"),
        "paths" => Dict())
    for name in ("all", "__init__", "__dict__", "__main__", "stan_model", "jax_model")
        dir = mktempdir()
        @test_throws r"model name .* conflicts with the generated" python_service(document, dir;
            package="names_service", copyright="Test", models=Dict(name => model))
        @test isempty(readdir(dir))
    end
    dir = mktempdir()
    python_service(document, dir; package="names_service", copyright="Test",
        models=Dict("stan_models" => model))
    @test isfile(joinpath(dir, "names_service", "runtime", "stan_models", "__init__.py"))
end

@testitem "Operation and field names preserve generated helpers and schema references" setup=[PythonServiceFixtures] tags=[:unit] begin
    using PythonServices
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        ids = ["document", "load_backend", "dict", "models", "__init__", "Widget",
               "NotImplementedError", "OPENAPI_URL", "DOCS_URL", "_response_value"]
        string_schema = Dict("type" => "string")
        properties = Dict{String,Any}(name => string_schema for name in
            ["Field", "Field_", "ConfigDict", "date", "str", "int", "model_dump"])
        properties["Widget"] = Dict("\$ref" => "#/components/schemas/Widget")
        properties["z_number"] = Dict("type" => "integer", "default" => 1)
        response = Dict("200" => Dict("description" => "Success", "content" =>
            Dict("application/json" => Dict("schema" =>
                Dict("\$ref" => "#/components/schemas/Collision")))))
        paths = Dict("/" * string(i) => Dict("get" =>
            Dict("operationId" => id, "responses" => response)) for (i, id) in enumerate(ids))
        document = Dict("openapi" => "3.1.0", "info" => Dict("title" => "Names", "version" => "1.0.0"),
            "paths" => paths, "components" => Dict("schemas" => Dict(
                "Collision" => Dict("type" => "object", "properties" => properties, "additionalProperties" => false),
                "Widget" => Dict("type" => "object", "properties" => Dict("value" => string_schema),
                    "required" => ["value"], "additionalProperties" => false))))
        dir = mktempdir()
        python_service(document, dir; package="names_service", copyright="2026 Test")
        write(joinpath(dir, "tests", "test_helpers.py"), """
            import pytest
            from fastapi.routing import APIRoute
            from fastapi.testclient import TestClient
            from names_service.app import create_app
            from names_service.backend import Backend
            from names_service.models import Collision

            PAYLOAD = {
                "Field": "one", "Field_": "two", "ConfigDict": "config",
                "date": "today", "str": "string", "int": "integer",
                "model_dump": "method", "Widget": {"value": "nested"},
                "z_number": 7,
            }
            ROUTES = [r for r in create_app().routes if isinstance(r, APIRoute)]


            class Echo(Backend):
                pass


            for route in ROUTES:
                setattr(Echo, route.name, lambda self: PAYLOAD.copy())


            def test_field_aliases_and_named_reference():
                parsed = Collision.model_validate(PAYLOAD)
                assert parsed.model_dump(by_alias=True) == PAYLOAD
                assert Collision.model_validate({}).model_dump(
                    by_alias=True, exclude_unset=True) == {}


            @pytest.mark.parametrize("route", ROUTES)
            def test_helpers_survive_and_each_route_dispatches(route):
                client = TestClient(create_app(Echo()))
                result = client.get(route.path)
                assert result.status_code == 200, result.text
                assert result.json() == PAYLOAD
                assert TestClient(create_app()).get(route.path).status_code == 501
                assert route.operation_id in $(PythonServices._py_value(ids))
            """)
        result = run_python(python, dir, "-m", "pytest", "-q", "-p", "no:cacheprovider", "tests")
        @test result.ok
        result.ok || println(result.output)
        style = run_python(python, dir, "-m", "pycodestyle", "names_service")
        @test style.ok
        style.ok || println(style.output)
    end
end
