---
name: cloud-product-pricing
description: >-
  百度云汽车团队云产品报价台查询与管理助手。支持：(1) 查询——自动登录报价台网站，提取全部云产品价格、折扣信息，
  支持自然语言搜索产品名称、规格、刊例价、折扣、成交价等；(2) 管理——管理员登录后台对 GPU 产品、云产品、折扣
  进行增删改操作。当用户提到"查产品价格"、"云产品报价"、"BCC多少钱"、"GPU价格"、"折扣信息"、"百度云报价台"、
  "产品刊例价"等查询需求，或"修改折扣"、"新增产品"、"添加GPU"、"删除产品"、"更新价格"、"批量设置折扣"、
  "编辑GPU规格"等管理需求时，必须使用此 skill。
---

# Cloud Product Pricing Skill

从百度云汽车团队云产品报价台（appmiaoda.com）查询产品价格和折扣信息，并对 GPU 产品、云产品、折扣进行管理操作。

## 网站信息

- **登录页**: `https://app-d119wkbihkhv.appmiaoda.com/login`
- **GPU选型页**: `https://app-d119wkbihkhv.appmiaoda.com/`（31款GPU产品规格参数）
- **云产品报价页**: `https://app-d119wkbihkhv.appmiaoda.com/cloud`（270条云产品价格折扣信息）
- **报价汇总页**: `https://app-d119wkbihkhv.appmiaoda.com/quote`
- **管理后台**: `https://app-d119wkbihkhv.appmiaoda.com/admin`（需admin权限，不能直接URL访问，须从 `/cloud` 页面点击"管理后台"链接进入）

## 凭据

### 普通用户（查询用）

- 用户名: `sa`
- 密码: `sa12345`
- 对应邮箱: `sa@miaoda.com`

### 管理员（管理操作用）

- 用户名: `admin`
- 密码: `admin123`

用户可以在查询时覆盖这些默认凭据，只需提供新的用户名和密码即可。管理操作必须使用 admin 账户登录。

---

# 第一部分：查询工作流

## 第一步：检查缓存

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

## 第二步：登录并提取数据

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

## 第三步：查询数据

读取缓存文件后，根据用户的自然语言查询进行搜索。支持以下查询维度：

- **按产品名称搜索**: 如"BCC"、"对等连接"、"RabbitMQ"等
- **按规格搜索**: 如"内存型m4"、"12C96G"等
- **按价格搜索**: 如"1000元以下的"、"最便宜的"等
- **按折扣搜索**: 如"30%折扣的"、"最低折扣"等
- **按分类搜索**: 如"计算类"、"存储类"、"网络类"等（分类对应页面tab：计算/存储/网络/数据库/云原生/安全）

搜索时使用模糊匹配，不区分大小写。将用户关键词与产品的 `name` 和 `spec` 字段进行匹配。

## 第四步：返回结果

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

---

# 第二部分：管理工作流

## 管理后台结构

管理后台位于 `/admin`，包含 5 个 tab：

| Tab 名称 | 功能说明 | 增删改支持 |
|---------|---------|-----------|
| GPU产品 | 管理 GPU 产品条目（31款） | 新增/编辑/删除 |
| 云产品 | 管理云产品条目（270条） | 新增/编辑/删除 |
| 分类管理 | 管理产品分类（计算/存储/网络/数据库/云原生/安全） | 新增/编辑/删除 |
| 折扣管理 | 管理最低折扣 | 新增/编辑/删除/批量设置 |
| 用户权限 | 管理用户账号（仅超管可操作） | 提升管理员/撤销管理员 |

### 进入管理后台的正确方式

**不能直接通过 URL 访问 `/admin`**，会被重定向回首页。必须：

1. 登录后导航到 `/cloud` 页面
2. 通过 JS 点击页面上的"管理后台"链接：
   ```bash
   dumate-browser-cli eval "async () => {
     const links = document.querySelectorAll('a');
     const adminLink = Array.from(links).find(a => a.textContent.includes('管理后台'));
     if (adminLink) { adminLink.click(); return 'clicked'; }
     return 'not_found';
   }"
   ```
3. 等待页面跳转到 `/admin`

### 管理后台通用登录流程

所有管理操作的第一步：

```bash
# 1. 初始化浏览器
dumate-browser-cli init

# 2. 打开登录页
dumate-browser-cli open "https://app-d119wkbihkhv.appmiaoda.com/login"

# 3. 获取快照
dumate-browser-cli snap

# 4. 填入 admin 凭据
dumate-browser-cli fill <账号ref> "admin"
dumate-browser-cli fill <密码ref> "admin123"
dumate-browser-cli click <进入按钮ref>

# 5. 导航到 /cloud 页面
dumate-browser-cli open "https://app-d119wkbihkhv.appmiaoda.com/cloud"

# 6. 通过 JS 点击"管理后台"链接进入后台
dumate-browser-cli eval "async () => {
  const links = document.querySelectorAll('a');
  const adminLink = Array.from(links).find(a => a.textContent.includes('管理后台'));
  if (adminLink) { adminLink.click(); return 'clicked'; }
  return 'not_found';
}"

# 7. 获取后台快照
dumate-browser-cli snap
```

### 表单操作规范（重要）

在管理后台填写表单时，必须遵循以下规范，否则数据无法正确保存：

**规范 1：每次 fill 后必须重新 snap 获取新 ref**

`dumate-browser-cli fill` 命令执行后，页面的 React 状态会更新，导致所有 ref 编号失效。因此：

```bash
# 正确做法：fill → snap → 找新ref → fill → snap → ...
dumate-browser-cli snap                        # 获取表单ref
dumate-browser-cli fill <字段1_ref> "值1"      # 填写第一个字段
dumate-browser-cli snap                        # ref已失效，重新获取
dumate-browser-cli fill <字段2_ref> "值2"      # 用新ref填写第二个字段
dumate-browser-cli snap                        # 再次重新获取
# ...如此反复
```

**禁止**：用同一个 snap 的 ref 连续 fill 多个字段，第二个必定失败。

**规范 2：禁止用 JS element.value = 直接赋值**

以下写法**不能**正确触发 React 状态更新，虽然 DOM 上能看到值，但保存后实际为空：

```javascript
// 错误写法 - 会导致数据保存为空
element.value = 'Test';
element.dispatchEvent(new Event('input', {bubbles:true}));
```

必须使用 `dumate-browser-cli fill` 命令，它内部使用 React 的 native setter：

```javascript
// fill 底层原理（不要自己调，直接用 fill 命令）
const setter = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, 'value').set;
setter.call(element, value);
element.dispatchEvent(new Event('input', { bubbles: true }));
```

**规范 3：下拉框使用 select 命令**

下拉框（combobox）用 `dumate-browser-cli select <ref> "选项文本"` 命令操作，不用 fill。

**规范 4：填写后验证**

所有字段填完后，用以下 JS 脚本一次性验证全部字段值是否正确：

```bash
dumate-browser-cli eval "async () => {
  const labels = document.querySelectorAll('label');
  const data = {};
  let count = 0;
  labels.forEach(label => {
    const text = label.innerText.trim();
    const input = label.querySelector('input') || label.querySelector('select');
    if (text && input && count < 30) {
      data[text] = input.value || '(empty)';
      count++;
    }
  });
  return JSON.stringify(data);
}"
```

**规范 5：定位列表中的目标条目**

管理后台没有搜索功能，需要用 JS 文本匹配定位目标卡片，然后找到其"编辑"或"删除"按钮：

```bash
dumate-browser-cli eval "async () => {
  const allDivs = document.querySelectorAll('div');
  for (const div of allDivs) {
    if (div.textContent === '目标产品名') {
      let card = div.parentElement;
      while (card && !card.querySelector('button')) {
        card = card.parentElement;
      }
      if (card) {
        const editBtn = Array.from(card.querySelectorAll('button')).find(b => b.textContent === '编辑');
        if (editBtn) { editBtn.click(); return 'clicked edit'; }
      }
    }
  }
  return 'not found';
}"
```

注意：如果产品名有多条匹配（如"BCC"有上百条），需要同时匹配产品名和规格，缩小范围到唯一条目。

**规范 6：删除操作的 confirm 对话框**

点击"删除"后，网站会弹出原生 `confirm` 对话框。必须在用户通过三阶段确认后，才执行 `dialog-accept`：

```bash
# 用户确认后才能执行
dumate-browser-cli dialog-accept
```

---

## 工作流 A：GPU 产品增删改

### GPU 表单字段

新增/编辑 GPU 产品表单包含以下 28 个字段：

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| ID | 文本 | 新增时填 | 产品ID（编辑时可能只读） |
| 型号 | 文本 | 是 | 简称（如"A100"、"4090"） |
| 全称 | 文本 | 是 | 完整名称（如"NVIDIA A100 Tensor Core GPU"） |
| 芯片架构 | 文本 | 是 | 如"Ampere"、"Hopper"、"Blackwell" |
| 制程 | 文本 | 是 | 如"4nm"、"7nm" |
| FP64 | 文本 | 否 | FP64 算力（TFLOPS） |
| FP16 | 文本 | 否 | FP16 算力 |
| BF16 | 文本 | 否 | BF16 算力 |
| FP32 | 文本 | 否 | FP32 算力 |
| TF32 | 文本 | 否 | TF32 算力 |
| INT8 | 文本 | 否 | INT8 算力 |
| FP8 | 文本 | 否 | FP8 算力 |
| FP4 | 文本 | 否 | FP4 算力 |
| RT Core | 文本 | 否 | RT Core 算力 |
| 显存 | 文本 | 是 | 如"80GB HBM3"、"24GB GDDR6X" |
| 显存带宽 | 文本 | 否 | 如"2TB/s" |
| SRAM | 文本 | 否 | SRAM 容量 |
| 尺寸 | 文本 | 否 | 物理尺寸 |
| PCIE | 文本 | 否 | PCIE 版本 |
| 卡间互连 | 文本 | 否 | 如"NVLink"、"PCIe" |
| 通信带宽 | 文本 | 否 | 通信带宽 |
| NVLink | 文本 | 否 | NVLink 详情 |
| C2C | 文本 | 否 | C2C 通信详情 |
| 单卡功耗 | 文本 | 否 | 如"400W" |
| 整机功耗 | 文本 | 否 | 如"10kW" |
| 来源 | 文本 | 是 | "进口" 或 "国产"（默认"进口"） |

### A1. 新增 GPU

1. 进入管理后台，点击"GPU产品"tab（默认已选中）
2. 点击"新增 GPU"按钮
3. 向用户确认 GPU 信息（至少需要：型号、全称、芯片架构、制程、显存、来源）
4. 填写表单各字段
5. **保存前最终确认**：展示所有填入的值，请用户确认
6. 点击"保存"
7. 确认列表中出现新 GPU 条目

### A2. 编辑 GPU

1. 在 GPU 列表中找到目标 GPU 的"编辑"按钮并点击
2. 表单展开，修改需要变更的字段
3. **保存前确认**：展示修改前后的值对比
4. 点击"保存"
5. 确认列表中对应条目已更新

### A3. 删除 GPU

1. 在 GPU 列表中找到目标 GPU 的"删除"按钮
2. **必须展示完整 GPU 信息并额外确认**（见安全保护机制）
3. 用户确认后点击"删除"
4. 确认条目已从列表消失

---

## 工作流 B：云产品增删改

### 云产品表单字段

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| 分类 | 下拉 | 是 | 计算/存储/网络/数据库/云原生/安全 |
| 产品 | 文本 | 是 | 产品名称（如"BCC"） |
| 规格 | 文本 | 是 | 规格描述（如"通用型g8 2C8G (bcc.g8.c2m8)"） |
| 单位 | 文本 | 是 | 计价单位（如"元/月"） |
| 刊例价 | 文本 | 是 | 原价金额（如"256.04"） |
| 计费方式 | 下拉 | 是 | 固定刊例价 / 按量计费 |

### B1. 新增产品

1. 进入管理后台，切换到"云产品"tab
2. 点击"新增产品"按钮
3. 向用户确认产品信息
4. 填写表单：分类(下拉)、产品(文本)、规格(文本)、单位(文本)、刊例价(文本)、计费方式(下拉)
5. **保存前最终确认**：展示所有填入的值
6. 点击"保存"
7. 确认产品列表中出现新条目

### B2. 编辑产品

1. 在云产品列表中找到目标产品的"编辑"按钮并点击
2. 表单展开（字段与新增一致），修改需要变更的字段
3. **保存前确认**：展示修改前后的值对比
4. 点击"保存"
5. 确认条目已更新

### B3. 删除产品

1. 在云产品列表中找到目标产品的"删除"按钮
2. **必须展示完整产品信息并额外确认**（见安全保护机制）
3. 用户确认后点击"删除"
4. 确认条目已从列表消失

---

## 工作流 C：折扣增删改

### 折扣口径

- **100 = 原价**，**80 = 8折**，**30 = 3折**，以此类推
- 折率范围为 0-100 的整数
- 最低折扣是普通用户的折扣下限，管理员不受限制

### 折扣表单字段

新增/编辑折扣表单包含以下字段：

| 字段 | 类型 | 必填 | 说明 |
|------|------|------|------|
| 维度 | 下拉 | 是 | 按分类大类 / 按产品名 |
| 分类大类 / 产品名 | 下拉 | 是 | 依赖"维度"选择，显示对应分类或产品列表 |
| 折率% (0-100) | 数字 | 是 | 折扣值，100=原价 |

### 批量设置分类折扣

折扣管理页面顶部有"批量设置分类折扣"功能：
- 分类下拉（计算/存储/网络/数据库/云原生/安全）
- 折率%输入框（默认100）
- "一键应用"按钮
- **注意**：将覆盖该分类下所有产品的产品级最低折扣，不可撤销

### C1. 新增折扣

1. 切换到"折扣管理"tab
2. 点击"新增最低折扣"按钮
3. 填写表单：维度(下拉)、分类大类/产品名(下拉)、折率%(数字)
4. **保存前确认**
5. 点击"保存"
6. 确认折扣列表中出现新条目

### C2. 编辑折扣

1. 在折扣列表中找到目标折扣的"编辑"按钮并点击
2. 修改折率值
3. **保存前确认**：展示修改前后的折率对比
4. 点击"保存"
5. 确认条目已更新

### C3. 删除折扣

1. 在折扣列表中找到目标折扣的"删除"按钮
2. **必须展示完整折扣信息并额外确认**（见安全保护机制）
3. 用户确认后点击"删除"
4. 确认条目已从列表消失

### C4. 批量设置分类折扣

1. 在折扣管理页面顶部找到"批量设置分类折扣"区域
2. 选择分类
3. 输入折率%
4. **必须额外强调不可撤销性，展示影响范围（该分类下N个产品），请用户确认**
5. 点击"一键应用"
6. 确认折扣列表已批量更新

---

# 第三部分：强安全保护机制

## 核心原则

**数据安全优先于操作效率。** 任何写操作（新增/编辑/删除/批量设置）在执行前必须通过完整的安全保护流程。宁可多问一次，不可误改一条。

## 三阶段确认机制

所有写操作必须经过三个阶段的确认：

### 阶段一：意图确认（操作前）

在执行任何浏览器操作前，先向用户确认操作意图：

> 即将执行以下操作：
> - **操作类型**：编辑/新增/删除/批量设置
> - **目标对象**：产品名称 + 规格或折扣条目
> - **变更内容**：修改前值 → 修改后值
>
> 确认要执行此操作吗？

用户明确回答"确认"/"是"/"执行"后，才进入浏览器操作。

### 阶段二：操作前快照备份（浏览器操作前）

在点击"编辑"/"删除"按钮前，必须先提取并保存当前条目的完整数据：

```bash
# 提取目标条目的完整信息，保存到操作日志
dumate-browser-cli eval "async () => {
  // 提取目标卡片/条目的完整文本内容
  const cards = document.querySelectorAll('[class*=\"card\"], [class*=\"item\"]');
  // 找到目标条目并返回完整数据
  const targetCard = /* 根据产品名/规格定位 */;
  return JSON.stringify({
    timestamp: new Date().toISOString(),
    action: 'edit/delete',
    target: targetCard.innerText
  });
}"
```

将快照数据保存到 `/tmp/pricing-admin-action-log.json`（追加模式）：

```bash
# 追加操作日志
echo '{"timestamp":"...","action":"...","target":"...","before":"...","after":"..."}' >> /tmp/pricing-admin-action-log.json
```

### 阶段三：保存前最终确认（点击保存前）

表单填写完成后、点击"保存"按钮前，展示最终参数：

> 即将保存以下变更：
> - 分类: 计算
> - 产品: BCC
> - 规格: 通用型g8 2C8G (bcc.g8.c2m8)
> - 刊例价: 256.04（原值: 286.20）
> - 计费方式: 固定刊例价
>
> **此操作将直接修改线上数据。确认保存？**

用户再次确认后，才点击"保存"。

## 删除操作特别保护

删除操作是不可逆的，执行额外的保护措施：

1. **完整信息展示**：删除前必须展示目标条目的全部字段值
2. **影响说明**：说明删除后该条目将从系统中永久消失
3. **二次确认**：使用明确的确认语句，不接受模糊回答
   > 即将删除以下条目，此操作不可恢复：
   > - 产品: BCC
   > - 规格: 经济型e1 2C4G (bcc.e1.c2m4)
   > - 刊例价: ¥105.8
   > - 分类: 计算
   > - 计费方式: 固定刊例价
   >
   > 请输入"确认删除"以执行删除操作。

4. **删除前快照**：将删除条目的完整数据保存到操作日志，以备恢复参考

## 批量操作特别保护

批量设置分类折扣会影响该分类下所有产品，执行额外保护：

1. **影响范围展示**：
   > 即将把"计算"分类下所有 270 个产品的最低折扣批量设置为 75%（7.5折）。
   > 当前各产品折扣值：[展示前10条当前折扣]
   > 此操作将覆盖该分类下所有产品的产品级最低折扣，且不可撤销。

2. **必须明确确认**：用户必须明确回答"确认执行批量操作"

## 操作日志

每次写操作都记录到操作日志文件 `/tmp/pricing-admin-action-log.json`：

```json
{
  "timestamp": "2026-08-06T17:00:00.000Z",
  "action": "edit",
  "category": "cloud_product",
  "target": "BCC 经济型e1 2C4G (bcc.e1.c2m4)",
  "before": {"刊例价": "105.8", "计费方式": "固定刊例价"},
  "after": {"刊例价": "120.0", "计费方式": "固定刊例价"},
  "confirmed_by_user": true
}
```

日志文件用于：
- 操作追溯：查看何时修改了什么
- 回滚参考：如果需要恢复原值，可从日志中查找

## 安全规范清单

| 规范 | 说明 |
|------|------|
| 三阶段确认 | 意图确认 → 快照备份 → 保存前确认 |
| 禁止自动执行 | 不得在未经用户明确确认的情况下执行任何写操作 |
| 操作前快照 | 执行修改/删除前先记录当前值到日志文件 |
| 删除特别保护 | 展示完整信息 + 影响说明 + 明确确认语句 |
| 批量操作特别保护 | 展示影响范围 + 不可撤销提醒 + 明确确认 |
| 操作日志 | 所有写操作记录到 `/tmp/pricing-admin-action-log.json` |
| admin 凭据安全 | 不要将密码写入任何持久化文件 |
| 操作后刷新缓存 | 管理操作后删除 `/tmp/cloud-pricing-cache.json` |

## 回滚参考

如果用户发现修改有误，可通过操作日志查找原始值：

```bash
# 查看最近的操作日志
cat /tmp/pricing-admin-action-log.json | python3 -m json.tool

# 查找特定产品的修改记录
grep "BCC" /tmp/pricing-admin-action-log.json
```

找到原始值后，可按照编辑工作流将值改回原值。

---

# 第四部分：重要注意事项

1. **浏览器初始化**: 每次会话首次使用 `dumate-browser-cli` 时必须先执行 `--version` 检查，再执行 `init`。`init` 命令需要设置 `timeout=1900000`。

2. **ref 时效性**: 页面快照中的 ref 编号在页面变化后会失效。每次导航或交互后都必须重新 `snap` 获取新的 ref。**特别注意**：执行 `fill` 命令后 ref 也会失效，连续填写多个表单字段时必须每次 `fill` 后重新 `snap`，详见"表单操作规范"。

3. **状态变更后观察**: 执行可能导致页面变化的操作（如点击、填表）后，必须先 `snap` 确认页面状态再继续下一步。

4. **数据缓存**: 提取的数据缓存在 `/tmp/cloud-pricing-cache.json`，有效期1小时。避免频繁登录网站。

5. **分页处理**: 云产品报价页显示"共 270 条"，如果页面有分页或滚动加载，需要滚动页面或翻页以加载全部数据。使用 `dumate-browser-cli mousewheel 0 5000` 滚动后重新提取。

6. **错误处理**:
   - 如果登录失败（用户名/密码错误），告知用户并提供正确凭据格式
   - 如果页面加载超时，重试一次后告知用户
   - 如果提取数据为空，检查页面是否正确加载
   - 如果浏览器不可用，告知用户浏览器环境异常

7. **凭据安全**: 不要将密码写入任何持久化文件。缓存文件只存储产品数据，不存储凭据信息。

8. **管理后台入口**: 不能直接通过 URL 访问 `/admin`，必须从 `/cloud` 页面点击"管理后台"链接进入。直接访问会被重定向回首页。

9. **管理操作三阶段确认**: 所有写操作（新增/编辑/删除/批量设置）必须经过三阶段确认，详见"强安全保护机制"。

10. **折扣口径**: 折率 100=原价，80=8折，30=3折。折率范围为 0-100 的整数。

11. **管理操作后刷新缓存**: 执行管理操作后，之前的缓存数据可能已过时。下次查询时应重新登录提取最新数据，或手动删除 `/tmp/cloud-pricing-cache.json`。

12. **操作日志**: 所有写操作必须记录到 `/tmp/pricing-admin-action-log.json`，用于追溯和回滚参考。

13. **桌面端视口**: 浏览器自动化使用桌面端视口（非移动端），管理后台在桌面端布局下功能完整。

---

# 第五部分：使用示例

## 查询示例

用户可能说：
- "查一下BCC内存型m4的价格"
- "有哪些30%折扣的产品"
- "A100 GPU的规格参数"
- "帮我看看对等连接的报价"
- "最便宜的云服务器是哪个"
- "存储类产品有哪些"
- "BCC m5系列的价格表"
- "帮我查一下百度云报价台上RabbitMQ的价格"

## 管理示例 - GPU

用户可能说：
- "新增一个GPU，型号是A100，芯片架构Ampere，显存80GB HBM3"
- "把4090的显存改成24GB GDDR6X"
- "删除5090D这个GPU"
- "编辑A100的单卡功耗为400W"

## 管理示例 - 云产品

用户可能说：
- "新增一个BCC产品，规格是通用型g8 2C8G，刊例价256.04"
- "把BCC经济型e1 2C4G的刊例价改成120元"
- "删除BCC经济型e1 2C4G这个产品"
- "帮我加一个新的云产品"

## 管理示例 - 折扣

用户可能说：
- "把BCC的折扣改成75%"
- "批量把计算类产品的折扣都设成70%"
- "修改内存型m4 12C96G的最低折扣为50%"
- "新增一个折扣，CDN回源流出流量，折率13%"
- "删除云防火墙的折扣条目"
