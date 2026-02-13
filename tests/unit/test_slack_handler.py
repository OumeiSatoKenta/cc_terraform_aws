import json
import os
from unittest.mock import MagicMock, patch

import pytest


@pytest.fixture(autouse=True)
def env_vars():
    """テスト用環境変数を設定する。"""
    os.environ["QUEUE_URL"] = "https://sqs.us-east-1.amazonaws.com/123456789012/test-queue"
    os.environ["SLACK_SECRET_ARN"] = "arn:aws:secretsmanager:us-east-1:123456789012:secret:test-slack"
    os.environ["IDEMPOTENCY_TABLE_NAME"] = "test-idempotency"
    yield
    for key in ["QUEUE_URL", "SLACK_SECRET_ARN", "IDEMPOTENCY_TABLE_NAME"]:
        os.environ.pop(key, None)


@pytest.fixture
def slack_handler_module():
    """slack_handler/index.py をモック付きでロードする。"""
    # boto3とaws_lambda_powertoolsをモックしてからモジュールをロードする
    mock_sqs = MagicMock()
    mock_secrets = MagicMock()
    mock_secrets.get_secret_value.return_value = {
        "SecretString": json.dumps({
            "signing_secret": "test-signing-secret",
            "bot_token": "xoxb-test-token",
        })
    }

    with patch.dict("sys.modules", {
        "aws_lambda_powertools": MagicMock(),
        "aws_lambda_powertools.utilities": MagicMock(),
        "aws_lambda_powertools.utilities.idempotency": MagicMock(),
    }):
        with patch("boto3.client") as mock_boto3_client:
            def client_factory(service_name, **kwargs):
                if service_name == "sqs":
                    return mock_sqs
                if service_name == "secretsmanager":
                    return mock_secrets
                return MagicMock()

            mock_boto3_client.side_effect = client_factory

            from conftest import load_lambda_module
            # モジュール名を変更してキャッシュを回避
            import importlib.util
            import sys
            from pathlib import Path

            file_path = Path(__file__).parent.parent.parent / "lambda" / "slack_handler" / "index.py"
            spec = importlib.util.spec_from_file_location("_test_slack_handler_index", file_path)
            module = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(module)

            yield {
                "module": module,
                "sqs": mock_sqs,
                "secrets": mock_secrets,
            }


class TestURLVerification:
    """URL Verification Challengeのテスト。"""

    def test_url_verification_returns_challenge(self, slack_handler_module):
        """URL Verification Challengeに正しいchallengeを返すこと。"""
        module = slack_handler_module["module"]

        event = {
            "headers": {
                "x-slack-request-timestamp": "1234567890",
                "x-slack-signature": "v0=valid",
            },
            "body": json.dumps({
                "type": "url_verification",
                "challenge": "test-challenge-token",
            }),
        }

        with patch.object(module, "verify_slack_signature"):
            response = module._handle_event(event, None)

        assert response["statusCode"] == 200
        body = json.loads(response["body"])
        assert body["challenge"] == "test-challenge-token"


class TestAppMention:
    """app_mentionイベント処理のテスト。"""

    def test_app_mention_sends_to_sqs(self, slack_handler_module):
        """app_mentionイベントでSQSにメッセージを送信すること。"""
        module = slack_handler_module["module"]
        mock_sqs = slack_handler_module["sqs"]

        body = {
            "type": "event_callback",
            "event": {
                "type": "app_mention",
                "user": "U1234567890",
                "text": "<@U_BOT_ID> テスト質問",
                "ts": "1234567890.123456",
                "channel": "C1234567890",
            },
        }

        event = {
            "headers": {
                "x-slack-request-timestamp": "1234567890",
                "x-slack-signature": "v0=valid",
            },
            "body": json.dumps(body),
        }

        with patch.object(module, "verify_slack_signature"):
            response = module._handle_event(event, None)

        assert response["statusCode"] == 200
        mock_sqs.send_message.assert_called_once()


class TestSignatureVerification:
    """Slack署名検証のテスト。"""

    def test_invalid_signature_returns_401(self, slack_handler_module):
        """署名検証失敗時に401を返すこと。"""
        module = slack_handler_module["module"]

        event = {
            "headers": {
                "x-slack-request-timestamp": "1234567890",
                "x-slack-signature": "v0=invalid",
            },
            "body": json.dumps({"type": "event_callback"}),
        }

        # verify_slack_signatureがValueErrorを送出するようにモック
        with patch.object(module, "verify_slack_signature", side_effect=ValueError("Invalid Slack signature")):
            response = module._handle_event(event, None)

        assert response["statusCode"] == 401
