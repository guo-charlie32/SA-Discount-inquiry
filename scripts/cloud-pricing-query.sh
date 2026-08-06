#!/bin/bash
# cloud-pricing-query.sh
# 从缓存文件中查询云产品价格信息
# 支持多关键词 AND 模糊匹配，通过环境变量传参避免转义问题
#
# 用法:
#   QUERY_KEYWORDS="BCC m4" bash cloud-pricing-query.sh
#   QUERY_KEYWORDS="GPU A100" bash cloud-pricing-query.sh
#
# 环境变量:
#   QUERY_KEYWORDS  - 搜索关键词（空格分隔，多关键词 AND 匹配）
#   CACHE_FILE      - 缓存文件路径（默认 /tmp/cloud-pricing-cache.json）

set -euo pipefail

CACHE_FILE="${CACHE_FILE:-/tmp/cloud-pricing-cache.json}"

if [ -z "${QUERY_KEYWORDS:-}" ]; then
  echo "ERROR: QUERY_KEYWORDS environment variable is required"
  echo "Usage: QUERY_KEYWORDS=\"BCC m4\" bash $0"
  exit 1
fi

if [ ! -f "$CACHE_FILE" ]; then
  echo "ERROR: Cache file not found at $CACHE_FILE"
  echo "Please run the skill workflow first to extract product data."
  exit 1
fi

# 使用 Python 进行 JSON 解析和模糊搜索
python3 - "$CACHE_FILE" "$QUERY_KEYWORDS" << 'PYTHON_EOF'
import json
import sys
import os

cache_file = sys.argv[1]
query_keywords = sys.argv[2]

# 读取缓存数据
with open(cache_file, 'r', encoding='utf-8') as f:
    data = json.load(f)

# 支持缓存格式：直接列表 或 {"products": [...]} 或 {"data": [...]}
if isinstance(data, dict):
    if 'products' in data:
        products = data['products']
    elif 'data' in data:
        products = data['data']
    else:
        products = [data]
elif isinstance(data, list):
    products = data
else:
    products = []

if not products:
    print("ERROR: No product data found in cache file.")
    sys.exit(1)

# 将查询关键词拆分为多个关键词（空格分隔）
keywords = [k.lower().strip() for k in query_keywords.split() if k.strip()]

if not keywords:
    print("ERROR: No valid keywords provided.")
    sys.exit(1)

# 对每个产品进行多关键词 AND 模糊匹配
matched = []
for p in products:
    name = str(p.get('name', '')).lower()
    spec = str(p.get('spec', '')).lower()
    # 合并所有字段为搜索文本
    all_text = name + ' ' + spec
    # 所有关键词都必须匹配（AND 逻辑）
    if all(kw in all_text for kw in keywords):
        matched.append(p)

# 输出结果
if matched:
    print(f"找到 {len(matched)} 条匹配产品：\n")
    for p in matched:
        name = p.get('name', '-')
        spec = p.get('spec', '-')
        list_price = p.get('listPrice', '-')
        min_discount = p.get('minDiscount', '-')
        discount = p.get('discount', '-')
        deal_price = p.get('dealPrice', '-')
        total_price = p.get('totalPrice', '-')
        quantity = p.get('quantity', '-')
        period = p.get('period', '-')
        print(f"  产品: {name}")
        print(f"  规格: {spec}")
        print(f"  刊例价: {list_price}")
        print(f"  最低折扣: {min_discount}")
        print(f"  当前折扣: {discount}")
        print(f"  成交价: {deal_price}")
        print(f"  数量: {quantity}")
        print(f"  购买时长: {period}")
        print(f"  预估总价: {total_price}")
        print()
else:
    total = len(products)
    print(f'未找到匹配 "{query_keywords}" 的产品。')
    print(f'请尝试以下方式：')
    print(f'  - 使用更简短的关键词（如 "BCC"、"m4"）')
    print(f'  - 查看产品分类：计算、存储、网络、数据库、云原生、安全')
    print(f'  - 当前系统共有 {total} 条产品记录')
PYTHON_EOF
