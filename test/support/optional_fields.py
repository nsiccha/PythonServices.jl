from typing import get_type_hints

import pytest
from fastapi.testclient import TestClient

from optional_service.app import create_app, document
from optional_service.backend import Backend
from optional_service.models import Recipe
import test_contract


class Echo(Backend):
    def recipe(self, *, request):
        return request

    def search(self, *, limit=None, tag=None, after=None):
        return [limit, tag, after]


class Dicts(Backend):
    def recipe(self, *, request):
        return {"title": "d", "rating": None, "part": {"name": "p"}}


class Nulls(Backend):
    def recipe(self, *, request):
        return {"title": "d", "rating": None, "total_time": None}


def client(backend):
    app = create_app(backend)
    return TestClient(app, raise_server_exceptions=False)


MINIMAL = {"title": "t", "rating": None}


def test_omitted_values_and_annotations():
    recipe = Recipe(**MINIMAL)
    assert recipe.total_time is None
    assert recipe.servings == 2
    hints = get_type_hints(Recipe)
    assert hints["total_time"] == int | None
    assert hints["from_"] == int | None
    assert hints["tags"] == list[str] | None
    assert hints["servings"] is int
    assert get_type_hints(Backend.search)["limit"] == int | None
    assert get_type_hints(Backend.form)["text"] == str | None
    assert get_type_hints(Backend.form)["level"] is int
    assert get_type_hints(Backend.optional)["request"] == Recipe | None


def test_fields_left_out_stay_out():
    response = client(Echo()).post("/recipe", json=MINIMAL)
    assert response.status_code == 200, response.text
    assert response.json() == MINIMAL
    response = client(Dicts()).post("/recipe", json=MINIMAL)
    assert response.json() == {
        "title": "d", "rating": None, "part": {"name": "p"}
    }


def test_given_fields_round_trip():
    body = {
        "title": "t", "rating": 1.5, "total_time": 0, "from": 3,
        "level": "low", "tags": ["a"], "part": {"name": "p"},
        "note": None, "servings": 2,
    }
    response = client(Echo()).post("/recipe", json=body)
    assert response.status_code == 200, response.text
    assert response.json() == body


@pytest.mark.parametrize(
    "field", ["total_time", "from", "tags", "level", "part", "servings"]
)
def test_null_only_where_the_document_allows_it(field):
    request = {**MINIMAL, field: None}
    response = client(Echo()).post("/recipe", json=request)
    assert response.status_code == 422


def test_invalid_responses():
    response = client(Nulls()).post("/recipe", json=MINIMAL)
    assert response.status_code == 500

    class Invalid(Backend):
        def recipe(self, *, request):
            request.total_time = None
            return request

        # The operation ID collides with the response helper.
        def _response_value_(self):
            recipe = Recipe(**MINIMAL)
            return recipe.model_copy(update={"total_time": None})

        def batch(self):
            return [self._response_value_()]

        def mapping(self):
            return {"one": self._response_value_()}

    api = client(Invalid())
    assert api.post("/recipe", json=MINIMAL).status_code == 500
    for path in ("/copy", "/batch", "/map"):
        assert api.post(path).status_code == 500


def test_valid_model_in_containers():
    data = {**MINIMAL, "from": 0, "note": None}

    class Valid(Backend):
        def _response_value_(self):
            return Recipe(**data)

        def batch(self):
            return [Recipe(**data)]

        def mapping(self):
            return {"one": Recipe(**data)}

    api = client(Valid())
    assert api.post("/copy").json() == data
    assert api.post("/batch").json() == [data]
    assert api.post("/map").json() == {"one": data}


def test_optional_parameters():
    echo = client(Echo())
    assert echo.get("/search").json() == [None, None, None]
    response = echo.get("/search", params={"limit": 3, "tag": "x"})
    assert response.json() == [3, "x", None]


class Record(Backend):
    def __init__(self):
        self.calls = []

    def record(self, **kwargs):
        self.calls.append(kwargs)
        return len(self.calls)

    note = form = optional = nullable = record


@pytest.mark.parametrize("path,data,expected", [
    ("/note", None, None),
    ("/note", {}, None),
    ("/note", {"other": "x"}, {"text": None}),
    ("/note", {"text": "abc"}, {"text": "abc"}),
    ("/form", None, {"level": 1, "tags": None, "text": None}),
    ("/form", {"other": "x"}, None),
    ("/form", {"text": ""}, None),
    ("/form", {"text": "abc"}, {"text": "abc", "level": 1,
                                "tags": None}),
    ("/form", {"text": "abc", "level": 0, "tags": ["a", "b"]},
     {"text": "abc", "level": 0, "tags": ["a", "b"]}),
])
def test_forms(path, data, expected):
    backend = Record()
    response = client(backend).post(path, data=data)
    assert response.status_code == (422 if expected is None else 200)
    assert backend.calls == ([] if expected is None else [expected])


@pytest.mark.parametrize("path,content,status", [
    ("/optional", None, 200),
    ("/optional", b"null", 422),
    ("/optional", b'{"title":"t","rating":null}', 200),
    ("/nullable", None, 422),
    ("/nullable", b"null", 200),
    ("/nullable", b'"abc"', 200),
])
def test_json_bodies(path, content, status):
    backend = Record()
    response = client(backend).post(
        path, content=content, headers={"content-type": "application/json"}
    )
    assert response.status_code == status, response.text
    value = None
    if content and content.startswith(b"{"):
        value = Recipe(**MINIMAL)
    elif content == b'"abc"':
        value = "abc"
    assert backend.calls == ([{"request": value}] if status == 200 else [])


@pytest.mark.parametrize("path", ["/form", "/note", "/optional"])
def test_contract_checks_body_presence(path, monkeypatch):
    changed = document()
    body = changed["paths"][path]["post"]["requestBody"]
    body["required"] = not body.get("required", False)
    monkeypatch.setattr(test_contract, "document", lambda: changed)
    with pytest.raises(AssertionError):
        test_contract.test_code_matches_document()
