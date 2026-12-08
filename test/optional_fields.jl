using TestItemRunner

# In OpenAPI, optional (absent from `required`) and nullable (a type that
# includes "null") are independent. A generated service lets an optional
# field be left out, admits null only where the document does, and leaves
# fields the backend did not set out of its responses
# (snag python-service-o-4525b52d).
@testmodule OptionalFieldFixtures begin
    export optional_document, ok_response

    ok_response(schema) = Dict("200" => Dict("description" => "OK", "content" =>
        Dict("application/json" => Dict("schema" => schema))))

    function optional_document()
        recipe = Dict("type" => "object", "properties" => Dict(
                "title" => Dict("type" => "string"),
                "total_time" => Dict("type" => "integer"),
                "from" => Dict("type" => "integer"),
                "level" => Dict("type" => "string", "enum" => ["low", "high"]),
                "tags" => Dict("type" => "array", "items" => Dict("type" => "string")),
                "part" => Dict("\$ref" => "#/components/schemas/Part"),
                "note" => Dict("type" => ["string", "null"]),
                "rating" => Dict("type" => ["number", "null"]),
                "servings" => Dict("type" => "integer", "default" => 2)),
            "required" => ["title", "rating"])
        part = Dict("type" => "object", "properties" => Dict("name" => Dict("type" => "string")),
                    "required" => ["name"])
        ref = Dict("\$ref" => "#/components/schemas/Recipe")
        Dict("openapi" => "3.1.0", "info" => Dict("title" => "Optional", "version" => "1.0.0"),
            "paths" => Dict(
                "/recipe" => Dict("post" => Dict("operationId" => "recipe",
                    "requestBody" => Dict("required" => true, "content" =>
                        Dict("application/json" => Dict("schema" => ref))),
                    "responses" => ok_response(ref))),
                "/search" => Dict("get" => Dict("operationId" => "search",
                    "parameters" => [
                        Dict("name" => "limit", "in" => "query", "required" => false,
                             "schema" => Dict("type" => "integer")),
                        # `required` left out: optional, as OpenAPI defines.
                        Dict("name" => "tag", "in" => "query", "schema" => Dict("type" => "string")),
                        Dict("name" => "after", "in" => "query", "required" => false,
                             "schema" => Dict("type" => ["string", "null"]))],
                    "responses" => ok_response(Dict("type" => "array", "items" => Dict())))),
                "/note" => Dict("post" => Dict("operationId" => "note",
                    "requestBody" => Dict("required" => true, "content" =>
                        Dict("application/x-www-form-urlencoded" => Dict("schema" =>
                            Dict("type" => "object",
                                 "properties" => Dict("text" => Dict("type" => "string")))))),
                    "responses" => ok_response(Dict("type" => "integer"))))),
            "components" => Dict("schemas" => Dict("Recipe" => recipe, "Part" => part)))
    end
end

@testitem "Optional fields and parameters are not made nullable" setup=[OptionalFieldFixtures] tags=[:unit] begin
    using PythonServices
    dir = mktempdir()
    python_service(optional_document(), dir; package="optional_service", copyright="2026 Test Holder")
    read_file(path...) = read(joinpath(dir, path...), String)

    models = read_file("optional_service", "models.py")
    # Optional, not nullable: may be left out, never null.
    @test contains(models, "    total_time: int = Field(default=None)\n")
    @test contains(models, "    from_: int = Field(default=None, alias=\"from\")\n")
    @test contains(models, "    level: Literal[\"low\", \"high\"] = Field(default=None)\n")
    @test contains(models, "    tags: list[str] = Field(default=None)\n")
    @test contains(models, "    part: Part = Field(default=None)\n")
    # Nullable as the document says, optional or required; defaults kept.
    @test contains(models, "    note: str | None = Field(default=None)\n")
    @test contains(models, "    rating: float | None\n")
    @test contains(models, "    servings: int = Field(default=2)\n")

    backend = read_file("optional_service", "backend.py")
    @test contains(backend, "limit: int = None")
    @test contains(backend, "tag: str = None")
    @test contains(backend, "after: str | None = None")
    @test contains(backend, "text: str = None")
    app = read_file("optional_service", "app.py")
    @test count("response_model_exclude_unset=True", app) == 3

    # A path parameter must be required, and `required` must be a boolean;
    # the document is refused before any file is written.
    for (location, required) in (("path", false), ("path", nothing), ("query", "yes"))
        document = optional_document()
        parameter = Dict{String,Any}("name" => "id", "in" => location, "schema" => Dict("type" => "string"))
        required === nothing || (parameter["required"] = required)
        document["paths"]["/item/{id}"] = Dict("get" => Dict("operationId" => "item",
            "parameters" => [parameter], "responses" => ok_response(Dict("type" => "string"))))
        refused = mktempdir()
        @test_throws ArgumentError python_service(document, refused; package="refused",
                                                  copyright="2026 Test Holder")
        @test isempty(readdir(refused))
    end
end

@testitem "Generated services leave out optional fields and refuse null where the document does" setup=[PythonServiceFixtures, OptionalFieldFixtures] tags=[:unit] begin
    using PythonServices
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to Python with the test requirements installed"
    else
        dir = mktempdir()
        python_service(optional_document(), dir; package="optional_service", copyright="2026 Test Holder")
        write(joinpath(dir, "tests", "test_optional.py"), """
            from fastapi.testclient import TestClient

            from optional_service.app import create_app
            from optional_service.backend import Backend


            class Echo(Backend):
                def recipe(self, *, request):
                    return request

                def search(self, *, limit=None, tag=None, after=None):
                    return [limit, tag, after]

                def note(self, *, text=None):
                    return -1 if text is None else len(text)


            class Dicts(Backend):
                def recipe(self, *, request):
                    return {"title": "d", "rating": None, "part": {"name": "p"}}


            class Nulls(Backend):
                def recipe(self, *, request):
                    return {"title": "d", "rating": None, "total_time": None}


            def client(backend):
                app = create_app(backend)
                return TestClient(app, raise_server_exceptions=False)


            MINIMAL = {"title": "t", "rating": None}


            def test_fields_left_out_stay_out():
                response = client(Echo()).post("/recipe", json=MINIMAL)
                assert response.status_code == 200, response.text
                assert response.json() == MINIMAL
                response = client(Dicts()).post("/recipe", json=MINIMAL)
                assert response.json() == {
                    "title": "d", "rating": None, "part": {"name": "p"}
                }


            def test_given_fields_round_trip():
                body = {
                    "title": "t", "rating": 1.5, "total_time": 5, "from": 3,
                    "level": "low", "tags": ["a"], "part": {"name": "p"},
                    "note": None, "servings": 4,
                }
                response = client(Echo()).post("/recipe", json=body)
                assert response.status_code == 200, response.text
                assert response.json() == body


            def test_null_only_where_the_document_allows_it():
                request = dict(MINIMAL, total_time=None)
                response = client(Echo()).post("/recipe", json=request)
                assert response.status_code == 422
                response = client(Nulls()).post("/recipe", json=MINIMAL)
                assert response.status_code == 500


            def test_optional_parameters():
                echo = client(Echo())
                assert echo.get("/search").json() == [None, None, None]
                response = echo.get("/search", params={"limit": 3, "tag": "x"})
                assert response.json() == [3, "x", None]
                assert echo.post("/note", data={}).json() == -1
                assert echo.post("/note", data={"text": "abc"}).json() == 3
            """)
        for args in (("-m", "pycodestyle", "optional_service", "tests"),
                     ("-m", "pytest", "-q", "-p", "no:cacheprovider", "tests"))
            result = run_python(python, dir, args...)
            @test result.ok
            result.ok || println(result.output)
        end
    end
end
