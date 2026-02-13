import json
import logging
import os
import re

import boto3
from aws_lambda_powertools.utilities.idempotency import (
    DynamoDBPersistenceLayer,
    IdempotencyConfig,
    idempotent,
)
from slack_sdk.signature import SignatureVerifier

logger = logging.getLogger()
logger.setLevel(logging.INFO)

sqs = boto3.client("sqs")
secrets_client = boto3.client("secretsmanager")
QUEUE_URL = os.environ["QUEUE_URL"]
SLACK_SECRET_ARN = os.environ["SLACK_SECRET_ARN"]

# Idempotency設定（Slackリトライによる重複処理を防止）
persistence_layer = DynamoDBPersistenceLayer(
    table_name=os.environ["IDEMPOTENCY_TABLE_NAME"]
)
idempotency_config = IdempotencyConfig(
    event_key_jmespath="body",
    expires_after_seconds=300,
)


def get_slack_signing_secret() -> str:
    """Secrets ManagerからSlack Signing Secretを取得する。"""
    response = secrets_client.get_secret_value(SecretId=SLACK_SECRET_ARN)
    return json.loads(response["SecretString"])["signing_secret"]


def verify_slack_signature(event: dict) -> None:
    """Slack署名を検証する。検証失敗時はValueErrorを送出。"""
    verifier = SignatureVerifier(get_slack_signing_secret())
    headers = {k.lower(): v for k, v in event.get("headers", {}).items()}
    body = event.get("body", "")
    timestamp = headers.get("x-slack-request-timestamp", "")
    signature = headers.get("x-slack-signature", "")
    if not verifier.is_valid(body, timestamp, signature):
        raise ValueError("Invalid Slack signature")


def _handle_event(event, context):
    """ハンドラのビジネスロジック。テスト容易性のためデコレータから分離。"""
    try:
        # 1. Slack署名検証
        verify_slack_signature(event)

        body = json.loads(event.get("body", "{}"))

        # 2. URL Verification (初回設定時)
        if body.get("type") == "url_verification":
            return {
                "statusCode": 200,
                "body": json.dumps({"challenge": body.get("challenge")}),
            }

        # 3. app_mentionイベントの処理
        slack_event = body.get("event", {})
        if slack_event.get("type") == "app_mention":
            sqs.send_message(QueueUrl=QUEUE_URL, MessageBody=json.dumps(body))
            return {"statusCode": 200}

        return {"statusCode": 200}
    except ValueError as e:
        logger.warning(f"Slack signature verification failed: {e}")
        return {"statusCode": 401, "body": "Unauthorized"}
    except Exception as e:
        logger.error(f"Unexpected error: {e}", exc_info=True)
        return {"statusCode": 500, "body": "Internal Server Error"}


@idempotent(config=idempotency_config, persistence_store=persistence_layer)
def handler(event, context):
    return _handle_event(event, context)
