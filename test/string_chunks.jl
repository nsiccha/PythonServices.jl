using TestItemRunner

@testitem "Python string chunks preserve escaped Unicode and scale linearly" setup=[PythonServiceFixtures] tags=[:unit] begin
    using PythonServices
    chunks = PythonServices._py_str_chunks
    samples = ["", "word "^40, "x"^10000, "λ😀\\\"\n\t\r\u0001\u2028"^100]
    python = service_python()
    if python === nothing
        @test_skip "Set PYTHONSERVICES_TEST_PYTHON to the service test environment"
    else
        for sample in samples, width in (10, 40, 79)
            parts = chunks(sample, width)
            @test all(length(p) <= width for p in parts)
            dir = mktempdir()
            write(joinpath(dir, "literal.py"), "value = (\n" * join(parts, "\n") * "\n)\n")
            write(joinpath(dir, "expected.txt"), sample)
            check = run_python(python, dir, "-c", "from pathlib import Path; from literal import value; assert value == Path('expected.txt').read_bytes().decode('utf-8')")
            @test check.ok
            check.ok || println(check.output)
        end
    end
    # This guards the demonstrated repeated-tail allocation, without timing
    # shared-host execution or compiling any numerical runtime.
    small, large = repeat("x", 16000), repeat("x", 64000)
    chunks(small, 79)
    chunks(large, 79)
    small_bytes = @allocated chunks(small, 79)
    large_bytes = @allocated chunks(large, 79)
    @test large_bytes < 5small_bytes
end
