using TestItemRunner

@testitem "JSON and form alternatives share validation and backend arguments" setup=[PythonServiceFixtures] begin
    using PythonServices
    python = service_python()
    schema = Dict("type" => "object", "properties" => Dict(
        "backend" => Dict("type" => "string"),
        "values" => Dict("type" => "array", "items" => Dict("type" => "integer")),
        "enabled" => Dict("type" => "boolean", "default" => true)),
        "required" => ["backend", "values"])
    content = Dict(media => Dict("schema" => deepcopy(schema)) for media in
        ("application/json", "application/x-www-form-urlencoded"))
    document = Dict("openapi" => "3.1.0", "info" => Dict("title" => "Bodies", "version" => "1"),
        "components" => Dict("schemas" => Dict("JsonFormRoute" => schema)),
        "paths" => Dict("/submit" => Dict("post" => Dict("operationId" => "submit",
            "requestBody" => Dict("required" => true, "content" => content),
            "responses" => Dict("200" => Dict("description" => "Echo",
                "content" => Dict("application/json" => Dict("schema" =>
                    Dict("\$ref" => "#/components/schemas/JsonFormRoute")))))))))
    before = deepcopy(document)
    dir = mktempdir()
    python_service(document, dir; package="body_service", copyright="2026 Test Holder")
    @test document == before
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the test environment"
    else
        write(joinpath(dir, "tests", "test_bodies.py"), """
            from fastapi.testclient import TestClient

            from body_service.app import create_app
            from body_service.backend import Backend, CallerFault


            class Echo(Backend):
                def submit(self, *, backend_, values, enabled=True):
                    if backend_ == "fault":
                        raise CallerFault(409, "conflict")
                    return {"backend": backend_, "values": values,
                            "enabled": enabled}


            def test_both_encodings():
                client = TestClient(create_app(Echo()))
                for encoding in ("json", "data"):
                    payload = {"backend": "alpha", "values": [2, 3]}
                    response = client.post("/submit", **{encoding: payload})
                    assert response.status_code == 200, response.text
                    assert response.json() == {**payload, "enabled": True}
                    payload["enabled"] = False
                    response = client.post("/submit", **{encoding: payload})
                    assert response.json() == payload
                    for invalid in ({}, {"backend": "a", "values": ["x"]}):
                        response = client.post("/submit", **{encoding: invalid})
                        assert response.status_code == 422, response.text
                    payload["backend"] = "fault"
                    response = client.post("/submit", **{encoding: payload})
                    assert response.status_code == 409, response.text
                    blank = TestClient(create_app(Backend()))
                    response = blank.post("/submit", **{encoding: payload})
                    assert response.status_code == 501, response.text
                response = client.post("/submit", content="{",
                                       headers={"Content-Type": "application/json"})
                assert response.status_code == 422
            """)
        for args in (("-m", "pycodestyle", "body_service", "tests"),
                     ("-m", "pytest", "-q", "-p", "no:cacheprovider", "tests"))
            result = run_python(python, dir, args...)
            @test result.ok
            result.ok || println(result.output)
        end
    end
    content["application/json"]["schema"]["required"] = ["backend"]
    @test_throws ArgumentError python_service(document, mktempdir();
        package="different_bodies", copyright="2026 Test Holder")
end
