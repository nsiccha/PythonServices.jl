using TestItemRunner

# Optional integrations run in a project that supplies their weak dependencies.
const RUN_HTMX = get(ENV, "PYTHONSERVICES_TEST_HTMX", "") == "1"
@run_package_tests filter=ti -> (RUN_HTMX || :htmx ∉ ti.tags) verbose=true
