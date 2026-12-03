using TestItemRunner

@testitem "Model registries retain every entry within the source line limit" setup=[PythonServiceFixtures] tags=[:unit] begin
    using PythonServices
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        for count in (1, 2, 9)
            @testset "$count models" begin
                names = ["model_" * string(i) for i in 1:count]
                lines = PythonServices._py_runtime_init("# Layout fixture", "fixture",
                    [name => (; kind="stan") for name in names], ["stan"])
                @test all(line -> length(line) <= 79, lines)
                dir = mktempdir()
                write(joinpath(dir, "runtime.py"), join(lines, '\n') * '\n')
                write(joinpath(dir, "names.json"), PythonServices.JSON.json(names))
                result = run_python(python, dir, "-c", """
                    import json
                    from pathlib import Path
                    namespace = {"__file__": str(Path("runtime.py").resolve())}
                    exec(Path("runtime.py").read_text(), namespace)
                    registry = object.__new__(namespace["Models"])
                    expected = []
                    for name in json.loads(Path("names.json").read_text()):
                        marker = object()
                        setattr(registry, name, marker)
                        expected.append(marker)
                    actual = registry.all()
                    assert isinstance(actual, list)
                    assert actual == expected
                    """)
                @test result.ok
                result.ok || println(result.output)
            end
        end
    end
end
