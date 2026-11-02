module PythonServicesHTMXObjectsExt

import PythonServices
using HTMXObjects: HTMXObjects, openapi, OpenAPIRoutes, SwaggerRoutes

function PythonServices.python_service(T::Type, dir::AbstractString;
        title::AbstractString="", version::AbstractString="1.0.0",
        description=nothing, servers=[], kwargs...)
    document = openapi(T; title, version, description, servers)
    openapi_url, docs_url = _py_document_urls(T, Set(keys(document.paths)))
    PythonServices.python_service(document, dir; openapi_url, docs_url, kwargs...)
end

# The paths `T` serves its own document and Swagger page at: an
# `OpenAPIRoutes` or `SwaggerRoutes` mount, else FastAPI's defaults when no
# operation uses them.
function _py_document_urls(::Type{T}, paths) where {T}
    mounts = Any[]
    hasmethod(HTMXObjects.DynamicObjects.meta, Tuple{Type{T}}) &&
        HTMXObjects._reflect_walk!(mounts, T, ""; enrich=(owner, route, _parents) -> (owner, route))
    function url(type, default)
        mounted = [r.path for (o, r) in mounts if o <: type]
        isempty(mounted) || return first(mounted)
        default in paths ? nothing : default
    end
    url(OpenAPIRoutes, "/openapi.json"), url(SwaggerRoutes, "/docs")
end

end
