#!/bin/bash

# 颜色输出
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 默认不使用CLI模式
USE_CLI=false

# 显示使用说明
usage() {
    echo -e "${BLUE}用法:${NC}"
    echo "  $0 [--use-cli] <API_URL> <API_KEY>"
    echo ""
    echo -e "${BLUE}参数:${NC}"
    echo "  --use-cli - 使用Claude Code CLI进行测试（绕过API限制）"
    echo "  API_URL   - API的基础URL (例如: https://api.example.com/v1)"
    echo "  API_KEY   - API密钥"
    echo ""
    echo -e "${BLUE}示例:${NC}"
    echo "  $0 https://api.example.com/v1 sk_xxx..."
    echo "  $0 --use-cli https://api.example.com/v1 sk_xxx..."
    echo ""
    exit 1
}

# 解析参数
POSITIONAL_ARGS=()
while [[ $# -gt 0 ]]; do
    case $1 in
        --use-cli)
            USE_CLI=true
            shift
            ;;
        -h|--help)
            usage
            ;;
        *)
            POSITIONAL_ARGS+=("$1")
            shift
            ;;
    esac
done

# 检查位置参数数量
if [ ${#POSITIONAL_ARGS[@]} -ne 2 ]; then
    echo -e "${RED}错误: 需要2个参数 (API_URL 和 API_KEY)${NC}\n"
    usage
fi

# API配置（从命令行参数获取）
API_URL="${POSITIONAL_ARGS[0]}"
API_KEY="${POSITIONAL_ARGS[1]}"

# 验证URL格式
if [[ ! "$API_URL" =~ ^https?:// ]]; then
    echo -e "${RED}错误: API_URL 必须以 http:// 或 https:// 开头${NC}"
    exit 1
fi

# 验证API_KEY不为空
if [ -z "$API_KEY" ]; then
    echo -e "${RED}错误: API_KEY 不能为空${NC}"
    exit 1
fi

echo -e "${YELLOW}=== API 模型查询与测试工具 ===${NC}\n"

if [ "$USE_CLI" = true ]; then
    echo -e "${BLUE}模式: Claude Code CLI (绕过API限制)${NC}\n"
    # 检查claude命令是否可用
    if ! command -v claude &> /dev/null; then
        echo -e "${RED}错误: 未找到 claude 命令，请先安装 Claude Code CLI${NC}"
        exit 1
    fi
else
    echo -e "${BLUE}模式: 直接API调用${NC}\n"
fi

# 解析选择输入的函数
parse_selection() {
    local input="$1"
    local max="$2"
    local -a selected=()

    # 将输入按逗号分割
    IFS=',' read -ra PARTS <<< "$input"

    for part in "${PARTS[@]}"; do
        # 去除空格
        part=$(echo "$part" | xargs)

        # 检查是否为范围 (如 1-5)
        if [[ "$part" =~ ^([0-9]+)-([0-9]+)$ ]]; then
            start="${BASH_REMATCH[1]}"
            end="${BASH_REMATCH[2]}"

            if [ "$start" -gt "$max" ] || [ "$end" -gt "$max" ] || [ "$start" -lt 1 ] || [ "$end" -lt 1 ]; then
                echo ""
                return 1
            fi

            for ((i=start; i<=end; i++)); do
                selected+=("$i")
            done
        # 检查是否为单个数字
        elif [[ "$part" =~ ^[0-9]+$ ]]; then
            if [ "$part" -gt "$max" ] || [ "$part" -lt 1 ]; then
                echo ""
                return 1
            fi
            selected+=("$part")
        else
            echo ""
            return 1
        fi
    done

    # 去重并排序
    printf '%s\n' "${selected[@]}" | sort -nu | tr '\n' ' '
    return 0
}

# 测试单个模型的函数（使用Python脚本）
test_model() {
    local model_name="$1"
    local model_index="$2"
    local total="$3"

    echo -e "${YELLOW}[${model_index}/${total}] 测试模型: ${model_name}${NC}"

    # 获取脚本所在目录
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    PYTHON_SCRIPT="$SCRIPT_DIR/test_model.py"

    # 检查Python脚本是否存在
    if [ ! -f "$PYTHON_SCRIPT" ]; then
        echo -e "${RED}  ✗ 错误: 找不到 test_model.py${NC}"
        return 1
    fi

    # 检查Python3是否可用
    if ! command -v python3 &> /dev/null; then
        echo -e "${RED}  ✗ 错误: 需要安装 python3${NC}"
        return 1
    fi

    # 调用Python脚本进行测试
    if [ "$USE_CLI" = true ]; then
        RESULT=$(python3 "$PYTHON_SCRIPT" --use-cli "$API_URL" "$API_KEY" "$model_name" 2>&1)
    else
        RESULT=$(python3 "$PYTHON_SCRIPT" "$API_URL" "$API_KEY" "$model_name" 2>&1)
    fi

    # 解析JSON结果
    SUCCESS=$(echo "$RESULT" | jq -r '.success' 2>/dev/null)

    if [ "$SUCCESS" = "true" ]; then
        CONTENT=$(echo "$RESULT" | jq -r '.content' 2>/dev/null)
        echo -e "${GREEN}  ✓ 成功${NC} - 回复: $CONTENT"
        return 0
    else
        ERROR=$(echo "$RESULT" | jq -r '.error' 2>/dev/null)
        if [ -n "$ERROR" ] && [ "$ERROR" != "null" ]; then
            echo -e "${RED}  ✗ 失败${NC} - 错误: $ERROR"
        else
            echo -e "${RED}  ✗ 失败${NC} - $RESULT"
        fi
        return 1
    fi
}

# 1. 查询可用模型列表
echo -e "${GREEN}[1] 查询可用模型列表...${NC}"
echo "API URL: $API_URL/models"
echo ""

MODELS_RESPONSE=$(curl -s -X GET "$API_URL/models" \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json")

# 检查请求是否成功
if [ $? -ne 0 ]; then
    echo -e "${RED}获取模型列表失败${NC}"
    exit 1
fi

# 提取模型ID列表
MODEL_IDS=$(echo "$MODELS_RESPONSE" | jq -r '.data[]?.id // .models[]?.id // empty' 2>/dev/null)

if [ -z "$MODEL_IDS" ]; then
    echo -e "${RED}没有找到可用模型${NC}"
    exit 1
fi

# 将模型ID存储到数组（兼容bash 3.2+）
MODEL_ARRAY=()
while IFS= read -r line; do
    MODEL_ARRAY+=("$line")
done <<< "$MODEL_IDS"
TOTAL_MODELS=${#MODEL_ARRAY[@]}

echo -e "${GREEN}找到 ${TOTAL_MODELS} 个模型:${NC}\n"

# 显示模型列表（带序号和分组）
current_provider=""
for i in "${!MODEL_ARRAY[@]}"; do
    model="${MODEL_ARRAY[$i]}"
    index=$((i + 1))

    # 根据模型名称判断提供商
    if [[ "$model" == claude-* ]]; then
        provider="Anthropic Claude"
    elif [[ "$model" == gemini-* ]]; then
        provider="Google Gemini"
    elif [[ "$model" == gpt-* ]]; then
        provider="OpenAI GPT"
    else
        provider="Other"
    fi

    # 如果提供商改变，显示分组标题
    if [ "$provider" != "$current_provider" ]; then
        [ -n "$current_provider" ] && echo ""
        echo -e "${BLUE}--- $provider ---${NC}"
        current_provider="$provider"
    fi

    printf "%3d) %s\n" "$index" "$model"
done

echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${YELLOW}请选择要测试的模型 (支持多种格式):${NC}"
echo -e "  ${GREEN}单个模型${NC}:   1"
echo -e "  ${GREEN}多个模型${NC}:   1,3,5"
echo -e "  ${GREEN}范围选择${NC}:   1-5"
echo -e "  ${GREEN}混合选择${NC}:   1,3-5,7,10-12"
echo -e "  ${GREEN}测试全部${NC}:   all"
echo -e "  ${GREEN}退出${NC}:       q 或 quit"
echo -e "${BLUE}========================================${NC}"

# 2. 等待用户选择
while true; do
    echo ""
    read -p "请输入你的选择: " user_input

    # 处理退出命令
    if [[ "$user_input" == "q" ]] || [[ "$user_input" == "quit" ]]; then
        echo -e "${YELLOW}已退出${NC}"
        exit 0
    fi

    # 处理全选
    if [[ "$user_input" == "all" ]]; then
        SELECTED_INDICES=$(seq 1 $TOTAL_MODELS | tr '\n' ' ')
        break
    fi

    # 解析选择
    SELECTED_INDICES=$(parse_selection "$user_input" "$TOTAL_MODELS")

    if [ $? -eq 0 ] && [ -n "$SELECTED_INDICES" ]; then
        # 显示选择的模型
        echo -e "\n${GREEN}你选择了以下模型:${NC}"
        for idx in $SELECTED_INDICES; do
            model="${MODEL_ARRAY[$((idx-1))]}"
            echo "  [$idx] $model"
        done

        # 确认
        read -p $'\n'"确认开始测试? (y/n): " confirm
        if [[ "$confirm" == "y" ]] || [[ "$confirm" == "Y" ]] || [[ "$confirm" == "yes" ]]; then
            break
        fi
    else
        echo -e "${RED}无效的选择，请重新输入${NC}"
    fi
done

# 3. 测试选中的模型
echo ""
echo -e "${YELLOW}=== 开始测试 ===${NC}\n"

# 统计变量
SELECTED_COUNT=$(echo "$SELECTED_INDICES" | wc -w | tr -d ' ')
SUCCESS_COUNT=0
FAIL_COUNT=0
CURRENT=0

# 存储结果
declare -a SUCCESS_MODELS
declare -a FAILED_MODELS

for idx in $SELECTED_INDICES; do
    CURRENT=$((CURRENT + 1))
    model="${MODEL_ARRAY[$((idx-1))]}"

    if test_model "$model" "$CURRENT" "$SELECTED_COUNT"; then
        SUCCESS_COUNT=$((SUCCESS_COUNT + 1))
        SUCCESS_MODELS+=("$model")
    else
        FAIL_COUNT=$((FAIL_COUNT + 1))
        FAILED_MODELS+=("$model")
    fi
    echo ""

    # 添加短暂延迟避免请求过快
    sleep 0.5
done

# 4. 显示测试总结
echo -e "${YELLOW}=== 测试总结 ===${NC}"
echo -e "测试模型数: $SELECTED_COUNT"
echo -e "${GREEN}成功: $SUCCESS_COUNT${NC}"
echo -e "${RED}失败: $FAIL_COUNT${NC}"
echo ""

if [ ${#SUCCESS_MODELS[@]} -gt 0 ]; then
    echo -e "${GREEN}✓ 可用模型:${NC}"
    for model in "${SUCCESS_MODELS[@]}"; do
        echo "  - $model"
    done
    echo ""
fi

if [ ${#FAILED_MODELS[@]} -gt 0 ]; then
    echo -e "${RED}✗ 不可用模型:${NC}"
    for model in "${FAILED_MODELS[@]}"; do
        echo "  - $model"
    done
    echo ""
fi

echo -e "${YELLOW}=== 测试完成 ===${NC}"
