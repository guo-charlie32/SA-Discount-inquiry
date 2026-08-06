---
name: cloud-product-pricing
description: >-
  百度云汽车团队云产品报价台查询助手。自动登录报价台网站，提取全部云产品价格、折扣信息，
  支持自然语言搜索产品名称、规格、刊例价、折扣、成交价等。当用户提到"查产品价格"、"云产品报价"、
  "BCC多少钱"、"GPU价格"、"折扣信息"、"百度云报价台"、"产品刊例价"等与云产品价格查询相关的需求时，
  必须使用此 skill。即使用户没有明确提到"报价台"，只要涉及查询百度智能云产品的价格、折扣、规格等信息，
  都应触发此 skill。
---

# Cloud Product Pricing Skill

从百度云汽车团队云产品报价台（appmiaoda.com）查询产品价格和折扣信息。

## 网站信息

- **登录页**: `https://app-d119wkbihkhv.appmiaoda.com/login`
- **GPU选型页**: `https://app-d119wkbihkhv.appmiaoda.com/`（31款GPU产品规格参数）
- **云产品报价页**: `https://app-d119wkbihkhv.appmiaoda.com/cloud`（270条云产品价格折扣信息）
- **报价汇总页**: `https://app-d119wkbihkhv.appmiaoda.com/quote`

## 默认凭据

- 用户名: `sa`
- 密码: `sa12345`
- 对应邮箱: `sa@miaoda.com`

用户可以在查询时覆盖这些默认凭据，只需提供新的用户名和密码即可。

## 工作流程

### 第一步：检查缓存

先检查本地缓存文件是否存在且未过期（1小时内有效）：

```bash
CACHE_FILE="/tmp/cloud-pricing-cache.json"
if [ -f "$CACHE_FILE" ]; then
  CACHE_AGE=$(( $(date +%s) - $(stat -c %Y "$CACHE_FILE" 2>/dev/null || stat -f %m "$CACHE_FILE" 2>/dev/null) ))
  if [ "$CACHE_AGE" -lt 3600 ]; then
    echo "CACHE_VALID"
  else
    echo "CACHE_EXPIRED"
  fi
else
  echo "CACHE_MISSING"
fi
```

- 如果缓存有效，直接跳到第三步使用缓存数据
- 如果缓存过期或不存在，继续第二步

### 第二步：登录并提取数据

使用 `dumate-browser-cli` 进行浏览器自动化：

1. **初始化浏览器**:
   ```bash
   dumate-browser-cli init
   ```

2. **打开登录页**:
   ```bash
   dumate-browser-cli open "https://app-d119wkbihkhv.appmiaoda.com/login"
   ```

3. **获取页面快照，找到输入框和按钮的 ref**:
   ```bash
   dumate-browser-cli snap
   ```
   登录页面结构：
   - 账号输入框：`textbox "账号"`（placeholder: "输入账号"）
   - 密码输入框：`textbox "密码"`（placeholder: "输入密码"）
   - 登录按钮：`button "进入"`

4. **填入凭据并登录**:
   ```bash
   dumate-browser-cli fill <账号ref> "sa"
   dumate-browser-cli fill <密码ref> "sa12345"
   dumate-browser-cli click <进入按钮ref>
   ```
   登录成功后 URL 会从 `/login` 跳转到 `/`

5. **导航到云产品报价页**:
   ```bash
   dumate-browser-cli open "https://app-d119wkbihkhv.appmiaoda.com/cloud"
   ```

6. **等待页面加载完成后提取数据**:
   ```bash
   dumate-browser-cli sleep 2
   ```

7. **提取全部产品数据**（执行提取脚本）:
   ```bash
   dumate-browser-cli eval "async () => {
     const buttons = document.querySelectorAll('button');
     const joinBtns = Array.from(buttons).filter(b => b.innerText.includes('加入报价'));
     const products = [];
     for (const btn of joinBtns) {
       const card = btn.parentElement.parentElement;
       const text = card.innerText;
       const lines = text.split('\n').map(l => l.trim()).filter(l => l);
       const p = {};
       p.name = lines[0];
       p.spec = lines[1];
       for (let j = 0; j < lines.length; j++) {
         if (lines[j] === '刊例价' && j + 1 < lines.length) p.listPrice = lines[j + 1];
         if (lines[j] === '最低折扣' && j + 1 < lines.length) p.minDiscount = lines[j + 1];
         if (lines[j] === '预估总价' && j + 1 < lines.length) p.totalPrice = lines[j + 1];
       }
       const inputs = card.querySelectorAll('input');
       const vals = Array.from(inputs).map(i => i.value);
       if (vals.length >= 4) {
         p.discount = vals[0];
         p.dealPrice = vals[1];
         p.quantity = vals[2];
         p.period = vals[3];
       }
       products.push(p);
     }
     return JSON.stringify(products);
   }"
   ```

8. **保存数据到缓存文件**:
   将提取的 JSON 数据保存到 `/tmp/cloud-pricing-cache.json`

9. **关闭浏览器**:
   ```bash
   dumate-browser-cli close
   ```

### 第三步：查询数据

读取缓存文件后，根据用户的自然语言查询进行搜索。支持以下查询维度：

- **按产品名称搜索**: 如"BCC"、"对等连接"、"RabbitMQ"等
- **按规格搜索**: 如"内存型m4"、"12C96G"等
- **按价格搜索**: 如"1000元以下的"、"最便宜的"等
- **按折扣搜索**: 如"30%折扣的"、"最低折扣"等
- **按分类搜索**: 如"计算类"、"存储类"、"网络类"等（分类对应页面tab：计算/存储/网络/数据库/云原生/安全）

搜索时使用模糊匹配，不区分大小写。将用户关键词与产品的 `name` 和 `spec` 字段进行匹配。

### 第四步：返回结果

**找到匹配产品时**，以表格形式展示：

| 产品名称 | 规格 | 刊例价 | 最低折扣 | 当前折扣 | 成交价 | 预估总价 |
|---------|------|--------|---------|---------|--------|---------|
| BCC | 内存型m4 12C96G | 1,741.2 | 30% | 50% | 870.6 | ¥10,447.2 |

如果结果较多（超过20条），只展示前20条并告知用户总数，建议用户缩小搜索范围。

**未找到匹配产品时**，明确告知：
> 未找到匹配"<用户查询词>"的产品。请尝试以下方式：
> - 使用更简短的关键词（如"BCC"、"m4"）
> - 查看产品分类：计算、存储、网络、数据库、云原生、安全
> - 当前系统共有 270 条产品记录

## GPU 选型数据

如果用户询问的是 GPU 产品（如"A100"、"H100"、"4090"等），需要导航到 GPU 选型页面 `/` 而非 `/cloud`。

GPU 产品卡片包含以下字段：
- 型号简称（如"A100"、"H100 SXM"）
- 全称（如"NVIDIA A100 Tensor Core GPU"）
- 进口/国产标签
- 芯片架构（如"Ampere"、"Hopper"、"Blackwell"）
- 制程（如"4nm"、"7nm"）
- 算力参数（FP64/FP16/BF16/FP32/TF32/INT8/FP8/FP4/RT Core）
- 硬件规格（显存、显存带宽、SRAM、尺寸、PCIE）
- 通信能力（卡间互连方式、NVLink通信、C2C通信）
- 功耗（单卡、整机）

GPU 数据提取方式与云产品类似，但卡片结构不同。使用以下脚本：

```bash
dumate-browser-cli eval "async () => {
  const cards = document.querySelectorAll('[class*=\"card\"], [class*=\"product\"]');
  const gpus = [];
  // 遍历查找包含芯片/算力关键词的卡片
  for (const card of cards) {
    const text = card.innerText || '';
    if (!text.includes('芯片') || !text.includes('算力')) continue;
    const lines = text.split('\n').map(l => l.trim()).filter(l => l);
    const gpu = {};
    gpu.shortName = lines[0];
    gpu.fullName = lines[1];
    gpu.category = lines[2];
    // 提取所有键值对
    for (let i = 0; i < lines.length; i++) {
      if (lines[i+1] && !lines[i].includes(':') && lines[i].length < 30) {
        gpu[lines[i]] = lines[i+1] || '-';
      }
    }
    gpus.push(gpu);
  }
  return JSON.stringify(gpus);
}"
```

## 重要注意事项

1. **浏览器初始化**: 每次会话首次使用 `dumate-browser-cli` 时必须先执行 `--version` 检查，再执行 `init`。`init` 命令需要设置 `timeout=1900000`。

2. **ref 时效性**: 页面快照中的 ref 编号在页面变化后会失效。每次导航或交互后都必须重新 `snap` 获取新的 ref。

3. **状态变更后观察**: 执行可能导致页面变化的操作（如点击、填表）后，必须先 `snap` 确认页面状态再继续下一步。

4. **数据缓存**: 提取的数据缓存在 `/tmp/cloud-pricing-cache.json`，有效期1小时。避免频繁登录网站。

5. **分页处理**: 云产品报价页显示"共 270 条"，如果页面有分页或滚动加载，需要滚动页面或翻页以加载全部数据。使用 `dumate-browser-cli mousewheel 0 5000` 滚动后重新提取。

6. **错误处理**:
   - 如果登录失败（用户名/密码错误），告知用户并提供正确凭据格式
   - 如果页面加载超时，重试一次后告知用户
   - 如果提取数据为空，检查页面是否正确加载
   - 如果浏览器不可用，告知用户浏览器环境异常

7. **凭据安全**: 不要将密码写入任何持久化文件。缓存文件只存储产品数据，不存储凭据信息。

## 使用示例

用户可能说：
- "查一下BCC内存型m4的价格"
- "有哪些30%折扣的产品"
- "A100 GPU的规格参数"
- "帮我看看对等连接的报价"
- "最便宜的云服务器是哪个"
- "存储类产品有哪些"
- "BCC m5系列的价格表"
- "帮我查一下百度云报价台上RabbitMQ的价格"
