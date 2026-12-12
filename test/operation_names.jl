using TestItemRunner

@testitem "Operation names dispatch through passed and environment-loaded backends" setup=[PythonServiceFixtures] tags=[:unit] begin
    using PythonServices
    import JSON
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        # dict is a working baseline control, not a previously broken operation.
        # Helper/field collisions also have direct coverage in parameter_names;
        # these cases exercise the distinct environment loader and class/object
        # targets, plus independent dispatch of normalized duplicate names.
        groups = [
            ["dict"], ["document"], ["load_backend"],
            ["a-b", "a_b", "a b", "a_b_2", "class", "class_", "1 operation"],
            ["models", "__init__", "__getattribute__", "__class__"],
            ["_backend_response", "_RESPONSES", "_RESPONSE_ADAPTERS"],
        ]
        for ids in groups
            @testset "$ids" begin
                response = Dict("200" => Dict("description" => "Operation identity", "content" =>
                    Dict("application/json" => Dict("schema" => Dict("type" => "string")))))
                document = Dict("openapi" => "3.1.0", "info" => Dict("title" => "Operation names", "version" => "1.0.0"),
                    "paths" => Dict("/op/" * string(i) => Dict("get" =>
                        Dict("operationId" => id, "responses" => response)) for (i, id) in enumerate(ids)))
                before = deepcopy(document)
                mktempdir() do dir
                    python_service(document, dir; package="operation_service", copyright="2026 Test")
                    @test document == before
                    write(joinpath(dir, "ids.json"), JSON.json(ids))
                    write(joinpath(dir, "test_backend.py"), raw"""
                        from fastapi.routing import APIRoute
                        from operation_service.app import create_app
                        from operation_service.backend import Backend

                        ROUTES = [route for route in create_app(Backend()).routes
                                  if isinstance(route, APIRoute)]


                        class Echo(Backend):
                            pass


                        def answer(operation_id):
                            def method(self):
                                return operation_id
                            return method


                        for route in ROUTES:
                            setattr(Echo, route.name, answer(route.operation_id))

                        instance = Echo()
                        """)
                    write(joinpath(dir, "tests", "test_names.py"), raw"""
                        import json
                        from pathlib import Path

                        import pytest
                        from fastapi.testclient import TestClient
                        from operation_service.app import create_app
                        from operation_service.backend import Backend
                        from test_backend import Echo, ROUTES

                        IDS = json.loads(Path("ids.json").read_text())


                        def test_normalization_keeps_every_operation_distinct():
                            assert len({route.name for route in ROUTES}) == len(IDS)
                            assert {route.operation_id for route in ROUTES} == set(IDS)
                            for route in ROUTES:
                                assert callable(getattr(Backend, route.name))
                            assert Backend.__init__ is object.__init__
                            assert Backend.__getattribute__ is object.__getattribute__


                        @pytest.mark.parametrize("mode", ["passed", "class", "instance"])
                        def test_backend_selection_preserves_dispatch(monkeypatch, mode):
                            monkeypatch.delenv("OPERATION_SERVICE_BACKEND", raising=False)
                            if mode == "passed":
                                # An explicit backend wins over an invalid env target.
                                monkeypatch.setenv("OPERATION_SERVICE_BACKEND", "missing:no")
                                app = create_app(Echo())
                            else:
                                target = "Echo" if mode == "class" else "instance"
                                monkeypatch.setenv("OPERATION_SERVICE_BACKEND",
                                                   "test_backend:" + target)
                                app = create_app()
                            client = TestClient(app)
                            for route in ROUTES:
                                result = client.get(route.path)
                                assert result.status_code == 200, result.text
                                assert result.json() == route.operation_id
                            shipped = client.get("/openapi.json").json()
                            actual = {op["operationId"]
                                      for item in shipped["paths"].values()
                                      for op in item.values()}
                            assert actual == set(IDS)


                        def test_default_backend_remains_usable(monkeypatch):
                            monkeypatch.delenv("OPERATION_SERVICE_BACKEND", raising=False)
                            for backend in [None, Backend()]:
                                client = TestClient(create_app(backend))
                                for route in ROUTES:
                                    result = client.get(route.path)
                                    assert result.status_code == 501, result.text
                        """)
                    result = run_python(python, dir, "-m", "pytest", "-q", "-p", "no:cacheprovider", "tests";
                        env=["OPERATION_SERVICE_BACKEND" => ""])
                    @test result.ok
                    result.ok || println(result.output)
                end
            end
        end
    end
end

@testitem "Model attributes and normalized field names retain their wire aliases" setup=[PythonServiceFixtures, SchemaFidelityFixtures] tags=[:unit] begin
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        # These are inherited model attributes and field normalization cases;
        # emitted module/helper bindings are covered in parameter_names.jl.
        names = ["dict", "copy", "schema", "model_fields", "_private", "a-b", "a_b"]
        schema = Dict("type" => "object", "properties" =>
            Dict(name => Dict("type" => "string") for name in names),
            "required" => names, "additionalProperties" => false)
        value = Dict(name => string(i) for (i, name) in enumerate(names))
        check_schema(python, schema, Any[value], Any[Dict()])
    end
end

@testitem "Component class normalization preserves distinct schemas and imported symbols" setup=[PythonServiceFixtures, SchemaFidelityFixtures] tags=[:unit] begin
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        names = ["a-b", "a_b", "AB", "BaseModel", "RootModel", "Field", "Backend", "Models", "123",
                 "BackendResponse", "TypeAdapter", "ValidationError", "dataclass"]
        components = Dict(name => Dict("type" => "object", "properties" =>
            Dict("value_" * string(i) => Dict("type" => "string")),
            "required" => ["value_" * string(i)], "additionalProperties" => false)
            for (i, name) in enumerate(names))
        properties = Dict("part_" * string(i) => Dict("\$ref" => "#/components/schemas/" * name)
            for (i, name) in enumerate(names))
        schema = Dict("type" => "object", "properties" => properties,
            "required" => collect(keys(properties)), "additionalProperties" => false)
        value = Dict("part_" * string(i) => Dict("value_" * string(i) => name) for (i, name) in enumerate(names))
        swapped = deepcopy(value)
        swapped["part_1"], swapped["part_2"] = swapped["part_2"], swapped["part_1"]
        check_schema(python, schema, Any[value], Any[swapped]; components)
    end
end
