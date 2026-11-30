"""AttestCloud demo API: a health check and a tiny item store in DynamoDB."""

import base64
import json
import os
import time
import uuid
from decimal import Decimal

import boto3

_table = None


def table():
    """Return the DynamoDB table, created on first use so tests can swap it."""
    global _table
    if _table is None:
        _table = boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])
    return _table


def _json_default(value):
    if isinstance(value, Decimal):
        return int(value) if value == value.to_integral_value() else float(value)
    raise TypeError(f"Cannot serialize {type(value).__name__}")


def _response(status, body):
    return {
        "statusCode": status,
        "headers": {"content-type": "application/json", "cache-control": "no-store"},
        "body": json.dumps(body, default=_json_default),
    }


def _body(event):
    raw = event.get("body") or "{}"
    if event.get("isBase64Encoded"):
        raw = base64.b64decode(raw).decode("utf-8")
    return json.loads(raw)


def handler(event, context):
    """Route an API Gateway HTTP API (payload v2.0) request."""
    route = event.get("routeKey", "")

    if route == "GET /health":
        return _response(200, {"status": "ok"})

    if route == "GET /items":
        result = table().scan(Limit=50)
        return _response(200, {"items": result.get("Items", [])})

    if route == "POST /items":
        try:
            body = _body(event)
        except (ValueError, UnicodeDecodeError):
            return _response(400, {"error": "Body must be JSON."})

        name = body.get("name") if isinstance(body, dict) else None
        if not isinstance(name, str) or not 1 <= len(name.strip()) <= 100:
            return _response(400, {"error": "`name` must be a string of 1-100 characters."})

        item = {"pk": str(uuid.uuid4()), "name": name.strip(), "created_at": int(time.time())}
        table().put_item(Item=item)
        return _response(201, item)

    return _response(404, {"error": "Not found."})
