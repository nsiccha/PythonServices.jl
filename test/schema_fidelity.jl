using TestItemRunner

@testmodule SchemaFidelityFixtures begin
    using Test, PythonServices
    import JSON
    export schema_document, check_schema

    include(joinpath(@__DIR__, "support", "python_helpers.jl"))

    function schema_document(schema; components=Dict{String,Any}())
        content = Dict("application/json" => Dict("schema" => schema))
        Dict("openapi" => "3.1.0", "info" => Dict("title" => "Schema fidelity", "version" => "1.0.0"),
            "components" => Dict("schemas" => components), "paths" => Dict("/echo" => Dict("post" =>
                Dict("operationId" => "echo", "requestBody" => Dict("required" => true, "content" => content),
                    "responses" => Dict("200" => Dict("description" => "Echo", "content" => content))))))
    end

    function check_schema(python, schema, valid, invalid; components=Dict{String,Any}())
        document = schema_document(schema; components)
        before = deepcopy(document)
        mktempdir() do dir
            python_service(document, dir; package="schema_service", copyright="2026 Test")
            @test document == before
            write(joinpath(dir, "cases.json"), JSON.json(Dict("valid" => valid, "invalid" => invalid)))
            write(joinpath(dir, "tests", "test_fidelity.py"), raw"""
                import json
                from pathlib import Path

                import pytest
                from fastapi.testclient import TestClient
                from pydantic import BaseModel
                from schema_service.app import create_app
                from schema_service.backend import Backend

                CASES = json.loads(Path("cases.json").read_text())


                class Echo(Backend):
                    def __init__(self, as_dict=False):
                        self.as_dict = as_dict

                    def echo(self, *, request):
                        if self.as_dict and isinstance(request, BaseModel):
                            return request.model_dump(
                                mode="json", by_alias=True, exclude_unset=True)
                        return request


                @pytest.mark.parametrize("value", CASES["valid"])
                @pytest.mark.parametrize("as_dict", [False, True])
                def test_valid_json_roundtrips(value, as_dict):
                    client = TestClient(create_app(Echo(as_dict)))
                    response = client.post(
                        "/echo", content=json.dumps(value),
                        headers={"Content-Type": "application/json"})
                    assert response.status_code == 200, response.text
                    assert response.json() == value


                @pytest.mark.parametrize("value", CASES["invalid"])
                def test_invalid_json_never_reaches_backend(value):
                    class MustNotRun(Backend):
                        def echo(self, *, request):
                            raise AssertionError("invalid request reached backend")

                    client = TestClient(create_app(MustNotRun()))
                    response = client.post(
                        "/echo", content=json.dumps(value),
                        headers={"Content-Type": "application/json"})
                    assert response.status_code == 422, response.text
                """)
            # Include the generated contract check: serving the original document
            # alone cannot prove that the generated validation has its semantics.
            result = run_python(python, dir, "-m", "pytest", "-q", "-p", "no:cacheprovider", "tests")
            @test result.ok
            result.ok || println(result.output)
        end
    end
end

@testitem "Component aliases retain scalar array map and JSON Pointer semantics" setup=[PythonServiceFixtures, SchemaFidelityFixtures] tags=[:unit] begin
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        cases = [
            ("scalar", Dict("type" => "string"), Any["hello"], Any[[]]),
            ("array", Dict("type" => "array", "items" => Dict("type" => "integer")), Any[[1, 2]], Any[["bad"]]),
            ("map", Dict("type" => "object", "additionalProperties" => Dict("type" => "integer")),
                Any[Dict("a" => 1)], Any[Dict("a" => "bad")]),
        ]
        for (name, schema, valid, invalid) in cases
            @testset "$name alias" begin
                # The alias is used as a body and response, and reached through
                # another component so references cannot degrade to empty objects.
                check_schema(python, Dict("\$ref" => "#/components/schemas/Alias"), valid, invalid;
                    components=Dict("Value" => schema, "Alias" => Dict("\$ref" => "#/components/schemas/Value")))
            end
        end
        @testset "escaped JSON Pointer tokens" begin
            schema = Dict("type" => "object", "properties" => Dict("value" => Dict("type" => "string")),
                "required" => ["value"], "additionalProperties" => false)
            for key in ("A/B~C", "A~1B")
                token = replace(key, "~" => "~0", "/" => "~1")
                check_schema(python, Dict("\$ref" => "#/components/schemas/" * token),
                    Any[Dict("value" => key)], Any[Dict("value" => [])]; components=Dict(key => schema))
            end
        end
    end
end

@testitem "Additional properties retain open closed and typed object semantics" setup=[PythonServiceFixtures, SchemaFidelityFixtures] tags=[:unit] begin
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        for named in (false, true), extra in (nothing, true, false, Dict("type" => "integer"))
            @testset "named=$named additionalProperties=$extra" begin
                schema = Dict{String,Any}("type" => "object", "properties" =>
                    Dict("name" => Dict("type" => "string")), "required" => ["name"])
                extra === nothing || (schema["additionalProperties"] = extra)
                valid = Any[Dict("name" => "one")]
                invalid = Any[Dict("name" => [])]
                if extra === false
                    push!(invalid, Dict("name" => "one", "extra" => 2))
                else
                    push!(valid, Dict("name" => "one", "extra" => 2))
                    if extra isa AbstractDict
                        push!(invalid, Dict("name" => "one", "extra" => []))
                    else
                        push!(valid, Dict("name" => "one", "extra" => Dict("nested" => [nothing, true])))
                    end
                end
                check_schema(python, named ? Dict("\$ref" => "#/components/schemas/Value") : schema, valid, invalid;
                    components=named ? Dict("Value" => schema) : Dict{String,Any}())
            end
        end
        for extra in (true, false)
            @testset "property-free object additionalProperties=$extra" begin
                schema = Dict("type" => "object", "additionalProperties" => extra)
                check_schema(python, schema, extra ? Any[Dict(), Dict("x" => 1)] : Any[Dict()],
                    extra ? Any[[]] : Any[Dict("x" => 1)])
            end
        end
    end
end

@testitem "Optional and nullable fields remain independent" setup=[PythonServiceFixtures, SchemaFidelityFixtures] tags=[:unit] begin
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        for named in (false, true), nullable in (Dict("type" => ["string", "null"]),
                         Dict("anyOf" => [Dict("type" => "string"), Dict("type" => "null")]))
            @testset "named=$named $nullable" begin
                schema = Dict("type" => "object", "properties" => Dict(
                    "optional" => Dict("type" => "string"), "nullable" => nullable,
                    "required" => Dict("type" => "string")), "required" => ["required", "nullable"],
                    "additionalProperties" => false)
                check_schema(python, named ? Dict("\$ref" => "#/components/schemas/Value") : schema,
                    Any[Dict("required" => "yes", "nullable" => nothing),
                        Dict("required" => "yes", "nullable" => "value", "optional" => "present")],
                    Any[Dict("required" => "yes"), Dict("nullable" => nothing),
                        Dict("required" => "yes", "nullable" => nothing, "optional" => nothing)];
                    components=named ? Dict("Value" => schema) : Dict{String,Any}())
            end
        end
    end
end

@testitem "Simple schema constraints validate independently" setup=[PythonServiceFixtures, SchemaFidelityFixtures] tags=[:unit] begin
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        cases = [
            ("minimum", Dict("type" => "integer", "minimum" => 2), Any[2, 3], Any[1]),
            ("maximum", Dict("type" => "integer", "maximum" => 2), Any[1, 2], Any[3]),
            ("exclusiveMinimum", Dict("type" => "number", "exclusiveMinimum" => 2), Any[2.5], Any[2]),
            ("exclusiveMaximum", Dict("type" => "number", "exclusiveMaximum" => 2), Any[1.5], Any[2]),
            ("multipleOf", Dict("type" => "integer", "multipleOf" => 2), Any[2, 4], Any[3]),
            ("minLength", Dict("type" => "string", "minLength" => 2), Any["ab"], Any["a"]),
            ("maxLength", Dict("type" => "string", "maxLength" => 2), Any["ab"], Any["abc"]),
            ("pattern", Dict("type" => "string", "pattern" => "^[A-Z]+\$"), Any["AB"], Any["ab"]),
            ("minItems", Dict("type" => "array", "items" => Dict("type" => "integer"), "minItems" => 1), Any[[1]], Any[[]]),
            ("maxItems", Dict("type" => "array", "items" => Dict("type" => "integer"), "maxItems" => 1), Any[[1]], Any[[1, 2]]),
            ("enum", Dict("type" => "integer", "enum" => [1, 2]), Any[1, 2], Any[3]),
            ("const", Dict("type" => "string", "const" => "fixed"), Any["fixed"], Any["other"]),
        ]
        for (name, schema, valid, invalid) in cases
            @testset "$name" begin
                check_schema(python, schema, valid, invalid)
            end
        end
    end
end

@testitem "True schemas accept arbitrary JSON values" setup=[PythonServiceFixtures, SchemaFidelityFixtures] tags=[:unit] begin
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        for named in (false, true)
            @testset "named=$named" begin
                check_schema(python, named ? Dict("\$ref" => "#/components/schemas/Anything") : true,
                    Any[true, 4, "text", [1, nothing], Dict("x" => false), nothing], Any[];
                    components=named ? Dict("Anything" => true) : Dict{String,Any}())
            end
        end
    end
end

@testitem "Unsupported schemas fail before publishing generated artifacts" setup=[SchemaFidelityFixtures] tags=[:unit] begin
    using PythonServices
    # Safety regression requested by the emitter integration: rejection must
    # replace silently discarded semantics. This is not a completeness claim
    # or an endorsement of leaving false/composition schemas unsupported.
    cases = [(false, "false schema"),
             (Dict("allOf" => [Dict("type" => "string")]), "allOf"),
             (Dict("oneOf" => [Dict("type" => "string"), Dict("type" => "integer")]), "oneOf"),
             (Dict("not" => Dict("type" => "string")), "not")]
    for (schema, diagnostic) in cases, named in (false, true)
        @testset "$diagnostic named=$named" begin
            document = schema_document(named ? Dict("\$ref" => "#/components/schemas/Value") : schema;
                components=named ? Dict("Value" => schema) : Dict{String,Any}())
            before = deepcopy(document)
            mktempdir() do dir
                err = try
                    python_service(document, dir; package="schema_service", copyright="2026 Test")
                    nothing
                catch caught
                    caught
                end
                @test err isa ArgumentError
                @test occursin(diagnostic, sprint(showerror, err))
                @test isempty(readdir(dir))
                @test document == before
            end
        end
    end
end
