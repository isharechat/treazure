# Treazure 可执行修复清单与并行派发方案（FIX-LIST）

> **来源**：综合 [`PAGE-AUDIT.md`](file:///Users/kyle/Projects.localized/treazure/build/page-audit/PAGE-AUDIT.md)、[`DEEP-AUDIT-INTERACTION.md`](file:///Users/kyle/Projects.localized/treazure/build/page-audit/DEEP-AUDIT-INTERACTION.md) 与 [`DEEP-AUDIT-STYLE.md`](file:///Users/kyle/Projects.localized/treazure/build/page-audit/DEEP-AUDIT-STYLE.md) 产出。
>
> **并行派发铁律**：以下 **7 个实施分组（Group A–G）按文件域严格正交划分，任意两个分组之间零共享文件**，可直接派发 7 个并行 Worker 同时实施（含跨组接口契约的条目已标注兼容默认值，确保各自独立通过单测；合入后再做一次全量 `flutter test` + 服务端测试回归）。
>
> **复杂度标尺**：`S`（≤ 0.5 人日，单点改动）/ `M`（0.5–1.5 人日，跨函数或新增抽屉）/ `L`（2+ 人日，含迁移/协议或页面重构）。

---

## 0. 并行分组总览与独占文件矩阵（零冲突核验）

| 分组 ID | 域名称 | 包含条目 | 条目数 | 独占文件清单（严禁他组修改） |
|---|---|---|---:|---|
| **Group A** | `app-ui-ledger` | `F01`–`F05` | 5 | `app/lib/ui/pages/ledger_home_page.dart`<br>`app/lib/ui/pages/transaction_detail_page.dart`<br>`app/lib/ui/pages/transaction_editor_page.dart`<br>`app/lib/ui/pages/search_filter_page.dart` |
| **Group B** | `app-ui-stats-assets` | `F06`–`F09` | 4 | `app/lib/ui/pages/stats_page.dart`<br>`app/lib/ui/pages/accounts_page.dart`<br>`app/lib/ui/pages/account_editor_page.dart` |
| **Group C** | `app-ui-profile-books` | `F10`–`F14` | 5 | `app/lib/ui/pages/profile_mine_page.dart`<br>`app/lib/ui/pages/auth_page.dart`<br>`app/lib/ui/pages/settings_page.dart`<br>`app/lib/ui/pages/books_management_page.dart`<br>`app/lib/ui/pages/book_members_page.dart`<br>`app/lib/ui/pages/categories_page.dart` |
| **Group D** | `app-ui-sync-recovery` | `F15`–`F20` | 6 | `app/lib/ui/pages/sync_center_page.dart`<br>`app/lib/ui/pages/snapshots_page.dart`<br>`app/lib/ui/pages/conflicts_page.dart`<br>`app/lib/ui/pages/epoch_align_wizard_page.dart`<br>`app/lib/ui/pages/rejected_rows_page.dart`<br>`app/lib/ui/pages/sync_reset_page.dart` |
| **Group E** | `app-shared-widgets` | `F21`–`F24` | 4 | `app/pubspec.yaml`<br>`app/lib/ui/theme/treazure_theme.dart`<br>`app/lib/ui/pages/main_shell_page.dart`<br>`app/lib/ui/widgets/tactile_components.dart`<br>`app/lib/ui/widgets/transaction_row.dart`<br>`app/lib/ui/widgets/money_widgets.dart`<br>`app/lib/ui/widgets/filter_drawer_sheet.dart`<br>`app/lib/ui/widgets/note_image_sheet.dart`<br>`app/lib/ui/widgets/treazure_plugins.dart`<br>`app/lib/ui/widgets/luo_xiaohei_assets.dart`<br>`app/lib/ui/widgets/category_appearance_picker.dart` |
| **Group F** | `app-controller-storage` | `F25` | 1 | `app/lib/app/treazure_controller.dart`<br>`app/lib/data/local/session_storage.dart` |
| **Group G** | `app-sync-protocol` | `F26`–`F27` | 2 | `app/lib/data/local/tables/accounts_table.dart`<br>`app/lib/data/local/app_database.dart`<br>`app/lib/data/sync/row_codec.dart`<br>`server/src/main/resources/db/migration/V3__account_credit_fields.sql`<br>`server/src/main/java/com/isharechat/treazure/server/sync/SyncTable.java`<br>`server/src/main/java/com/isharechat/treazure/server/sync/SyncRowCodec.java`<br>`server/src/main/java/com/isharechat/treazure/server/auth/`（用户资料端点） |

> **派发节奏建议**：
> - **方案一（全量 7 组并发）**：直接并行启动 A–G；其中 `F01` 预算按月读取可先通过可选参数/扩展接口对接（或在 F 合入后一行替换调用），`F22` 沉淀的共享返回钮/抽屉壳供后续收口复用。
> - **方案二（两波零返工）**：Wave 1 并行跑 **E + F + G**（主题/共用组件 + 控制器 + 端云协议）；Wave 2 并行跑 **A + B + C + D**（直接消费 Wave 1 的新 Token、共享返回钮、按月预算接口与 `repaymentDay`/资料接口）。

---

## Group A · `app-ui-ledger`（账单明细、详情、记一笔与搜索）

### `F01` · 明细页月度预算 5 态规范对齐与 Hero 收支格复用
- **所属页面/域**：`01 · 明细` / `app-ui-ledger`
- **复杂度**：`M`
- **问题描述**（`I-07`, `S-06`, `S-10`）：①预算已用为 ¥0 时进度条被 `clamp(0.06, 1.0)` 渲染出 6% 绿条；②未设置预算时仍渲染空进度条；③超支仅写「已超预算」不显示超支金额；④预算弹窗 `E4` 使用裸 `AlertDialog`；⑤Hero 内月收入/月支出绕过 `SummaryMoneyCell` 手写硬编码色值。
- **原型依据**：`3:560`（`34:692-720` 月度预算 5 态）、`38:2384`（`E4 · 月度预算`）、`3:2`
- **代码落点**：`app/lib/ui/pages/ledger_home_page.dart:580-660, 848-865, 1158-1275, 1300-1375`
- **建议最小改法**：
  1. 预算条严格按 5 态渲染：未设预算隐藏进度条仅显「设置预算」入口；`monthExpense == 0` 宽度为 `0.0`（移除 `0.06` 下限）；超支文案改为 `超预算 ${formatMoney(monthExpense - budget, currency: bookCurrency)}` 并以 `t.coral` 填满；使用进度标签 `12px Bold`。
  2. 将 `_openBudgetDialog` 改为 `showTreazureModalSheet` 贴底表单抽屉（对齐 `38:2384`）。
  3. 月收入/月支出双格改为复用 `SummaryMoneyCell`（移除 `L859-862` 硬编码色值）。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/ledger_boundaries_test.dart test/ui/stitch_redesign_test.dart`。
  - 构造 widget 测试断言：未设预算不渲染进度条容器；预算 8000 支出 0 时 `widthFactor == 0.0`；预算 8000 支出 8500 时文本包含 `超预算 ¥500.00`。

### `F02` · 明细页日分组头口径、账本快切抽屉与日期选择器对齐
- **所属页面/域**：`01 · 明细` / `app-ui-ledger`
- **复杂度**：`M`
- **问题描述**（`I-05`, `I-06`, `C-12`）：①日分组头文案为「支出」而非原型「净支出」；②左上角账本胶囊直跳全屏 `BooksManagementPage`，缺少快速切换抽屉；③月份选择器缺少「按年」模式与取消/确定提交语义（点月即生效）。
- **原型依据**：`3:2`、`38:4540`（切换账本 · 快速选择）、`34:260` / `34:353`（日期选择器 · 按月/按年）
- **代码落点**：`app/lib/ui/pages/ledger_home_page.dart:145-290, 1020-1045, 1575-1595`
- **建议最小改法**：
  1. `L1581` 日分组头文案在当日存在退款或支出时改为 `净支出 ...`。
  2. `ledger_book_switcher` 点击弹出快速切换抽屉：列出全部账本供一键 `switchBook`，底部固定「管理账本」按钮跳转 `BooksManagementPage`（`38:4540`）。
  3. `_openMonthPicker` 增加「按月 / 按年」切换与草稿态「取消 / 确定」底部按钮，取消不修改 `_selectedMonth`。
- **验收动作**：
  - 新增/运行 widget 测试：`cd app && flutter test test/ui/ledger_boundaries_test.dart`；验证点账本胶囊先出快切抽屉再点「管理账本」进管理页，点日期选择取消后月份不变。

### `F03` · 记一笔保存反馈统一、账本隔离与账户选择器增强
- **所属页面/域**：`05 · 记一笔（支出/收入/转账）` / `app-ui-ledger`
- **复杂度**：`M`
- **问题描述**（`I-09`, `I-10`, `C-05`, `S-11`）：①新建收入保存走 `showTreazureToast` 而支出/转账走 `showTreazureSavedToast`，同一入口体验割裂；②`_pickBook` 在用户保存前即全局 `c.switchBook`，取消记账导致底层页面静默串账本；③账户选择器标题未区分「扣款账户/收款账户」、信用卡缺额度副行、转账未标记/禁选已选对侧账户；④兜底异常直接展示 `e.toString()`。
- **原型依据**：`2:158`、`38:5319`、`38:5675`、`38:7427`、`45:9104`、`38:7554`、`108:1408`
- **代码落点**：`app/lib/ui/pages/transaction_editor_page.dart:313-445, 459-515, 700-730, 915-930`
- **建议最小改法**：
  1. `L702` 新建任意类型（含收入）统一调用 `showTreazureSavedToast(context)`；`L725` 将兜底 `e.toString()` 替换为可读中文提示「保存失败，请检查输入后重试」。
  2. `_pickBook` 改为记录目标 `_targetBookId` 草稿（或仅在确认保存时/返回后恢复原账本，避免取消抽屉后污染底层账本）；若暂需加载目标账本账户/分类，关闭未保存时自动切回初始账本。
  3. `_pickAccount` 按模式显示「扣款账户 / 收款账户 / 选择转出账户 / 选择转入账户」；`CREDIT` 账户增加「总额度 / 可用」副行；转账模式下置灰已选的对侧账户。
- **验收动作**：
  - 运行 `cd app && flutter test test/ui/record_transaction_sheet_test.dart`；补充用例验证：①新建收入弹出 `tx_saved_toast`；②记一笔切账本后点关闭不改变底层活跃账本；③转账选择转入账户时当前转出账户不可重复选。

### `F04` · 账单/退款详情删除反馈与退款抽屉规范对齐
- **所属页面/域**：`账单详情 / 退款详情 / 编辑与复制退款` / `app-ui-ledger`
- **复杂度**：`M`
- **问题描述**（`I-11`, `S-07`, `S-11`, `S-15`）：①删除后弹默认 Material `SnackBar`（`L252,267`）；②`mode == duplicate` 且原单已全额退款时仍预填金额允许点保存才报错；③再退抽屉缺「原额·已退·可退」三段摘要；④退款账户选择器为简陋 `ListTile` 且退款备注不支持选图；⑤「未找到该账单记录」态过于简陋。
- **原型依据**：`2:80`, `46:10361`, `48:11554`–`48:12057`, `48:12691`
- **代码落点**：`app/lib/ui/pages/transaction_detail_page.dart:245-295, 710-725, 946-1350`
- **建议最小改法**：
  1. 删除后的撤销反馈改用统一风格底部胶囊条或带样式 `SnackBar`（暖可可底 + 边框 + 撤销钮），移除裸 Material 样式。
  2. `_RefundEditorSheet`：`maxAmount <= 0` 时直接展示明确阻断横幅（「原账单已全额退款，无法再记退款」）并设 `confirmEnabled: false`；再退模式顶部展示「原额 · 已退 · 可退」三段摘要；编辑/复制模式增加原账单摘要条与「保存只更新这笔退款，不会发起真实退款」说明；统一备注+金额边框样式对齐记一笔，账户选择列表补齐图标与余额。
  3. 「未找到该账单记录」态补 `TactileCard` + 返回按钮。
- **验收动作**：
  - 运行 `cd app && flutter test test/ui/refund_flow_test.dart`；补充用例验证全额退款后点复制再记时保存按钮处于禁用态且展示阻断说明。

### `F05` · 搜索与筛选页跨账本回显、只读态、空态与反馈修复
- **所属页面/域**：`07 · 搜索与筛选` / `app-ui-ledger`
- **复杂度**：`S`
- **问题描述**（`I-12`, `C-06`, `S-07`, `S-15`）：①跨账本搜索选中外账本账户时胶囊退化为「已选账户 ▾」；②跨账本结果行全量误传当前账本 `c.isReadOnlyBook`；③空结果仅一行纯文本无插画与快捷重置按钮；④异常提示使用裸 `SnackBar`。
- **原型依据**：`2:320`, `38:5528`, `38:5210`
- **代码落点**：`app/lib/ui/pages/search_filter_page.dart:268-276, 530-545, 745-805`
- **建议最小改法**：
  1. `accountLabel` 优先从 `_multiBookSnapshot?.accounts` 查找账户名，回退 `c.accountById`。
  2. 列表行按 `item.row.bookId` 查询对应 `BookEntry.readOnly` 而非统一用 `c.isReadOnlyBook`。
  3. `L271` 改用 `showTreazureToast`。
  4. 空态封装 `TactileCard` + `LuoIllustration` +「重置筛选」快捷按钮（无结果态）与搜索引导文案（未输入无筛选态）。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/ledger_boundaries_test.dart` 并新增搜索页单测，验证跨账本账户名正确回显、只读账本行灰显而可写账本行正常、空态出现重置按钮。

---

## Group B · `app-ui-stats-assets`（统计、资产与账户编辑）

### `F06` · 统计页隐私掩码补齐、无账本/只读态与顶栏尺寸统一
- **所属页面/域**：`02 · 统计` / `app-ui-stats-assets`
- **复杂度**：`M`
- **问题描述**（`C-01`, `C-04`, `S-05`）：①`StatsPage` 全页完全未读取 `c.privacyMasked`，开启「默认隐藏金额」后仍明文展示结余/收入/支出/环图/趋势/分类排行全部金额；②无账本空态缺失，只读副本未向 Hero 透传 `readOnly: c.isReadOnlyBook`；③顶栏控件高度 `40px` 与明细/搜索/资产的 `38px` 不一致。
- **原型依据**：`3:151`、`2:2255`（D6 默认隐藏金额）、`48:18240`（`38×38`）
- **代码落点**：`app/lib/ui/pages/stats_page.dart:114, 870-920, 1184-1315, 1537-1910, 2181-2526`
- **建议最小改法**：
  1. 将 `masked: c.privacyMasked` 透传至 `_CompactBalanceSummaryCard`、`_CategoryBreakdownCard`、`_TrendChartCard`、`_CategoryRankRow`，开启掩码时全部金额替换为 `****`（保留百分比与图形比例）。
  2. `c.activeBookId == null` 时展示空账本引导卡片；向 `NotchedMascotHeroCard` 传入 `readOnly: c.isReadOnlyBook`。
  3. `_kTopControlHeight` 由 `40.0` 统一改为 `38.0`，移除 `L2513` 硬编码 `Color(0xFF3A2416)` 改用 `t.onAccentInk`。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/stats_filter_test.dart`；新增断言：`c.togglePrivacyMasked()` 后统计页所有金额文本均显示 `****`，不出现原始数字。

### `F07` · 统计页「已用本期收入」6 态规范对齐
- **所属页面/域**：`02 · 统计` / `app-ui-stats-assets`
- **复杂度**：`S`
- **问题描述**（`I-08`）：`stats_page.dart:812-814, 1566-1575` 用整数百分比（非 1 位小数），支出超收入时仅显超 100% 数字而非「支出超出收入 ¥X」，无收入有支出/本期无收支时仍渲染空进度条并退化为「暂无收入」。
- **原型依据**：`3:560`（`34:654-691` 统计 · 已用本期收入 6 态规则）
- **代码落点**：`app/lib/ui/pages/stats_page.dart:810-816, 1560-1735`
- **建议最小改法**：
  1. 用纯整数计算 1 位小数十分位百分比（`tenths = (expense * 1000 + income ~/ 2) ~/ income`，整除 10 显示整数如 `100%` / `0%`，否则 `${tenths ~/ 10}.${tenths % 10}%`）。
  2. 严格实现 6 态文案与进度条显隐：
     - 有收入且 `0 <= expense <= income`：显示进度条 + `已用本期收入 XX.X%`；
     - 有收入且 `expense > income`：进度条填满并用警示色 + `支出超出收入 ¥X`（掩码时 `****`）；
     - 无收入有支出：**隐藏进度条**，显示 `本期支出 ¥X`；
     - 无收入无支出：**隐藏进度条**，显示 `本期暂无收支`。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/stats_filter_test.dart`；为上述 6 态补充单元测试覆盖全部边界。

### `F08` · 资产页/账户编辑页已删账户自迁移 Bug 修复与深色模式修复
- **所属页面/域**：`03 · 资产`、`12 · 编辑账户` / `app-ui-stats-assets`
- **复杂度**：`M`
- **问题描述**（`I-01`, `S-03`, `S-13`）：①`accounts_page.dart:960` 点已删账户红卡把已删账户自身传入 `AccountEditorPage`，导致 `account_editor_page.dart:722` 将流水迁移给已删账户自身形成死循环；②新建账户态（`ex == null`）仍渲染无按钮的迁移红卡；③`accounts_page.dart:547` `+` 按钮在深色底 `t.surface` 上写死 `#3A2416` 导致图标不可见，且多处硬编码 `#3A2416`；④账户图标盒 `52×52` 内放 `19px` 图标比例失衡。
- **原型依据**：`3:293`、`2:794`
- **代码落点**：`app/lib/ui/pages/accounts_page.dart:540-560, 950-980, 1140-1210, 1430-1490`、`app/lib/ui/pages/account_editor_page.dart:245-260, 355-405, 660-740`
- **建议最小改法**：
  1. `accounts_page.dart:960` 点击已删账户迁移红卡时，弹出目标有效账户选择抽屉（从 `ownAccounts` 选目标账户）直接执行迁移，或传入首个有效账户而非已删账户本身。
  2. `account_editor_page.dart:664` 仅在 `ex != null && !ex.isDeleted` 且 `deletedWithTxs.any((d) => d.account.id != ex.id)` 时渲染迁移卡，并在反推期初（`L250`）增加 `targetInitial.abs() > kMaxAmount` 溢出校验。
  3. 将 `accounts_page.dart:547` 改为 `foregroundColor: canManageOwn ? t.ink : t.readOnlyInk`，替换 `L1147,1155,1202,1445,1480` 硬编码 `#3A2416` 为 `t.onAccentInk`；账户图标盒收敛为 `40×40`（图标 `20px`）；`account_editor_page.dart:377` `'Back'` 改为 `'返回'`。
- **验收动作**：
  - 新增 widget 测试验证：①删除带流水账户后点击资产页红卡可迁移到有效账户且红卡消失；②新建账户页不展示无按钮红卡；③深色模式下 `accounts_add_button` 前景色对比度正常（等于 `t.ink`）。

### `F09` · 资产页同步状态徽标对齐、新建账户 `E5` 分流与信用卡字段补齐
- **所属页面/域**：`03 · 资产`、`12 · 编辑账户` / `app-ui-stats-assets`
- **复杂度**：`M`
- **问题描述**（`I-13`, `I-21`, `C-02`, `C-12`, `S-06`）：①资产页顶栏个人图标缺少冲突/拒绝 `Badge.count`，与明细页不一致；②点 `+` 缺 `E5` 资金账户/信用卡两步分流抽屉；③信用卡编辑与额度弹窗存在错字「本额度」、`_setCreditLimitSheet` 提前 `pop` 且为裸 `AlertDialog`、缺「可用额度」只读预览与「每月还款日（1–31 日）」输入项（与 `F26` 协议衔接）；④Hero 胶囊「跨币种转账」在纯 CNY 账本易误导。
- **原型依据**：`3:293`, `38:2409`（`E5`）, `38:2300`（`E1`）, `38:2431`（`E6`）
- **代码落点**：`app/lib/ui/pages/accounts_page.dart:565-575, 780-810, 1785-1858`、`app/lib/ui/pages/account_editor_page.dart:555-595`
- **建议最小改法**：
  1. `accounts_profile_button` 补齐与 `ledger_profile_button` 一致的 `Badge.count`（冲突+拒绝总数）。
  2. 点 `+` 先弹 `E5` 贴底抽屉选择「资金账户 / 信用卡」，再携带初始 `accountType` 进入编辑器；Hero 胶囊文案改为「转账」（多币种时可显示「跨币种转账」）。
  3. 修复 `account_editor_page.dart:587` 与 `accounts_page.dart:1810` 错字「本额度」；`_setCreditLimitSheet` 改贴底抽屉并在 `await updateAccount` 成功后 `pop`；`AccountEditorPage` 信用卡区增加只读「可用额度」预览与「每月还款日（1–31 日）」可选输入（待 `F26` 就绪后落库）。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/stitch_redesign_test.dart`；新增用例验证点 `+` 弹出 `E5` 分流抽屉、有冲突时资产页个人图标展示红点计数。

---

## Group C · `app-ui-profile-books`（我的、登录、设置、多账本、成员与分类）

### `F10` · 分类删除补齐强二次确认 & 成员页破坏性操作与空输入修复
- **所属页面/域**：`13 · 二级分类管理`、`11 · 成员与共享` / `app-ui-profile-books`
- **复杂度**：`S`
- **问题描述**（`I-02`, `I-18`, `S-06`）：①`categories_page.dart:239-249` 点「删除该分类」直接软删无二次确认且无 `try/catch`；②`book_members_page.dart:97` 作废邀请码与 `L565` 取消所有权转让无二次确认与异常捕获；③`_respondTransferDialog`(`L247`) 使用未设样式的裸 `AlertDialog` 且空输入静默关闭无提示。
- **原型依据**：`2:866`, `2:704`, `2:2180`
- **代码落点**：`app/lib/ui/pages/categories_page.dart:235-255, 325`、`app/lib/ui/pages/book_members_page.dart:95-115, 245-295, 335, 560-570`
- **建议最小改法**：
  1. `categories_page.dart:245` 删除分类前弹出 `showCriticalConfirmDialog`（说明历史账单保留、含子分类时提示影响），并包裹 `try/catch` 反馈结果。
  2. `book_members_page.dart`：作废邀请码与取消转让前增补 `showCriticalConfirmDialog` 及 `SyncApiException` 捕获；`_respondTransferDialog` 改用 `TactileCard` 风格并对空编号展示内联错误提示。
  3. 同步将两页英文 `Tooltip('Back')` 改为 `'返回'`。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/ledger_boundaries_test.dart`；新增用例验证点「删除该分类」弹出强确认框，点取消不删除，点确认才删除。

### `F11` · 「04 我的」已登录/未登录信息架构收敛与指标热区打通
- **所属页面/域**：`04 · 我的` / `app-ui-profile-books`
- **复杂度**：`M`
- **问题描述**（`I-14`, `I-15`, `C-10`）：①已登录态沿用旧三栏 + 独立 `SettingsPage`，与最新原型 `3:412` 及本页游客态结构分裂；②游客态无直接「外观主题」入口（需猜点「默认隐藏金额」）；③同步中心卡三项指标（待上传/待确认冲突/无法同步）均不可点击跳转；④点身份卡跳设置页而非个人资料入口。
- **原型依据**：`3:412`, `38:2032`, `38:4409`
- **代码落点**：`app/lib/ui/pages/profile_mine_page.dart:90-100, 260-360, 725-1051, 1210-1280`
- **建议最小改法**：
  1. 将 `_SpaceMetricsBar` 三列分别包 `InkWell`：点「待上传」→ `SyncCenterPage`，点「待确认冲突」→ `ConflictsPage`，点「无法同步」→ `RejectedRowsPage`。
  2. 已登录态列表分组对齐 `3:412` 平铺结构（账本与共享：账本管理/分类管理/成员与共享；备份与同步：备份与恢复/账单导出/同步服务器/校准与重置/导出同步日志；隐私与账号：外观主题/默认隐藏金额开关/退出账号强确认），游客态在「隐私与账号」组显式补「手账外观主题」入口；保留 `SettingsPage` 类兼容旧路由/测试。
  3. 身份卡预留个人资料弹窗入口（`F27` 完成后接入昵称/头像编辑）。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/profile_sync_status_test.dart`；新增断言验证三项指标点击分别跳转空间同步/冲突/无法同步页，且游客态可直接看到主题切换入口。

### `F12` · 登录与注册页本机账本认领改显式确认 + 服务器 URL 严格校验
- **所属页面/域**：`08 · 登录与注册` / `app-ui-profile-books`
- **复杂度**：`S`
- **问题描述**（`I-14`, `I-16`）：①`_claimGuest = true` 默认自动认领上传离线账本，违背原型 `38:4426`「登录成功，本机账单不会自动上传」的显式确认；②`_applyServerUrl` 仅判非空，未校验 `http://` / `https://` 协议与合法主机。
- **原型依据**：`2:416`, `2:1678`, `38:4426`（同步本机账本？）
- **代码落点**：`app/lib/ui/pages/auth_page.dart:47, 81-98, 122-160, 176, 380-405`
- **建议最小改法**：
  1. `_claimGuest` 默认置 `false`（或在登录/注册成功后若存在 `_guestBooks`，弹出 `showCriticalConfirmDialog` 对应 `38:4426`：「本机账单不会自动上传，是否上传《XXX》并开启同步？」→ 暂不上传 / 上传此账本）。
  2. `_applyServerUrl` 与 `_testConnection` 复用 `Uri.tryParse` 校验 `http/https` 与非空 `host`；`L176` `'Back'` 改为 `'返回'`。
- **验收动作**：
  - 新增 widget 测试验证：输入非法 URL `abc` 点保存报错不写入；登录前不默认静默勾选认领（或登录后弹出显式认领确认框）。

### `F13` · 设置页退出导航闭环、JSON 导出补齐与深色图标修复
- **所属页面/域**：`09 · 设置` / `app-ui-profile-books`
- **复杂度**：`S`
- **问题描述**（`I-17`, `S-03`, `S-06`）：①退出账号后停留在设置页未回到「04 我的」未登录态；②「导出数据备份（CSV / JSON）」只导出 CSV 且无 `try/catch`；③`settings_export_logs_tile` 等行在深色模式下 `iconBg: t.surfaceSunken` + `t.onAccentInk` 导致图标不可见；④关于弹窗用裸 `AlertDialog`；⑤英文 `'Back'` Tooltip。
- **原型依据**：`2:1703`（A7 退出当前账号？）, `2:2160`（D2 导出备份）
- **代码落点**：`app/lib/ui/pages/settings_page.dart:231-250, 268, 415-485, 554-615`
- **建议最小改法**：
  1. 退出登录后执行 `if (context.mounted && Navigator.of(context).canPop()) Navigator.of(context).pop()` 返回「04 我的」（此时自动切换为未登录态）。
  2. 导出备份点击后提供 CSV / JSON 选择（分别调 `exportBookCsv` / `exportRescueJson`），全部导出加 `try/catch` + `showTreazureToast` 兜底。
  3. `_SettingsSquareIcon` 增加可选 `iconColor` 参数：对 `t.surfaceSunken` 及深色半透明底传 `t.ink`，确保深色模式高对比可见；关于弹窗改 `TactileCard` 风格；`'Back'` 改为 `'返回'`。
- **验收动作**：
  - 新增 widget 测试验证：退出账号确认后页面 `pop` 返回；深色模式下 `settings_export_logs_tile` 图标色为 `t.ink`。

### `F14` · 多账本管理页 `A8/A9` 防重入、文案自洽与抽屉化对齐
- **所属页面/域**：`10 · 多账本管理` / `app-ui-profile-books`
- **复杂度**：`S`
- **问题描述**（`I-18`, `S-06`）：①`A8` 新建账本缺提交防重入锁、异常兜底暴露 `e.toString()`；②同弹窗内写「个人账户不随账本共享」紧接「首个默认账户」输入框自相矛盾；③`A8/A9` 均为裸 `AlertDialog` 而非原型 390px 底部抽屉；④英文 `'Back'` Tooltip。
- **原型依据**：`2:605`, `2:1720`（A8）, `2:1741`（A9）
- **代码落点**：`app/lib/ui/pages/books_management_page.dart:90-350, 422`
- **建议最小改法**：
  1. `A8` 增加 `var creating = false` 防连点锁；`on Object` 异常改人性化提示「创建账本失败，请稍后重试」；在账户归属尚未重构前移除自相矛盾的「个人账户不随账本共享」静态文案（待决策项 2 拍板后再同步更新）。
  2. 将 `A8`/`A9` 改为 `showTreazureModalSheet` 贴底表单抽屉（配合 `viewInsets.bottom` 避让键盘）；`'Back'` 改为 `'返回'`。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/ledger_boundaries_test.dart`；验证连点「创建并切换」不重复创建多本账本。

---

## Group D · `app-ui-sync-recovery`（空间同步、快照、冲突、重连与重置）

### `F15` · 空间同步页状态机对齐、指标直达、深色修复与备份确认
- **所属页面/域**：`14 · 空间同步` / `app-ui-sync-recovery`
- **复杂度**：`M`
- **问题描述**（`I-15`, `I-19`, `C-02`, `S-03`）：①`statusHeadline` 缺失 `c.authRequired` 与 `hasSyncError` 状态，导致与「我的」页同步状态自相矛盾；②三列指标不可点；③只读态深色模式下 `_MetricCell` 标签用 `t.onAccentInk` 几乎不可见且分割线硬编码 `0xFFE2D49A`；④手动备份缺 `B7` 说明确认且错误框吐出 `'$e'`。
- **原型依据**：`2:1022`（触点 3/4/7）, `2:1880`（B7 创建云端备份）
- **代码落点**：`app/lib/ui/pages/sync_center_page.dart:71-145, 165, 290-345, 640-664`
- **建议最小改法**：
  1. 对齐 `ProfileMinePage` 的完整状态判定顺序：`readOnly → isGuest → isSyncingNow → isAuthRequired → isEpochPaused → hasSyncError → conflict/rejected → pending → 已同步`，登录过期时主按钮导流 `AuthPage(isReauth: true)`。
  2. 三列指标（待确认冲突/无法同步）包 `InkWell` 直达 `ConflictsPage` / `RejectedRowsPage`。
  3. 手动备份前弹 `showCriticalConfirmDialog`（对齐 `B7` 说明），失败使用 `humanizeApiError` 脱敏。
  4. `_MetricCell` 增加 `labelColor`（只读传 `t.readOnlyInk`），移除 `0xFFE2D49A` 改用 `t.ink.withValues(alpha: 0.16)`；`'Back'` 改 `'返回'`。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/profile_sync_status_test.dart`；补充用例验证 `authRequired == true` 时 `SyncCenterPage` 与 `ProfileMinePage` 均显示登录过期文案。

### `F16` · 云端快照页防重入/反馈补齐与预览页隐私掩码及币种修复
- **所属页面/域**：`15 · 云端快照与还原预览` / `app-ui-sync-recovery`
- **复杂度**：`S`
- **问题描述**（`I-19`, `C-01`, `C-08`, `S-06`）：①「立即创建云端备份」直连 `c.createManualSnapshot` 无防重入锁、无 `try/catch`、无成功/失败反馈；②上传 JSON 裸 `AlertDialog` 缺防重入锁与异常脱敏；③`SnapshotPreviewPage` 忽略 `c.privacyMasked` 明文显金额、硬编码用 `preview.book?.currency`、静默截断 50 笔流水无提示。
- **原型依据**：`2:1121`, `2:1902`, `2:2255`（D6）
- **代码落点**：`app/lib/ui/pages/snapshots_page.dart:68-135, 150-240, 695-765`
- **建议最小改法**：
  1. `SnapshotsPage` 增加 `_creating`/`_refreshing` 状态与 `try/catch` + Toast/错误横幅；上传 JSON 增加 `uploading` 锁并脱敏异常，外框改 `TactileCard` 风格。
  2. `SnapshotPreviewPage` 接入 `c.privacyMasked` 遮罩账户余额与流水金额；流水币种按 `preview.accounts` 映射该笔账单关联账户币种；当 `activeSnapTxs.length > 50` 时在底部渲染「仅预览前 50 笔，共 N 笔」提示。
  3. 英文 `'Back'` 改为 `'返回'`。
- **验收动作**：
  - 新增 widget 测试验证：开启 `privacyMasked` 后 `SnapshotPreviewPage` 金额均显示 `****`；超 50 笔时显示截断提示。

### `F17` · 冲突与合并页 GONE 重建确认、防重入、异常脱敏与币种修复
- **所属页面/域**：`16 · 待确认冲突与合并` / `app-ui-sync-recovery`
- **复杂度**：`S`
- **问题描述**（`I-20`, `C-08`）：①GONE「保留修改并作为新账单重建」无确认弹窗；②全部合并操作缺少 `_resolving` 防连点锁；③`_handleDiscardGone` 吐出原始 `e.toString()`；④`_buildFieldBlock` 金额硬编码用 `currentBook.currency`。
- **原型依据**：`2:1200`, `2:1954`–`2:1988`
- **代码落点**：`app/lib/ui/pages/conflicts_page.dart:42-145, 170, 665-685`
- **建议最小改法**：
  1. 增加 `String? _resolvingTicketId` 防止同一工单重复点击；`_handleRecreateGone` 增加 `showCriticalConfirmDialog` 说明将按新账单计入余额。
  2. `_handleDiscardGone` 异常捕获改为 `SyncApiException` 走 `humanizeApiError`，兜底改为「清理失败，请稍后重试」。
  3. 按 `rowMap['account_id']` 查找账户币种格式化金额，回退 `currentBook.currency`；`'Back'` 改 `'返回'`。
- **验收动作**：
  - 新增单测验证重建 GONE 工单前弹确认弹窗，且处理中按钮禁用。

### `F18` · 重连对齐向导补齐缺失分类重映射（解除死路）与异常脱敏
- **所属页面/域**：`17 · 重连对齐向导` / `app-ui-sync-recovery`
- **复杂度**：`M`
- **问题描述**（`I-03`, `I-20`, `C-08`）：①当云端还原导致离线新建账单的原**分类**不存在时，UI 仅提供账户重选下拉框而无分类重选，用户被永久卡死；②异常兜底吐出 `e.toString()`；③列表金额硬编码用 `currentBook.currency`。
- **原型依据**：`2:1274`, `2:2036`（C5 带入离线新建账单）
- **代码落点**：`app/lib/ui/pages/epoch_align_wizard_page.dart:110-125, 150, 500-573`
- **建议最小改法**：
  1. `_carryOverTile` 同时检测 `categoryMissing`（`tx.txType != TxType.transfer && tx.categoryId != null && !activeCats.any(...)`），存在时渲染「重选归属分类」下拉框（含「未分类」选项）并写入 `_remaps[tx.id]`；若 `activeAccs.isEmpty` 展示明确引导提示。
  2. `L118` 异常脱敏为中文提示；金额按原账户币种格式化；`'Back'` 改 `'返回'`。
- **验收动作**：
  - 构造离线新建账单引用已删分类的场景，验证向导展示分类重选下拉框且选择后可成功带入。

### `F19` · 无法同步账单修正页补齐转账转入账户重选（解除死路）与脱敏
- **所属页面/域**：`18 · 无法同步账单修正` / `app-ui-sync-recovery`
- **复杂度**：`S`
- **问题描述**（`I-04`, `I-20`）：①转账记录若 `toAccountId` 已删，表单仅提供单一账户下拉框并原样透传旧 `tx.toAccountId`，导致永久无法修复；②异常兜底暴露 `e.toString()`；③`discardRejectedRow` 缺 `try/catch`。
- **原型依据**：`2:1342`, `2:2120`
- **代码落点**：`app/lib/ui/pages/rejected_rows_page.dart:35-155, 190, 490-540`
- **建议最小改法**：
  1. 新增 `_selectedToAccountId` 状态并在 `_bindTransaction` 初始化；当 `tx.txType == TxType.transfer` 时渲染「重新选择转入账户」下拉框，校验 `_selectedToAccountId != null && _selectedToAccountId != _selectedAccountId` 后传入 `fixRejectedTransaction`。
  2. `L120` 异常脱敏，`L147` 补 `try/catch` + Toast；`'Back'` 改 `'返回'`。
- **验收动作**：
  - 构造 `toAccountId` 已删的被拒转账，验证页面显示转入账户下拉框、重选后保存成功。

### `F20` · 重置本机同步页补齐响应式监听与全量异常兜底
- **所属页面/域**：`19 · 重置本机同步` / `app-ui-sync-recovery`
- **复杂度**：`S`
- **问题描述**（`I-20`, `C-04`）：①`build` 未包 `ListenableBuilder(listenable: c)`，账本/权限变化不刷新；②`_runSafeCalibration` 与 `_runClearAndResync` 漏掉非 `SyncApiException` 异常兜底；③JSON/CSV/日志导出缺 `try/catch`。
- **原型依据**：`2:1428`, `2:2100`
- **代码落点**：`app/lib/ui/pages/sync_reset_page.dart:45-165, 350-415, 480`
- **建议最小改法**：
  1. `build` 最外层包裹 `ListenableBuilder(listenable: c, ...)`。
  2. 安全校准、清空重拉补充 `on Object` 捕获并设置可读 `_error`；3 处导出加 `try/catch` + `showTreazureToast`；`'Back'` 改 `'返回'`。
- **验收动作**：
  - 新增单测验证在 `SyncResetPage` 打开期间将账本切换为只读副本后页面即时切换为只读提示态。

---

## Group E · `app-shared-widgets`（设计系统主题、共用组件与插画规范）

### `F21` · 设计系统字体、语义色 Token、字阶与底栏/键盘规格对齐 `3:560`
- **所属页面/域**：`00 · 组件与角色规范` / `app-shared-widgets`
- **复杂度**：`M`
- **问题描述**（`S-01`, `S-02`, `S-03`, `S-04`, `S-14`）：①`pubspec.yaml` 未打包 `Noto Sans SC` / `Plus Jakarta Sans`；②`income (#3E9E35→#2F8A35)`、`coralInk (#8A251E→#A63832)` 色值偏差，且缺 `softMint`/`softButter`/`sheetCanvas (#F8F6EF)`/进度条轨道与超支色 Token；③缺 5 档字阶（17/22, 15/20, 13/18, 19/25, 15/21）；④底栏与金额键盘存在 1–4px 微差。
- **原型依据**：`3:560`（`34:611-639`, `38:4505`, `38:5674`）
- **代码落点**：`app/pubspec.yaml:75-113`、`app/lib/ui/theme/treazure_theme.dart:46-460`、`app/lib/ui/widgets/money_widgets.dart:240-390`、`app/lib/ui/pages/main_shell_page.dart:210-275`
- **建议最小改法**：
  1. 引入并声明 `Plus Jakarta Sans`（数字/金额）与 `Noto Sans SC`（或明确子集/权重文件）至 `pubspec.yaml` 及 `treazure_theme.dart` 金额/正文样式（若受包体体积限制，至少打包 `Plus Jakarta Sans` Bold/ExtraBold 用于全 App 金额，中文声明优先系统苹方/思源黑体）。
  2. 校准 `income = Color(0xFF2F8A35)`、`coralInk = Color(0xFFA63832)`，新增 `softMint` / `softButter` / `sheetCanvas` / `progressTrack` / `progressOver` Token（兼顾深浅双套）及 5 档字阶 Getter（`sectionTitle`, `listTitle`, `controlLabel`, `amountSub`, `amountList`），保持既有 Getter 向后兼容。
  3. 微调 `AmountKeypad` 按键 `h=50, r=13, hardMd` 及底栏 `h=60, label 12px, FAB 50×50`；移除 `category_appearance_picker.dart:209` 硬编码 `Colors.white` 改用 `t.surface`。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/stitch_redesign_test.dart test/ui/full_app_perf_and_transitions_test.dart`；核对 `TreazureTheme.light` 色值与 `3:560` 逐项一致。

### `F22` · 沉淀共用顶部返回钮、标准贴底抽屉壳与统一 Toast 样式
- **所属页面/域**：共用基础组件 / `app-shared-widgets`
- **复杂度**：`M`
- **问题描述**（`S-05`, `S-06`, `S-07`, `S-08`）：全 App 存在 3 套顶栏返回钮（12 页重复复制+英文 `'Back'`）、4 套底部抽屉底板与拖柄样式、`showTreazureSavedToast` 硬编码 `#3A2416`。
- **原型依据**：`48:18281`, `48:18476`, `48:18541`, `108:1408`
- **代码落点**：`app/lib/ui/widgets/tactile_components.dart:690-1015`、`app/lib/ui/widgets/filter_drawer_sheet.dart:360-405`
- **建议最小改法**：
  1. 在 `tactile_components.dart` 新增共用 `TreazureBackButton`（统一 `38×38`、手账描边、中文 Tooltip `'返回'`）与 `TreazureBottomSheetShell`（统一底板 `t.sheetCanvas` `#F8F6EF`、居中 `40×4` 拖柄、`SafeArea(top: false)`）。
  2. 将 `filter_drawer_sheet.dart` 切换至 `TreazureBottomSheetShell`（底板由白底对齐 `#F8F6EF`，拖柄宽对齐 `40`）。
  3. 消除 `showTreazureSavedToast` 硬编码 `Color(0xFF3A2416)`（改用 `t.isDark ? t.surfaceSunken : t.ink`）。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/stats_filter_test.dart test/ui/stitch_redesign_test.dart`；新增 `TreazureBackButton` 与 `TreazureBottomSheetShell` 组件测试。

### `F23` · 修复 `TreazureTransactionRow` 死参数与列表金额字阶 + 修复 `NoteImageSheet` 边框
- **所属页面/域**：共用流水行与备注抽屉 / `app-shared-widgets`
- **复杂度**：`S`
- **问题描述**（`C-07`, `S-04`, `S-12`）：①`TreazureTransactionRow` 声明了 `showFullDate`/`actorName`/`isSharedBook`/`showSyncBadges` 但在 `build` 中完全未使用；②流水金额使用 `18px w800` 偏大（原型 `15/21 Bold`）且退款徽标硬编码 `0xFFE0F5DA`；③`NoteImageSheet` 输入框未覆写 `enabledBorder`/`focusedBorder` 且删除图片钮用裸 `CircleAvatar`。
- **原型依据**：`48:18248`, `48:18568`, `48:18634`, `34:630`, `38:6061`
- **代码落点**：`app/lib/ui/widgets/transaction_row.dart:22-318`、`app/lib/ui/widgets/note_image_sheet.dart:260-318`
- **建议最小改法**：
  1. `TreazureTransactionRow`：当 `showFullDate` 为真时在账户旁或副行展示短日期；当 `isSharedBook` 且 `actorName` 非空时在副行轻展示记录人；金额改用列表金额字阶（`15px Bold`）；退款徽标改用 `t.softMint` 移除 `0xFFE0F5DA`。
  2. `NoteImageSheet`：`TextField` 显式设置 `enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false`；图片移除圆钮改为手账描边容器（`t.ink` 底 + `t.surface` 叉号）。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/refund_flow_test.dart test/ui/ledger_boundaries_test.dart`；新增单测断言 `showFullDate: true` 与 `isSharedBook: true` 真实渲染对应信息。

### `F24` · 统一 `NotchedMascotHeroCard` 形态与 `treazure_plugins` 日期时间抽屉
- **所属页面/域**：共用 Hero 卡与日期时间选择器 / `app-shared-widgets`
- **复杂度**：`M`
- **问题描述**（`I-22`, `S-08`, `S-09`）：①`NotchedMascotHeroCard` 传 `mascot` 时切斜缺口+叠 PNG、不传时画完整矩形+叠 SVG，与注释「不再切缺口」矛盾；②`showTreazureDateTimePicker` 为居中弹窗，缺少原型 `38:7579` 的「昨天/前天」快捷选项与滚轮选年月/时分。
- **原型依据**：`34:740`, `38:7579`–`38:7992`, `48:18476`
- **代码落点**：`app/lib/ui/widgets/luo_xiaohei_assets.dart:367-530`、`app/lib/ui/widgets/treazure_plugins.dart:684-1210`
- **建议最小改法**：
  1. `NotchedMascotHeroCard` 统一绘制完整圆角矩形（`notchHeight` 归零对齐正式原型 `34:740`），角色叠坐右上外沿；对齐全部 Hero 卡视觉形态。
  2. `showTreazureDateTimePicker` 改为贴底抽屉形态，补齐「今天 / 昨天 / 前天」三颗快捷胶囊，并支持点击年月/时分切换滚轮选择（`ListWheelScrollView`）。
- **验收动作**：
  - 执行 `cd app && flutter test test/ui/record_transaction_sheet_test.dart test/ui/stitch_redesign_test.dart`；新增用例验证点击「昨天」「前天」快捷选项正确回填日期。

---

## Group F · `app-controller-storage`（控制器与本地持久化）

### `F25` · 月度预算升级按 `(bookId, yearMonth)` 存储 + 已删账户迁移防自迁移守卫
- **所属页面/域**：控制器与本地存储 / `app-controller-storage`
- **复杂度**：`S`
- **问题描述**（`I-01`, `I-07`）：①`monthlyBudgets` 仅以 `bookId` 为键，修改某月预算会篡改全部历史月份；②`migrateDeletedAccountTransactions` 未校验 `fromAccountId == toAccountId` 或目标账户是否已删除，导致 UI 误传时静默自迁移。
- **原型依据**：`38:2384`（E4 月度预算）, `3:560`（`34:692`）
- **代码落点**：`app/lib/app/treazure_controller.dart:654-665, 1733-1748`、`app/lib/data/local/session_storage.dart:55-90`
- **建议最小改法**：
  1. `monthlyBudgetFor(String bookId, {String? yearMonth})` 与 `setMonthlyBudget(String bookId, int? minorUnits, {String? yearMonth})` 支持复合键 `'$bookId:$yearMonth'`，当指定月无值时兼容回退读取旧键 `bookId`（零破坏升级，保持旧调用编译通过）。
  2. `migrateDeletedAccountTransactions` 开头增加防御校验：若 `fromAccountId == toAccountId` 或目标账户不存在/已删除，抛出 `LedgerValidationException('请选择一个未删除的目标账户')`。
- **验收动作**：
  - 执行 `cd app && flutter test`（重点覆盖 controller 与 storage 单测）；新增单元测试断言：①2026-11 与 2026-12 预算互不影响；②迁移到自身或已删账户抛出 `LedgerValidationException`。

---

## Group G · `app-sync-protocol`（端云同步协议与后端接口）

### `F26` · 信用卡 `credit_limit` 与 `repayment_day` 纳入端云同步协议与快照
- **所属页面/域**：端云同步协议 / `app-sync-protocol`
- **复杂度**：`L`
- **问题描述**（`C-09`）：`creditLimit` 仅存本地未入同步协议，换机/重拉/快照还原必丢；`repayment_day`（每月还款日 1–31）在端云完全缺失。
- **原型依据**：`3:293`, `38:2300`（`E1`）, `38:2431`（`E6`）
- **代码落点**：
  - 客户端：`app/lib/data/local/tables/accounts_table.dart:24-28`、`app/lib/data/local/app_database.dart`、`app/lib/data/sync/row_codec.dart:90-102`
  - 服务端：新增 `server/src/main/resources/db/migration/V3__account_credit_fields.sql`、`server/src/main/java/com/isharechat/treazure/server/sync/SyncTable.java:31-43`、`server/src/main/java/com/isharechat/treazure/server/sync/SyncRowCodec.java:128-133`
- **建议最小改法**：
  1. 服务端 Flyway `V3` 给 `accounts` 新增 `credit_limit BIGINT NULL CHECK (credit_limit IS NULL OR credit_limit > 0)` 与 `repayment_day SMALLINT NULL CHECK (repayment_day IS NULL OR (repayment_day >= 1 AND repayment_day <= 31))`；`SyncTable.ACCOUNTS` 与 `SyncRowCodec` 纳入该两列及范围校验，确保快照导出/还原自动涵盖。
  2. 客户端 `accounts_table.dart` 新增 `IntColumn get repaymentDay => integer().nullable()();` 并完成 Drift Schema 升级迁移；`row_codec.dart` `accounts` 编解码纳入 `credit_limit` 与 `repayment_day`（兼容老服务端缺字段返回 `null`）。
- **验收动作**：
  - 服务端：`cd server && ./mvnw test`（含 Flyway 迁移与同步 push/pull/snapshot 集成测试，验证 `credit_limit`/`repayment_day` 往返无损且非法值 400 拦截）。
  - 客户端：`cd app && flutter test`（含 Drift 迁移与 `row_codec` 往返测试）。

### `F27` · 补齐「个人资料」修改（昵称与头像）后端契约与认证接口
- **所属页面/域**：账号资料接口 / `app-sync-protocol`
- **复杂度**：`M`
- **问题描述**（`I-14`）：原型 `38:4409`（个人资料）允许已登录用户修改昵称与头像，但服务端认证/用户控制器目前无更新接口。
- **原型依据**：`38:4409`（个人资料）、`3:412`（热区 `个人资料 · 账号设置`）
- **代码落点**：`server/src/main/java/com/isharechat/treazure/server/auth/`（新增 `PATCH /api/v1/auth/me` 或 `UserProfileController`）
- **建议最小改法**：
  1. 服务端新增鉴权接口 `PATCH /api/v1/auth/me`，支持更新 `displayName`（1–64 字符）与预设头像标识 `avatarKey`（校验合法白名单），返回更新后的用户信息。
  2. 同步补充单元测试与鉴权/边界测试（未登录 401、空昵称/超长 400）。
- **验收动作**：
  - 执行 `cd server && ./mvnw test`；验证更新昵称后重新拉取 `/auth/me` 及成员列表均返回新昵称。

---

## 2. 待产品决策项（严禁列入 FIX-LIST，拍板后再拆单）

以下 **4 项**涉及业务口径或顶层领域模型分歧，必须先由产品拍板：

| 决策编号 | 来源 | 分歧主题 | 选项 A（代码现状） | 选项 B（正式原型规范） | 阻塞影响与后续说明 |
|---|---|---|---|---|---|
| **PD-01** | 已知待拍板 ① | **跨月退款计算口径** | **SHARE-30 M6 现金口径**：原单保留毛额、退款月冲减当月支出 | **原型全期原单净额口径**（`3:2`, `46:10360`, `48:10878`）：退款始终冲减原支出净额 | **不论选 A 或 B，拍板后必须立刻立项修复两处已知数据矛盾 Bug（`C-03`）**：①跨月全额退款原单同时显示「全额退款」与非零毛额；②统计页分类排行之和 ≠ 环图总支出。 |
| **PD-02** | 已知待拍板 ② | **个人账户归属与账户级显式共享** | **随账本归属**：`accounts.book_id` 挂账本，作为账本骨架同步；共享资产为占位空实现 | **账户独立归个人 + 显式共享**（`3:560`, `3:293`, `38:4443`）：个人账户不随账本共享，用户按账户勾选对外只读共享 | 影响 DB 模型（`accounts.book_id` vs `user_id`）、同步与快照边界、以及 `38:4443`「共享哪些个人账户？」端云契约。 |
| **PD-03** | 审计补充建议 | **借入 / 借出个人债务领域** | 全栈 0 实现；资产页仅「总资产 / 总负债」两格 | 资产页 2×2 四宫格（`3:293`）含「总借入 / 总借出」并计入净资产公式 + `E2 · 借入与借出明细`（`38:2328`） | 需拍板：是否纳入 v1、采用独立债务表还是扩展账户类型、是否支持还款/收款结清流水与多端同步。 |
| **PD-04** | 审计补充建议 | **多币种 & 深色模式（「夜手账」）在 v1 的产品定位** | 代码已深度实现多币种独立统计与 `TreazureTheme.dark` 深色主题 | 原型 `3:560`（`3:564`, `38:4538`）标注「`v1 · 纯浅色手账`」与「`仅用人民币 ¥`」 | 建议确认：**保留多币种与深色模式作为已落地增强能力**（本清单 `F08`/`F13`/`F15`/`F21` 已默认按保留深色模式修复可见性缺陷），或明确裁剪范围以精简设置与账户表单。 |
