using TestItemRunner

@testitem "OpenAPI success statuses and HTTP parameters" setup=[PythonServiceFixtures] tags=[:unit] begin
    using PythonServices
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        string_schema = Dict("type" => "string")
        response(code="200"; content=true) = Dict(code => merge(
            Dict("description" => "Success"), content ? Dict("content" =>
                Dict("application/json" => Dict("schema" => string_schema))) : Dict()))
        param(name, location; required=false, schema=string_schema) =
            Dict("name" => name, "in" => location, "schema" => schema,
                 "required" => required)
        paths = Dict{String,Any}(
            "/created" => Dict("post" => Dict("operationId" => "created", "responses" => response("201"))),
            "/accepted" => Dict("post" => Dict("operationId" => "accepted", "responses" => response("202"))),
            "/empty" => Dict("delete" => Dict("operationId" => "empty", "responses" => response("204"; content=false))),
            "/empty-ok" => Dict("get" => Dict("operationId" => "empty_ok", "responses" => response(; content=false))),
            "/optional" => Dict("get" => Dict("operationId" => "optional", "responses" => response(),
                "parameters" => [Dict("name" => "q", "in" => "query", "schema" => string_schema)])),
            "/header" => Dict("get" => Dict("operationId" => "header", "responses" => response(),
                "parameters" => [param("X_Token", "header"; required=true)])),
            "/cookie" => Dict("get" => Dict("operationId" => "cookie", "responses" => response(),
                "parameters" => [param("session-id", "cookie"; required=true)])),
            "/path/{item}" => Dict("summary" => "Shared parameters",
                "parameters" => [param("item", "path"; required=true), param("q", "query"; required=true)],
                "get" => Dict("operationId" => "path", "responses" => response(),
                    "parameters" => [param("q", "query"; schema=Dict("type" => "string", "default" => "fallback"))])),
            "/anonymous" => Dict("get" => Dict("responses" => response())),
        )
        for method in ("head", "options", "trace")
            paths["/" * method] = Dict(method => Dict("operationId" => method, "responses" => response()))
        end
        document = Dict("openapi" => "3.1.0", "info" => Dict("title" => "HTTP", "version" => "1.0.0"), "paths" => paths)
        before = deepcopy(document)
        dir = mktempdir()
        python_service(document, dir; package="http_service", copyright="2026 Test")
        @test document == before
        write(joinpath(dir, "tests", "test_http.py"), """
            import pytest
            from fastapi.testclient import TestClient
            from http_service.app import create_app
            from http_service.backend import Backend


            class Echo(Backend):
                def created(self):
                    return "created"

                accepted = created
                head = created
                options = created
                trace = created
                get__anonymous = created

                def empty(self):
                    return None

                empty_ok = empty

                def optional(self, *, q=None):
                    return "missing" if q is None else q

                def header(self, *, X_Token):
                    return X_Token

                def cookie(self, *, session_id):
                    return session_id

                def path(self, *, item, q="fallback"):
                    return item + ":" + q


            @pytest.mark.parametrize("path,method,status,body", [
                ("/created", "post", 201, b'"created"'),
                ("/accepted", "post", 202, b'"created"'),
                ("/empty", "delete", 204, b""),
                ("/empty-ok", "get", 200, b""),
                ("/head", "head", 200, b""),
                ("/options", "options", 200, b'"created"'),
                ("/trace", "trace", 200, b'"created"'),
                ("/anonymous", "get", 200, b'"created"'),
            ])
            def test_success_response(path, method, status, body):
                result = TestClient(create_app(Echo())).request(method, path)
                assert result.status_code == status, result.text
                assert result.content == body


            def test_wire_parameters():
                client = TestClient(create_app(Echo()))
                assert client.get("/optional").json() == "missing"
                assert client.get("/optional?q=present").json() == "present"
                assert client.get("/header").status_code == 422
                assert client.get("/header?X_Token=query").status_code == 422
                assert client.get("/header", headers={"X_Token": "h"}).json() == "h"
                assert client.get("/header", headers={"X-Token": "h"}).status_code == 422
                assert client.get("/cookie").status_code == 422
                client.cookies.set("session-id", "c")
                assert client.get("/cookie").json() == "c"
                assert client.get("/path/key").json() == "key:fallback"
                assert client.get("/path/key?q=override").json() == "key:override"


            def test_validation_and_unimplemented():
                class Invalid(Echo):
                    def created(self):
                        return {"wrong": "shape"}

                client = TestClient(create_app(Invalid()), raise_server_exceptions=False)
                assert client.post("/created").status_code == 500
                assert TestClient(create_app()).post("/created").status_code == 501
            """)
        result = run_python(python, dir, "-m", "pytest", "-q", "-p", "no:cacheprovider", "tests")
        @test result.ok
        result.ok || println(result.output)
        style = run_python(python, dir, "-m", "pycodestyle", "http_service", "tests/test_contract.py")
        @test style.ok
        style.ok || println(style.output)
    end
end

@testitem "Unsupported HTTP contracts fail before writing service files" tags=[:unit] begin
    using PythonServices
    response = Dict("200" => Dict("description" => "Text", "content" =>
        Dict("text/plain" => Dict("schema" => Dict("type" => "string")))))
    op = Dict{String,Any}("operationId" => "text", "responses" => response)
    doc = Dict("openapi" => "3.1.0", "info" => Dict("title" => "Unsupported", "version" => "1"),
        "paths" => Dict("/text" => Dict("get" => op)))
    dir = mktempdir()
    @test_throws ArgumentError python_service(doc, dir; package="unsupported", copyright="Test")
    @test isempty(readdir(dir))
    op["responses"] = Dict("200" => Dict("description" => "Empty"))
    op["parameters"] = [Dict("name" => "x", "in" => "path", "schema" => Dict("type" => "string"))]
    @test_throws ArgumentError python_service(doc, dir; package="unsupported", copyright="Test")
    @test isempty(readdir(dir))
end
