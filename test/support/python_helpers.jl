# A Python that has the generated service's dependencies: `PYTHONSERVICES_TEST_PYTHON`
# (an error showing its import failure when it lacks them, since it was
# chosen on purpose), else `python3` when it has them, else `nothing`.
function service_python()
    probe(py) = run_python(py, mktempdir(), "-c",
        "import fastapi, pydantic, pytest, pycodestyle, httpx, python_multipart")
    chosen = get(ENV, "PYTHONSERVICES_TEST_PYTHON", "")
    if !isempty(chosen)
        probed = probe(chosen)
        probed.ok || error("PYTHONSERVICES_TEST_PYTHON=$chosen cannot import fastapi, pydantic, pytest, pycodestyle, httpx or python-multipart:\n$(probed.output)")
        return chosen
    end
    py = Sys.which("python3")
    py !== nothing && probe(py).ok ? py : nothing
end

# Run `args` with `python` in `dir`; its output, and whether it succeeded.
function run_python(python, dir, args...; env=Pair{String,String}[])
    out = IOBuffer()
    cmd = addenv(Cmd(`$python $args`; dir), "PYTHONPATH" => dir, "PYTHONDONTWRITEBYTECODE" => "1", env...)
    ok = success(pipeline(ignorestatus(cmd); stdout=out, stderr=out))
    (; ok, output=String(take!(out)))
end
