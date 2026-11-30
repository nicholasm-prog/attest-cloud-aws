import json
from decimal import Decimal

import pytest

import handler


class FakeTable:
    def __init__(self):
        self.items = []

    def scan(self, Limit):
        return {"Items": self.items[:Limit]}

    def put_item(self, Item):
        self.items.append(Item)


@pytest.fixture(autouse=True)
def fake_table(monkeypatch):
    table = FakeTable()
    monkeypatch.setattr(handler, "_table", table)
    return table


def call(route, body=None):
    event = {"routeKey": route}
    if body is not None:
        event["body"] = body if isinstance(body, str) else json.dumps(body)
    response = handler.handler(event, None)
    return response["statusCode"], json.loads(response["body"])


def test_health():
    assert call("GET /health") == (200, {"status": "ok"})


def test_create_then_list(fake_table):
    status, item = call("POST /items", {"name": "  evidence  "})
    assert status == 201
    assert item["name"] == "evidence"

    fake_table.items[0]["created_at"] = Decimal(item["created_at"])  # DynamoDB returns Decimal
    status, body = call("GET /items")
    assert status == 200
    assert body["items"][0]["name"] == "evidence"


@pytest.mark.parametrize("body", ["not json", {"name": ""}, {"name": "x" * 101}, {"other": 1}, "[1]"])
def test_rejects_bad_input(body, fake_table):
    status, _ = call("POST /items", body)
    assert status == 400
    assert fake_table.items == []


def test_unknown_route():
    assert call("DELETE /items")[0] == 404
