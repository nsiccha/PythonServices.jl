# Changelog

## 0.1.1

- Escape request parameter names `self`, `backend`, and `unimplemented` in generated Python signatures. Preserve their original query, path, and form names through aliases, including when a suffixed name is also present. These inputs previously produced invalid Python, failed endpoint calls, or errors instead of the default HTTP 501 response.

## 0.1.0

- Extract the FastAPI service generator and BridgeStan/nutpie and NumPyro runtimes from HTMXObjects 0.1.41.
- Generate services directly from OpenAPI documents represented by dictionaries or named tuples. Preserve document metadata and unrelated components when adding model endpoints.
- Keep `python_service(AppType, dir; ...)` through an optional HTMXObjects extension. StanBlocks and ReactiveKernelsPPL model support also loads through optional extensions.

Source: HTMXObjects commit `d2a86956a221035c4f1b9ac629836e90ae77a2b5`.
