import json
import os
from unittest.mock import MagicMock, patch

import pytest


@pytest.fixture(autouse=True)
def env_vars():
    """テスト用環境変数を設定する。"""
    os.environ["BEDROCK_AGENT_ID"] = "test-agent-id"
    os.environ["BEDROCK_AGENT_ALIAS_ID"] = "test-alias-id"
    os.environ["SLACK_SECRET_ARN"] = "arn:aws:secretsmanager:us-east-1:123456789012:secret:test-slack"
    yield
    for key in ["BEDROCK_AGENT_ID", "BEDROCK_AGENT_ALIAS_ID", "SLACK_SECRET_ARN"]:
        os.environ.pop(key, None)


@pytest.fixture
def processor_module():
    """message_processor/index.py をロードする。"""
    from conftest import load_lambda_module
    return load_lambda_module("message_processor")


class TestExtractQuestion:
    """extract_question関数のテスト。"""

    def test_removes_single_mention(self, processor_module):
        """単一のメンションを正しく除去すること。"""
        result = processor_module.extract_question("<@U1234567890> 有給申請の手順は？")
        assert result == "有給申請の手順は？"

    def test_removes_multiple_mentions(self, processor_module):
        """複数のメンションを正しく除去すること。"""
        result = processor_module.extract_question("<@U1234567890> <@U0987654321> テスト")
        assert result == "テスト"

    def test_handles_no_mention(self, processor_module):
        """メンションがない場合はテキストをそのまま返すこと。"""
        result = processor_module.extract_question("普通のテキスト")
        assert result == "普通のテキスト"

    def test_handles_empty_text(self, processor_module):
        """空テキストの場合は空文字列を返すこと。"""
        result = processor_module.extract_question("")
        assert result == ""


class TestFormatResponse:
    """format_response関数のテスト。"""

    def test_returns_answer_when_provided(self, processor_module):
        """回答がある場合はそのまま返すこと。"""
        result = processor_module.format_response("テスト回答です。")
        assert result == "テスト回答です。"

    def test_returns_error_message_when_empty(self, processor_module):
        """回答が空の場合はエラーメッセージを返すこと。"""
        result = processor_module.format_response("")
        assert "関連する情報が見つかりませんでした" in result

    def test_returns_error_message_when_none(self, processor_module):
        """回答がNoneの場合はエラーメッセージを返すこと。"""
        result = processor_module.format_response(None)
        assert "関連する情報が見つかりませんでした" in result


class TestCollectAgentResponse:
    """collect_agent_response関数のテスト。"""

    def test_collects_single_chunk(self, processor_module):
        """単一チャンクを正しく結合すること。"""
        response = {
            "completion": [
                {"chunk": {"bytes": "テスト回答".encode("utf-8")}},
            ]
        }
        result = processor_module.collect_agent_response(response)
        assert result == "テスト回答"

    def test_collects_multiple_chunks(self, processor_module):
        """複数チャンクを正しく結合すること。"""
        response = {
            "completion": [
                {"chunk": {"bytes": "パート1".encode("utf-8")}},
                {"chunk": {"bytes": "パート2".encode("utf-8")}},
            ]
        }
        result = processor_module.collect_agent_response(response)
        assert result == "パート1パート2"

    def test_handles_empty_completion(self, processor_module):
        """completionが空の場合は空文字列を返すこと。"""
        response = {"completion": []}
        result = processor_module.collect_agent_response(response)
        assert result == ""

    def test_handles_missing_completion(self, processor_module):
        """completionキーがない場合は空文字列を返すこと。"""
        response = {}
        result = processor_module.collect_agent_response(response)
        assert result == ""
