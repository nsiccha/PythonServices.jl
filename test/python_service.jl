using TestItemRunner

@testitem "python_service writes a FastAPI package from an OpenAPI document" setup=[PythonServiceFixtures] tags=[:unit] begin
    using PythonServices
    import JSON
    dir = mktempdir()
    written = generate_service(dir)
    relative = sort!([relpath(p, dir) for p in written])
    @test relative == sort!([".dockerignore", "Dockerfile", "LICENSE", "README.md", "pyproject.toml",
        joinpath("ps_service", "__init__.py"), joinpath("ps_service", "app.py"),
        joinpath("ps_service", "backend.py"), joinpath("ps_service", "models.py"),
        joinpath("ps_service", "openapi.json"), joinpath("ps_service", "py.typed"),
        joinpath("tests", "test_contract.py")])
    read_file(path...) = read(joinpath(dir, path...), String)

    # Every Python file carries the license notice and the copyright line.
    for file in ("__init__.py", "app.py", "backend.py", "models.py")
        text = read_file("ps_service", file)
        @test startswith(text, "# SPDX-License-Identifier: GPL-3.0-or-later\n# Copyright (C) 2026 Test Holder\n")
        @test contains(text, "either version 3 of the License, or (at your option)")
    end
    @test startswith(read_file("LICENSE"), "                    GNU GENERAL PUBLIC LICENSE")
    @test contains(read_file("pyproject.toml"), "license = \"GPL-3.0-or-later\"")
    @test contains(read_file("pyproject.toml"), "\"python-multipart>=0.0.34\"")   # `note` takes a form
    @test contains(read_file("pyproject.toml"), "\"fastapi>=0.165.0\"")
    @test contains(read_file("pyproject.toml"), "\"pydantic>=2.14.4\"")
    # The image runs the installed package as an unprivileged user, so files
    # copied with the build host's modes (0600 under umask 077) stay readable.
    @test contains(read_file("Dockerfile"), "RUN chmod -R a+rX /tmp/service \\\n    && pip install --no-cache-dir /tmp/service")
    @test contains(read_file("Dockerfile"), "USER service\nWORKDIR /home/service\n")

    # The shipped document is the one `openapi` renders.
    @test JSON.parse(read_file("ps_service", "openapi.json")) == service_document()

    # Models: struct docstrings, field docstrings, nullable fields, enums as
    # literals, a NamedTuple type named after where it appears, wire names a
    # Python field cannot carry as aliases, and maps.
    models = read_file("ps_service", "models.py")
    @test contains(models, "class PSAlarm(BaseModel):\n    \"\"\"One alarm of the rule.\n")
    @test contains(models, "    start: datetime = Field(description=\"Start hour (UTC).\")\n")
    @test contains(models, "    rain_share: float | None = Field(\n        description=(\n")
    @test contains(models, "    level: Literal[\"ps_low\", \"ps_high\"]\n")
    @test contains(models, "    from_: int = Field(alias=\"from\")\n")
    @test contains(models, "    json_: str = Field(alias=\"json\")\n")
    @test contains(models, "    extra: PSReportExtra | None\n")
    @test contains(models, "    counts: dict[str, int]\n")
    @test contains(models, "    anything: Any\n")
    @test contains(models, "    children: list[PSNode]\n")
    @test contains(models, "class NoteResponse(BaseModel):\n    model_config = ConfigDict(extra=\"allow\")\n\n    level: int\n    saved: bool\n")

    # Endpoints: the mounts' document and Swagger page are FastAPI's own, an
    # untyped route answers any JSON, parameters keep their place and
    # descriptions, and each calls its backend method.
    app = read_file("ps_service", "app.py")
    @test contains(app, "OPENAPI_URL = \"/openapi\"\nDOCS_URL = \"/docs\"\n")
    @test !contains(app, "operation_id=\"docs\"") && !contains(app, "operation_id=\"openapi\"")
    @test contains(app, "    def index() -> None:\n        backend.index()\n        return None\n")
    @test contains(app, "        kenn: Annotated[str, Path(description=\"the probe's id\")],\n")
    @test contains(app, "        k: Annotated[float, Query(description=\"threshold multiple\")] = 3.0,\n")
    @test contains(app, "        _form: Annotated[NoteForm | None, Form()] = None,\n")
    @test contains(app, "    ) -> list[PSAlarm]:\n        return _response_value(backend.alarms(kenn=kenn, k=k))\n")

    backend = read_file("ps_service", "backend.py")
    @test contains(backend, "ENVIRONMENT_VARIABLE = \"PS_SERVICE_BACKEND\"")
    @test contains(backend, "    def alarms(self, *, kenn: str, k: float = 3.0) -> list[PSAlarm]:\n")
    @test contains(backend, "        raise unimplemented(\"alarms\")\n")

    # No line of generated Python exceeds PEP 8's 79 characters.
    for file in ("app.py", "backend.py", "models.py")
        @test all(line -> length(line) <= 79, eachline(joinpath(dir, "ps_service", file)))
    end
    @test all(line -> length(line) <= 79, eachline(joinpath(dir, "tests", "test_contract.py")))
end

@testitem "python_service lays Python out within 79 columns" setup=[PythonServiceFixtures] tags=[:unit] begin
    using PythonServices
    import JSON
    H = PythonServices
    # Every field shape across name and description lengths around the
    # breaking points: one line, a broken call, a split string.
    words = ["µSv/h", "Tagesgang,", "Quantil", "(5-%)", "a", "Messstelle"]
    prose = join(words[mod1.(1:200, length(words))], " ")
    float_or_none = H._pyunion([H._pyname("float"), H._pyname("None")])
    too_long = String[]
    for name_length in 1:30, text_length in 20:140, required in (true, false), alias in (nothing, "a"),
            default in ("None", "1000")
        field = H._PyField("f"^name_length, alias, float_or_none, required, required ? nothing : default,
                           first(prose, text_length))
        append!(too_long, filter(line -> length(line) > 79, H._py_field_lines(field)))
    end
    @test isempty(too_long)
    lines = ["                longer_field_name="]
    H._py_append!(lines, H._PyFormValue("longer_field_name", "None"), 16; tail=1)
    @test all(line -> length(line) <= 79, lines)
    # A long docstring wraps; an unbreakable one becomes concatenated literals.
    for text in (repeat("word ", 60), "https://example.com/" * repeat("x", 120))
        @test all(line -> length(line) <= 79, H._py_docstring(text, 4))
    end
end

@testitem "python_service writes the license it is given and refuses bad arguments" setup=[PythonServiceFixtures] tags=[:unit] begin
    using PythonServices
    import JSON
    mit = mktempdir()
    generate_service(mit; license="MIT")
    @test startswith(read(joinpath(mit, "LICENSE"), String), "MIT License\n\nCopyright (c) 2026 Test Holder\n")
    @test contains(read(joinpath(mit, "ps_service", "app.py"), String), "# Licensed under the MIT License; see LICENSE.")
    only_v3 = mktempdir()
    generate_service(only_v3; license="GPL-3.0-only")
    header = read(joinpath(only_v3, "ps_service", "models.py"), String)
    @test contains(header, "# Software Foundation, version 3 of the License.\n")
    @test !contains(header, "any later version")

    @test_throws ArgumentError generate_service(mktempdir(); license="Apache-2.0")
    @test_throws ArgumentError python_service(service_document(), mktempdir(); package="PS-Service", copyright="2026 X")
    @test_throws ArgumentError python_service(service_document(), mktempdir(); package="import", copyright="2026 X")
    @test_throws ArgumentError python_service(service_document(), mktempdir(); package="ps", copyright=" ")
end
