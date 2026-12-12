using TestItemRunner

# These checks execute generated Python with standard-library stubs only.
# No model runtime is imported, no model is compiled, and no chains run.
@testmodule RuntimeInvariantFixtures begin
    using PythonServices
    export runtime_check, RUNTIME_CHECKS

    function runtime_check()
        dir = mktempdir()
        runtime = joinpath(dir, "runtime")
        mkpath(joinpath(runtime, "stm"))
        write(joinpath(runtime, "__init__.py"), join(PythonServices._py_runtime_init(
            "# Runtime invariant fixture", "fixture",
            ["stm" => (; kind="stan"), "jxm" => (; kind="jax")], ["stan", "jax"]), "\n"))
        write(joinpath(runtime, "stan_model.py"), PythonServices._PY_STAN_RUNTIME)
        write(joinpath(runtime, "jax_model.py"), PythonServices._PY_JAX_RUNTIME)
        write(joinpath(runtime, "stm", "model.stan"), "")
        script = joinpath(dir, "check.py")
        write(script, RUNTIME_CHECKS)
        python = get(ENV, "PYTHONSERVICES_TEST_PYTHON", something(Sys.which("python3"), "python3"))
        output = IOBuffer()
        ok = success(pipeline(ignorestatus(`$python -I $script`); stdout=output, stderr=output))
        (; ok, output=String(take!(output)))
    end

    const RUNTIME_CHECKS = raw"""
import copy
import importlib
import importlib.util
import itertools
import hashlib
import json
import sys
import threading
import types
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from unittest.mock import patch


class Array(list):
    @property
    def shape(self):
        return (len(self),)

    def tolist(self):
        return list(self)


# Install every optional runtime import before any generated runtime loads.
# Missing stub methods fail: accidentally starting an actual fit cannot pass.
for name in (
    "bridgestan", "nutpie", "nutpie.compile_stan", "numpy",
    "jax", "jax.numpy", "numpyro", "numpyro.infer",
):
    sys.modules[name] = types.ModuleType(name)
sys.modules["bridgestan"].StanModel = object
sys.modules["nutpie"]._lib = types.SimpleNamespace()
sys.modules["nutpie.compile_stan"].CompiledStanModel = object
sys.modules["numpyro.infer"].MCMC = object
sys.modules["numpyro.infer"].NUTS = object
sys.modules["numpy"].array = list
sys.modules["numpy"].asarray = Array
sys.modules["jax.numpy"].asarray = lambda values, **kw: Array(values)
sys.modules["jax.numpy"].float64 = float
sys.modules["jax"].vmap = lambda f: lambda rows: Array(map(f, rows))

serial = itertools.count()
root = Path(__file__).parent / "runtime"


outputs = [
    dict(name=name, generative=role, dims=[], fields=[],
         block="parameters" if role == "posterior" else "generated_quantities")
    for name, role in (("a", "posterior"), ("b", "posterior"),
                       ("prediction", "draw"), ("likelihood", "pointwise_loglik"))
]
metadata_format = "bridgestan-output-metadata/1"
interface = dict(
    format="stanblocks-interface/2", source_sha256=hashlib.sha256(b"").hexdigest(),
    runtime_metadata=dict(provider="bridgestan", format=metadata_format,
                          python_method="output_metadata"),
    data=[], parameters=["a", "b"], outputs=outputs,
)
(root / "stm" / "interface.json").write_text(json.dumps(interface))


def load_runtime():
    # Each case starts with a genuinely cold service cache.
    name = f"runtime_fixture_{next(serial)}"
    spec = importlib.util.spec_from_file_location(name, root / "__init__.py")
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    spec.loader.exec_module(module)
    return module


class Instance:
    def output_metadata(self):
        return dict(format=metadata_format, outputs=[
            dict(name=o["name"], block=o["block"], type={"name": "real"})
            for o in outputs
        ])

    def new_rng(self, seed):
        return seed

    def param_names(self, **kw):
        names = ["a", "b"]
        return names + ["prediction", "likelihood"] if kw else names

    def param_unconstrain(self, values):
        return values

    def param_constrain(self, theta, **kw):
        return [*theta, theta[0], theta[1]]


class RuntimeInvariants(unittest.TestCase):
    def test_concurrent_first_use_shares_wrappers_and_compile_lock(self):
        runtime = load_runtime()
        stan = importlib.import_module(runtime.__name__ + ".stan_model")
        constructor = stan.StanModel
        entered, release, second_call = (
            threading.Event() for _ in range(3)
        )
        created, compiled = [], []

        def delayed(directory):
            wrapper = constructor(directory)
            created.append(wrapper)
            entered.set()
            if not release.wait(5):
                raise TimeoutError("constructor was not released")
            return wrapper

        def compile_model(path, **kw):
            compiled.append(path)
            return path.with_suffix(".so")

        function = getattr(
            runtime.load_models, "__wrapped__", runtime.load_models
        )

        def use(profile=False):
            def entered_load(frame, event, arg):
                if event == "call" and frame.f_code is function.__code__:
                    second_call.set()

            if profile:
                sys.setprofile(entered_load)
            try:
                models = runtime.load_models()
                return models, models.stm.library
            finally:
                sys.setprofile(None)

        with patch.object(stan, "StanModel", delayed), patch.object(
            sys.modules["bridgestan"], "compile_model", compile_model,
            create=True,
        ), ThreadPoolExecutor(max_workers=2) as pool:
            first = pool.submit(use)
            try:
                self.assertTrue(entered.wait(5))
                second = pool.submit(use, True)
                # The second caller enters load_models while the first
                # constructor is blocked; no scheduler sleeps are needed.
                self.assertTrue(second_call.wait(5))
            finally:
                release.set()
            a, library_a = first.result(timeout=5)
            b, library_b = second.result(timeout=5)
        self.assertIs(a, b)
        self.assertIs(a.stm, b.stm)
        self.assertIs(a.jxm, b.jxm)
        self.assertIs(a.stm._lock, b.stm._lock)
        self.assertIs(runtime.load_models(), a)
        self.assertEqual(len(created), 1)
        self.assertEqual(len(compiled), 1)
        self.assertEqual(library_a, library_b)

    def test_failed_initialization_retries(self):
        runtime = load_runtime()
        stan = importlib.import_module(runtime.__name__ + ".stan_model")
        constructor = stan.StanModel
        with patch.object(stan, "StanModel", side_effect=RuntimeError("bad")):
            with self.assertRaisesRegex(RuntimeError, "bad"):
                runtime.load_models()
        with patch.object(stan, "StanModel", wraps=constructor) as create:
            models = runtime.load_models()
            self.assertIs(runtime.load_models(), models)
            self.assertEqual(create.call_count, 1)

    def test_stan_draw_columns(self):
        model = load_runtime().load_models().stm
        for operation, key, values in (
            (model.predict, "prediction", [1.0, 3.0]),
            (model.log_likelihood, "likelihood", [2.0, 4.0]),
        ):
            draws = {"a": [1.0, 3.0], "b": [2.0, 4.0]}
            original = copy.deepcopy(draws)
            with patch.object(model, "instance", return_value=Instance()):
                self.assertEqual(operation({}, draws), {key: values})
            self.assertEqual(draws, original)
            with patch.object(model, "instance") as instance:
                self.assertEqual(operation({}, {"a": [], "b": []}), {key: []})
                instance.assert_not_called()
            # One value per draw is the generated Draws schema's contract.
            # Check longer, shorter and mixed-empty columns in both orders.
            for a, b in ((1, 2), (2, 1), (0, 1), (1, 0)):
                with self.subTest(operation=key, lengths=(a, b)):
                    draws = {"a": [1.0] * a, "b": [2.0] * b}
                    original = copy.deepcopy(draws)
                    with patch.object(model, "instance") as instance:
                        with self.assertRaisesRegex(ValueError, "same length"):
                            operation({}, draws)
                        instance.assert_not_called()
                    self.assertEqual(draws, original)

    def test_jax_draw_columns(self):
        model = load_runtime().load_models().jxm
        model._module = types.SimpleNamespace(
            DATA={}, prepare_data=lambda: {},
            log_likelihood=lambda row: row[0],
        )
        draws = {"unconstrained": [[1.0], [3.0]], "a": [1.0, 3.0]}
        original = copy.deepcopy(draws)
        self.assertEqual(
            model.log_likelihood({}, draws), {"log_likelihood": [1.0, 3.0]}
        )
        self.assertEqual(draws, original)
        with patch.object(model, "data") as prepare:
            self.assertEqual(
                model.log_likelihood({}, {"unconstrained": [], "a": []}),
                {"log_likelihood": []},
            )
            prepare.assert_not_called()
        for u, a in ((1, 2), (2, 1), (0, 1), (1, 0)):
            with self.subTest(lengths=(u, a)):
                draws = {"unconstrained": [[1.0]] * u, "a": [1.0] * a}
                original = copy.deepcopy(draws)
                with patch.object(model, "data") as prepare:
                    with self.assertRaisesRegex(ValueError, "same length"):
                        model.log_likelihood({}, draws)
                    prepare.assert_not_called()
                self.assertEqual(draws, original)


unittest.main(verbosity=2)
"""
end

@testitem "generated model runtime initialization and draw invariants" setup=[RuntimeInvariantFixtures] tags=[:unit] begin
    result = runtime_check()
    result.ok || println(result.output)
    @test result.ok
    @test occursin("Ran 4 tests", result.output)
end

@testitem "Stan output shapes follow the request binding" setup=[PythonServiceFixtures] tags=[:unit] begin
    using PythonServices
    python = get(ENV, "PYTHONSERVICES_TEST_PYTHON", something(Sys.which("python3"), "python3"))
    script = joinpath(@__DIR__, "support", "stan_shapes.py")
    mktempdir() do dir
        runtime = joinpath(dir, "stan_model.py")
        write(runtime, PythonServices._PY_STAN_RUNTIME)
        result = run_python(python, dir, "-I", script, runtime)
        result.ok || println(result.output)
        @test result.ok
        @test occursin("Ran 7 tests", result.output)
    end
end
