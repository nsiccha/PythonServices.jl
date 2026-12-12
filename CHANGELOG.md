# Changelog

## 0.1.4

- Reconstruct Stan outputs from each request's bound BridgeStan metadata, including empty matrix rows, nested tuples and arrays of tuples. Check program identity and coordinate agreement. Regenerate with StanBlocks 0.2.99+ and rebuild the library with the pinned BridgeStan 2.9.3 fork.
- Preserve sole successful response statuses, empty bodies, headers, cookies, path-level parameters, HEAD/OPTIONS/TRACE, and omitted operation IDs in generated services and their contract tests. Optional parameters default to absent.
- Support every declared concrete success response with status-specific validation. For operations with multiple successes, backends select one with `BackendResponse(status, body)`; bare values use declared 200, and require explicit selection when 200 is absent.
- Keep generated operation, model, and helper names distinct. Support scalar, array, map, and boolean-true component aliases, escaped schema references, additional-property validation, and common numeric/string/array constraints. Unsupported schema constructs fail before artifacts are written.
- Split long Python string literals in linear space and time, including unbroken and escaped Unicode text.
- Preserve allowed extra fields when backends return model instances, including inside lists and dictionaries.
- Accept equivalent JSON and URL-encoded request bodies from current HTMXObjects OpenAPI documents. Both encodings validate through the same generated fields and preserve the backend's keyword arguments, aliases, defaults, and repeated array fields.
- Refresh the generated Python dependency floors to the current releases and use HTTPX2 for the test client. Ordinary services require Python 3.11 or later; model services require Python 3.12 or later. Generated Dockerfiles default to Python 3.14, the newest version with published nutpie wheels.
- Update the optional Julia integration environment to the maintained package revisions, including ReactiveKernelsPPL's MutatingFunctions dependency. Keep Julia 1.10 coverage explicit and update the workflow actions. Model CI installs the shared model requirements file.
- Adopt published Treebars and StanBlocks support for OrderedCollections 2, including StanBlocks' shared descriptor semantics and LogExpFunctions implementation.
- Provision plain and integration tests with the published PrecompileTools 1.4.0 compatibility extension for Julia 1.10/1.11. The `--core` provisioning mode supplies the plain CI job without optional model packages.
- Refresh registered direct and indirect dependencies when reusing a test environment, retaining the selected source commits and precompiling only after provisioning finishes.
- Initialize generated JAX fits from the emitted module's `dimension(prepared)` API so parameter counts follow each request's data. Static and data-dependent layouts use the same path, including multi-chain initialization.
- Share one generated model registry across concurrent first calls, retry failed initialization, and reject unequal draw-column lengths before model evaluation. Empty draw batches return empty results directly.
- Wrap larger model registries within the generated source line limit while preserving model order.
- Generate Python packaging metadata with Julia's TOML standard library while preserving package values and bundled model artifacts.

## 0.1.3

- Validate returned Pydantic models after assignment or copying, including models in lists and dictionaries. Invalid responses return 500. Unset fields stay absent and aliases, explicit defaults and allowed nulls survive.
- Include Python type information in wheels. Model attributes and backend arguments expose possible `None` values from omission while keeping the document's rules for explicit nulls.
- Check form presence separately from required fields. Omitting an optional form passes the existing backend keywords with defaults or `None`. Generated contract tests compare `requestBody.required` for JSON and forms.
- Distinguish an absent JSON body from literal `null`. Regenerated services require Python 3.11+, FastAPI 0.165.0+ and Pydantic 2.9.0+. Stan services still require Python 3.12+.

## 0.1.2

- Keep optional and nullable independent in generated services. An optional property or parameter that the document does not declare nullable may be left out but is no longer typed `T | None`: FastAPI documents it as the document does, so the generated contract test passes, and a request sending `null` for it answers 422. Responses leave out every optional field the backend did not set (`response_model_exclude_unset`), instead of sending `null`, or its default where the document declares one; a backend returning `None` for a field that is not nullable fails response validation. Nullable and required fields, and request defaults, are unchanged.
- Treat a parameter without `required` as optional, as OpenAPI defines, instead of failing generation. A path parameter must be required, and `required` must be a boolean; other documents are refused before files are written.

## 0.1.1

- Escape request parameter names `self`, `backend`, and `unimplemented` in generated Python signatures. Preserve their original query, path, and form names through aliases, including when a suffixed name is also present. These inputs previously produced invalid Python, failed endpoint calls, or errors instead of the default HTTP 501 response.

## 0.1.0

- Extract the FastAPI service generator and BridgeStan/nutpie and NumPyro runtimes from HTMXObjects 0.1.41.
- Generate services directly from OpenAPI documents represented by dictionaries or named tuples. Preserve document metadata and unrelated components when adding model endpoints.
- Keep `python_service(AppType, dir; ...)` through an optional HTMXObjects extension. StanBlocks and ReactiveKernelsPPL model support also loads through optional extensions.

Source: HTMXObjects commit `d2a86956a221035c4f1b9ac629836e90ae77a2b5`.
