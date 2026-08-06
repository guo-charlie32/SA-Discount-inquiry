# Cloud Product Pricing Skill

百度云汽车团队云产品报价台查询助手。自动登录报价台网站，提取全部云产品价格、折扣信息，支持自然语言搜索产品名称、规格、刊例价、折扣、成交价等。

## 功能

- 自动登录 `appmiaoda.com` 报价台（默认 sa/sa12345，可覆盖）
- 从云产品报价页 `/cloud` 提取全部 270 条产品数据
- 支持 GPU 选型页 `/` 的规格参数查询（31 款 GPU）
- 自然语言模糊搜索，按产品名、规格、价格、折扣等维度查询
- 未找到匹配产品时给出明确提示和搜索建议
- 1 小时数据缓存，避免频繁登录

## 文件结构

```
cloud-product-pricing/
├── SKILL.md                        # 技能定义文档
├── README.md                       # 说明文档
└── scripts/
    ├── cloud-pricing-query.sh      # 查询脚本（多关键词 AND 模糊匹配）
    └── extract_products.py         # 数据提取辅助脚本
```

## 使用方式

安装到 DuMate 的 skill 目录后，直接在对话中用自然语言提问即可触发：

- "查一下 BCC 内存型 m4 的价格"
- "有哪些 30% 折扣的产品"
- "A100 GPU 的规格参数"
- "帮我看看对等连接的报价"
- "最便宜的云服务器是哪个"
- "存储类产品有哪些"

## 数据来源

- **登录页**: `https://app-d119wkbihkhv.appmiaoda.com/login`
- **GPU 选型页**: `https://app-d119wkbihkhv.appmiaoda.com/`
- **云产品报价页**: `https://app-d119wkbihkhv.appmiaoda.com/cloud`
- **报价汇总页**: `https://app-d119wkbihkhv.appmiaoda.com/quote`
