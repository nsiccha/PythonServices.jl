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
        function post(name, response; body=nothing)
            operation = Dict{String,Any}("operationId" => name, "responses" => ok_response(response))
            body === nothing || (operation["requestBody"] = body)
            Dict("post" => operation)
        end
        json(schema, required) = Dict("required" => required,
            "content" => Dict("application/json" => Dict("schema" => schema)))
        # Body required defaults to false. When present it must have text.
        form = Dict("content" => Dict("application/x-www-form-urlencoded" => Dict("schema" =>
            Dict("type" => "object", "required" => ["text"], "properties" => Dict(
                "text" => Dict("type" => "string"),
                "level" => Dict("type" => "integer", "default" => 1),
                "tags" => Dict("type" => "array", "items" => Dict("type" => "string")))))))
        Dict("openapi" => "3.1.0", "info" => Dict("title" => "Optional", "version" => "1.0.0"),
            "paths" => Dict(
                "/recipe" => post("recipe", ref; body=json(ref, true)),
                "/copy" => post("_response_value", ref),
                "/batch" => post("batch", Dict("type" => "array", "items" => ref)),
                "/map" => post("mapping", Dict("type" => "object", "additionalProperties" => ref)),
                "/optional" => post("optional", Dict("type" => "integer"); body=json(ref, false)),
                "/nullable" => post("nullable", Dict("type" => "integer");
                    body=json(Dict("type" => ["string", "null"]), true)),
                "/form" => post("form", Dict("type" => "integer"); body=form),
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

@testitem "Parameter and request body requirements must be valid" setup=[OptionalFieldFixtures] tags=[:unit] begin
    using PythonServices
    invalid_body = optional_document()
    invalid_body["paths"]["/recipe"]["post"]["requestBody"]["required"] = "yes"
    dir = mktempdir()
    @test_throws ArgumentError python_service(invalid_body, dir; package="refused",
                                              copyright="2026 Test Holder")
    @test isempty(readdir(dir))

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
    import JSON
    python = service_python(; typing=true)
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to Python with the test requirements installed"
    else
        dir = mktempdir()
        document = optional_document()
        before = deepcopy(document)
        python_service(document, dir; package="optional_service", copyright="2026 Test Holder")
        @test document == before
        @test JSON.parsefile(joinpath(dir, "optional_service", "openapi.json")) == before
        cp(joinpath(@__DIR__, "support", "optional_fields.py"),
           joinpath(dir, "tests", "test_optional.py"))
        for args in (("-m", "pycodestyle", "optional_service", "tests"),
                     ("-m", "mypy", "optional_service"),
                     ("-m", "pytest", "-q", "-p", "no:cacheprovider", "tests"))
            result = run_python(python, dir, args...)
            @test result.ok
            result.ok || println(result.output)
        end
        write(joinpath(dir, "minutes.py"), """
            from optional_service.models import Recipe

            def minutes(recipe: Recipe) -> int:
                return recipe.total_time + 1
            """)
        unchecked = run_python(python, dir, "-m", "mypy", "minutes.py")
        @test !unchecked.ok && contains(unchecked.output, "[operator]")
        write(joinpath(dir, "minutes.py"), """
            from optional_service.models import Recipe

            def minutes(recipe: Recipe) -> int:
                if recipe.total_time is None:
                    return 0
                return recipe.total_time + 1
            """)
        guarded = run_python(python, dir, "-m", "mypy", "minutes.py")
        @test guarded.ok
        guarded.ok || println(guarded.output)
    end
end
