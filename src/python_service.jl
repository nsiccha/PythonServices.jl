# --- Python service: a FastAPI package generated from an app's OpenAPI document ---
#
# `python_service(document, dir; …)` writes a standalone Python package serving
# the operations its OpenAPI document describes (user decision `1iheds0`): pydantic models
# from `components.schemas`, one FastAPI endpoint per operation, and a
# `Backend` class with one method per operation that computes the answers. The
# document is the single source: the package ships it as `openapi.json`, serves
# it verbatim, and its contract test checks that the generated code still
# matches it. The `OpenAPIRoutes`/`SwaggerRoutes` mounts become FastAPI's own
# document and Swagger page at the same paths.

const _PY_WIDTH = 79       # PEP 8 line length
const _PY_DOC_WIDTH = 72   # PEP 8 docstring and comment length

const _PY_LICENSES = ("GPL-3.0-or-later", "GPL-3.0-only", "MIT")
const _PY_GPL_TEXT = joinpath(dirname(@__DIR__), "assets", "licenses", "GPL-3.0.txt")

const _PY_KEYWORDS = Set(["False", "None", "True", "and", "as", "assert", "async",
    "await", "break", "class", "continue", "def", "del", "elif", "else", "except",
    "finally", "for", "from", "global", "if", "import", "in", "is", "lambda",
    "nonlocal", "not", "or", "pass", "raise", "return", "try", "while", "with",
    "yield"])

# `BaseModel` attributes a field must not shadow (besides the `model_` prefix).
const _PY_MODEL_ATTRIBUTES = Set(["construct", "copy", "dict", "from_orm", "json",
    "parse_file", "parse_obj", "parse_raw", "schema", "schema_json",
    "update_forward_refs", "validate"])

# Names the generated modules import or define themselves.
const _PY_MODULE_NAMES = Set(["Any", "Annotated", "BaseModel", "RootModel", "ConfigDict", "Field",
    "Literal", "date", "datetime", "Backend", "Models", "CallerFault", "FastAPI", "Form",
    "JSONResponse", "Response", "Path", "Query", "Header", "Cookie", "Body", "Request", "APIRoute", "get_openapi",
    "JsonFormRoute", "FORM_ARRAYS", "_response_value", "BackendResponse", "dataclass",
    "TypeAdapter", "ValidationError", "ResponseValidationError", "_backend_response",
    "_RESPONSES", "_RESPONSE_ADAPTERS", "AfterValidator", "SkipJsonSchema", "TypeAlias", "_Omitted"])

# Locals of `create_app` an endpoint function must not shadow.
const _PY_APP_LOCALS = Set(["app", "backend", "shipped", "served_document",
    "caller_fault", "unimplemented", "document", "load_backend", "models", "_Service",
    "OPENAPI_URL", "DOCS_URL", "NotImplementedError"])

# Bindings used inside generated endpoint and backend method bodies. Keep
# request values distinct from them, retaining their wire names as aliases.
const _PY_PARAM_LOCALS = Set(["self", "backend", "unimplemented", "_backend_response"])

const _PY_METHOD_ORDER = ("get", "post", "put", "patch", "delete", "head", "options", "trace")

# Where each name of a type expression is imported from.
const _PY_TYPE_IMPORTS = Dict("Annotated" => "typing", "Any" => "typing", "TypeAlias" => "typing",
                              "Literal" => "typing", "date" => "datetime",
                              "datetime" => "datetime", "Field" => "pydantic")
const _PY_BUILTIN_TYPES = Set(["list", "dict", "str", "int", "float", "bool", "None"])

# The model classes among the names a file's types use.
_py_model_names(names) =
    sort!([n for n in names if !haskey(_PY_TYPE_IMPORTS, n) && !(n in _PY_BUILTIN_TYPES)])

# --- Reading the document ---
#
# `openapi` mixes NamedTuples (Symbol keys, declared order) and Dicts (String
# keys); these read either by its string key.
_pyget(x::NamedTuple, key::AbstractString, default=nothing) = get(x, Symbol(key), default)
_pyget(x::AbstractDict, key::AbstractString, default=nothing) =
    get(x, key) do
        get(x, Symbol(key), default)
    end
_pyentries(x::NamedTuple) = [(String(k), v) for (k, v) in pairs(x)]
_pyentries(x::AbstractDict) = sort!([(String(k), v) for (k, v) in x]; by=first)

# OpenAPI documents may mix named tuples, dictionaries and JSON parser objects.
# Own all containers before adding model paths or schemas.
_py_document(x::Union{NamedTuple,AbstractDict}) =
    Dict{String,Any}(String(k) => _py_document(v) for (k, v) in pairs(x))
_py_document(x::Union{Tuple,AbstractVector}) = [_py_document(v) for v in x]
_py_document(x) = x

# --- Python source: expressions laid out within the line length ---
#
# Generated code is PEP 8 by construction: an expression is written on one
# line when it fits, otherwise broken inside its brackets, one item per line.

# A string literal, split into implicitly concatenated pieces when too long.
struct _PyStr
    text::String
end

# A type expression: a name (`str`, `ApiHour`), a subscript (`list[…]`,
# `Literal[…]`) or, with `union`, the alternatives `A | B`. A `Literal`'s
# arguments are source text.
struct _PyType
    head::String
    args::Vector{Any}
    union::Bool
end
_pyname(head) = _PyType(head, Any[], false)
_pysub(head, args...) = _PyType(head, Any[args...], false)
function _pyunion(alternatives)
    flat = Any[]
    for t in alternatives
        t isa _PyType && t.union ? append!(flat, t.args) : push!(flat, t)
    end
    unique!(_py_one, flat)
    # `None` last, as written by hand.
    sort!(flat; by=t -> _py_one(t) == "None")
    length(flat) == 1 ? only(flat) : _PyType("|", flat, true)
end

# A call `head(args…)`; arguments are expressions, with `_PyKw` for keywords.
struct _PyCall
    head::String
    args::Vector{Any}
end

# A list value, using the same wrapping rules as calls and type arguments.
struct _PyList
    items::Vector{Any}
end

# A keyword argument in a call, for both inline and wrapped rendering.
struct _PyKw
    key::String
    value::Any
end

struct _PyFormValue
    attribute::String
    default::String
end

function _py_escape(s::AbstractString)
    io = IOBuffer()
    for c in s
        if c == '\\'
            print(io, "\\\\")
        elseif c == '"'
            print(io, "\\\"")
        elseif c == '\n'
            print(io, "\\n")
        elseif c == '\r'
            print(io, "\\r")
        elseif c == '\t'
            print(io, "\\t")
        elseif iscntrl(c) || c in ('\u2028', '\u2029')
            print(io, "\\u", string(UInt32(c); base=16, pad=4))
        else
            print(io, c)
        end
    end
    String(take!(io))
end
_py_literal(s::AbstractString) = "\"" * _py_escape(s) * "\""

# `text` as string literals of at most `width` characters each, broken after
# spaces and newlines where it can be.
function _py_str_chunks(text::AbstractString, width::Integer)
    room = max(width - 2, 8)
    chunks, current = String[], Char[]
    used = 0
    escaped_width(c) = c in ('\\', '"', '\n', '\r', '\t') ? 2 :
        iscntrl(c) || c in ('\u2028', '\u2029') ? 6 : 1
    function flush!()
        isempty(current) || push!(chunks, _py_literal(String(current)))
        empty!(current)
        used = 0
    end
    for word in eachmatch(r"[^ \n]*[ \n]*", text)
        piece = word.match
        isempty(piece) && continue
        size = sum(escaped_width, piece)
        if used + size <= room
            append!(current, piece)
            used += size
            continue
        end
        flush!()
        for c in piece
            size = escaped_width(c)
            used + size > room && flush!()
            push!(current, c)
            used += size
        end
    end
    flush!()
    isempty(chunks) ? [_py_literal("")] : chunks
end

_py_one(x::AbstractString) = x
_py_one(x::_PyStr) = _py_literal(x.text)
_py_one(x::_PyKw) = x.key * "=" * _py_one(x.value)
_py_one(x::_PyFormValue) = "_form." * x.attribute * " if _form is not None else " * x.default
function _py_one(x::_PyType)
    x.union && return join(map(_py_one, x.args), " | ")
    isempty(x.args) ? x.head : x.head * "[" * join(map(_py_one, x.args), ", ") * "]"
end
_py_one(x::_PyCall) = x.head * "(" * join(map(_py_one, x.args), ", ") * ")"
_py_one(x::_PyList) = "[" * join(map(_py_one, x.items), ", ") * "]"

# `x` as source lines: the first continues a line with `avail` characters left
# (`tail` more follow `x` on its last line); later lines carry their own
# indentation, based on the statement's `indent`.
function _py_lines(x, indent::Integer, avail::Integer, tail::Integer=0)
    one = _py_one(x)
    length(one) + tail <= avail ? [one] : _py_break(x, indent, tail)
end

_py_break(x::AbstractString, indent, tail) = [x]
function _py_break(x::_PyFormValue, indent, tail)
    pad = " "^(indent + 4)
    ["(", pad * "_form." * x.attribute, pad * "if _form is not None",
     pad * "else " * x.default, " "^indent * ")"]
end
function _py_break(x::_PyStr, indent, tail)
    pad = " "^(indent + 4)
    ["("; [pad * c for c in _py_str_chunks(x.text, _PY_WIDTH - indent - 4)]; " "^indent * ")"]
end
function _py_break(x::_PyKw, indent, tail)
    lines = _py_lines(x.value, indent, _PY_WIDTH - indent - length(x.key) - 1, tail)
    lines[1] = x.key * "=" * lines[1]
    lines
end
function _py_break(x::_PyType, indent, tail)
    isempty(x.args) && return [_py_one(x)]
    x.union ? _py_block("(", ")", x.args, indent; separator="| ") :
              _py_block(x.head * "[", "]", x.args, indent)
end
_py_break(x::_PyCall, indent, tail) = _py_block(x.head * "(", ")", x.args, indent)
_py_break(x::_PyList, indent, tail) = _py_block("[", "]", x.items, indent)

function _py_block(open, close, items, indent; separator="")
    pad = indent + 4
    lines = [open]
    for (i, item) in enumerate(items)
        prefix = i > 1 ? separator : ""
        suffix = isempty(separator) ? "," : ""
        sub = _py_lines(item, pad, _PY_WIDTH - pad - length(prefix), length(suffix))
        sub[1] = " "^pad * prefix * sub[1]
        sub[end] *= suffix
        append!(lines, sub)
    end
    push!(lines, " "^indent * close)
    lines
end

# Append `x` to the last of `lines`, which is indented by `indent`.
function _py_append!(lines, x, indent; tail=0)
    sub = _py_lines(x, indent, _PY_WIDTH - length(lines[end]), tail)
    lines[end] *= sub[1]
    append!(lines, sub[2:end])
    lines
end

# A docstring at `indent`: wrapped at word boundaries, keeping the text's own
# lines and list indentation. Text with a word too long to wrap is written as
# concatenated literals instead, so no line exceeds the limit.
function _py_docstring(text::AbstractString, indent::Integer)
    body = strip(replace(text, "\\" => "\\\\", "\"\"\"" => "\\\"\\\"\\\""))
    endswith(body, "\"") && (body = chop(body) * "\\\"")
    pad = " "^indent
    one = pad * "\"\"\"" * body * "\"\"\""
    !occursin('\n', body) && length(one) <= _PY_WIDTH && return [one]
    wrapped = String[]
    for line in _py_reflow(body)
        append!(wrapped, _py_wrap_line(line, _PY_DOC_WIDTH - indent))
    end
    lines = [pad * "\"\"\"" * wrapped[1]; [isempty(l) ? "" : pad * l for l in wrapped[2:end]];
             pad * "\"\"\""]
    all(l -> length(l) <= _PY_WIDTH, lines) && return lines
    sub = _py_lines(_PyStr(text), indent, _PY_WIDTH - indent)
    [pad * sub[1]; sub[2:end]]
end

# Markdown `text` as logical lines: a paragraph's (or list item's) soft line
# breaks are joined, so it can be wrapped anew; blank lines, headings, quotes,
# tables and code keep their lines.
function _py_reflow(text::AbstractString)
    lines = String[]
    fenced, joinable = false, false
    for line in split(text, '\n')
        if startswith(lstrip(line), "```")
            fenced = !fenced
            push!(lines, line)
            joinable = false
        elseif fenced || isempty(strip(line)) || occursin(r"^(?: {4}|\t)", line) ||
               occursin(r"^\s*(?:#|>|\|)", line)
            push!(lines, line)
            joinable = false
        elseif !joinable || occursin(r"^\s*[-*+] ", line) ||
               # Inside a paragraph only `1.` starts an ordered list (CommonMark).
               occursin(r"^\s*1[.)] ", line)
            push!(lines, line)
            joinable = true
        else
            lines[end] = rstrip(lines[end]) * " " * strip(line)
        end
    end
    lines
end

function _py_wrap_line(line::AbstractString, width::Integer)
    length(line) <= width && return [rstrip(line)]
    lead = match(r"^\s*(?:[-*+] |\d+[.)] )?", line).match
    hang = " "^length(lead)
    out, current = String[], ""
    for word in split(line[nextind(line, 0, length(lead) + 1):end], ' '; keepempty=false)
        candidate = isempty(current) ? word : current * " " * word
        if !isempty(current) && length((isempty(out) ? lead : hang) * candidate) > width
            push!(out, (isempty(out) ? lead : hang) * current)
            current = word
        else
            current = candidate
        end
    end
    push!(out, (isempty(out) ? lead : hang) * current)
    out
end

# Python source of a JSON value (a parameter default).
_py_value(x::Nothing) = "None"
_py_value(x::Bool) = x ? "True" : "False"
_py_value(x::Integer) = string(x)
_py_value(x::AbstractFloat) = isnan(x) ? "float(\"nan\")" : isinf(x) ?
    (x > 0 ? "float(\"inf\")" : "-float(\"inf\")") : repr(Float64(x))
_py_value(x::AbstractString) = _py_literal(x)
_py_value(x::Symbol) = _py_literal(string(x))
_py_value(x::AbstractVector) = "[" * join(map(_py_value, x), ", ") * "]"
_py_value(x::NamedTuple) = "{" * join([_py_literal(string(k)) * ": " * _py_value(v) for (k, v) in pairs(x)], ", ") * "}"
_py_value(x::AbstractDict) = "{" * join([_py_literal(string(k)) * ": " * _py_value(v) for (k, v) in _pyentries(x)], ", ") * "}"

# --- Names ---

function _py_unique(base::AbstractString, taken)
    name, n = String(base), 1
    while name in taken
        n += 1
        name = base * "_" * string(n)
    end
    push!(taken, name)
    name
end

# `ApiHour`, `Main.JRAlarm_Int64` → `MainJRAlarmInt64`: PEP 8 CapWords.
function _py_capwords(name::AbstractString)
    parts = split(replace(name, r"[^A-Za-z0-9]+" => " "), ' '; keepempty=false)
    word = join(uppercasefirst.(parts))
    (isempty(word) || isdigit(first(word))) ? "Model" * word : word
end

function _py_class_name!(taken, raw::AbstractString)
    name = _py_capwords(raw)
    (name in _PY_KEYWORDS || name in _PY_MODULE_NAMES) && (name *= "Model")
    _py_unique(name, taken)
end

# A Python name for a JSON field or parameter; `alias` is the wire name when
# the two differ (a keyword, a non-ASCII or otherwise invalid identifier, or
# a name pydantic reserves).
function _py_member_name!(taken, wire::AbstractString; reserved=Set{String}(), globals=Set{String}())
    base = replace(wire, r"[^A-Za-z0-9_]" => "_")
    base = lstrip(base, '_')
    (isempty(base) || isdigit(first(base))) && (base = "field_" * base)
    (base in _PY_KEYWORDS || base in reserved || base in globals ||
        startswith(base, "model_")) && (base *= "_")
    name = _py_unique(base, taken)
    (name, name == wire ? nothing : String(wire))
end

function _py_function_name!(taken, operation_id::AbstractString)
    base = replace(operation_id, r"[^A-Za-z0-9_]" => "_")
    (isempty(base) || isdigit(first(base))) && (base = "operation_" * base)
    (base in _PY_KEYWORDS || base in _PY_APP_LOCALS || base in _PY_MODULE_NAMES || base in _PY_BUILTIN_TYPES ||
        (startswith(base, "__") && endswith(base, "__"))) && (base *= "_")
    _py_unique(base, taken)
end

# --- JSON Schema → Python types ---
#
# `openapi` describes types with a small, fixed JSON-Schema vocabulary
# (`_openapi_type_schema`, `_openapi_response_schema`): `$ref`, objects with
# `properties`, maps (`additionalProperties`), arrays, scalar enums, nullable
# unions, `date`/`date-time` strings and unconstrained values. Constraints use
# pydantic Field metadata; unsupported composition keywords fail explicitly.

struct _PyField
    name::String
    alias::Union{Nothing,String}
    type::_PyType
    required::Bool
    default::Union{Nothing,String}   # Python source of an optional field's default
    description::Union{Nothing,String}
end

struct _PyClass
    name::String
    description::Union{Nothing,String}
    fields::Vector{_PyField}
    root::Union{Nothing,_PyType}
    extra::Union{Nothing,_PyType}
end

struct _PyContext
    components::Any
    component_classes::Dict{String,String}
    built_components::Set{String}
    classes::Vector{_PyClass}       # in dependency order
    taken::Set{String}
end
function _PyContext(components)
    taken = union(_PY_MODULE_NAMES, _PY_BUILTIN_TYPES)
    names = Dict{String,String}()
    # Allocate named schemas before operations and fields can hide their names.
    for (key, _) in _pyentries(components)
        names[key] = _py_class_name!(taken, key)
    end
    _PyContext(components, names, Set{String}(), _PyClass[], taken)
end

_py_type(c::_PyContext, schema::Bool, hint::AbstractString) = schema ? _pyname("Any") :
    throw(ArgumentError("python_service: false schemas are not supported ($hint)"))

function _py_check_schema(schema, hint)
    for (key, _) in _pyentries(schema)
        key in ("allOf", "oneOf", "not", "if", "then", "else", "patternProperties",
                "unevaluatedProperties", "dependentSchemas", "dependentRequired",
                "contains", "prefixItems", "uniqueItems", "minProperties", "maxProperties") &&
            throw(ArgumentError("python_service: unsupported schema keyword $key ($hint)"))
    end
end

function _py_type(c::_PyContext, schema, hint::AbstractString)
    _py_check_schema(schema, hint)
    T = _py_schema_type(c, schema, hint)
    _pyget(schema, "nullable", false) === true && (T = _pyunion([T, _pyname("None")]))
    args = Any[]
    for (wire, keyword) in (("minimum", "ge"), ("maximum", "le"),
            ("exclusiveMinimum", "gt"), ("exclusiveMaximum", "lt"),
            ("multipleOf", "multiple_of"), ("minLength", "min_length"),
            ("maxLength", "max_length"), ("pattern", "pattern"),
            ("minItems", "min_length"), ("maxItems", "max_length"))
        value = _pyget(schema, wire)
        value === nothing || push!(args, _PyKw(keyword, _py_value(value)))
    end
    isempty(args) ? T : _PyType("Annotated", Any[T, _PyCall("Field", args)], false)
end

function _py_schema_type(c::_PyContext, schema, hint::AbstractString)
    ref = _pyget(schema, "\$ref")
    ref !== nothing && return _pyname(_py_component_class!(c, ref))
    values = _pyget(schema, "enum")
    if values !== nothing
        isempty(values) && throw(ArgumentError("python_service: empty enums are not supported ($hint)"))
        all(v -> v isa Union{Nothing,Bool,Real,AbstractString}, values) || throw(ArgumentError(
            "python_service: enum values must be JSON scalars ($hint)"))
        return _PyType("Literal", Any[_py_value(v) for v in values], false)
    end
    constant = _pyget(schema, "const", missing)
    if constant !== missing
        constant isa Union{Nothing,Bool,Real,AbstractString} || throw(ArgumentError(
            "python_service: const values must be JSON scalars ($hint)"))
        return _PyType("Literal", Any[_py_value(constant)], false)
    end
    any_of = _pyget(schema, "anyOf")
    any_of !== nothing && return _pyunion([_py_type(c, s, hint) for s in any_of])
    t = _pyget(schema, "type")
    t === nothing && return _pyname("Any")
    t isa AbstractVector && return _pyunion([_py_type_of(c, schema, String(x), hint) for x in t])
    _py_type_of(c, schema, String(t), hint)
end

function _py_type_of(c::_PyContext, schema, t::AbstractString, hint)
    t == "null" && return _pyname("None")
    t == "boolean" && return _pyname("bool")
    t == "integer" && return _pyname("int")
    t == "number" && return _pyname("float")
    if t == "string"
        format = _pyget(schema, "format")
        format == "date-time" && return _pyname("datetime")
        format == "date" && return _pyname("date")
        return _pyname("str")
    end
    if t == "array"
        items = _pyget(schema, "items")
        return _pysub("list", items === nothing ? _pyname("Any") : _py_type(c, items, hint * "Item"))
    end
    if t == "object"
        (_pyget(schema, "properties") !== nothing || _pyget(schema, "additionalProperties") === false) &&
            return _pyname(_py_class!(c, _py_class_name!(c.taken, hint), schema).name)
        values = _pyget(schema, "additionalProperties")
        return _pysub("dict", _pyname("str"),
                      values === nothing ? _pyname("Any") : _py_type(c, values, hint * "Value"))
    end
    throw(ArgumentError("python_service: no Python type for the JSON-schema type \"$t\""))
end

function _py_component_class!(c::_PyContext, ref::AbstractString)
    prefix = "#/components/schemas/"
    startswith(ref, prefix) ||
        throw(ArgumentError("python_service: cannot resolve the reference \"$ref\""))
    key = replace(ref[length(prefix) + 1:end], "~1" => "/", "~0" => "~")
    name = get(c.component_classes, key, nothing)
    name === nothing && throw(ArgumentError("python_service: missing schema reference $ref"))
    key in c.built_components && return name
    # Mark before building, so a recursive type refers to its allocated name.
    push!(c.built_components, key)
    schema = _pyget(c.components, key)
    if schema isa Union{AbstractDict,NamedTuple} && _pyget(schema, "type") == "object" &&
            _pyget(schema, "nullable", false) !== true && _pyget(schema, "anyOf") === nothing &&
            _pyget(schema, "\$ref") === nothing && _pyget(schema, "enum") === nothing &&
            _pyget(schema, "const", missing) === missing &&
            (_pyget(schema, "properties") !== nothing || _pyget(schema, "additionalProperties") === false)
        return _py_class!(c, name, schema).name
    end
    root = _py_type(c, schema, name * "Value")
    description = schema isa Bool ? nothing : _pyget(schema, "description")
    push!(c.classes, _PyClass(name, description, _PyField[], root, nothing))
    name
end

# Build the class `name` for an object schema; classes its fields need are
# built first, so `c.classes` lists dependencies before their users.
function _py_class!(c::_PyContext, name::AbstractString, schema)
    _py_check_schema(schema, name)
    required = Set(String.(something(_pyget(schema, "required"), String[])))
    taken = Set{String}()
    properties = _pyentries(_pyget(schema, "properties", Dict()))
    types = [_py_type(c, field, name * _py_capwords(wire)) for (wire, field) in properties]
    additional = _pyget(schema, "additionalProperties", true)
    extra = additional === false ? nothing : _py_type(c, additional, name * "Extra")
    fields = map(collect(zip(properties, types))) do ((wire, field), T)
        pyname, alias = _py_member_name!(taken, wire; reserved=_PY_MODEL_ATTRIBUTES, globals=c.taken)
        isrequired = wire in required
        default = field isa Bool ? nothing : _pyget(field, "default")
        source = isrequired ? nothing : _py_value(default)
        description = field isa Bool ? nothing : _pyget(field, "description")
        _PyField(pyname, alias, T, isrequired, source, description)
    end
    cls = _PyClass(name, _pyget(schema, "description"), fields, nothing, extra)
    push!(c.classes, cls)
    cls
end

# --- Operations ---

struct _PyParam
    name::String
    alias::Union{Nothing,String}
    marker::String               # FastAPI parameter marker (Path, Header, Body, …)
    type::_PyType
    default::Union{Nothing,String}   # Python source; `nothing` = required
    description::Union{Nothing,String}
    embed::Bool
end

_PyParam(name, alias, marker, type, default, description) =
    _PyParam(name, alias, marker, type, default, description, false)

struct _PySuccess
    status::Int
    type::_PyType
    description::Union{Nothing,String}
    body::Bool
end

struct _PyOperation
    path::String
    method::String
    operation_id::String
    name::String
    summary::Union{Nothing,String}
    description::Union{Nothing,String}
    params::Vector{_PyParam}
    form_fields::Vector{Pair{_PyParam,String}}  # backend parameter => form attribute
    form_arrays::Union{Nothing,Vector{String}}
    responses::Vector{_PySuccess}
end

_py_default_status(op) = length(op.responses) == 1 ? only(op.responses).status :
    any(r -> r.status == 200, op.responses) ? 200 : nothing
_py_return_type(op) = _pyunion([r.type for r in op.responses])

function _py_param(c::_PyContext, taken, wire, schema, marker, required, hint; embed=false)
    name, alias = _py_member_name!(taken, wire; reserved=_PY_PARAM_LOCALS)
    T = _py_type(c, schema, hint * _py_capwords(wire))
    default = schema isa Bool ? nothing : _pyget(schema, "default")
    source = if required
        nothing
    elseif default === nothing
        "None"
    else
        _py_value(default)
    end
    description = schema isa Bool ? nothing : _pyget(schema, "description")
    _PyParam(name, alias, marker, T, source, description, embed)
end

function _py_operation(c::_PyContext, functions, path, method, op, path_params=[])
    operation_id = _pyget(op, "operationId", method * "_" * path)
    name = _py_function_name!(functions, operation_id)
    hint = _py_capwords(name)
    taken = Set{String}()
    params = _PyParam[]
    form_fields = Pair{_PyParam,String}[]
    # Operation parameters override path parameters with the same wire key.
    parameters = Dict{Tuple{String,String},Any}()
    parameter_order = Tuple{String,String}[]
    for p in [path_params; something(_pyget(op, "parameters"), [])]
        location, wire = _pyget(p, "in"), _pyget(p, "name")
        location isa AbstractString && wire isa AbstractString || throw(ArgumentError(
            "python_service: parameters need a name and a supported location"))
        key = (location, wire)
        haskey(parameters, key) || push!(parameter_order, key)
        parameters[key] = p
    end
    markers = Dict("path" => "Path", "query" => "Query", "header" => "Header", "cookie" => "Cookie")
    for (location, wire) in parameter_order
        p = parameters[(location, wire)]
        marker = get(markers, location, nothing)
        marker === nothing && throw(ArgumentError("python_service: unsupported parameter location $location"))
        required = _pyget(p, "required", false)
        required isa Bool || throw(ArgumentError("python_service: parameter required must be boolean"))
        location == "path" && !required && throw(ArgumentError(
            "python_service: path parameter $wire must be required"))
        push!(params, _py_param(c, taken, _pyget(p, "name"), _pyget(p, "schema"), marker,
                                required, hint))
    end
    body = _pyget(op, "requestBody")
    form_arrays = nothing
    if body !== nothing
        required = _pyget(body, "required", false)
        required isa Bool || throw(ArgumentError(
            "python_service: the `required` of requestBody for $name must be true or false"))
        contents = _pyget(body, "content")
        json = _pyget(contents, "application/json")
        form = _pyget(contents, "application/x-www-form-urlencoded")
        dual = json !== nothing && form !== nothing
        if dual
            _pyget(json, "schema") == _pyget(form, "schema") || throw(ArgumentError(
                "python_service: JSON and form alternatives must describe the same object"))
            form_arrays = String[]
        end
        for (media, content) in _pyentries(contents)
            schema = _pyget(content, "schema")
            if media == "application/json"
                dual && continue
                # One JSON object: the endpoint's `request` parameter.
                pname, alias = _py_member_name!(taken, "request")
                push!(params, _PyParam(pname, alias, "Body", _py_type(c, schema, hint * "Request"),
                                       required ? nothing : "None",
                                       _pyget(body, "description")))
                continue
            end
            media == "application/x-www-form-urlencoded" ||
                throw(ArgumentError("python_service: no form for request bodies of type $media"))
            # FastAPI checks presence for a possibly absent form model, then
            # validates its fields together. Keep the backend's flat keywords.
            model = _py_class!(c, _py_class_name!(c.taken, hint * "Form"), schema; form=true)
            T = _pyunion([_pyname(model.name), _pyname("None")])
            push!(params, _PyParam("_form", nothing, dual ? "Body" : "Form", T, required ? nothing : "None",
                                   _pyget(body, "description")))
            properties = _pyget(schema, "properties")
            for f in model.fields
                wire = something(f.alias, f.name)
                key, alias = _py_member_name!(taken, wire; reserved=_PY_PARAM_LOCALS)
                default = if f.required && !required
                    _py_value(_pyget(_pyget(properties, wire), "default"))
                else
                    f.default
                end
                param = _PyParam(key, alias, "Form", f.type, default, f.description)
                push!(form_fields, param => f.name)
                isarray(t) = t.head == "list" || (t.union && any(isarray, t.args))
                dual && isarray(f.type) && push!(form_arrays, wire)
            end
        end
    end
    responses = _pyget(op, "responses")
    successes = [(code, response) for (code, response) in _pyentries(responses)
                 if occursin(r"^2[0-9][0-9]$", code)]
    isempty(successes) && throw(ArgumentError(
        "python_service: operation $operation_id needs a concrete success response"))
    rendered = _PySuccess[]
    for (code, response) in successes
        content = _pyget(response, "content")
        content === nothing || all(first(entry) == "application/json" for entry in _pyentries(content)) ||
            throw(ArgumentError("python_service: only JSON response content is supported for $operation_id"))
        json = content === nothing ? nothing : _pyget(content, "application/json")
        status = parse(Int, code)
        status in (204, 205) && json !== nothing && throw(ArgumentError(
            "python_service: response $code cannot declare a body"))
        suffix = length(successes) == 1 ? "Response" : "Response" * code
        returns = json === nothing ? _pyname("None") :
            _py_type(c, _pyget(json, "schema", Dict()), hint * suffix)
        push!(rendered, _PySuccess(status, returns, _pyget(response, "description"), json !== nothing))
    end
    _PyOperation(path, method, operation_id, name, _pyget(op, "summary"),
                 _pyget(op, "description"), params, form_fields, form_arrays, rendered)
end

# --- The files ---

function _py_header(license, copyright)
    lines = ["# SPDX-License-Identifier: " * license, "# Copyright (C) " * copyright]
    if license == "MIT"
        push!(lines, "#", "# Licensed under the MIT License; see LICENSE.")
    else
        later = license == "GPL-3.0-or-later"
        append!(lines, [
            "#",
            "# This program is free software: you can redistribute it and/or modify it",
            "# under the terms of the GNU General Public License as published by the Free",
            later ? "# Software Foundation, either version 3 of the License, or (at your option)" :
                    "# Software Foundation, version 3 of the License.",
            ])
        later && push!(lines, "# any later version.")
        append!(lines, [
            "#",
            "# This program is distributed in the hope that it will be useful, but WITHOUT",
            "# ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or",
            "# FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for",
            "# more details.",
            "#",
            "# You should have received a copy of the GNU General Public License along",
            "# with this program. If not, see <https://www.gnu.org/licenses/>.",
            ])
    end
    push!(lines, "#", "# Generated by PythonServices.python_service from the app's OpenAPI document;",
          "# regenerate it instead of editing this file.")
    lines
end

# Names a type expression uses, for the imports of the file it appears in.
_py_names!(acc, t) = acc
function _py_names!(acc, t::_PyType)
    t.union || push!(acc, t.head)
    foreach(a -> _py_names!(acc, a), t.args)
    acc
end
function _py_names!(acc, t::_PyCall)
    t.head == "Field" && push!(acc, "Field")
    foreach(a -> _py_names!(acc, a), t.args)
    acc
end
_py_names!(acc, t::_PyKw) = _py_names!(acc, t.value)

function _py_import_lines(_from::AbstractString, names)
    isempty(names) && return String[]
    names = sort!(collect(names))
    one = "from " * _from * " import " * join(names, ", ")
    length(one) <= _PY_WIDTH && return [one]
    ["from " * _from * " import ("; ["    " * n * "," for n in names]; ")"]
end

function _py_type_imports(names)
    lines = String[]
    for mod in ("datetime", "typing", "pydantic")
        append!(lines, _py_import_lines(mod, [n for n in names if get(_PY_TYPE_IMPORTS, n, "") == mod]))
    end
    lines
end

_py_type_names(types) = foldl(_py_names!, types; init=Set{String}())

# An unset default may be None in Python. On the wire only a declared
# nullable type accepts an explicit null.
_py_nullable(t) = t.head in ("None", "Any") || (t.union && any(_py_nullable, t.args))
_py_omittable(p) = p.default == "None" && !_py_nullable(p.type)
_py_input_type(p) = _py_omittable(p) ? _pyunion([p.type, _pyname("_Omitted")]) : p.type
_py_backend_type(p) = _py_omittable(p) ? _pyunion([p.type, _pyname("None")]) : p.type

function _py_models_file(c::_PyContext, header, title, ops)
    fields = (f for cls in c.classes for f in cls.fields)
    class_types(cls) = [Any[f.type for f in cls.fields];
        cls.root === nothing ? Any[] : Any[cls.root];
        cls.extra === nothing ? Any[] : Any[cls.extra]]
    names = _py_type_names(t for cls in c.classes for t in class_types(cls))
    pydantic = ["BaseModel", "Field"]
    push!(pydantic, "ConfigDict")
    any(cls -> cls.root !== nothing, c.classes) && push!(pydantic, "RootModel")
    omitted = any(_py_omittable, fields) || any(_py_omittable, (p for op in ops for p in op.params))
    if omitted
        push!(names, "Annotated", "TypeAlias")
        push!(pydantic, "AfterValidator")
    end
    lines = [header; ""; _py_docstring("Request and response models of " * title * ".", 0)]
    push!(lines, "", "from __future__ import annotations", "")
    std = _py_type_imports(setdiff(names, ["Field"]))
    isempty(std) || append!(lines, [std; ""])
    append!(lines, _py_import_lines("pydantic", pydantic))
    if omitted
        append!(lines, [
            "from pydantic.json_schema import SkipJsonSchema",
            "", "",
            "def _reject_null(value: None) -> None:",
            "    raise ValueError(\"Omit this value instead of sending null\")",
            "", "",
            "# Python sees None for an omitted value. Explicit inputs undergo",
            "# validation, so this branch accepts no input and adds no schema.",
            "_Omitted: TypeAlias = Annotated[",
            "    SkipJsonSchema[None], AfterValidator(_reject_null)",
            "]",
        ])
    end
    classes = Set(cls.name for cls in c.classes)
    defined, rebuild = Set{String}(), String[]
    for cls in c.classes
        base = cls.root === nothing ? "BaseModel" : "RootModel"
        # A quoted root type supports aliases of later or recursive components.
        if cls.root === nothing
            push!(lines, "", "", "class " * cls.name * "($base):")
        else
            push!(lines, "", "", "class " * cls.name * "(")
            push!(lines, "    RootModel[")
            _py_append!(lines, _PyStr(_py_one(cls.root)), 4)
            lines[end] *= "]"
            push!(lines, "):")
        end
        body = String[]
        cls.description === nothing || append!(body, _py_docstring(cls.description, 4))
        if cls.root === nothing
            isempty(body) || push!(body, "")
            config = Any[_PyKw("extra", _PyStr(cls.extra === nothing ? "forbid" : "allow"))]
            any(f -> f.alias !== nothing, cls.fields) && push!(config, _PyKw("populate_by_name", "True"))
            push!(body, "    model_config = ")
            _py_append!(body, _PyCall("ConfigDict", config), 4)
            if cls.extra !== nothing && cls.extra.head != "Any"
                push!(body, "    __pydantic_extra__: ")
                _py_append!(body, _pysub("dict", _pyname("str"), cls.extra), 4)
                body[end] *= " = Field(init=False)"
            end
        end
        isempty(body) || isempty(cls.fields) || push!(body, "")
        foreach(f -> append!(body, _py_field_lines(f)), cls.fields)
        append!(lines, isempty(body) ? ["    pass"] : body)
        push!(defined, cls.name)
        # A class naming one defined further down resolves it once all exist.
        later = setdiff(intersect(_py_type_names(class_types(cls)), classes), defined)
        isempty(later) || push!(rebuild, cls.name)
    end
    isempty(rebuild) || append!(lines, vcat("", "", [n * ".model_rebuild()" for n in rebuild]))
    lines
end

function _py_field_lines(f::_PyField)
    args = Any[]
    f.required || push!(args, _PyKw("default", f.default))
    f.alias === nothing || push!(args, _PyKw("alias", _PyStr(f.alias)))
    f.description === nothing || push!(args, _PyKw("description", _PyStr(f.description)))
    lines = ["    " * f.name * ": "]
    isempty(args) && return _py_append!(lines, f.type, 4)
    _py_append!(lines, _py_input_type(f), 4; tail=length(" = Field("))
    lines[end] *= " = "
    _py_append!(lines, _PyCall("Field", args), 4)
end

# `def <name>(…) -> <returns>:` at `indent`, with keyword-only `params`
# (name, type, default source) after `self` when `method`.
function _py_def_lines(name, params, returns, indent; method=false)
    head = " "^indent * "def " * name * "("
    lead = method ? ["self"] : String[]
    isempty(params) || push!(lead, "*")
    one_params = [n * ": " * _py_one(t) * (d === nothing ? "" : " = " * d) for (n, t, d) in params]
    one = head * join([lead; one_params], ", ") * ") -> "
    if length(one) + length(_py_one(returns)) + 1 <= _PY_WIDTH
        lines = [one]
    else
        lines = [head]
        foreach(l -> push!(lines, " "^(indent + 4) * l * ","), lead)
        for (n, t, d) in params
            sub = [" "^(indent + 4) * n * ": "]
            _py_append!(sub, t, indent + 4; tail=d === nothing ? 1 : length(d) + 4)
            sub[end] *= (d === nothing ? "" : " = " * d) * ","
            append!(lines, sub)
        end
        push!(lines, " "^indent * ") -> ")
    end
    _py_append!(lines, returns, indent; tail=1)
    lines[end] *= ":"
    lines
end

function _py_annotated(p::_PyParam)
    args = Any[]
    p.marker == "Header" && push!(args, _PyKw("convert_underscores", "False"))
    p.embed && push!(args, _PyKw("embed", "True"))
    p.alias === nothing || push!(args, _PyKw("alias", _PyStr(p.alias)))
    p.description === nothing || push!(args, _PyKw("description", _PyStr(p.description)))
    _PyType("Annotated", Any[_py_input_type(p), _PyCall(p.marker, args)], false)
end

_py_endpoint_params(op) = op.params
_py_backend_params(op) = [filter(p -> p.marker != "Form", op.params); first.(op.form_fields)]
_py_operation_types(ops, params) = [t for op in ops for t in [[r.type for r in op.responses]; [p.type for p in params(op)]]]

# FastAPI describes additional response models but does not validate responses
# returned directly. Reuse Pydantic's adapters for each selected status.
function _py_success_helpers(ops)
    lines = ["_RESPONSES = {"]
    for op in ops
        length(op.responses) > 1 || continue
        push!(lines, "    ")
        _py_append!(lines, _PyStr(op.operation_id), 4; tail=3)
        lines[end] *= ": {"
        for response in op.responses
            args = Any[_PyKw("description", _PyStr(something(response.description, "Success")))]
            if response.body
                model = _py_one(response.type) == "None" ? _PyCall("type", Any["None"]) : response.type
                push!(args, _PyKw("model", model))
            end
            push!(lines, "        $(response.status): ")
            _py_append!(lines, _PyCall("dict", args), 8; tail=1)
            lines[end] *= ","
        end
        push!(lines, "    },")
    end
    append!(lines, [
        "}",
        "_RESPONSE_ADAPTERS = {",
        "    operation: {",
        "        status: TypeAdapter(spec[\"model\"]) if \"model\" in spec else None",
        "        for status, spec in responses.items()",
        "    }",
        "    for operation, responses in _RESPONSES.items()",
        "}",
        "", "",
        "def _backend_response(value, operation, default):",
        "    if isinstance(value, BackendResponse):",
        "        status, value = value.status, value.body",
        "    else:",
        "        status = default",
        "    if status is None:",
        "        raise ValueError(",
        "            f\"{operation} requires BackendResponse(status, body)\"",
        "        )",
        "    adapters = _RESPONSE_ADAPTERS[operation]",
        "    if type(status) is not int or status not in adapters:",
        "        raise ValueError(f\"{operation}: undeclared success {status!r}\")",
        "    adapter = adapters[status]",
        "    if adapter is None:",
        "        if value is not None:",
        "            raise ValueError(f\"{operation}: {status} has no body\")",
        "        return Response(status_code=status)",
        "    value = _response_value(value)",
        "    try:",
        "        validated = adapter.validate_python(value)",
        "    except ValidationError as error:",
        "        errors = [",
        "            {**item, \"loc\": (\"response\",) + item[\"loc\"]}",
        "            for item in error.errors()",
        "        ]",
        "        raise ResponseValidationError(errors, body=value) from error",
        "    content = adapter.dump_python(",
        "        validated, mode=\"json\", by_alias=True, exclude_unset=True",
        "    )",
        "    return JSONResponse(content, status_code=status)",
        "", "",
    ])
    lines
end

# FastAPI's documented APIRoute hook normalizes the alternate encoding before
# its usual Body validation. JSON and form inputs share the backend keywords.
const _PY_JSON_FORM_ROUTE = """
class JsonFormRoute(APIRoute):
    \"\"\"Validate JSON and URL-encoded alternatives with one body schema.\"\"\"

    def get_route_handler(self):
        original = super().get_route_handler()
        if self.operation_id not in FORM_ARRAYS:
            return original
        schema = get_openapi(title=\"\", version=\"\", routes=[self])
        method = next(iter(self.methods)).lower()
        body = schema[\"paths\"][self.path_format][method][\"requestBody\"]
        self.openapi_extra = {\"requestBody\": {\"content\": {
            \"application/x-www-form-urlencoded\":
                body[\"content\"][\"application/json\"],
        }}}

        async def route(request):
            media = request.headers.get(\"content-type\", \"\")
            if media.split(\";\", 1)[0].strip().lower() != (
                \"application/x-www-form-urlencoded\"
            ):
                return await original(request)
            form = await request.form()
            arrays = FORM_ARRAYS[self.operation_id]
            values = {
                key: form.getlist(key) if key in arrays else form[key]
                for key in form
            }
            data = json.dumps(values).encode(\"utf-8\")
            headers = [
                (key, value) for key, value in request.scope[\"headers\"]
                if key.lower() not in (b\"content-type\", b\"content-length\")
            ]
            headers += [
                (b\"content-type\", b\"application/json\"),
                (b\"content-length\", str(len(data)).encode(\"ascii\")),
            ]
            scope = {**request.scope, \"headers\": headers}
            sent = False

            async def receive():
                nonlocal sent
                if sent:
                    return await request.receive()
                sent = True
                return {\"type\": \"http.request\", \"body\": data,
                        \"more_body\": False}

            return await original(Request(scope, receive))

        return route
"""

function _py_app_file(ops, header, title, version, openapi_url, docs_url, env)
    dual = any(op -> op.form_arrays !== nothing, ops)
    multiple = any(op -> length(op.responses) > 1, ops)
    names = _py_type_names(_py_operation_types(ops, _py_endpoint_params))
    push!(names, "Any")
    any(_py_omittable, (p for op in ops for p in op.params)) && push!(names, "_Omitted")
    isempty(ops) || all(op -> isempty(op.params), ops) || push!(names, "Annotated")
    markers = Set(p.marker for op in ops for p in op.params)
    lines = [header; ""; _py_docstring("FastAPI app of " * title * " " * version * ".", 0)]
    push!(lines, "", "import json", "from importlib import resources")
    append!(lines, _py_type_imports(names))
    push!(lines, "")
    append!(lines, _py_import_lines("fastapi", union(Set(["FastAPI", "Request"]), markers)))
    push!(lines, "from fastapi.responses import JSONResponse, Response",
          "from pydantic import BaseModel", "")
    multiple && append!(lines, ["from fastapi.exceptions import ResponseValidationError",
        "from pydantic import TypeAdapter, ValidationError", ""])
    if dual
        append!(lines, ["from fastapi.openapi.utils import get_openapi", "from fastapi.routing import APIRoute", ""])
    end
    append!(lines, _py_import_lines(".backend", [["Backend", "CallerFault", "load_backend"];
        multiple ? ["BackendResponse"] : String[]]))
    append!(lines, _py_import_lines(".models", _py_model_names(names)))
    url(u) = u === nothing ? "None" : _py_literal(u)
    push!(lines, "", "OPENAPI_URL = " * url(openapi_url), "DOCS_URL = " * url(docs_url), "", "")
    if dual
        arrays = Dict(op.operation_id => op.form_arrays for op in ops if op.form_arrays !== nothing)
        push!(lines, "FORM_ARRAYS = ")
        _py_append!(lines, _PyCall("json.loads", Any[_PyStr(JSON.json(arrays))]), 0)
        append!(lines, ["", ""])
        append!(lines, split(chomp(_PY_JSON_FORM_ROUTE), '\n'))
        append!(lines, ["", ""])
    end
    push!(lines, "def document() -> dict[str, Any]:")
    append!(lines, _py_docstring("The OpenAPI document the service was generated from.", 4))
    push!(lines, "    text = resources.files(__package__).joinpath(\"openapi.json\")",
          "    return json.loads(text.read_text(encoding=\"utf-8\"))", "", "")
    append!(lines, [
        "def _response_value(value: Any) -> Any:",
        "    \"\"\"Give FastAPI the supplied values to validate, even for models.\"\"\"",
        "    if isinstance(value, BaseModel):",
        "        return value.model_dump(by_alias=True, exclude_unset=True)",
        "    if isinstance(value, (list, tuple)):",
        "        return [_response_value(item) for item in value]",
        "    if isinstance(value, dict):",
        "        return {key: _response_value(item) for key, item in value.items()}",
        "    return value",
        "", "",
        ])
    multiple && append!(lines, _py_success_helpers(ops))
    push!(lines, "def create_app(backend: Backend | None = None) -> FastAPI:")
    append!(lines, _py_docstring("""
        The service, answering through `backend`.

        Without a backend, the one the environment variable `$env` names
        (`module:object`) is loaded; without that, every operation answers
        501. The app serves its OpenAPI document as generated, at
        `OPENAPI_URL`.""", 4))
    append!(lines, [
        "    if backend is None:",
        "        backend = load_backend()",
        "    shipped = document()",
        "",
        "    class _Service(FastAPI):",
        "        def openapi(self) -> dict[str, Any]:",
        "            return shipped",
        "",
        "    app = ",
    ])
    _py_append!(lines, _PyCall("_Service", Any[
        _PyKw("title", _PyStr(title)), _PyKw("version", _PyStr(version)),
        _PyKw("openapi_url", "OPENAPI_URL"), _PyKw("docs_url", "DOCS_URL"), _PyKw("redoc_url", "None")]), 4)
    dual && push!(lines, "    app.router.route_class = JsonFormRoute")
    append!(lines, [
        "",
        "    @app.exception_handler(CallerFault)",
        "    async def caller_fault(",
        "        request: Request, fault: CallerFault",
        "    ) -> JSONResponse:",
        "        return JSONResponse({\"detail\": fault.message}, fault.status)",
        "",
        "    @app.exception_handler(NotImplementedError)",
        "    async def unimplemented(",
        "        request: Request, error: NotImplementedError",
        "    ) -> JSONResponse:",
        "        return JSONResponse({\"detail\": str(error)}, 501)",
        ])
    for op in ops
        dynamic = length(op.responses) > 1
        response = first(op.responses)
        args = Any[_PyStr(op.path), _PyKw("operation_id", _PyStr(op.operation_id))]
        # This declared status only seeds FastAPI's OpenAPI metadata; the
        # helper requires an explicit status when no default is unambiguous.
        status = something(_py_default_status(op), response.status)
        status == 200 || push!(args, _PyKw("status_code", string(status)))
        if dynamic || !response.body
            push!(args, _PyKw("response_class", "Response"), _PyKw("response_model", "None"))
        else
            push!(args, _PyKw("response_model_exclude_unset", "True"))
        end
        op.summary === nothing || push!(args, _PyKw("summary", _PyStr(op.summary)))
        op.description === nothing || push!(args, _PyKw("description", _PyStr(op.description)))
        if dynamic
            push!(args, _PyKw("responses", _pysub("_RESPONSES", _PyStr(op.operation_id))))
        elseif response.description !== nothing
            push!(args, _PyKw("response_description", _PyStr(response.description)))
        end
        push!(lines, "", "    @")
        _py_append!(lines, _PyCall("app." * op.method, args), 4)
        append!(lines, _py_def_lines(op.name, [(p.name, _py_annotated(p), p.default) for p in op.params],
                                     dynamic ? _pyname("Response") : response.type, 4))
        kwargs = Any[_PyKw(p.name, p.name) for p in op.params if p.marker != "Form"]
        for form in op.params
            form.marker == "Form" || continue
            required = form.default === nothing
            required && push!(lines, "        assert _form is not None")
            for (p, attr) in op.form_fields
                value = required ? "_form." * attr : _PyFormValue(attr, p.default)
                push!(kwargs, _PyKw(p.name, value))
            end
        end
        call = _PyCall("backend." * op.name, kwargs)
        push!(lines, dynamic || response.body ? "        return " : "        ")
        if dynamic
            call = _PyCall("_backend_response", Any[call, _PyStr(op.operation_id),
                _py_default_status(op) === nothing ? "None" : string(_py_default_status(op))])
        elseif response.body
            call = _PyCall("_response_value", Any[call])
        end
        _py_append!(lines, call, 8)
        dynamic || response.body || push!(lines, "        return None")
    end
    push!(lines, "", "    return app")
    lines
end

function _py_backend_file(ops, header, title, env, model_calls)
    multiple = any(op -> length(op.responses) > 1, ops)
    names = _py_type_names(_py_operation_types(ops, _py_backend_params))
    multiple && push!(names, "Any")
    lines = [header; ""; _py_docstring("The backend of " * title * ": one method per operation.", 0)]
    push!(lines, "", "import importlib", "import os")
    multiple && push!(lines, "from dataclasses import dataclass")
    append!(lines, _py_type_imports(names))
    models = _py_model_names(names)
    isempty(models) || append!(lines, [""; _py_import_lines(".models", models)])
    isempty(model_calls) || append!(lines, _py_import_lines(".runtime", ["Models", "load_models"]))
    push!(lines, "", "ENVIRONMENT_VARIABLE = " * _py_literal(env), "", "")
    multiple && append!(lines, [
        "@dataclass(frozen=True)",
        "class BackendResponse:",
        "    \"\"\"Select a declared success status and its validated body.\"\"\"",
        "",
        "    status: int",
        "    body: Any = None",
        "", "",
    ])
    push!(lines, "class CallerFault(Exception):")
    append!(lines, _py_docstring("A request the caller got wrong, answered with `status`.", 4))
    append!(lines, [
        "",
        "    def __init__(self, status: int, message: str) -> None:",
        "        super().__init__(message)",
        "        self.status = status",
        "        self.message = message",
        "",
        "",
        "def unimplemented(name: str) -> NotImplementedError:",
        ])
    append!(lines, _py_docstring("The error of an operation no backend implements (501).", 4))
    append!(lines, [
        "    return NotImplementedError(",
        "        f\"The backend does not implement {name}; set \"",
        "        f\"{ENVIRONMENT_VARIABLE} to module:object naming one that does.\"",
        "    )",
        "",
        "",
        "class Backend:",
        ])
    append!(lines, _py_docstring("""
        Computes the answer of each operation of the service.

        Subclass it and override the methods of the operations you serve;
        the others answer 501. A method returns its declared type: model
        instances, or dicts and lists that validate against them.""" *
        (isempty(model_calls) ? "" : """

        The model endpoints run their model (`self.models`).""") , 4))
    if !isempty(model_calls)
        push!(lines, "", "    @property", "    def models(self) -> Models:")
        append!(lines, _py_docstring("The models of the service (`runtime`).", 8))
        push!(lines, "        return load_models()")
    end
    for op in ops
        push!(lines, "")
        params = [(p.name, _py_backend_type(p), p.default) for p in _py_backend_params(op)]
        returns = _py_return_type(op)
        length(op.responses) > 1 && (returns = _pyunion([returns, _pyname("BackendResponse")]))
        append!(lines, _py_def_lines(op.name, params, returns, 4; method=true))
        append!(lines, _py_docstring(something(op.summary, "The answer of `" * op.operation_id * "`."), 8))
        call = get(model_calls, op.name, nothing)
        if call === nothing
            push!(lines, "        raise ")
            _py_append!(lines, _PyCall("unimplemented", Any[_PyStr(op.name)]), 8)
        else
            push!(lines, "        return ")
            _py_append!(lines, _py_model_call(call...), 8)
        end
    end
    push!(lines, "", "", "def load_backend() -> Backend:")
    append!(lines, _py_docstring("""
        The backend `$env` names, as `module:object`.

        A class is instantiated; any other object is used as it is. Without
        the variable, every operation answers 501.""", 4))
    append!(lines, [
        "    spec = os.environ.get(ENVIRONMENT_VARIABLE, \"\")",
        "    if not spec:",
        "        return Backend()",
        "    module_name, _, attribute = spec.partition(\":\")",
        "    if not attribute:",
        "        raise ValueError(",
        "            f\"{ENVIRONMENT_VARIABLE} must read module:object, not {spec!r}.\"",
        "        )",
        "    target = getattr(importlib.import_module(module_name), attribute)",
        "    return target() if isinstance(target, type) else target",
        ])
    lines
end

# The generated contract test: FastAPI's own description of the generated
# code, compared with the shipped document after normalizing what FastAPI
# adds or spells differently (titles, descriptions, `422` responses,
# `anyOf` with `null`, `additionalProperties: true`, `items: {}`, `$ref`s).
function _py_contract_test(header, package)
    lines = [header; ""; _py_docstring("Contract test: the generated code matches the document it serves.", 0)]
    append!(lines, [
        "",
        "from fastapi.openapi.utils import get_openapi",
        "from fastapi.testclient import TestClient",
        "",
        "from $package.app import DOCS_URL, OPENAPI_URL, create_app, document",
        "",
        "SKIPPED = {OPENAPI_URL, DOCS_URL}",
        "",
        "",
        "def canonical(schema, components, seen=()):",
        ])
    append!(lines, _py_docstring("`schema` with its references inlined, in a comparable form.", 4))
    append!(lines, [
        "    if isinstance(schema, list):",
        "        return [canonical(item, components, seen) for item in schema]",
        "    if schema is True:",
        "        return {}",
        "    if not isinstance(schema, dict):",
        "        return schema",
        "    ref = schema.get(\"\$ref\")",
        "    if ref is not None:",
        "        name = ref.rsplit(\"/\", 1)[-1]",
        "        name = name.replace(\"~1\", \"/\").replace(\"~0\", \"~\")",
        "        if name in seen:",
        "            return {\"recursive\": True}",
        "        return canonical(components[name], components, seen + (name,))",
        "    out = {}",
        "    for key, value in schema.items():",
        "        if key in (\"title\", \"description\"):",
        "            continue",
        "        if key == \"properties\":",
        "            value = {",
        "                k: canonical(v, components, seen) for k, v in value.items()",
        "            }",
        "        elif key == \"required\":",
        "            value = sorted(value)",
        "        elif key in (\"default\", \"const\", \"enum\", \"examples\", \"example\"):",
        "            pass",
        "        else:",
        "            value = canonical(value, components, seen)",
        "        out[key] = value",
        "    if out.get(\"required\") == []:",
        "        del out[\"required\"]",
        "    if out.get(\"additionalProperties\") in (True, {}):",
        "        del out[\"additionalProperties\"]",
        "    if out.get(\"items\") == {}:",
        "        del out[\"items\"]",
        "    if out.get(\"properties\") == {}:",
        "        del out[\"properties\"]",
        "    if len(out.get(\"enum\", [])) == 1:",
        "        out[\"const\"] = out.pop(\"enum\")[0]",
        "    if out.pop(\"nullable\", False):",
        "        kind = out.get(\"type\", [])",
        "        kind = kind if isinstance(kind, list) else [kind]",
        "        out[\"type\"] = kind + [\"null\"]",
        "    alternatives = out.pop(\"anyOf\", None)",
        "    if alternatives is not None:",
        "        others = [a for a in alternatives if a != {\"type\": \"null\"}]",
        "        if len(others) == 1 and len(others) < len(alternatives):",
        "            merged = dict(others[0])",
        "            kind = merged.get(\"type\", [])",
        "            kind = kind if isinstance(kind, list) else [kind]",
        "            merged[\"type\"] = kind + [\"null\"]",
        "            out.update(merged)",
        "        else:",
        "            out[\"anyOf\"] = alternatives",
        "    if isinstance(out.get(\"type\"), list):",
        "        out[\"type\"] = sorted(set(out[\"type\"]))",
        "    return out",
        "",
        "",
        "def request_body(body, components):",
        "    if body is None:",
        "        return None",
        "    required = body.get(\"required\", False)",
        "    content = {}",
        "    for media, entry in body[\"content\"].items():",
        "        schema = canonical(entry[\"schema\"], components)",
        "        if media == \"application/x-www-form-urlencoded\":",
        "            # FastAPI wraps one form model with a presence condition.",
        "            # Unwrap only when it agrees with the body's required flag.",
        "            empty = {\"maxProperties\": 0}",
        "            match schema.get(\"allOf\"):",
        "                case [{\"not\": test}, {\"anyOf\": [model]}] if required:",
        "                    if test == empty:",
        "                        schema = model",
        "                case [{\"anyOf\": [test, {\"anyOf\": [model]}]}] if not required:",
        "                    if test == empty:",
        "                        schema = model",
        "        content[media] = schema",
        "    return required, content",
        "",
        "",
        "def operations(doc):",
        ])
    append!(lines, _py_docstring("Each operation of `doc`, in the form `canonical` compares.", 4))
    append!(lines, [
        "    components = doc.get(\"components\", {}).get(\"schemas\", {})",
        "    found = {}",
        "    for path, item in doc[\"paths\"].items():",
        "        if path in SKIPPED:",
        "            continue",
        "        for method, operation in item.items():",
        "            if method not in {\"get\", \"post\", \"put\", \"patch\",",
        "                              \"delete\", \"head\", \"options\", \"trace\"}:",
        "                continue",
        "            parameters = {",
        "                (p[\"in\"], p[\"name\"]): (",
        "                    p.get(\"required\", False),",
        "                    canonical(p[\"schema\"], components),",
        "                )",
        "                for p in (item.get(\"parameters\", [])",
        "                          + operation.get(\"parameters\", []))",
        "            }",
        "            body = operation.get(\"requestBody\")",
        "            responses = {}",
        "            for code, response in operation[\"responses\"].items():",
        "                if len(code) != 3 or not code.isdigit():",
        "                    continue",
        "                if not 200 <= int(code) < 300:",
        "                    continue",
        "                responses[code] = {",
        "                    media: canonical(content.get(\"schema\", {}),",
        "                                     components)",
        "                    for media, content in response.get(\"content\", {}).items()",
        "                }",
        "            found[(path, method)] = {",
        "                \"operationId\": operation.get(\"operationId\",",
        "                                             f\"{method}_{path}\"),",
        "                \"parameters\": parameters,",
        "                \"requestBody\": request_body(body, components),",
        "                \"responses\": responses,",
        "            }",
        "    return found",
        "",
        "",
        "def test_code_matches_document():",
        "    app = create_app()",
        "    generated = get_openapi(",
        "        title=app.title, version=app.version, routes=app.routes",
        "    )",
        "    assert operations(generated) == operations(document())",
        "",
        "",
        "def test_document_is_served():",
        "    if OPENAPI_URL is not None:",
        "        client = TestClient(create_app())",
        "        assert client.get(OPENAPI_URL).json() == document()",
        ])
    lines
end

_py_minimum_python(models) = isempty(models) ? "3.11" : "3.12"

function _py_pyproject(package, distribution, title, version, license, forms, models)
    dependencies = ["fastapi>=0.165.0", "pydantic>=2.14.4", "uvicorn>=0.55.0"]
    forms && push!(dependencies, "python-multipart>=0.0.34")
    kinds = Set(m.kind for (_, m) in models)
    "stan" in kinds && append!(dependencies, ["bridgestan==" * _PY_BRIDGESTAN_VERSION,
                                              "nutpie[stan]==" * _PY_NUTPIE_VERSION, "numpy>=2.5.5"])
    "jax" in kinds && append!(dependencies, ["jax>=0.12.1", "numpy>=2.5.5", "numpyro>=0.22.0", "scipy>=1.18.1"])
    unique!(dependencies)
    subpackages = isempty(models) ? String[] :
        [package * ".runtime"; [package * ".runtime." * name for (name, _) in models]]
    package_data = Dict(package => ["openapi.json", "py.typed"])
    for (name, m) in models
        data = [first(f) for f in m.files if !endswith(first(f), ".py")]
        isempty(data) || (package_data[package * ".runtime." * name] = data)
    end
    document = Dict(
        "build-system" => Dict("requires" => ["setuptools>=84.2.1"], "build-backend" => "setuptools.build_meta"),
        "project" => Dict(
            "name" => distribution, "version" => version, "description" => title,
            "readme" => "README.md", "license" => license, "license-files" => ["LICENSE"],
            # Current model dependencies require Python 3.12; FastAPI requires 3.11.
            "requires-python" => (">=" * _py_minimum_python(models)),
            "dependencies" => dependencies,
            "optional-dependencies" => Dict("test" => ["httpx2>=2.17.0", "pycodestyle>=2.15.0", "pytest>=9.2.0"])),
        "tool" => Dict("setuptools" => Dict(
            "packages" => [package; subpackages], "package-data" => package_data)))
    [
        "# SPDX-License-Identifier: " * license,
        "# Generated by PythonServices.python_service; regenerate it instead of editing.",
        "",
        split(chomp(sprint(io -> TOML.print(io, document; sorted=true))), '\n')...,
    ]
end

function _py_dockerfile(package, license, python, models)
    stan = any(m.kind == "stan" for (_, m) in models)
    [
        "# SPDX-License-Identifier: " * license,
        "# Generated by PythonServices.python_service; regenerate it instead of editing.",
        "FROM python:" * python * "-slim",
        (stan ? [
            "# BridgeStan's C++ source, for the Stan programs: the C++ toolchain compiles",
            "# them, and its make fetches the Stan compiler with curl.",
            "ARG BRIDGESTAN_VERSION=" * _PY_BRIDGESTAN_VERSION,
            "ENV BRIDGESTAN=/opt/bridgestan/bridgestan-\${BRIDGESTAN_VERSION}",
            "RUN apt-get update \\",
            "    && apt-get install -y --no-install-recommends build-essential ca-certificates curl \\",
            "    && rm -rf /var/lib/apt/lists/* \\",
            "    && mkdir -p /opt/bridgestan \\",
            "    && curl -fsSL -o /tmp/bridgestan.tar.gz \\",
            "        https://github.com/roualdes/bridgestan/releases/download/v\${BRIDGESTAN_VERSION}/bridgestan-\${BRIDGESTAN_VERSION}.tar.gz \\",
            "    && tar -xzf /tmp/bridgestan.tar.gz -C /opt/bridgestan \\",
            "    && rm /tmp/bridgestan.tar.gz"] : String[])...,
        "COPY pyproject.toml README.md LICENSE /tmp/service/",
        "COPY " * package * " /tmp/service/" * package,
        "# The copies keep the build host's file modes; the installed package runs,",
        "# readable by the unprivileged user.",
        "RUN chmod -R a+rX /tmp/service \\",
        "    && pip install --no-cache-dir /tmp/service \\",
        (isempty(models) ? String[] : [
            "    && python -m " * package * ".runtime \\",
            "    && chmod -R a+rX \"\$(python -c 'import " * package * "; print(" * package * ".__path__[0])')\" \\"])...,
        # The compiled programs load BridgeStan's TBB library from its source.
        (stan ? ["    && chmod -R a+rX /opt/bridgestan \\"] : String[])...,
        "    && rm -rf /tmp/service \\",
        "    && useradd --create-home --uid 10001 service",
        "USER service",
        "WORKDIR /home/service",
        "EXPOSE 8000",
        "CMD [\"uvicorn\", \"--factory\", \"" * package * ".app:create_app\", \"--host\", \"0.0.0.0\", \"--port\", \"8000\"]",
    ]
end

function _py_readme(title, version, package, distribution, env, license, copyright, ops, openapi_url, docs_url, models)
    licensed = license == "MIT" ? "the MIT License" :
        license == "GPL-3.0-only" ? "the GNU General Public License, version 3" :
        "the GNU General Public License, version 3 or (at your option) any later version"
    rows = ["| `$(uppercase(op.method)) $(op.path)` | `$(op.name)` | " *
            replace(something(op.summary, ""), "|" => "\\|") * " |" for op in ops]
    [
        "<!-- SPDX-License-Identifier: $license -->",
        "<!-- Generated by PythonServices.python_service; regenerate it instead of editing. -->",
        "",
        "# $title",
        "",
        "A FastAPI service for version $version of the interface, generated from its OpenAPI",
        "document (`$package/openapi.json`" *
            (openapi_url === nothing ? "" : ", served at `$openapi_url`") *
            (docs_url === nothing ? ")." : ", with a Swagger page at `$docs_url`)."),
        "",
        "## Run it",
        "",
        "Use Python " * _py_minimum_python(models) * " or later.",
        "",
        "```sh",
        "pip install .",
        "uvicorn --factory $package.app:create_app",
        "```",
        "",
        "or in a container:",
        "",
        "```sh",
        "docker build -t $distribution .",
        "docker run -p 8000:8000 $distribution",
        "```",
        "",
        "## Plug in a backend",
        "",
        "Each operation calls the method of the same name on a backend object. Subclass",
        "`$package.backend.Backend`, override the methods of the operations you serve (the",
        "others answer 501), and name your class in `$env` as `module:object`:",
        "",
        "```sh",
        "$env=my_models:Models uvicorn --factory $package.app:create_app",
        "```",
        "",
        "In a container, install the module into an image built on this one and set",
        "`$env` there. A method returns its declared type: model instances from",
        "`$package.models`, or dicts and lists that validate against them. Raise",
        "`$package.backend.CallerFault(status, message)` to answer the caller with an error.",
        "Tests and other Python code can pass a backend directly: `create_app(Models())`.",
        (any(op -> length(op.responses) > 1, ops) ? [
            "",
            "For an operation declaring multiple success statuses, return",
            "`$package.backend.BackendResponse(status, body)` to select one. The body",
            "is validated against that status's schema; a bodyless status requires",
            "`None`. A bare value uses 200 if declared. When multiple successes omit",
            "200, an explicit `BackendResponse` is required. Invalid statuses or bodies",
            "are backend errors (HTTP 500), not successful responses.",
        ] : String[])...,
        "",
        "An omitted input uses its default or `None`. Check for `None` before using it.",
        "Only nullable schemas accept explicit nulls. Omitting an optional form passes",
        "all its keywords with defaults or `None`. A supplied form must include every",
        "required field. Responses omit unset fields and validate returned models,",
        "including copies and models inside lists or dictionaries.",
        "",
        "| Operation | Method | Summary |",
        "|---|---|---|",
        rows...,
        _py_models_readme(package, models)...,
        "",
        "## Test it",
        "",
        "```sh",
        "pip install '.[test]'",
        "pycodestyle $package tests",
        "pytest",
        "```",
        "",
        "`tests/test_contract.py` checks that the code still matches `openapi.json`.",
        (isempty(models) ? String[] : ["`tests/test_models.py` checks the models (see *Models*)."])...,
        "",
        "## License",
        "",
        "Copyright (C) $copyright. Licensed under $licensed; see `LICENSE`.",
    ]
end

function _py_license_text(license, copyright)
    license == "MIT" || return read(_PY_GPL_TEXT, String)
    """
    MIT License

    Copyright (c) $copyright

    Permission is hereby granted, free of charge, to any person obtaining a copy
    of this software and associated documentation files (the "Software"), to deal
    in the Software without restriction, including without limitation the rights
    to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
    copies of the Software, and to permit persons to whom the Software is
    furnished to do so, subject to the following conditions:

    The above copyright notice and this permission notice shall be included in all
    copies or substantial portions of the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
    IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
    FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
    AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
    LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
    OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
    SOFTWARE.
    """
end

"""
    python_service(document, dir; package, copyright,
                   license="GPL-3.0-or-later", python="3.14",
                   openapi_url, docs_url, models=(;), reference_draws=2)
    python_service(AppType, dir; title="", version="1.0.0",
                   description=nothing, servers=[], kwargs...)

Write a standalone FastAPI package from an OpenAPI document (`AbstractDict` or
`NamedTuple`). The document's `info.title` and `info.version` supply the package
metadata. The input is read-only: model endpoints are added to a fresh document.

The generated package contains pydantic models, one endpoint and a keyword-only
`Backend` method per operation, the shipped document, a Dockerfile, license,
README, and pytest contract tests. Subclass `Backend` to implement application
logic; the default methods answer HTTP 501. Select it with
`<PACKAGE>_BACKEND=module:object` or pass it to `create_app(backend)`.

For multiple declared success statuses, the generated `BackendResponse(status,
body)` selects the response and validates its body against that status's schema.
A bare return uses the sole success status, or 200 when declared. Multiple
success statuses without 200 require an explicit `BackendResponse`.

`openapi_url` and `docs_url` default to `/openapi.json` and `/docs`, disabled when
an operation occupies that path. An explicit URL reserves that path for the
document or Swagger UI; `nothing` disables it. With HTMXObjects loaded, the
`AppType` overload calls `openapi(AppType; title, version, description, servers)`
and uses the app's `OpenAPIRoutes` and `SwaggerRoutes` mount paths.

`models=(; name=model, ...)` adds the model's supported `fit`, `predict`, and
`log_likelihood` endpoints under `/models/<name>/`. StanBlocks models run through
BridgeStan/nutpie (Python 3.12+); bound ReactiveKernelsPPL models run their emitted
JAX modules through NumPyro. Load the model package to activate its extension.
Draws travel in requests; application backends can call `self.models.<name>`.

`reference_draws` controls the Julia reference draws written for the Python
model tests. The default is two; zero disables references. Stan references
compile the program with BridgeStan. The Dockerfile prepares model artifacts.

`package` and model names must be lowercase Python identifiers. Generated
Python follows PEP 8, including the 79-column limit. `license` accepts
`"GPL-3.0-or-later"` (default), `"GPL-3.0-only"`, or `"MIT"`. `copyright` names
the copyright holder, for example `"2026 Jane Doe"`. Returns the written paths.
"""
function python_service(document::Union{AbstractDict,NamedTuple}, dir::AbstractString; package::AbstractString,
        copyright::AbstractString, license::AbstractString="GPL-3.0-or-later",
        python::AbstractString="3.14",
        openapi_url=(_pyget(_pyget(document, "paths"), "/openapi.json") !== nothing ? nothing : "/openapi.json"),
        docs_url=(_pyget(_pyget(document, "paths"), "/docs") !== nothing ? nothing : "/docs"),
        models=(;), reference_draws::Integer=2)
    occursin(r"^[a-z_][a-z0-9_]*$", package) && !(package in _PY_KEYWORDS) ||
        throw(ArgumentError("python_service: package must be a lowercase Python identifier, not \"$package\""))
    license in _PY_LICENSES ||
        throw(ArgumentError("python_service: license must be one of $(join(_PY_LICENSES, ", ")), not \"$license\""))
    isempty(strip(copyright)) &&
        throw(ArgumentError("python_service: copyright names the holder, e.g. \"2026 Jane Doe\""))
    reference_draws >= 0 ||
        throw(ArgumentError("python_service: reference_draws must be nonnegative, not $reference_draws"))
    specs = Pair{String,_PyModel}[]
    for (key, model) in pairs(models)
        name = String(key)
        occursin(r"^[a-z_][a-z0-9_]*$", name) && !(name in _PY_KEYWORDS) || throw(ArgumentError(
            "python_service: a model name must be a lowercase Python identifier, not \"$name\""))
        (name == "all" || (startswith(name, "__") && endswith(name, "__"))) &&
            throw(ArgumentError("python_service: model name $name conflicts with the generated Models interface"))
        name in ("stan_model", "jax_model") && throw(ArgumentError(
            "python_service: model name $name conflicts with the generated runtime modules"))
        push!(specs, name => _py_model(model, name; reference_draws))
    end
    sort!(specs; by=first)
    doc = _py_model_document(_py_document(document), specs)
    paths = Set(keys(doc["paths"]))
    c = _PyContext(get(get(doc, "components", Dict()), "schemas", Dict{String,Any}()))
    # Functions and imported model names coexist in annotation scopes.
    functions = c.taken
    ops = _PyOperation[]
    for path in sort!(collect(paths))
        path in (openapi_url, docs_url) && continue
        item = doc["paths"][path]
        for method in _PY_METHOD_ORDER
            op = get(item, method, nothing)
            op === nothing || push!(ops, _py_operation(c, functions, path, method, op, get(item, "parameters", [])))
        end
    end
    # Components no operation reached still become models.
    for name in sort!(collect(keys(c.components)))
        _py_component_class!(c, "#/components/schemas/" * replace(name, "~" => "~0", "/" => "~1"))
    end
    distribution = replace(package, '_' => '-')
    env = uppercase(package) * "_BACKEND"
    header = _py_header(license, copyright)
    name = doc["info"]["title"]
    version = doc["info"]["version"]
    forms = any(op -> op.form_arrays !== nothing, ops) ||
        any(p -> p.marker == "Form", (p for op in ops for p in op.params))
    model_calls = Dict{String,Tuple{String,String}}()
    for (model, m) in specs, method in _py_model_methods(m)
        op = only(o for o in ops if o.operation_id == model * "_" * method)
        model_calls[op.name] = (model, method)
    end
    files = [
        joinpath(package, "__init__.py") => [header; ""; _py_docstring(name * " " * version * ", a generated FastAPI service.", 0)],
        joinpath(package, "py.typed") => String[],
        joinpath(package, "models.py") => _py_models_file(c, header, name, ops),
        joinpath(package, "backend.py") => _py_backend_file(ops, header, name, env, model_calls),
        joinpath(package, "app.py") => _py_app_file(ops, header, name, version, openapi_url, docs_url, env),
        joinpath("tests", "test_contract.py") => _py_contract_test(header, package),
        "pyproject.toml" => _py_pyproject(package, distribution, name, version, license, forms, specs),
        "Dockerfile" => _py_dockerfile(package, license, python, specs),
        ".dockerignore" => ["tests", "**/__pycache__"],
        "README.md" => _py_readme(name, version, package, distribution, env, license, copyright,
                                  ops, openapi_url, docs_url, specs),
    ]
    if !isempty(specs)
        kinds = Set(m.kind for (_, m) in specs)
        runtime = joinpath(package, "runtime")
        push!(files, joinpath(runtime, "__init__.py") => _py_runtime_init(header, package, specs, kinds),
                     joinpath(runtime, "__main__.py") => _py_runtime_main(header),
                     joinpath("tests", "test_models.py") => _py_models_test(header, package, specs))
        "stan" in kinds && push!(files, joinpath(runtime, "stan_model.py") => _py_runtime_file(header, _PY_STAN_RUNTIME))
        "jax" in kinds && push!(files, joinpath(runtime, "jax_model.py") => _py_runtime_file(header, _PY_JAX_RUNTIME),
            # The modules ReactiveKernelsPPL emits keep their own layout.
            "setup.cfg" => ["# Generated by PythonServices.python_service; regenerate it instead of editing.",
                            "[pycodestyle]", "exclude = model.py"])
        for (model, m) in specs
            push!(files, joinpath(runtime, model, "__init__.py") =>
                [header; ""; _py_docstring("The artifacts of the model $model.", 0)])
        end
    end
    written = String[]
    for (relative, lines) in files
        path = joinpath(dir, relative)
        mkpath(dirname(path))
        write(path, join(lines, '\n') * '\n')
        push!(written, path)
    end
    path = joinpath(dir, package, "openapi.json")
    write(path, JSON.json(doc) * '\n')
    push!(written, path)
    for (model, m) in specs
        for (file, text) in m.files
            path = joinpath(dir, package, "runtime", model, file)
            write(path, text)
            push!(written, path)
        end
        m.reference === nothing && continue
        path = joinpath(dir, "tests", "references", model * ".json")
        mkpath(dirname(path))
        write(path, JSON.json(Dict{String,Any}("data" => m.reference.data,
            "draws" => m.reference.draws, "log_likelihood" => m.reference.log_likelihood)) * '\n')
        push!(written, path)
    end
    path = joinpath(dir, "LICENSE")
    write(path, _py_license_text(license, copyright))
    push!(written, path)
    written
end
