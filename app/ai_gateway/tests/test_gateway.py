import json

import pytest
from botocore.exceptions import ClientError

import gateway


class FakeBedrock:
    def __init__(self, result=None, error=None):
        self.result = result or {
            "output": {"message": {"role": "assistant", "content": [{"text": "Least privilege means "}, {"text": "minimal access."}]}},
            "stopReason": "end_turn",
            "usage": {"inputTokens": 12, "outputTokens": 7},
        }
        self.error = error
        self.calls = []

    def converse(self, **kwargs):
        self.calls.append(kwargs)
        if self.error:
            raise self.error
        return self.result


@pytest.fixture(autouse=True)
def env(monkeypatch):
    monkeypatch.setenv("MODEL_ID", "amazon.nova-micro-v1:0")
    monkeypatch.setenv("GUARDRAIL_ID", "gr-test")
    monkeypatch.setenv("GUARDRAIL_VERSION", "1")
    monkeypatch.setenv("MAX_OUTPUT_TOKENS", "256")


def use(monkeypatch, fake):
    monkeypatch.setattr(gateway, "_client", fake)
    return fake


def call(body, route="POST /ai/ask"):
    event = {"routeKey": route}
    if body is not None:
        event["body"] = body if isinstance(body, str) else json.dumps(body)
    response = gateway.handler(event, None)
    return response["statusCode"], json.loads(response["body"])


def test_answers_with_the_allow_listed_model_and_guardrail(monkeypatch):
    fake = use(monkeypatch, FakeBedrock())
    status, body = call({"prompt": "  What is least privilege?  "})

    assert status == 200
    assert body == {"answer": "Least privilege means minimal access.", "blocked": False, "model": "amazon.nova-micro-v1:0"}
    sent = fake.calls[0]
    assert sent["modelId"] == "amazon.nova-micro-v1:0"
    assert sent["messages"][0]["content"][0]["text"] == "What is least privilege?"
    assert sent["guardrailConfig"]["guardrailIdentifier"] == "gr-test"
    assert sent["guardrailConfig"]["guardrailVersion"] == "1"
    assert sent["inferenceConfig"]["maxTokens"] == 256


def test_reports_guardrail_blocks(monkeypatch):
    use(monkeypatch, FakeBedrock(result={
        "output": {"message": {"role": "assistant", "content": [{"text": "Sorry, I can't help with that."}]}},
        "stopReason": "guardrail_intervened",
    }))
    status, body = call({"prompt": "My SSN is 123-45-6789"})
    assert status == 200
    assert body["blocked"] is True


def test_never_logs_the_prompt(monkeypatch, capsys):
    use(monkeypatch, FakeBedrock())
    call({"prompt": "confidential-marker-42"})
    assert "confidential-marker-42" not in capsys.readouterr().out


@pytest.mark.parametrize("body", ["not json", {"prompt": ""}, {"prompt": "   "}, {"prompt": "x" * 4001}, {"other": 1}, "[1]"])
def test_rejects_bad_input_without_calling_bedrock(monkeypatch, body):
    fake = use(monkeypatch, FakeBedrock())
    status, _ = call(body)
    assert status == 400
    assert fake.calls == []


def test_bedrock_errors_return_502_without_details(monkeypatch, capsys):
    error = ClientError({"Error": {"Code": "AccessDeniedException", "Message": "secret detail"}}, "Converse")
    use(monkeypatch, FakeBedrock(error=error))
    status, body = call({"prompt": "hello"})
    assert status == 502
    assert "secret detail" not in json.dumps(body)
    assert "hello" not in capsys.readouterr().out


def test_unknown_route():
    assert call(None, route="GET /ai/ask")[0] == 404
