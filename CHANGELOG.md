# Changelog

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
