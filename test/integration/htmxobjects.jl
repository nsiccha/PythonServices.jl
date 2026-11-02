using TestItemRunner

# `python_service(T, dir; …)` writes a standalone FastAPI service for the JSON
# routes `openapi(T)` describes (todo `1g4u07e`, user decision `1iheds0`):
# pydantic models, one endpoint per operation, a `Backend` class with one
# method per operation, and the shipped document with a contract test.
@testmodule HTMXServiceFixtures begin
    using HTMXObjects, Dates
    using PythonServices: python_service
    import JSON
    export PSAlarm, PSReport, PSNode, PSLevel, ps_low, ps_high, PSInner, PSApp,
           generate_service, service_python, run_python

    @enum PSLevel ps_low ps_high

    """
    One alarm of the rule.

    Raised when two neighbouring probes exceed the threshold in the same hour.
    """
    struct PSAlarm
        "Start hour (UTC)."
        start::DateTime
        probes::Vector{String}
        "Share of the rise that rain explains; a description long enough to be wrapped over more than one line of Python."
        rain_share::Union{Float64,Nothing}
    end

    "A day's report."
    struct PSReport
        day::Date
        level::PSLevel
        from::Int
        json::String
        alarms::Vector{PSAlarm}
        extra::Union{Nothing,@NamedTuple{note::String}}
        counts::Dict{String,Int}
        anything::Any
    end

    "A tree node."
    struct PSNode
        name::String
        children::Vector{PSNode}
    end

    const PS_ALARM = (start=DateTime(2026, 10, 24, 2), probes=["a", "b"], rain_share=nothing)

    @htmx struct PSInner
        """
        Alarms of one probe

        # Arguments
        - `kenn`: the probe's id
        - `k`: threshold multiple
        """
        @get alarms(kenn::String; k::Float64 = 3.0)::JSONResponse{Vector{PSAlarm}} =
            [merge(PS_ALARM, (; probes=[kenn], rain_share=k))]
        "The report of the day."
        @get index()::JSONResponse{PSReport} = (; day=Date(2026, 10, 24), level=ps_high, from=3,
            json="j", alarms=[PS_ALARM], extra=(; note="n"), counts=Dict("a" => 1),
            anything=[1, "x"])
    end

    @htmx struct PSApp
        "Status of the service."
        @get index() = MIMEResponse("application/json", "{\"ok\":true}")
        @get tree()::JSONResponse{PSNode} = PSNode("root", [PSNode("leaf", PSNode[])])
        "Save a note."
        @post note(; text::String = "", level::Int = 1)::JSONResponse{@NamedTuple{saved::Bool, level::Int}} =
            (; saved=true, level)
        @include inner = PSInner()
        @include openapi = OpenAPIRoutes(; root=PSApp, title="PS service", version="1.2.0")
        @include docs = SwaggerRoutes(; spec_url="/openapi")
    end

    generate_service(dir; kwargs...) = python_service(PSApp, dir; package="ps_service",
        copyright="2026 Test Holder", title="PS service", version="1.2.0", kwargs...)

    include(joinpath(@__DIR__, "..", "support", "python_helpers.jl"))

end

@testitem "a generated service passes pycodestyle and its contract test, and answers as the Julia routes do" setup=[HTMXServiceFixtures] tags=[:htmx] begin
    using HTMXObjects
    using PythonServices: python_service
    import PythonServices, JSON
    python = service_python()
    if python === nothing
        @test_skip "no Python with fastapi, pydantic, pytest, pycodestyle, httpx and python-multipart (set PYTHONSERVICES_TEST_PYTHON)"
    else
        dir = mktempdir()
        generate_service(dir)
        style = run_python(python, dir, "-m", "pycodestyle", "ps_service", "tests")
        @test style.ok
        style.ok || println(style.output)
        contract = run_python(python, dir, "-m", "pytest", "-q", "-p", "no:cacheprovider", "tests")
        @test contract.ok
        contract.ok || println(contract.output)

        # The Julia routes' answers, which the Python service must give too
        # with a backend that computes the same values.
        route!(PSApp())
        requests = [
            ("GET", "/", ""), ("GET", "/tree", ""), ("GET", "/inner", ""),
            ("GET", "/inner/alarms/p1?k=2.5", ""), ("POST", "/note", "level=2&text=hi"),
        ]
        answers = Dict{String,String}()
        for (method, target, body) in requests
            headers = isempty(body) ? Pair{String,String}[] :
                ["Content-Type" => "application/x-www-form-urlencoded"]
            req = HTTP.Request(method, target, headers, Vector{UInt8}(body))
            response = first(HTTP.Handlers.gethandler(HTMXObjects.ROUTER, req))(req)
            @test response.status == 200
            answers[method * " " * target] = String(response.body)
        end
        write(joinpath(dir, "julia_answers.json"), HTMXObjects._schema_json_encode(answers))
        write(joinpath(dir, "fixture_backend.py"), """
            from ps_service.backend import Backend, CallerFault

            ALARM = {"start": "2026-10-24T02:00:00", "probes": ["a", "b"],
                     "rain_share": None}


            class FixtureBackend(Backend):
                def index(self):
                    return {"ok": True}

                def tree(self):
                    return {"name": "root",
                            "children": [{"name": "leaf", "children": []}]}

                def inner(self):
                    return {"day": "2026-10-24", "level": "ps_high", "from": 3,
                            "json": "j", "alarms": [ALARM],
                            "extra": {"note": "n"}, "counts": {"a": 1},
                            "anything": [1, "x"]}

                def alarms(self, *, kenn, k=3.0):
                    if kenn == "missing":
                        raise CallerFault(404, "no probe " + kenn)
                    return [{**ALARM, "probes": [kenn], "rain_share": k}]

                def note(self, *, level=1, text=""):
                    return {"saved": True, "level": level}
            """)
        write(joinpath(dir, "parity.py"), """
            import json
            import sys

            from fastapi.testclient import TestClient

            from ps_service.app import create_app
            from ps_service.backend import Backend

            failures = []
            client = TestClient(create_app())   # PS_SERVICE_BACKEND names it
            with open("julia_answers.json") as f:
                answers = json.load(f)
            for request, body in answers.items():
                method, target = request.split(" ", 1)
                if method == "POST":
                    form = dict(p.split("=") for p in "level=2&text=hi".split("&"))
                    response = client.post(target, data=form)
                else:
                    response = client.get(target)
                if response.status_code != 200 or response.json() != json.loads(body):
                    failures.append((request, response.status_code, response.text, body))

            missing = client.get("/inner/alarms/missing")
            if (missing.status_code, missing.json()) != (404, {"detail": "no probe missing"}):
                failures.append(("CallerFault", missing.status_code, missing.text))
            unconfigured = TestClient(create_app(Backend())).get("/tree")
            if unconfigured.status_code != 501 or "implement tree" not in unconfigured.json()["detail"]:
                failures.append(("501", unconfigured.status_code, unconfigured.text))

            for failure in failures:
                print(failure)
            sys.exit(1 if failures else 0)
            """)
        parity = run_python(python, dir, "parity.py";
                            env=["PS_SERVICE_BACKEND" => "fixture_backend:FixtureBackend"])
        @test parity.ok
        parity.ok || println(parity.output)
    end
end
