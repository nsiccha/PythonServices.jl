using TestItemRunner

@testitem "Multiple success responses select and validate their own schema" setup=[PythonServiceFixtures] tags=[:unit] begin
    using PythonServices
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        response(schema; description="Success") = Dict("description" => description,
            "content" => Dict("application/json" => Dict("schema" => schema)))
        created = Dict("type" => "object", "properties" => Dict(
            "dict" => Dict("type" => "string"), "optional" => Dict("type" => "string")),
            "required" => ["dict"], "additionalProperties" => Dict("type" => "integer"))
        responses = Dict(
            "200" => response(Dict("type" => "string")),
            "201" => response(Dict("\$ref" => "#/components/schemas/Created"); description=repeat("created ", 35)),
            "202" => response(Dict("type" => "array", "items" => Dict("type" => "integer"))),
            "203" => response(Dict("type" => "null")),
            "204" => Dict("description" => "No content"),
            "205" => Dict("description" => "Reset content"),
        )
        operation(id, rs) = Dict("operationId" => id, "responses" => rs)
        document = Dict("openapi" => "3.1.0", "info" => Dict("title" => "Responses", "version" => "1"),
            "components" => Dict("schemas" => Dict("Created" => created)),
            "paths" => Dict(
                "/select" => Dict("get" => operation("select", responses)),
                "/explicit" => Dict("get" => operation("explicit", Dict(k => responses[k] for k in ("201", "202")))),
                "/empty" => Dict("get" => operation("empty", Dict(k => responses[k] for k in ("204", "205")))),
            ))
        before = deepcopy(document)
        dir = mktempdir()
        python_service(document, dir; package="response_service", copyright="2026 Test")
        @test document == before
        write(joinpath(dir, "tests", "test_success.py"), raw"""
            import pytest
            from fastapi.exceptions import ResponseValidationError
            from fastapi.testclient import TestClient
            from response_service.app import create_app
            from response_service.backend import Backend, BackendResponse
            from response_service.models import Created


            class Selected(Backend):
                def __init__(self, value):
                    self.value = value

                def select(self):
                    return self.value

                explicit = select
                empty = select


            def client(value, **kwargs):
                return TestClient(create_app(Selected(value)), **kwargs)


            @pytest.mark.parametrize("status,value,expected", [
                (200, "ok", "ok"),
                (201, {"dict": "created", "extra": 3},
                 {"dict": "created", "extra": 3}),
                (201, Created(**{"dict": "model", "extra": 4}),
                 {"dict": "model", "extra": 4}),
                (202, [1, 2], [1, 2]),
                (203, None, None),
            ])
            def test_selected_status_and_schema(status, value, expected):
                result = client(BackendResponse(status, value)).get("/select")
                assert result.status_code == status
                assert result.json() == expected


            @pytest.mark.parametrize("status", [204, 205])
            @pytest.mark.parametrize("path", ["/select", "/empty"])
            def test_bodyless_success(status, path):
                result = client(BackendResponse(status)).get(path)
                assert result.status_code == status
                assert result.content == b""
                assert "content-type" not in result.headers


            def test_200_is_the_only_implicit_multi_success():
                result = client("bare").get("/select")
                assert result.status_code == 200
                assert result.json() == "bare"
                for path in ["/explicit", "/empty"]:
                    with pytest.raises(ValueError, match="requires BackendResponse"):
                        client(None).get(path)
                result = client(BackendResponse(202, [1])).get("/explicit")
                assert result.status_code == 202
                assert result.json() == [1]


            @pytest.mark.parametrize("value", [
                BackendResponse(200, {"dict": "belongs to 201"}),
                BackendResponse(201, "belongs to 200"),
                BackendResponse(202, ["wrong"]),
                BackendResponse(203, "not null"),
                BackendResponse(204, "not empty"),
                BackendResponse(205, "not empty"),
                BackendResponse(299, "undeclared"),
                BackendResponse(400, "not a declared success"),
                BackendResponse("201", {"dict": "wrong status type"}),
                BackendResponse(201.0, {"dict": "wrong status type"}),
                BackendResponse(True, "wrong status type"),
                BackendResponse([], "unhashable status"),
                {"status": 201, "body": {"dict": "not an envelope"}},
            ])
            def test_invalid_backend_response_is_not_a_success(value):
                result = client(value, raise_server_exceptions=False).get("/select")
                assert result.status_code == 500


            def test_invalid_models_are_revalidated_without_mutating_them():
                value = Created(**{"dict": "valid", "extra": 4})
                value.dict_ = []
                with pytest.raises(ResponseValidationError):
                    client(BackendResponse(201, value)).get("/select")
                assert value.dict_ == []
                assert value.model_extra == {"extra": 4}


            def test_default_backend_still_answers_501():
                result = TestClient(create_app()).get("/select")
                assert result.status_code == 501
            """)
        result = run_python(python, dir, "-m", "pytest", "-q", "-p", "no:cacheprovider", "tests")
        @test result.ok
        result.ok || println(result.output)
        style = run_python(python, dir, "-m", "pycodestyle", "response_service", "tests/test_contract.py")
        @test style.ok
        style.ok || println(style.output)
    end
end

@testitem "Every declared success is checked before artifacts are written" tags=[:unit] begin
    using PythonServices
    valid = Dict("description" => "Empty")
    invalid = Dict("description" => "Unsupported", "content" => Dict(
        "text/plain" => Dict("schema" => Dict("type" => "string"))))
    responses = Dict("200" => valid, "201" => invalid)
    doc = Dict("openapi" => "3.1.0", "info" => Dict("title" => "Responses", "version" => "1"),
        "paths" => Dict("/response" => Dict("get" => Dict("responses" => responses))))
    dir = mktempdir()
    @test_throws ArgumentError python_service(doc, dir; package="unsupported", copyright="Test")
    @test isempty(readdir(dir))
    responses["201"] = valid
    responses["204"] = Dict("description" => "Invalid body", "content" => Dict(
        "application/json" => Dict("schema" => Dict("type" => "string"))))
    @test_throws ArgumentError python_service(doc, dir; package="unsupported", copyright="Test")
    @test isempty(readdir(dir))
end
