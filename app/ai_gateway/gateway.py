"""AttestCloud AI gateway: one controlled path from the API to Amazon Bedrock.

Every request goes through the same checks: a size limit on the prompt, a fixed
allow-listed model, a Bedrock Guardrail, and a cap on output tokens. Prompts and
answers are never written to this function's logs; Bedrock's invocation logging
records them in a KMS-encrypted log group instead.
"""

import base64
import json
import os

import boto3
from botocore.exceptions import BotoCoreError, ClientError

MAX_PROMPT_CHARS = 4000

_client = None


def client():
    """Return the Bedrock runtime client, created on first use so tests can swap it."""
    global _client
    if _client is None:
        _client = boto3.client("bedrock-runtime")
    return _client


def _response(status, body):
    return {
        "statusCode": status,
        "headers": {"content-type": "application/json", "cache-control": "no-store"},
        "body": json.dumps(body),
    }


def _body(event):
    raw = event.get("body") or "{}"
    if event.get("isBase64Encoded"):
        raw = base64.b64decode(raw).decode("utf-8")
    return json.loads(raw)


def _answer_text(result):
    content = result.get("output", {}).get("message", {}).get("content", [])
    return "".join(part.get("text", "") for part in content)


def handler(event, context):
    """Handle POST /ai/ask from the HTTP API (payload v2.0)."""
    if event.get("routeKey") != "POST /ai/ask":
        return _response(404, {"error": "Not found."})

    try:
        body = _body(event)
    except (ValueError, UnicodeDecodeError):
        return _response(400, {"error": "Body must be JSON."})

    prompt = body.get("prompt") if isinstance(body, dict) else None
    if not isinstance(prompt, str) or not 1 <= len(prompt.strip()) <= MAX_PROMPT_CHARS:
        return _response(400, {"error": f"`prompt` must be a string of 1-{MAX_PROMPT_CHARS} characters."})

    model_id = os.environ["MODEL_ID"]
    try:
        result = client().converse(
            modelId=model_id,
            messages=[{"role": "user", "content": [{"text": prompt.strip()}]}],
            inferenceConfig={"maxTokens": int(os.environ.get("MAX_OUTPUT_TOKENS", "512")), "temperature": 0.2},
            guardrailConfig={
                "guardrailIdentifier": os.environ["GUARDRAIL_ID"],
                "guardrailVersion": os.environ["GUARDRAIL_VERSION"],
                "trace": "disabled",
            },
        )
    except ClientError as error:
        # Log the error code only: never the prompt.
        print(json.dumps({"event": "bedrock_error", "code": error.response.get("Error", {}).get("Code")}))
        return _response(502, {"error": "The model is unavailable. Try again later."})
    except BotoCoreError as error:
        print(json.dumps({"event": "bedrock_error", "code": type(error).__name__}))
        return _response(502, {"error": "The model is unavailable. Try again later."})

    blocked = result.get("stopReason") == "guardrail_intervened"
    usage = result.get("usage", {})
    print(json.dumps({
        "event": "bedrock_call",
        "model": model_id,
        "blocked": blocked,
        "input_tokens": usage.get("inputTokens"),
        "output_tokens": usage.get("outputTokens"),
    }))
    return _response(200, {"answer": _answer_text(result), "blocked": blocked, "model": model_id})
