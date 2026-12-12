# PythonServices.jl

Generate a standalone FastAPI service from an OpenAPI document, with pydantic models, typed endpoints, a backend interface, Docker packaging, and executable contract tests.

```julia
using PythonServices
import JSON

document = JSON.parsefile("openapi.json")
python_service(document, "service";
    package="my_service", copyright="2026 Jane Doe")
```

The document can be an `AbstractDict` or a `NamedTuple`. Its `info.title` and `info.version` determine the generated package's metadata. Generation leaves the input unchanged. `openapi_url` and `docs_url` default to `/openapi.json` and `/docs`; a default occupied by an operation is disabled. Pass a path explicitly to use it for the document or Swagger UI, or `nothing` to disable it.

With HTMXObjects loaded, the existing app-type call is available:

```julia
using HTMXObjects
using PythonServices: python_service

python_service(ApiV1, "service";
    package="my_service", copyright="2026 Jane Doe",
    title="My API", version="1.0.0")
```

The adapter uses `openapi(ApiV1)` and preserves the app's `OpenAPIRoutes` and `SwaggerRoutes` mount paths. HTMXObjects is optional; document-only generation does not load it.

Declare JSON routes with `::JSONResponse{T}` and return the value. An untyped `MIMEResponse` can leave the response body out of OpenAPI. The generator treats a success without `content` as bodyless, including HTTP 200.

## Implement the backend

Services generated with PythonServices 0.1.4 require Python 3.11+, FastAPI 0.165.0+ and Pydantic 2.14.4+. Services with models require Python 3.12+. Regenerate and reinstall the service to pick up generator changes.

Generation writes `<package>/{models,backend,app}.py`, the original document, `pyproject.toml`, a Dockerfile, a README, a license, and `tests/test_contract.py`. Override the keyword-only methods of `Backend` in your own module, then set `MY_SERVICE_BACKEND=module:ClassName`. Unimplemented methods answer HTTP 501. `CallerFault(status, message)` returns a caller-facing error.

```sh
cd service
python -m pip install '.[test]'
python -m pytest
uvicorn my_service.app:create_app --factory
```

Generated Python uses at most 79 columns. The default output license is GPL-3.0-or-later; `license="GPL-3.0-only"` and `license="MIT"` are also supported. The Julia package itself is MIT-licensed.

Request parameter names that collide with generated bindings (`self`, `backend`, and `unimplemented`) gain a trailing underscore in Python, with a numeric suffix if needed for uniqueness. Their query, path, and form names stay unchanged. This correction requires PythonServices 0.1.1 or later.

From PythonServices 0.1.4, an operation may accept both JSON and URL-encoded forms when the two media entries describe the same object schema, as current HTMXObjects routes do. Both formats call the same backend keyword arguments and share validation. Repeated form keys supply array fields. Different schemas for the two encodings are rejected during generation.

Where the document declares multiple successful responses, return `BackendResponse(status, body)` from the generated backend module to select a status. A bare return selects a declared 200. If several successes omit 200, select one explicitly. Each body must match its status schema. Use `None` for a bodyless status.

### Missing values and explicit nulls

- An omitted property or parameter takes its declared default, or `None` if it has none. Generated wheels include `py.typed`. Check for `None` before using a value whose type includes it. For Pydantic models, `model_fields_set` distinguishes an omitted field from one explicitly supplied.
- A required body must be present. A JSON body or property accepts `null` only if its schema permits it. Invalid requests return 422 before the backend runs.
- A supplied URL-encoded form must include all required fields. Omitting an optional form passes every form keyword to the backend with its default or `None`.
- Responses omit unset fields and preserve supplied values, including explicit defaults and allowed nulls. Invalid model values cause HTTP 500 even after assignment or `model_copy(update=...)`.

## Statistical models

Pass `models=(; name=model, ...)` to add `/models/<name>/fit`, `/predict`, and `/log_likelihood` for the operations each model supports. Requests carry data and draws; the service keeps no fitted state. Custom backend methods can call `self.models.<name>`.

- Load StanBlocks 0.2.99 or later for SLIC models, Stan models, or model descriptors. The generated service pins the [BridgeStan 2.9.3 fork](https://github.com/nsiccha/bridgestan/tree/d2c7932abca1d4340a544b39a8fcf706e24d9171) and nutpie 0.16.11. Predictions and log likelihoods recompute transformed parameters using the request's data.
- Load ReactiveKernelsPPL for bound RKPPL models or structural plans. The generated service runs the emitted JAX module through NumPyro, exposing fitting and log likelihoods. From PythonServices 0.1.4, fit initialization uses the module's `dimension(prepared)` API so parameter counts follow the request's data.

Regenerate Stan bundles together and rebuild the model library. The runtime verifies the program digest in `stanblocks-interface/2` and reads `output_metadata()` once from the BridgeStan instance bound to the request. A draw of `matrix[N, 0]` returns `[[], []]` for N=2 and `[[], [], []]` for N=3. Tuple fields use the interface's labels. Export-time lengths and textual size expressions never supply request sizes. This covers physical axes only. Grouping ragged outputs requires separate information.

The pinned Python package downloads its matching native source (`0f6fe82614e8`) during preparation. The Docker build uses the same downloader. An explicit `BRIDGESTAN` must select compatible sources. Missing metadata, stale program interfaces and incompatible coordinates raise errors.

By default, generation emits two reference draws and their Julia log likelihoods for the Python tests. For Stan this compiles the model with BridgeStan. `reference_draws=0` disables reference generation. The Dockerfile prepares model artifacts during its build.

## Verification

The default Docker image uses Python 3.14, the newest Python with published nutpie wheels. Pass `python="3.15"` for a service without Stan models; installing nutpie on Python 3.15 requires a source build, which this update has not verified.

Install `test/requirements.txt` into a Python environment and set `PYTHONSERVICES_TEST_PYTHON` to its executable. Prepare the Julia environment with `julia test/provision.jl /path/to/test-env --core`, then run `julia --project=/path/to/test-env test/runtests.jl`. Without the Python dependencies, the Python checks report skips.

To exercise both runtimes, also install `test/requirements-models.txt` and set `PYTHONSERVICES_TEST_PYTHON_MODELS=1`; any skipped runtime check then fails. For the optional Julia extensions, `julia test/provision.jl /path/to/test-env` prepares a separate environment with pinned public dependencies. Run:

```sh
PYTHONSERVICES_TEST_HTMX=1 \
PYTHONSERVICES_TEST_MODELS=/path/to/test-env \
PYTHONSERVICES_TEST_PYTHON=/path/to/venv/bin/python \
PYTHONSERVICES_TEST_PYTHON_MODELS=1 \
julia --project=/path/to/test-env test/runtests.jl
```

The provisioning revisions record the 2 December dependency checks with the StanBlocks pin refreshed on 12 December. Both modes select the published `nsiccha/PrecompileTools.jl` `dogfood` revision of current 1.4.0 that preserves Julia 1.10/1.11 support; the registered 1.4.0 release requires Julia 1.12. This is a compatibility extension, not an upstream support-policy bug. Set `JULIA_PKG_PRECOMPILE_AUTO=0` when only resolving the environment. This does not run models; the model tests above do.

The extraction preserves HTMXObjects' generator behavior. It does not translate Julia route bodies: business logic belongs in the backend. The supported OpenAPI schema surface includes component references, objects, arrays, dictionaries, nullable values, enums, and date/time values; unsupported schema types raise an error.
