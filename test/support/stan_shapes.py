"""Standard-library checks against the generated module. No Stan evaluation."""

import copy
import hashlib
import importlib.util
import json
import sys
import tempfile
import threading
import types
import unittest
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from unittest.mock import Mock, patch

for name in ("bridgestan", "nutpie", "nutpie.compile_stan", "numpy"):
    sys.modules[name] = types.ModuleType(name)
sys.modules["bridgestan"].StanModel = object
sys.modules["nutpie"]._lib = object()
sys.modules["nutpie.compile_stan"].CompiledStanModel = object
sys.modules["numpy"].array = list
spec = importlib.util.spec_from_file_location("stan_model", sys.argv.pop())
stan = importlib.util.module_from_spec(spec)
spec.loader.exec_module(stan)

SOURCE = b"fixture program"
PARAM = "parameters"
GQ = "generated_quantities"
FORMAT = "bridgestan-output-metadata/1"


def output(name, rank=0, fields=None, block=GQ, role="draw"):
    # Deliberately unrelated export sizes and unevaluable size text.
    return dict(name=name, block=block, generative=role, dims=[99] * rank,
                size=["not a request size"] * rank, fields=fields or [])


def field(i, *args):
    return dict(output(*args), key=str(i))


def matrix(n, m):
    return dict(name="matrix", rows=n, cols=m)


def record(*children):
    return dict(name="tuple", num_elements=len(children),
                element_types=list(children))


REAL = dict(name="real")
INTERFACE = dict(
    format="stanblocks-interface/2",
    source_sha256=hashlib.sha256(SOURCE).hexdigest(),
    runtime_metadata=dict(provider="bridgestan", format=FORMAT,
                          python_method="output_metadata"),
    data=[dict(name="ids", supplied=True, encoding="value")],
    parameters=["a"],
    outputs=[
        output("a", block=PARAM, role="posterior"),
        output("grid", 2),
        output("derived", 2, role="pointwise_loglik"),
        output("outer", 2),
        output("ordinary", 2),
        output("square", 2),
        output("nested", 0, [
            field(1, "grid", 2),
            field(2, "record", 0, [field(1, "value"), field(2, "xs", 1)]),
        ]),
        output("pairs", 1, [field(1, "left"), field(2, "right", 2)]),
    ],
)


class Bound:
    def __init__(self, ids):
        n = len(ids)
        j = max(ids, default=0)
        self.calls = 0
        self.columns = ["a", "ordinary.1.1", "ordinary.2.1",
                        "ordinary.1.2", "ordinary.2.2", "square.1.1",
                        "square.2.1", "square.1.2", "square.2.2",
                        "nested:2:1", "nested:2:2.1"]
        self.columns.extend(f"pairs.{i + 1}:1" for i in range(n))
        self.flat = [1, 11, 21, 12, 22, 1, 2, 3, 4, 17, 18, *range(n)]
        nodes = [
            REAL, matrix(n, 0), matrix(j, 0), matrix(0, n),
            matrix(2, 2), matrix(2, 2),
            record(matrix(j, 0), record(REAL, dict(name="vector", length=1))),
            dict(name="array", length=n,
                 element_type=record(REAL, matrix(n, 0))),
        ]
        self.metadata = dict(format=FORMAT, outputs=[
            dict(name=o["name"], block=o["block"], type=node)
            for o, node in zip(INTERFACE["outputs"], nodes, strict=True)
        ])

    def output_metadata(self):
        self.calls += 1
        if self.calls != 1:
            raise AssertionError("expected one metadata call per instance")
        return self.metadata

    def param_names(self, **kw):
        return self.columns if kw else ["a"]

    def new_rng(self, seed):
        return seed

    def param_unconstrain(self, values):
        assert self.calls == 1 and values == [1]
        return values

    def param_constrain(self, theta, **kw):
        return self.flat


class Shapes(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        (self.root / "model.stan").write_bytes(SOURCE)
        (self.root / "interface.json").write_text(json.dumps(INTERFACE))
        self.model = stan.StanModel(self.root)
        self.model.instance = lambda data: Bound(data["ids"])

    def test_one_draw_rebinding(self):
        for n in (2, 3):
            result = self.model.predict({"ids": [1] * n}, {"a": [1]})
            self.assertEqual(result["grid"], [[[]] * n])

    def test_parameter_coordinates(self):
        pair = output("pair", 0, [field(1, "x"), field(2, "cov", 2)],
                      PARAM, "posterior")
        interface = dict(INTERFACE, parameters=["pair"], outputs=[pair])
        model = Mock(spec=["output_metadata", "param_names"])
        model.output_metadata.return_value = dict(format=FORMAT, outputs=[
            dict(name="pair", block=PARAM, type=record(REAL, matrix(2, 2)))
        ])
        columns = ["pair:1", "pair:2.1.1", "pair:2.2.1", "pair:2.1.2",
                   "pair:2.2.2"]
        model.param_names.return_value = columns
        layout = stan.OutputLayout(model, interface)
        found = {"pair": []}
        layout.append(found, [1, 2, 3, 4, 5])
        self.assertEqual(found, {"pair": [{"x": 1, "cov": [[2, 4], [3, 5]]}]})
        self.assertEqual(layout.draw(found, 0), [1, 2, 3, 4, 5])
        model.param_names.side_effect = [columns[:-1], columns]
        with self.assertRaisesRegex(ValueError, "coordinate"):
            stan.OutputLayout(model, interface)

    def test_simultaneous_requests(self):
        barrier = threading.Barrier(3)

        def bind(data):
            model = Bound(data["ids"])
            barrier.wait(timeout=10)
            return model

        self.model.instance = bind

        def predict(n):
            return self.model.predict({"ids": [4] * n}, {"a": [1, 1]})

        with ThreadPoolExecutor(3) as pool:
            results = list(pool.map(predict, [2, 3, 0]))
        for n, result in zip([2, 3, 0], results):
            self.assertEqual(result["grid"], [[[]] * n] * 2)
            self.assertEqual(result["outer"], [[], []])
            self.assertEqual(result["ordinary"], [[[11, 12], [21, 22]]] * 2)
            self.assertEqual(result["square"], [[[1, 3], [2, 4]]] * 2)
            self.assertEqual(result["nested"], [
                {"grid": [[]] * (4 if n else 0),
                 "record": {"value": 17, "xs": [18]}}
            ] * 2)
            self.assertEqual(result["pairs"], [
                [{"left": i, "right": [[]] * n} for i in range(n)]
            ] * 2)
            self.assertIsNot(result["grid"][0], result["grid"][1])
        self.assertEqual(self.model.interface, INTERFACE)

    def test_transformed_data(self):
        for j in (2, 5):
            result = self.model.log_likelihood({"ids": [1, j]}, {"a": [1]})
            self.assertEqual(result, {"derived": [[[]] * j]})

    def test_metadata_only_and_empty_parameters(self):
        interface = dict(INTERFACE, parameters=["grid"], outputs=[
            output("grid", 2, block=PARAM, role="posterior")
        ])
        model = Mock(spec=["output_metadata", "param_names", "param_num"])
        model.output_metadata.return_value = dict(format=FORMAT, outputs=[
            dict(name="grid", block=PARAM, type=matrix(3, 0))
        ])
        model.param_names.return_value = [""]
        model.param_num.return_value = 0
        layout = stan.OutputLayout(model, interface, parameters_only=True)
        model.output_metadata.assert_called_once_with()
        found = {"grid": []}
        layout.append(found, [])
        self.assertEqual(found["grid"], [[[], [], []]])
        self.assertEqual(layout.draw(found, 0), [])
        with self.assertRaisesRegex(ValueError, "shape"):
            layout.draw({"grid": [[[]]]}, 0)

    def test_bundle_capability(self):
        requirement = INTERFACE["runtime_metadata"]
        for change in (dict(format="old"), dict(source_sha256="wrong"),
                       dict(runtime_metadata={}),
                       dict(runtime_metadata=dict(requirement, format="new"))):
            with self.subTest(change=change), self.assertRaises(ValueError):
                stan.check_interface(dict(INTERFACE, **change), SOURCE)
        with self.assertRaisesRegex(RuntimeError, "output_metadata"):
            stan.OutputLayout(object(), INTERFACE)
        (self.root / "model.stan").write_bytes(b"other program")
        with self.assertRaisesRegex(ValueError, "model.stan"):
            stan.StanModel(self.root)

    def test_metadata_and_coordinates_fail_before_evaluation(self):
        for case in ("format", "missing", "name", "block", "rank", "type",
                     "field", "arity", "negative", "bool", "fractional",
                     "duplicate", "absent", "outside", "extra", "zero"):
            instance = Bound([])
            rows = instance.metadata["outputs"]
            grid = rows[1]["type"]
            interface = copy.deepcopy(INTERFACE)
            if case == "format":
                instance.metadata["format"] = "new"
            elif case == "missing":
                rows.pop()
            elif case in ("name", "block"):
                rows[1][case] = "wrong"
            elif case == "rank":
                grid.update(name="vector", length=1)
            elif case == "type":
                # Unsupported even below a zero-length array of tuples.
                rows[-1]["type"]["element_type"]["element_types"][1] = {
                    "name": "unknown"
                }
            elif case == "field":
                interface["outputs"][-1]["fields"][1]["key"] = "1"
            elif case == "arity":
                rows[-2]["type"]["num_elements"] = 3
            elif case in ("negative", "bool", "fractional"):
                grid["cols"] = {"negative": -1, "bool": True,
                                "fractional": 1.5}[case]
            elif case == "absent":
                instance.columns.pop()
            elif case == "duplicate":
                instance.columns.append("a")
            elif case == "extra":
                instance.columns.append("bad")
            else:
                instance.columns[1] = (
                    "grid.1.1" if case == "outside" else "ordinary.0.1"
                )
            with self.subTest(case=case), self.assertRaises(ValueError):
                with patch.object(instance, "new_rng",
                                  side_effect=AssertionError):
                    self.model.interface = interface
                    self.model.instance = lambda data: instance
                    self.model.predict({"ids": []}, {"a": [1]})


if __name__ == "__main__":
    unittest.main(verbosity=2)
