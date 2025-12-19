# API 模型测试脚本

交互式测试API提供的模型是否可用的Shell脚本，使用Python进行API调用以获得更好的兼容性。

## 功能特性

- ✅ 查询API提供的所有模型列表
- ✅ **交互式选择**要测试的模型（单选/多选）
- ✅ 按提供商分组显示模型（Claude、Gemini、GPT等）
- ✅ 灵活的选择语法（范围、逗号、混合）
- ✅ **使用Python进行API调用**（更可靠，更好的错误处理）
- ✅ 彩色输出，易于阅读
- ✅ 详细的错误报告
- ✅ 测试结果统计和汇总

## 文件说明

- **`test_api.sh`** - 主脚本（Shell）
  - 处理用户交互和模型选择
  - 显示分组的模型列表
  - 调用Python脚本进行测试
  - 汇总测试结果

- **`test_model.py`** - Python测试脚本
  - 执行实际的API调用
  - 处理HTTP请求和响应
  - 返回JSON格式的测试结果
  - 包含 User-Agent 头以支持特定API限制

## 依赖��求

- `bash` - Shell脚本解释器（3.2+，兼容macOS）
- `python3` - Python 3.x（用于API调用）
- `curl` - HTTP请求工具（用于获取模型列表）
- `jq` - JSON处理工具（可选，用于格式化输出）

### 安装依赖

**macOS:**
```bash
# Python3 通常已预装
# 安装 jq (可选)
brew install jq
```

**Ubuntu/Debian:**
```bash
sudo apt install python3 curl jq
```

**CentOS/RHEL:**
```bash
sudo yum install python3 curl jq
```

## 使用方法

### 基本用法

```bash
./test_api.sh <API_URL> <API_KEY>
```

### 参数说明

- `API_URL`: API的基础URL（必须包含 http:// 或 https://）
- `API_KEY`: API密钥

### 使用示例

```bash
# 启动交互式测试
./test_api.sh "https://api.example.com/v1" "your-api-key"

# 查看帮助
./test_api.sh
```

## 交互式选择

### 选择语法

| 输入格式 | 说明 | 示例 |
|---------|------|------|
| `1` | 单个模型 | 测试第1个模型 |
| `1,3,5` | 多个模型（逗号分隔） | 测试第1、3、5个模型 |
| `1-5` | 范围选择 | 测试第1到第5个模型 |
| `1,3-5,7` | 混合选择 | 组合使用逗号和范围 |
| `all` | 全部测试 | 测试所有模型 |
| `q` 或 `quit` | 退出 | 退出脚本 |

### 选择示例

```
找到 20 个模型:

--- Anthropic Claude ---
  1) claude-3-5-haiku-20241022
  2) claude-3-5-sonnet-20241022
  ...

--- Google Gemini ---
 12) gemini-2.5-flash
 13) gemini-2.5-pro
 ...

请输入你的选择: 1,3-5

你选择了以下模型:
  [1] claude-3-5-haiku-20241022
  [3] claude-3-7-sonnet-20250219
  [4] claude-3-haiku-20240307
  [5] claude-3-opus-20240229

确认开始测试? (y/n): y

=== 开始测试 ===

[1/4] 测试模型: claude-3-5-haiku-20241022
  ✓ 成功 - 回复: Hello

[2/4] 测试模型: claude-3-7-sonnet-20250219
  ✗ 失败 - 错误: Account not found

...

=== 测试总结 ===
测试模型数: 4
成功: 1
失败: 3
```

## 技术细节

### 为什么使用Python？

- 更好的HTTP请求处理
- 更可靠的JSON解析
- 更详细的错误信息
- 支持设置自定义User-Agent头
- 更容易处理超时和网络错误

### 兼容性

- Shell脚本兼容 bash 3.2+（包括macOS默认bash）
- Python脚本使用标准库，无需额外依赖
- 使用 `while read` 循环代替 `mapfile`以支持旧版bash

## 注意事项

- 每个请求之间有0.5秒延迟，避免请求过快
- 确保API密钥有足够的权限和配额
- Python脚本设置30秒超时

## License

MIT
