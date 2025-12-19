# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

交互式API模型测试工具，用于查询和测试各种AI模型（Claude、Gemini、GPT等）的可用性。

## Architecture

- **test_api.sh** - 主入口，处理用户交互、模型列表获取、选择解析、结果汇总
- **test_model.py** - API调用执行器，通过shell脚本调用，返回JSON格式结果

流程：Shell脚本获取模型列表 → 用户交互选择 → 循环调用Python脚本测试 → 汇总结果

### API Endpoints
- `GET /models` - 获取模型列表（curl调用，Bearer认证：`Authorization: Bearer <key>`）
- `POST /messages` - 测试模型（Python调用，Anthropic认证：`x-api-key: <key>`）

### API Request Format (test_model.py)
使用Anthropic原生Messages API格式：
- 认证头: `x-api-key` (非Bearer)
- 版本头: `anthropic-version: 2023-06-01`
- 响应格式: `{"content": [{"text": "..."}], ...}`

### JSON Output Format (test_model.py)
- 成功: `{"success": true, "content": "..."}`
- 失败: `{"success": false, "error": "..."}`

### Model Grouping
模型按前缀分组显示：`claude-*` → Anthropic, `gemini-*` → Google, `gpt-*` → OpenAI

### Selection Syntax
- 单个: `1` | 多个: `1,3,5` | 范围: `1-5` | 混合: `1,3-5,7` | 全部: `all` | 退出: `q`

## Commands

```bash
# 运行测试工具（直接API调用）
./test_api.sh <API_URL> <API_KEY>

# 使用Claude Code CLI模式（绕过API限制）
./test_api.sh --use-cli <API_URL> <API_KEY>

# 直接测试单个模型
python3 test_model.py <API_URL> <API_KEY> <MODEL_NAME>
python3 test_model.py --use-cli <API_URL> <API_KEY> <MODEL_NAME>

# 设置执行权限
chmod +x test_api.sh test_model.py
```

## Key Technical Details

- Shell脚本兼容bash 3.2+（macOS默认），使用`while read`代替`mapfile`
- Python脚本仅使用标准库（urllib.request, subprocess），无第三方依赖
- 直接模式：API调用使用User-Agent: `Claude-Code-CLI/1.0`，超时30秒
- CLI模式：通过环境变量`ANTHROPIC_BASE_URL`和`ANTHROPIC_AUTH_TOKEN`调用claude命令，超时120秒
- 请求间隔0.5秒

## Dependencies

- bash 3.2+
- python3
- curl（获取模型列表）
- jq（解析JSON结果，必需）
