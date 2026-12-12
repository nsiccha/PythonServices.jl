"""Check request-dependent initialization without importing a sampler."""

import importlib.util
import sys
import types
import unittest
from unittest.mock import patch


def load_runtime(path):
    jax = types.ModuleType("jax")
    jax.random = types.SimpleNamespace(PRNGKey=lambda seed: seed)
    jnp = types.ModuleType("jax.numpy")
    jnp.zeros = lambda shape: types.SimpleNamespace(
        shape=(shape,) if isinstance(shape, int) else shape
    )
    numpyro = types.ModuleType("numpyro")
    infer = types.ModuleType("numpyro.infer")
    infer.MCMC = infer.NUTS = None
    modules = {
        "jax": jax,
        "jax.numpy": jnp,
        "numpy": types.ModuleType("numpy"),
        "numpyro": numpyro,
        "numpyro.infer": infer,
    }
    spec = importlib.util.spec_from_file_location("jax_model", path)
    runtime = importlib.util.module_from_spec(spec)
    with patch.dict(sys.modules, modules):
        spec.loader.exec_module(runtime)
    return runtime


RUNTIME = load_runtime(sys.argv.pop(1))


class DynamicLayoutTests(unittest.TestCase):
    def check_layout(self, static):
        prepared_calls, dimension_calls, runs = [], [], []

        def prepare_data(width):
            prepared = {"width": width}
            prepared_calls.append(prepared)
            return prepared

        def dimension(prepared):
            self.assertIs(prepared, prepared_calls[-1])
            dimension_calls.append(prepared)
            return 5 if static else prepared["width"]

        module = types.SimpleNamespace(
            DATA={"width": {}},
            prepare_data=prepare_data,
            dimension=dimension,
            log_density=lambda u, **data: 0.0,
        )
        if static:
            module.DIMENSION = 5

        class FakeMCMC:
            def __init__(self, kernel, **options):
                self.options = options

            def run(self, key, *, init_params):
                runs.append((key, init_params.shape, self.options))

            def get_samples(self):
                return "sample-sentinel"

        model = RUNTIME.JaxModel("unused")
        model._module = module
        model.draws = lambda samples, prepared: (samples, prepared)
        with patch.object(RUNTIME, "MCMC", FakeMCMC), patch.object(
            RUNTIME, "NUTS", lambda **kwargs: kwargs
        ):
            for chains in (1, 3):
                for width in (2, 7):
                    with self.subTest(static=static, chains=chains, width=width):
                        result = model.fit(
                            {"width": width}, chains=chains,
                            samples=4, warmup=6, seed=19,
                        )
                        size = 5 if static else width
                        shape = (size,) if chains == 1 else (chains, size)
                        self.assertEqual(runs[-1][0:2], (19, shape))
                        self.assertEqual(runs[-1][2]["num_chains"], chains)
                        self.assertEqual(runs[-1][2]["num_samples"], 4)
                        self.assertEqual(runs[-1][2]["num_warmup"], 6)
                        self.assertEqual(result[0], "sample-sentinel")
                        self.assertIs(result[1], prepared_calls[-1])
        self.assertEqual(len(prepared_calls), 4)
        self.assertEqual(len(dimension_calls), 4)
        self.assertEqual(len(runs), 4)

    def test_dynamic_layout_without_static_dimension(self):
        self.check_layout(static=False)

    def test_static_layout_uses_the_same_prepared_data_api(self):
        self.check_layout(static=True)


if __name__ == "__main__":
    unittest.main()
