#!/usr/bin/env python3
"""
API模型测试工具 - Python版本
支持两种模式：
1. 直接API调用（默认）
2. 通过Claude Code CLI调用（--use-cli）
"""

import sys
import json
import subprocess
import os
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError

def test_model_direct(api_url, api_key, model_name):
    """直接API调用测试模型"""
    endpoint = f"{api_url}/messages"

    payload = {
        "model": model_name,
        "messages": [
            {
                "role": "user",
                "content": "Say 'Hello' in one word"
            }
        ],
        "max_tokens": 50
    }

    headers = {
        "x-api-key": api_key,
        "anthropic-version": "2023-06-01",
        "Content-Type": "application/json",
        "User-Agent": "Claude-Code-CLI/1.0"
    }

    try:
        request = Request(
            endpoint,
            data=json.dumps(payload).encode('utf-8'),
            headers=headers,
            method='POST'
        )

        with urlopen(request, timeout=30) as response:
            response_data = json.loads(response.read().decode('utf-8'))

            # Anthropic Messages API格式
            if 'content' in response_data and len(response_data['content']) > 0:
                content = response_data['content'][0].get('text', '')
                if content:
                    return {"success": True, "content": content.strip()[:100]}

            # OpenAI兼容格式（备用）
            if 'choices' in response_data and len(response_data['choices']) > 0:
                content = response_data['choices'][0].get('message', {}).get('content', '')
                if content:
                    return {"success": True, "content": content.strip()[:100]}

            return {"success": False, "error": "No valid response content"}

    except HTTPError as e:
        error_body = e.read().decode('utf-8')
        try:
            error_data = json.loads(error_body)
            error_msg = error_data.get('error', {}).get('message', '') or \
                       error_data.get('error', {}).get('type', '') or \
                       str(error_data)
        except:
            error_msg = f"HTTP {e.code}"
        return {"success": False, "error": error_msg}

    except URLError as e:
        return {"success": False, "error": f"Network error: {str(e.reason)}"}

    except Exception as e:
        return {"success": False, "error": str(e)}


def test_model_cli(api_url, api_key, model_name):
    """通过Claude Code CLI测试模型"""
    # 设置环境变量
    env = os.environ.copy()
    env["ANTHROPIC_BASE_URL"] = api_url
    env["ANTHROPIC_AUTH_TOKEN"] = api_key

    try:
        # 使用claude命令进行测试
        result = subprocess.run(
            [
                "claude",
                "-p",  # print mode
                "--model", model_name,
                "--output-format", "json",
                "--tools", "",  # 禁用所有工具
                "--", "Say 'Hello' in one word"
            ],
            env=env,
            capture_output=True,
            text=True,
            timeout=120
        )

        if result.returncode == 0:
            try:
                # 解析JSON输出
                output = json.loads(result.stdout)
                content = output.get("result", "")
                if content:
                    return {"success": True, "content": content.strip()[:100]}
                return {"success": False, "error": "No response content"}
            except json.JSONDecodeError:
                # 如果不是JSON，直接使用stdout
                if result.stdout.strip():
                    return {"success": True, "content": result.stdout.strip()[:100]}
                return {"success": False, "error": "Empty response"}
        else:
            error_msg = result.stderr.strip() or result.stdout.strip() or f"Exit code: {result.returncode}"
            return {"success": False, "error": error_msg[:200]}

    except subprocess.TimeoutExpired:
        return {"success": False, "error": "Timeout (60s)"}
    except FileNotFoundError:
        return {"success": False, "error": "claude command not found"}
    except Exception as e:
        return {"success": False, "error": str(e)}


def main():
    # 解析参数
    use_cli = "--use-cli" in sys.argv
    args = [a for a in sys.argv[1:] if a != "--use-cli"]

    if len(args) != 3:
        print("Usage: python3 test_model.py [--use-cli] <API_URL> <API_KEY> <MODEL_NAME>")
        print("  --use-cli  使用Claude Code CLI进行测试（绕过API限制）")
        sys.exit(1)

    api_url = args[0]
    api_key = args[1]
    model_name = args[2]

    if use_cli:
        result = test_model_cli(api_url, api_key, model_name)
    else:
        result = test_model_direct(api_url, api_key, model_name)

    # 输出JSON格式的结果
    print(json.dumps(result))

if __name__ == "__main__":
    main()
