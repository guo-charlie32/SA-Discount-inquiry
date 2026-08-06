#!/usr/bin/env python3
"""
extract_products.py
从云产品报价页面提取产品数据的辅助脚本。

该脚本接收一段从浏览器 eval 提取的 JSON 字符串，
将其解析并规范化为统一格式的产品列表。

用法:
    # 从 stdin 读取
    echo '{"products": [...]}' | python3 extract_products.py

    # 从文件读取
    python3 extract_products.py /tmp/raw-products.json

    # 从参数读取
    python3 extract_products.py '{"products": [...]}'

输出:
    规范化后的 JSON 产品列表，每条包含:
    {
      "name": "BCC",
      "spec": "内存型m4 12C96G",
      "listPrice": "1,741.2",
      "minDiscount": "30%",
      "discount": "50%",
      "dealPrice": "870.6",
      "quantity": "1",
      "period": "1",
      "totalPrice": "¥10,447.2"
    }
"""

import json
import sys


def normalize_product(raw: dict) -> dict:
    """将一条原始产品数据规范化为统一格式。"""
    return {
        "name": raw.get("name", "-"),
        "spec": raw.get("spec", "-"),
        "listPrice": raw.get("listPrice", "-"),
        "minDiscount": raw.get("minDiscount", "-"),
        "discount": raw.get("discount", "-"),
        "dealPrice": raw.get("dealPrice", "-"),
        "quantity": raw.get("quantity", "-"),
        "period": raw.get("period", "-"),
        "totalPrice": raw.get("totalPrice", "-"),
    }


def extract(data):
    """从各种可能的 JSON 结构中提取产品列表。"""
    if isinstance(data, dict):
        if "products" in data:
            return data["products"]
        elif "data" in data:
            return data["data"]
        else:
            return [data]
    elif isinstance(data, list):
        return data
    else:
        return []


def main():
    # 确定输入来源
    if len(sys.argv) > 1:
        # 文件路径或 JSON 字符串
        arg = sys.argv[1]
        if arg.startswith("{") or arg.startswith("["):
            data = json.loads(arg)
        else:
            with open(arg, "r", encoding="utf-8") as f:
                data = json.load(f)
    else:
        # 从 stdin 读取
        raw = sys.stdin.read().strip()
        if raw:
            data = json.loads(raw)
        else:
            print("ERROR: No input provided.", file=sys.stderr)
            sys.exit(1)

    products = extract(data)
    normalized = [normalize_product(p) for p in products]

    # 输出规范化 JSON
    print(json.dumps(normalized, ensure_ascii=False, indent=2))

    # 输出统计到 stderr
    print(f"\n--- Extracted {len(normalized)} products ---", file=sys.stderr)


if __name__ == "__main__":
    main()
