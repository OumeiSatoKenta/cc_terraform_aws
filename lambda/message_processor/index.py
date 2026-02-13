import json
import logging
import os
import re

import boto3
from slack_sdk import WebClient

logger = logging.getLogger()
logger.setLevel(logging.INFO)

bedrock_agent_runtime = boto3.client("bedrock-agent-runtime")
secrets_client = boto3.client("secretsmanager")

AGENT_ID = os.environ["BEDROCK_AGENT_ID"]
AGENT_ALIAS_ID = os.environ["BEDROCK_AGENT_ALIAS_ID"]
SLACK_SECRET_ARN = os.environ["SLACK_SECRET_ARN"]


def get_secret(secret_arn: str) -> dict:
    """Secrets Managerからシークレットを取得する。"""
    response = secrets_client.get_secret_value(SecretId=secret_arn)
    return json.loads(response["SecretString"])


def extract_question(text: str) -> str:
    """Slackメンションを除去して質問テキストを抽出する。"""
    return re.sub(r"<@[A-Z0-9]+>", "", text).strip()


def collect_agent_response(response: dict) -> str:
    """Bedrock Agentのストリーミングレスポンスを結合する。"""
    completion = ""
    for event in response.get("completion", []):
        chunk = event.get("chunk", {})
        if "bytes" in chunk:
            completion += chunk["bytes"].decode("utf-8")
    return completion


def format_response(answer: str) -> str:
    """回答テキストをSlack向けにフォーマットする。"""
    if not answer:
        return "申し訳ございません。関連する情報が見つかりませんでした。質問を変えてお試しください。"
    return answer


def handler(event, context):
    """SQS batchItemFailuresパターンで部分失敗に対応する。"""
    slack_creds = get_secret(SLACK_SECRET_ARN)
    slack_client = WebClient(token=slack_creds["bot_token"])
    batch_item_failures = []

    for record in event["Records"]:
        slack_event = {}
        try:
            message = json.loads(record["body"])
            slack_event = message.get("event", {})

            # 1. Bedrock Agent呼び出し
            session_id = slack_event.get("thread_ts") or slack_event.get("ts")
            response = bedrock_agent_runtime.invoke_agent(
                agentId=AGENT_ID,
                agentAliasId=AGENT_ALIAS_ID,
                sessionId=session_id,
                inputText=extract_question(slack_event.get("text", "")),
            )

            # 2. ストリーミングレスポンスを結合
            answer = collect_agent_response(response)

            # 3. Slackに返信
            slack_client.chat_postMessage(
                channel=slack_event["channel"],
                thread_ts=slack_event.get("thread_ts") or slack_event.get("ts"),
                text=format_response(answer),
            )
        except Exception as e:
            logger.error(f"Failed to process message: {e}", exc_info=True)
            batch_item_failures.append({"itemIdentifier": record["messageId"]})
            channel = slack_event.get("channel")
            if channel:
                slack_client.chat_postMessage(
                    channel=channel,
                    thread_ts=slack_event.get("thread_ts") or slack_event.get("ts"),
                    text="内部エラーが発生しました。管理者に連絡してください。",
                )

    return {"batchItemFailures": batch_item_failures}
