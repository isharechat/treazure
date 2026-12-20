# Treazure 整体风格统一性深度审计报告（DEEP-AUDIT-STYLE）

> **审计基准**
> - **规范基线**：Figma「Treazure v1 · 正式原型」Section 00 `00 · 组件与角色规范`（`3:560`）、`皇受 · 角色设定`（`11:18`）及 9 个主 Component（`38:5674`, `48:16750`, `48:18240`, `48:18248`, `48:18568`, `48:18634`, `48:18281`, `48:18476`, `48:18541`）
> - **代码基线**：`app/pubspec.yaml`、`app/lib/ui/theme/treazure_theme.dart`、10 个共用组件（`app/lib/ui/widgets/`）与全部 20 个页面文件（`app/lib/ui/pages/`）
> - **视觉证据**：[`00-spec-typography.png`](file:///Users/kyle/Projects.localized/treazure/build/page-audit/frames/00-spec-typography.png)、[`00-spec-stats-ratio.png`](file:///Users/kyle/Projects.localized/treazure/build/page-audit/frames/00-spec-stats-ratio.png)、[`00-spec-budget-rules.png`](file:///Users/kyle/Projects.localized/treazure/build/page-audit/frames/00-spec-budget-rules.png)、[`04-mine-logged-in.png`](file:///Users/kyle/Projects.localized/treazure/build/page-audit/frames/04-mine-logged-in.png)、[`04-mine-guest.png`](file:///Users/kyle/Projects.localized/treazure/build/page-audit/frames/04-mine-guest.png)

---

## 0. 风格审计总览

| 维度 | 问题总数 | P0（深色不可见/严重视觉缺陷） | P1（规范偏离/组件分裂） | P2（微调与精修） |
|---|---:|---:|---:|---:|
| **维度 3 · 整体风格统一性**（`S-01`–`S-15`） | **15** | 1 | 8 | 6 |

---

## 1. 对照 00 区规范（`3:560`）逐项核对表

### 1.1 色彩体系对照（`3:565`, `34:632-635`, `34:665-716`, `48:18281`）

| 色彩项 | 原型 00 区规范（节点 ID） | 代码实现（`treazure_theme.dart`） | 状态 | 差异说明与影响 |
|---|---|---|---|---|
| 暖白底色 | `#FAF9F3`（`3:571`） | `canvas: 0xFFFAF9F3`（`L120`） | 一致 | 全部主页面背景一致 |
| 纯白卡片 | `#FFFFFF`（`3:575`） | `surface: 0xFFFFFFFF`（`L121`） | 一致 | 卡片主底色一致 |
| 可可主色 / 描边 / 硬阴影 | `#3A2416`（`3:579`, `34:632`） | `ink / shadowColor: 0xFF3A2416`（`L123,128`） | 一致 | 核心手账线条一致 |
| 次要文字色 | `#745B49`（`34:633`） | `inkSoft: 0xFF745B49`（`L124`） | 一致 | 日期/辅助说明一致 |
| 薄荷绿主点缀 | `#9EE093`（`3:583`） | `mint: 0xFF9EE093`（`L129`） | 一致 | 主按钮/选中胶囊一致 |
| 奶油黄高亮 | `#FFF4BD`（`3:587`） | `butter: 0xFFFFF4BD`（`L132`） | 一致 | Hero 卡底色一致 |
| 珊瑚粉警示 | `#F4978E`（`3:591`） | `coral: 0xFFF4978E`（`L137`） | 一致 | 危险按钮/警示底色一致 |
| **正向金额色** | **`#2F8A35`**（`34:634`） | **`income: 0xFF3E9E35`**（`L141`） | **偏差 (`S-02`)** | 偏亮、对比度弱于原型规范 `#2F8A35` |
| **错误 / 需处理文字色** | **`#A63832`**（`34:635`） | **`coralInk: 0xFF8A251E`**（`L139`） | **偏差 (`S-02`)** | 偏深暗，与原型错误色 `#A63832` 不一致 |
| **进度条色板** | 轨道 `#E8DCC6`、预算绿 `#A4DE92`、统计杏 `#F6AA8D`、超支红 `#D66C61`（`34:665-716`） | 轨道 `t.surface` + 1.6px 描边；填充 `t.mint` / `t.coral`（无超支深红与暖米无描边轨道 Token） | **偏差 (`S-02`)** | 预算条与统计占比条未对齐 `3:560` 无硬框柔和轨道与超支警示色 |
| **抽屉底板与拖柄** | 底板 `#F8F6EF`、拖柄 `#D1C7BA` / `#CFC5B9` `40×4`（`48:18281`, `48:18476`, `48:18541`） | 无 `sheetCanvas` Token；筛选/统计日期抽屉用 `t.surface (#FFFFFF)`，记一笔/退款/备注用 `t.canvas (#FAF9F3)` | **分裂 (`S-08`)** | 4 套抽屉底板色与拖柄宽（36/38/40）各异 |
| **浅薄荷 / 浅奶油 Hero 与徽标底色** | 柔和浅绿 / 浅黄底（`3:412`, `2:605`, `2:1022`） | `TreazureTheme` 未定义 `softMint` / `softButter` Token，导致 **13 个页面各自硬编码 7 种不同相近色值** | **散乱 (`S-03`)** | 见下表 1.2 硬编码清查 |

### 1.2 绕过 `TreazureTheme` 的硬编码色值 & 深色模式（「夜手账」）缺陷清查（`S-03`）

| 类别 | 文件:行 | 硬编码代码 / 缺陷 | 深色模式影响 |
|---|---|---|---|
| **P0 深色不可见** | `accounts_page.dart:547` | `accounts_add_button`：`backgroundColor: t.surface`（深色 `#261D16`）叠加 `foregroundColor: const Color(0xFF3A2416)` | **`+` 图标几乎完全不可见**（深棕叠深棕） |
| **P0 深色不可见** | `settings_page.dart:469, 608` | 日志行 `iconBg: t.surfaceSunken`（深色 `#2F241B`）叠加 `_SettingsSquareIcon` 固定 `color: t.onAccentInk`（`#3A2416`）；同文件 `L419`/`L450` 半透明底亦偏暗 | **日志图标在深色下几乎不可见** |
| **P0 深色不可见** | `sync_center_page.dart:292, 653` | 只读态指标条底色 `t.surface`（深色 `#261D16`），`_MetricCell` 标签固定 `t.onAccentInk.withValues(alpha: 0.78)`（`#3A2416`） | **只读态深色下三列指标标题几乎不可见** |
| **重复造浅薄荷底** | `account_editor_page.dart:357`、`book_members_page.dart:299,858`、`books_management_page.dart:398`、`epoch_align_wizard_page.dart:131`、`sync_center_page.dart:100`、`sync_reset_page.dart:147` | 7 处复制 `const Color(0xFFE3F4DF)` | 应收敛为 `t.softMint` Token |
| **重复造浅绿底（另两套 hex）** | `ledger_home_page.dart:859`、`transaction_row.dart:252`（`0xFFE0F5DA`）；`profile_mine_page.dart:95`（`0xFFE6F7E2` / `0xFF1F3021`） | 同类浅薄荷底出现 3 个不同 hex（`#E3F4DF` / `#E0F5DA` / `#E6F7E2`） | 色彩漂移，需统一 Token |
| **重复造浅奶油底** | `conflicts_page.dart:355`、`epoch_align_wizard_page.dart:130`、`snapshots_page.dart:487`、`sync_reset_page.dart:146`（`0xFFFBF0B2`）；`profile_mine_page.dart:94`（`0xFFFFF0CC`）；`tactile_components.dart:307`（`0xFFF7D877`）；`transaction_detail_page.dart:775`（`0xFFF6D972`） | 同类浅黄底出现 4 个不同 hex | 应收敛为 `t.softButter` / `t.gold` Token |
| **硬编码主色/分割色** | `accounts_page.dart:1147,1155,1202,1445,1480`、`stats_page.dart:2513`、`tactile_components.dart:900`（`Color(0xFF3A2416)`）；`sync_center_page.dart:300,316`（`Color(0xFFE2D49A)`）；`category_appearance_picker.dart:209`（`Colors.white`） | 直接写死字面量未走 `t.onAccentInk` / `t.ink` / `t.surface` | 破坏主题切换一致性 |

---

### 1.3 字体资产与字号层级对照（`34:611-639`）

#### A. 字体资产缺口（`S-01`）
- **原型规范**（`34:613`, `34:745`）：`中文：Noto Sans SC · 金额：Plus Jakarta Sans`。
- **代码实证**：
  - `app/pubspec.yaml:76-113` `fonts:` 配置段完全注释，全仓扫描 `*.ttf` / `*.otf` **数量为 0**。
  - `treazure_theme.dart:448-453` 仅声明 `fontFamilyFallback: ['Plus Jakarta Sans', 'PingFang SC', 'Noto Sans SC', 'sans-serif']`，未设置 `fontFamily` 且未打包字体文件，运行态全部静默回退至系统字体（iOS/macOS 回退 SF Pro + PingFang，Android 回退 Roboto + Noto）。

#### B. 字号层级逐项对照（`S-04`）

| 规范层级（`34:614-631`） | 原型规格（字号/行高/字重/字体） | 代码对应 Token（`treazure_theme.dart:210-303`） | 对齐评估 |
|---|---|---|---|
| 页面标题 | `24 / 30` Bold (700) · Noto Sans SC | `headlineLg: 24 / 32 w800` | 行高/字重略偏重 |
| **区块标题** | **`17 / 22` Bold (700)** · Noto Sans SC | **缺失**（各页混用 `headlineSm 18/24` 或 `labelLg 14/20`） | **缺失 Token** |
| **列表主文案** | **`15 / 20` Bold (700)** · Noto Sans SC | **缺失**（`TreazureTransactionRow` 用 `labelLg 14/20 w800`；`transaction_editor_page.dart:1599` 手写 `fontSize: 15`） | **缺失 Token** |
| **控件标签** | **`13 / 18` Bold (700)** · Noto Sans SC | **缺失**（各页混用 `labelMd 12/16` 与 `labelLg 14/20`；`book_input_selector_bar.dart:80` 手写 `fontSize: 14`） | **缺失 Token** |
| 辅助说明 | `12 / 17` Medium (500) · Noto Sans SC | `bodySm: 12 / 18 w500` | 基本对齐 |
| 图例与占比 | `11 / 15` Medium (500) · Noto Sans SC | `labelSm: 11 / 14 w800`（字重偏粗，且 `profile_mine_page:1395`、`stats_page:1857` 手写 `fontSize: 10`，`ledger_home_page:444` 手写 `fontSize: 8.5`） | 存在手填字号 |
| 主金额 | `31 / 40` ExtraBold (800) · Plus Jakarta Sans | `amountXl: 34 / 40 w800` | 偏大 3px |
| **次金额** | **`19 / 25` ExtraBold (800)** · Plus Jakarta Sans | **缺失**（仅有 `amountLg 26/32`、`amountMd 18/24`） | **缺失 Token** |
| **列表金额** | **`15 / 21` Bold (700)** · Plus Jakarta Sans | **缺失**（`TreazureTransactionRow:183` 直接用 `MoneySize.md = 18px w800`，明显偏大） | **缺失 Token** |
| 进度条标签 | `12 / 17` Bold (700) · `#3A2416`（`34:639`） | 明细/统计均用 `labelSm (11px)` | 偏小 1px |

---

### 1.4 核心共用组件对照（9 个原型 Component & 全 App 复用核查）

| 组件类别 | 原型规范 / Component ID | 实现文件 | 一致性与绕过复制核查 | 问题编号 |
|---|---|---|---|---|
| **底部导航** | `38:4505`（紧凑版 `312×60`, 2px 描边, 选中 `#A9DE92` `104×48` 1px 描边, 字 `12px Bold`, FAB `50×50`） | `main_shell_page.dart:212-270` | 整体高度还原：`maxWidth: 312`, `h=62`, 选中 `t.mint` 1.5px 描边, 字 `11px w700`, FAB `46×46`。微差见 `S-14`。 | `S-14` |
| **金额键盘** | `38:5674`（`390×272`, `#F2EEE4`, 顶 1px 描边 `r=24`; 按键 `88×50`, `r=13`, 2px 描边 + `(2,3)` 阴影; 运算键 `#FFF8C8`; 保存 `88×107` `#9EE093` `r=14`） | `money_widgets.dart:151-473` | 记一笔与记退款**100% 统一复用** `AmountKeypad`，键位排布完全一致。微差：按键 `h=48, r=14, hardSm(1.5,2.5)`，顶描边 2px。 | `S-14` |
| **筛选按钮（文字/图标）** | `48:16750`（`82×32`） / `48:18240`（`38×38` 圆钮） | `search_filter_page.dart:582`, `stats_page.dart:988` | 搜索页 `38×38` 一致；统计页顶栏全组用 `40×40`（`_kTopControlHeight = 40.0`），与明细/搜索/资产的 `38×38` 差 2px。 | `S-05` |
| **单条账单与退款流水底板** | `48:18248` / `48:18568` / `48:18634`（`358×62`, 图标 `38×38 r=11`, 退款灰阶 `#EEEEEE` 描边 `#B4B4B4`, 金额 `14.1–15px`） | `transaction_row.dart:22-318` | 明细、详情关联行、搜索**已统一复用** `TreazureTransactionRow`；但①金额用 `18px` 偏大；②硬编码 `0xFFE0F5DA`；③`showFullDate`/`actorName`/`isSharedBook`/`showSyncBadges` 四个参数声明后未使用。 | `S-04`, `C-07` |
| **筛选标准/日期范围/月年抽屉底板** | `48:18281` / `48:18476` / `48:18541`（贴底 `#F8F6EF`, 拖柄 `40×4 #D1C7BA`） | `filter_drawer_sheet.dart:371`、`stats_page.dart:356`、`ledger_home_page.dart:151`、`treazure_plugins.dart:690` | **明显分裂**：①筛选抽屉与统计日期抽屉用白底 `#FFFFFF` + `36×4` 拖柄；②明细月份选择用四周留白悬浮 `TactileCard`；③日期范围与记账时间用居中弹窗 `_TreazureDateDialog`；④记一笔/退款/备注抽屉用 `#FAF9F3` + `38×4` 拖柄。 | `S-08` |
| **顶部导航栏 & 返回按钮** | 统一 `38×38` 按钮高度与手账圆角风格 | 全 20 个页面 | **严重分裂（3 套实现 + 12 处复制）**：①38×38 圆形无阴影 1.5px（明细/搜索/我的/资产）；②40×40 圆形无阴影（统计）；③38×38 方形 `r=12` 2px 描边 + 硬阴影 + 英文 `Tooltip('Back')`（账户编辑/登录/设置/多账本/成员/分类/空间同步/快照/冲突/重连/无法同步/重置，共 12 页各自复制一遍！）。 | `S-05` |
| **确认弹窗 & 表单弹窗** | `showCriticalConfirmDialog`（硬描边手账卡）& 原型底部抽屉 | `tactile_components.dart:696` vs 7 处裸 `AlertDialog` | 强确认已统一走 `showCriticalConfirmDialog`；但 **7 处表单/信息弹窗仍用裸 `AlertDialog`**（预算 `E4`、反推 `B2`、设额度、新建账本 `A8`、加入账本 `A9`、响应转让、关于、上传 JSON），其中 `book_members_page.dart:247` 连圆角和底色都未设置。 | `S-06` |
| **轻反馈（Toast / SnackBar）** | `108:1408` 顶部深棕胶囊 Toast | `tactile_components.dart:876-909` vs 2 处 `SnackBar` | `search_filter_page.dart:271` 与 `transaction_detail_page.dart:252,267` 绕过 Toast 用默认 Material `SnackBar`；且 `showTreazureToast`（炭黑+图标）与 `showTreazureSavedToast`（硬编码 `#3A2416` 无图标）双轨并存。 | `S-07` |
| **Hero 卡片与官图插画** | `34:740`（`358×241`，完整圆角矩形，角色叠坐右上角外沿） | `luo_xiaohei_assets.dart:406-530` | **形态与画风双轨分裂**：传入 `OfficialHeroMascot`（明细/统计/资产/多账本）时切出 `40px` 右上斜缺口 + 叠 PNG 官图（与文件自身注释「不再切缺口」矛盾）；不传 `mascot`（账户编辑/快照预览/重置页）时画完整圆角矩形 + 叠旧 SVG 角色。 | `S-09` |
| **收支/资产双格汇总卡 (`SummaryMoneyCell`)** | 统计/明细/资产共用等宽浅色子卡 | `money_widgets.dart:82` vs `ledger_home_page.dart:1158-1275` | 统计与资产共用 `SummaryMoneyCell`（`r=12, pad=6×7`），明细页绕过该组件手写了两格（`r=14, pad=10×10` + 硬编码 `0xFFE0F5DA`/`0xFFFDE6CF`）。 | `S-10` |
| **备注+金额同行输入栏 & 账户选择器** | 记一笔与记退款共用底栏与输入形态 | `transaction_editor_page.dart:919,325` vs `transaction_detail_page.dart:1280,1023` | 记一笔输入栏用 `divider 1.5px r=16`，记退款用 `ink 2px r=14`；记一笔账户选择器带彩色圆角图标+余额，记退款绕过复用写成简陋 `ListTile`。 | `S-11` |
| **备注图片抽屉 (`NoteImageSheet`)** | `38:6061`, `46:10108`, `46:10142` | `note_image_sheet.dart:266, 303` | `TextField` 仅设 `border: InputBorder.none` 未覆盖主题 `enabledBorder`/`focusedBorder` 产生多余内框；移除图片钮用裸 `CircleAvatar` 未适配 `TreazureTheme`。 | `S-12` |
| **列表图标盒 & 空态插画** | 图标 `38–40px`，空态配角色插画卡片 | 全 20 个页面 | 资产页账户图标盒 `52×52` 内放 `19px` 小图标比例失衡（对比流水/设置/分类 `38–40px`）；`SearchFilterPage` 空态仅一行纯文本、多账本空分区与详情「未找到」无插画引导。 | `S-13`, `S-15` |

---

## 2. 风格问题编号索引（`S-01`–`S-15`）

| 编号 | 严重度 | 问题摘要 | 涉及文件 | 对应 FIX-LIST |
|---|---|---|---|---|
| `S-01` | P1 | `Noto Sans SC` / `Plus Jakarta Sans` 未打包进 `pubspec.yaml` | `app/pubspec.yaml`, `treazure_theme.dart` | `F21` |
| `S-02` | P1 | `income`/`coralInk` 语义色偏差；缺 `softMint`/`softButter`/`sheetCanvas` 及进度条色 Token | `treazure_theme.dart` | `F21` |
| `S-03` | **P0** | 深色模式 3 处图标/文字几乎不可见（资产 `+`、设置日志图标、空间同步只读指标）+ 13 页 28 处硬编码色值 | `accounts_page.dart`, `settings_page.dart`, `sync_center_page.dart` 等 | `F08`, `F13`, `F15`, `F21` |
| `S-04` | P1 | 字阶缺失 5 档（17/22, 15/20, 13/18, 19/25, 15/21）；列表金额 `18px` 偏大；4 页手写魔法字号 | `treazure_theme.dart`, `transaction_row.dart`, `money_widgets.dart` | `F21`, `F23` |
| `S-05` | P1 | 顶栏返回按钮 3 套风格 + 12 页复制实现 + 英文 `'Back'` Tooltip；统计顶栏 `40px` 与他页 `38px` 不齐 | `tactile_components.dart`, `stats_page.dart` 及 12 个二级页 | `F06`, `F22` |
| `S-06` | P1 | 7 处业务弹窗仍用裸 `AlertDialog`（其中 E4/A8/A9 原型为底部抽屉，响应转让未设手账样式） | `ledger_home_page.dart`, `books_management_page.dart`, `book_members_page.dart`, `account_editor_page.dart`, `accounts_page.dart`, `settings_page.dart`, `snapshots_page.dart` | `F01`, `F09`, `F10`, `F13`, `F14`, `F16`, `F22` |
| `S-07` | P1 | 2 处裸 `SnackBar`（搜索、详情删除）+ 双套 Toast（`showTreazureToast` vs 硬编码 `#3A2416` `showTreazureSavedToast`） | `search_filter_page.dart`, `transaction_detail_page.dart`, `tactile_components.dart` | `F03`, `F04`, `F05`, `F22` |
| `S-08` | P1 | 底部抽屉底板（`#FFFFFF`/`#FAF9F3`/悬浮卡）与拖柄（36/38/40）4 套分裂，未统一对齐 `#F8F6EF` + `40×4` | `filter_drawer_sheet.dart`, `tactile_components.dart`, `treazure_plugins.dart`, `accounts_page.dart`, `stats_page.dart`, `ledger_home_page.dart` | `F22`, `F24` |
| `S-09` | P1 | `NotchedMascotHeroCard` 缺口+PNG vs 无缺口+SVG 双轨分裂（与代码自身注释冲突） | `luo_xiaohei_assets.dart` | `F24` |
| `S-10` | P2 | `SummaryMoneyCell` 在 `LedgerHomePage` 被绕过手写复制 | `ledger_home_page.dart`, `money_widgets.dart` | `F01` |
| `S-11` | P2 | 记一笔与记退款的「备注+金额同行框」及「账户选择抽屉」各自实现样式漂移 | `transaction_editor_page.dart`, `transaction_detail_page.dart` | `F03`, `F04` |
| `S-12` | P2 | `NoteImageSheet` 输入框未覆写 `enabledBorder`/`focusedBorder` 且删除钮用裸 `CircleAvatar` | `note_image_sheet.dart` | `F23` |
| `S-13` | P2 | 资产账户图标盒 `52×52` 内配 `19px` 图标比例失衡（全 App 其他行统一 `38–40px`） | `accounts_page.dart` | `F08` |
| `S-14` | P2 | `AmountKeypad` 按键尺寸/圆角/阴影与底部导航栏高度/字号与 00 区存在 1–4px 微差 | `money_widgets.dart`, `main_shell_page.dart` | `F21` |
| `S-15` | P2 | 搜索无结果/未输入态、详情未找到态缺少统一空态插画卡片与引导按钮 | `search_filter_page.dart`, `transaction_detail_page.dart` | `F04`, `F05` |
