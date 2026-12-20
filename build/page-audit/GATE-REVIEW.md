# Treazure 交付门禁复核报告 · Wave 1+2（GATE-REVIEW）

> **审查日期**：2026-12-20  
> **审查角色**：交付门禁审查员（Antigravity · 只读审查）  
> **复核基线**：`develop` HEAD `5fdcb16f069f3f533f4b3356439913759bd0b19f`（覆盖 `fca65ea..5fdcb16` 全部 Wave 1+2 合入）  
> **复核基准**：[`FIX-LIST.md`](file:///Users/kyle/Projects.localized/treazure/build/page-audit/FIX-LIST.md)（`F01`–`F27`，A–G 七组正交修复）  
> **参考材料**：[`PAGE-AUDIT.md`](file:///Users/kyle/Projects.localized/treazure/build/page-audit/PAGE-AUDIT.md)、[`DEEP-AUDIT-INTERACTION.md`](file:///Users/kyle/Projects.localized/treazure/build/page-audit/DEEP-AUDIT-INTERACTION.md)、[`DEEP-AUDIT-STYLE.md`](file:///Users/kyle/Projects.localized/treazure/build/page-audit/DEEP-AUDIT-STYLE.md)

---

## 1. 总体结论：**PASS**

| 维度 | 结果 | 详情 |
|---|---|---|
| **总体门禁判定** | **PASS** | `F01`–`F27` 全部落地（**23 项 `fixed`**，**4 项 `partial`**，**0 项 `not_fixed`**，**0 项 `regressed`**），4 项 `partial` 均已明确说明原因且无阻塞性缺陷。 |
| **客户端静态分析** | **PASS（0 issues）** | `app/` 下执行 `dart analyze --fatal-infos --fatal-warnings` 退出码 `0`（`No issues found!`）。 |
| **客户端全量测试** | **PASS（282 pass / 1 skip / 0 fail）** | `app/` 下执行 `flutter test --reporter=compact` 耗时 23s，全绿；唯一 skip 为 `app/test/e2e/multi_client_e2e_test.dart:37`（需环境变量 `TREAZURE_E2E_URL`）。 |
| **服务端测试** | **已验证（93/93）** | 沿用交付基线本地 Docker 验证结果（含 `5fdcb16` 更新的 `MigrationSchemaTest` V3 迁移与列/约束校验）。 |
| **全局代码卫生抽检** | **PASS** | `app/lib/ui/pages/` 下：`本额度` 错字 **0 处**、硬编码 `0xFF3A2416` **0 处**、英文 `'Back'` Tooltip **0 处**。 |

---

## 2. 逐项统计汇总（F01–F27）

| 状态 | 数量 | 条目编号 |
|---|---:|---|
| `fixed` | **23** | `F01`–`F20`, `F22`, `F23`, `F24` |
| `partial` | **4** | `F21`（字体未打包 `.ttf`，采用 fallback 策略）、`F25`（实现完整，缺独立 controller 单测）、`F26`（端云实现完整，缺协议往返单测）、`F27`（服务端端点落地，缺 `AuthApiTest` PATCH 用例；客户端接线在途不计失败） |
| `not_fixed` | **0** | — |
| `regressed` | **0** | — |
| **合计** | **27** | — |

---

## 3. F01–F27 逐项复核明细

### Group A · `app-ui-ledger`（commit `13855d4` / merge `d4aa9c1`）

| 编号 | 状态 | 代码落点与核验证据 | 测试覆盖证据 |
|---|---|---|---|
| **F01** | `fixed` | `app/lib/ui/pages/ledger_home_page.dart:1098-1110, 1405-1580, 1913-2116`：<br>①按 `yearMonth` 复合键读取预算；未设预算隐藏 `ledger_budget_progress_bar`；`monthExpense <= 0` 时 `budgetWidthFactor == 0.0`（移除 `0.06` 下限）；超支显示 `超预算 ${formatMoney(monthExpense - budget)}` 并以 `t.progressOver` 填满；<br>②`_BudgetEditorSheet` 改用 `showTreazureModalSheet` + `TreazureBottomSheetShell`；<br>③月收入/月支出双格复用 `SummaryMoneyCell`。 | `app/test/ui/ledger_boundaries_test.dart`：`F01: 月度预算 5 态、贴底抽屉按月隔离与 SummaryMoneyCell 复用` |
| **F02** | `fixed` | `app/lib/ui/pages/ledger_home_page.dart:137-460, 1773`：<br>①日分组头改为 `净支出 ...`；<br>②`ledger_book_switcher` 弹出 `_openBookSwitcherSheet` 快切抽屉，支持一键切换账本，底部固定「管理账本」跳 `BooksManagementPage`；<br>③`_openMonthPicker` 增加「按月 / 按年」模式切换与草稿态「取消 / 确定」提交语义。 | `app/test/ui/ledger_boundaries_test.dart`：`F02: 账本快切抽屉切换/管理跳转，日期选择器按月/按年且取消不改月份`（含 `F01` 断言 `净支出`） |
| **F03** | `fixed` | `app/lib/ui/pages/transaction_editor_page.dart:355-510, 813-832, 895-905, 1268-1274`：<br>①新建全部类型（含收入）统一调 `showTreazureSavedToast`；兜底异常脱敏为 `'保存失败，请检查输入后重试'`；<br>②`_pickBook` 取消关闭或系统返回时通过 `_closeWithoutSaving` / `PopScope.onPopInvokedWithResult` 自动恢复初始账本，不污染底层页面；<br>③`_pickAccount` 按模式区分「扣款/收款/转出/转入」标题，`CREDIT` 显示「总额度 / 可用」副行，转账置灰并禁用对侧已选账户。 | `app/test/ui/record_transaction_sheet_test.dart`：`F03: 新建收入弹出 tx_saved_toast、切账本关闭不串账本、账户选择器标题与信用卡额度副行`、用例 `7.`（转账同账户拦截） |
| **F04** | `fixed` | `app/lib/ui/pages/transaction_detail_page.dart:263-306, 323-360, 1080-1142, 1290-1440`：<br>①删除撤销条改用统一手账胶囊样式 `SnackBar`（暖可可/深色底 + 描边 + `t.mint` 撤销钮）；<br>②`_RefundEditorSheet` 在 `maxAmount <= 0` 时展示阻断提示并禁用保存；再退展示「原额·已退·可退」三段摘要；编辑/复制展示原单摘要与非真实退款说明；支持 `NoteImageSheet` 选图；账户选择补齐类型图标与余额；<br>③未找到记录态改为 `TactileCard(key: 'tx_detail_not_found_card')` + `TreazureBackButton`。 | `app/test/ui/refund_flow_test.dart`：`F04: 再退三段摘要、编辑原单摘要说明、退款账户余额与未找到空态卡片`、`退款详情复制再记（预填草稿不落库、超额与原账单全退拦截）与统一删除二次确认...` |
| **F05** | `fixed` | `app/lib/ui/pages/search_filter_page.dart:270, 517-535, 575, 751-815`：<br>①`resolveSelectedAccountName` 优先查 `_multiBookSnapshot?.accounts`，回退 `c.accountById`；<br>②列表行 `rowReadOnly` 按 `booksById[item.row.bookId]?.readOnly` 独立判定；<br>③异常提示改用 `showTreazureToast`；<br>④空态封装 `TactileCard(key: 'search_empty_card')` + `LuoIllustration` + 有筛选时的「重置筛选」按钮；顶栏复用 `TreazureBackButton`。 | `app/test/ui/ledger_boundaries_test.dart`：`F05: 搜索页跨账本外账本账户名回显与按行独立只读态`、`搜索空态不显示结果数量或重复提示` |

### Group B · `app-ui-stats-assets`（commit `85cec49` / merge `a613a93`）

| 编号 | 状态 | 代码落点与核验证据 | 测试覆盖证据 |
|---|---|---|---|
| **F06** | `fixed` | `app/lib/ui/pages/stats_page.dart:115, 836, 889-974, 1611-1655`：<br>①全页将 `masked: c.privacyMasked` 透传至结余卡、分类环图、趋势图与分类排行行；<br>②`activeBookId == null` 补齐空账本引导卡；向 `NotchedMascotHeroCard` 透传 `readOnly: c.isReadOnlyBook`；<br>③`_kTopControlHeight` 统一为 `38.0`，无硬编码 `#3A2416`。 | `app/test/ui/stats_assets_f06_f09_test.dart`：`F06 & F07 · 统计页隐私掩码全覆盖、无账本空态、顶栏 38px 与 6 态渲染` |
| **F07** | `fixed` | `app/lib/ui/pages/stats_page.dart:1530-1608`：<br>`StatsExpenseRatioDisplay.compute` 使用纯整数十分位算法 `((expenseTotal * 1000 + incomeTotal ~/ 2) ~/ incomeTotal)`，严格覆盖全部 6 态（正常 0%/1 位小数/100%、超收入 `支出超出收入 ¥X` 填满警示条、无收入有支出隐藏进度条显 `本期支出 ¥X`、无收支隐藏进度条显 `本期暂无收支`）并支持隐私掩码。 | `app/test/ui/stats_assets_f06_f09_test.dart`：`F07 · 「已用本期收入」6 态纯整数计算规则`（`覆盖全部 6 态与隐私掩码`）及 `F06 & F07` widget 断言 |
| **F08** | `fixed` | `app/lib/ui/pages/accounts_page.dart:195-340, 540-570, 1608-1660`、`app/lib/ui/pages/account_editor_page.dart:245-260, 420-450, 660-740`：<br>①点击已删账户红卡弹出 `_openDeletedAccountMigrationSheet` 从有效 `ownAccounts` 选目标直接迁移，彻底杜绝自迁移死循环；<br>②`AccountEditorPage` 新建态（`ex == null`）或已删态隐藏迁移卡，反推期初增补 `kMaxAmount` 溢出校验；<br>③深色模式 `+` 按钮改用 `t.ink`/`t.readOnlyInk`，硬编码 `#3A2416` 全部替换为 `t.onAccentInk`，图标盒收敛为 `40×40`（图标 `20px`），返回钮使用 `TreazureBackButton`（中文 `'返回'`）。 | `app/test/ui/stats_assets_f06_f09_test.dart`：`F08 · 已删账户迁移闭环（不自迁移）、新建态隐藏迁移卡、深色模式 + 按钮对比度与中文返回` |
| **F09** | `fixed` | `app/lib/ui/pages/accounts_page.dart:139-192, 565-580, 1729-1760, 1959-2085`、`account_editor_page.dart:500-615`、`ledger_dao.dart:248-390`、`treazure_controller.dart:1590-1638`：<br>①`accounts_profile_button` 接入 `badgeCount` 展示冲突+拒绝计数红点；<br>②点 `+` 先弹 `E5` 分流抽屉（资金账户 / 信用卡）；Hero 胶囊单币种显示「转账」、多币种显示「跨币种转账」；<br>③清除「本额度」错字；`_CreditLimitSheet` 改用 `TreazureBottomSheetShell` 并在 `await updateAccount` 成功后 `pop`；`AccountEditorPage` 补齐只读「可用额度」预览与「每月还款日（1–31 日）」输入并完整打通 DAO/Controller 持久化。 | `app/test/ui/stats_assets_f06_f09_test.dart`：`F09 · E5 信用卡分流、可用额度预览、每月还款日持久化与顶栏同步冲突徽标`；`app/test/database/ledger_dao_test.dart`：`createAccount 支持可选 repaymentDay 与 null，且拒绝非法值与非信用卡账户` |

### Group C · `app-ui-profile-books`（commits `e4ea12a`, `51d1769`, `d2edebb` / merges `6e43fee`, `5482c83`）

| 编号 | 状态 | 代码落点与核验证据 | 测试覆盖证据 |
|---|---|---|---|
| **F10** | `fixed` | `app/lib/ui/pages/categories_page.dart:245-295`、`app/lib/ui/pages/book_members_page.dart:101-148, 280-360`：<br>①删除分类前弹出 `showCriticalConfirmDialog`（含子分类及历史账单保留说明）并包裹 `try/catch` + Toast；<br>②作废邀请码与 `_cancelTransfer` 均增补 `showCriticalConfirmDialog` 与异常捕获；<br>③`_respondTransferDialog` 改为 `TactileCard` 风格并对空编号显示内联 `errorText`；两页均使用 `TreazureBackButton`（中文 `'返回'`）。 | `app/test/ui/group_c2_simple_fixes_test.dart`：`F10 分类删除：弹强确认框，取消不删除，确认才删除`（注：成员作废/取消转让为代码审阅核验，建议后续补 widget 用例） |
| **F11** | `fixed` | `app/lib/ui/pages/profile_mine_page.dart:86-160, 725-820, 941-1280, 1459-1535`：<br>①`_SpaceMetricsBar` 三项指标（`mine_metric_pending` / `mine_metric_conflicts` / `mine_metric_rejected`）支持点击直达空间同步/冲突/无法同步页；<br>②已登录态与游客态统一为平铺三组信息架构（账本与共享 / 备份与同步 / 隐私与账号），游客态显式展示「手账外观主题」入口；保留 `SettingsPage` 兼容旧路由；<br>③身份条点击弹出 `mine_profile_sheet` 个人资料抽屉（预留 F27 客户端接线）。 | `app/test/ui/profile_sync_status_test.dart`：`7) F11 同步中心三项指标热区点击直达空间同步、冲突与无法同步页`、`8) F11 已登录平铺三组信息架构、个人资料抽屉、主题/隐私切换与退出强确认`、`9) F11 游客态在「隐私与账号」组显式展示主题切换入口并可切换外观` |
| **F12** | `fixed` | `app/lib/ui/pages/auth_page.dart:48, 82-145, 194`：<br>①`_claimGuest` 默认置 `false`，不再静默认领上传本地离线账本；<br>②`_isValidServerUrl` 在保存、测连与提交前严格校验 `http/https` 与非空 `host`；顶栏复用 `TreazureBackButton`。 | `app/test/ui/group_c2_simple_fixes_test.dart`：`F12 登录页：离线账本认领默认不勾选`、`F12 服务器地址：非法 URL 保存报错且不写入` |
| **F13** | `fixed` | `app/lib/ui/pages/settings_page.dart:229-310, 495-520, 606-666`：<br>①退出账号确认并完成 `c.logout()` 后自动 `Navigator.of(context).pop()` 返回「我的」页；<br>②`_openExportSheet` 补齐 CSV 与 JSON（`exportRescueJson`）双格式选择，全部导出与日志导出包裹 `try/catch` + Toast；<br>③`_SettingsSquareIcon` 在深色模式 `surfaceSunken` 或半透明底上自动切为 `t.ink` 高对比；关于弹窗改 `showCriticalConfirmDialog` 风格；顶栏复用 `TreazureBackButton`。 | `app/test/ui/group_c2_simple_fixes_test.dart`：`F13 深色模式：导出日志行图标使用 t.ink 高对比`、`F13 退出账号：确认后返回「我的」页（pop 闭环）` |
| **F14** | `fixed` | `app/lib/ui/pages/books_management_page.dart:115-350, 489`：<br>①`A8` 新建账本增加 `creating` 防重入锁、兜底异常脱敏为 `'创建账本失败，请稍后重试'`、移除自相矛盾的「个人账户不随账本共享」静态文案；<br>②`A8` 与 `A9` 均改为 `showTreazureModalSheet` + `TreazureBottomSheetShell` 贴底抽屉并适配 `viewInsets.bottom`；顶栏复用 `TreazureBackButton`。 | `app/test/ui/group_c2_simple_fixes_test.dart`：`F14 新建账本：连点「创建并切换」只创建一本`；`app/test/ui/pages_10_to_14_test.dart` |

### Group D · `app-ui-sync-recovery`（commits `4a4a177`, `12eb24d` / merges `b1ba0d0`, `004a870`）

| 编号 | 状态 | 代码落点与核验证据 | 测试覆盖证据 |
|---|---|---|---|
| **F15** | `fixed` | `app/lib/ui/pages/sync_center_page.dart:72-145, 200-255, 347-445`：<br>①完整对齐 `ProfileMinePage` 状态机（含 `isAuthRequired` 与 `hasSyncError`），登录过期主按钮导流 `AuthPage(isReauth: true)`；<br>②待确认冲突与无法同步指标格支持点击直达 `ConflictsPage` / `RejectedRowsPage`；<br>③手动备份增加 B7 风格 `showCriticalConfirmDialog` 确认与 `humanizeApiError` 脱敏；<br>④`_MetricCell` 增加 `labelColor`（只读态 `t.readOnlyInk`），分割线改为 `t.ink.withValues(alpha: 0.16)`；顶栏复用 `TreazureBackButton`。 | `app/test/ui/profile_sync_status_test.dart`：`7) F15 空间同步页状态机与我的页对齐：登录过期与网络失败一致且主按钮导流重新登录`、`8) F15 空间同步页指标直达、手动备份 B7 确认与异常脱敏、深色只读态对比度修复` |
| **F16** | `fixed` | `app/lib/ui/pages/snapshots_page.dart:68-215, 281-287, 427-436, 550-560, 826-910`：<br>①增加 `_creating`/`_refreshing` 防重入锁与 `try/catch` 反馈；上传 JSON 弹窗增加 `uploading` 锁、异常脱敏及手账描边样式（注：仍用带手账 `RoundedRectangleBorder` 的 `AlertDialog` 壳，视觉与交互均已收敛）；<br>②`SnapshotPreviewPage` 全面接入 `c.privacyMasked` 遮罩金额、按 `snapAccountCurrency` 映射流水币种、超 50 笔渲染 `仅预览前 50 笔，共 N 笔` 截断提示，返回 Tooltip 改为 `'返回'`。 | `app/test/ui/pages_15_to_19_test.dart`：`F16 快照预览：开启隐私掩码后金额全部脱敏，不泄露明文金额`、`F16 快照预览：超 50 笔流水截断展示并提示总笔数` |
| **F17** | `fixed` | `app/lib/ui/pages/conflicts_page.dart:41-198, 387`：<br>①增加 `_resolvingTicketId` 防连点锁并在处理中禁用合并操作按钮；<br>②`_handleRecreateGone` 增加 `showCriticalConfirmDialog` 说明将作为新账单计入余额；<br>③`_handleDiscardGone` 区分 `SyncApiException` 与兜底文案 `'清理失败，请稍后重试'`；<br>④`_currencyForAccount` 按冲突行 `account_id` 查账户币种；返回 Tooltip 改为 `'返回'`。 | `app/test/ui/pages_15_to_19_test.dart`：`F17 冲突 GONE 重建：先弹确认弹窗，取消不重建，确认后处理中禁用` |
| **F18** | `fixed` | `app/lib/ui/pages/epoch_align_wizard_page.dart:37, 103-155, 495-640`：<br>①`_carryOverTile` 同时检测缺失分类并渲染 `align_remap_category_${tx.id}` 下拉框（支持有效同类型分类与「未分类」哨兵），彻底解除离线新建账单分类丢失死路；无可用账户时展示明确引导提示 `align_no_active_accounts_hint_${tx.id}`；<br>②异常兜底脱敏，列表金额按原账户币种格式化，顶栏复用 `TreazureBackButton`。 | `app/test/ui/pages_15_to_19_test.dart`：`17-F18 重连对齐向导：缺失分类支持重选有效分类或未分类并成功带入，金额按原账户币种格式化`、`17-F18 重连对齐向导：无可用账户时展示引导提示且非 API 异常脱敏` |
| **F19** | `fixed` | `app/lib/ui/pages/rejected_rows_page.dart:38, 70-75, 110-183, 520-537`：<br>①新增 `_selectedToAccountId` 与 `rejected_fix_to_account_dropdown` 下拉框，校验转入账户有效且不等于转出账户后传入 `fixRejectedTransaction`，解除转账目标已删死路；<br>②保存异常脱敏，`discardRejectedRow` 包裹 `try/catch` + Toast，返回 Tooltip 改为 `'返回'`。 | `app/test/ui/pages_15_to_19_test.dart`：`F19 无法同步转账：转入账户已删时提供重选下拉，重选后可保存` |
| **F20** | `fixed` | `app/lib/ui/pages/sync_reset_page.dart:58-62, 131-169, 379-420`：<br>①`build` 最外层包裹 `ListenableBuilder(listenable: widget.controller)` 响应账本/只读态变更；<br>②安全校准与清空重拉补充 `on Object` 兜底；`_exportSafely` 统一包裹 JSON/CSV/日志导出并 Toast 提示；返回 Tooltip 改为 `'返回'`。 | `app/test/ui/pages_15_to_19_test.dart`：`F20 校准与重置：页面打开期间切为只读副本即时切换只读提示态` |

### Group E · `app-shared-widgets`（commits `1520f75`, `044dfa0` / merges `b32d29c`, `be74d47`）

| 编号 | 状态 | 代码落点与核验证据 | 测试覆盖证据 |
|---|---|---|---|
| **F21** | `partial` | **已落地**：`app/lib/ui/theme/treazure_theme.dart` 校准 `income (#2F8A35)`、`coralInk (#A63832)`，新增 `softMint` / `softButter` / `sheetCanvas (#F8F6EF)` / `progressTrack` / `progressOver`（浅/深双套 + `copyWith`/`lerp`）及 5 档字阶（`sectionTitle` 17/22、`listTitle` 15/20、`controlLabel` 13/18、`amountSub` 19/25、`amountList` 15/21）；`money_widgets.dart` 对齐 `AmountKeypad`（`h=50, r=13, hardMd`, 保存键 `h=108`）；`main_shell_page.dart` 对齐底栏（`h=60, label 12px, FAB 50×50` 且保留三项等宽热区）；`category_appearance_picker.dart:209` 移除 `Colors.white`。<br>**Partial 原因**：`app/pubspec.yaml:78-79` 未实际打包 `Plus Jakarta Sans` / `Noto Sans SC` 本地 `.ttf` 字体资源，而是通过 `fontFamilyFallback` 回退系统字体（已注明系包体与测试字体注入权衡，不阻塞发布）。 | `app/test/ui/shared_widgets_spec_test.dart`：`F21 · 设计系统 Token、字阶与键盘规格对齐 3:560`（3 个用例全绿） |
| **F22** | `fixed` | `app/lib/ui/widgets/tactile_components.dart` 新增 `TreazureBackButton`（`38×38`、手账描边、中文 `'返回'` Tooltip）与 `TreazureBottomSheetShell`（`t.sheetCanvas` 底板、`40×4` 拖柄、`SafeArea(top: false)`），消除 `showTreazureSavedToast` 硬编码 `#3A2416`；`filter_drawer_sheet.dart` 切换至 `TreazureBottomSheetShell`。 | `app/test/ui/shared_widgets_spec_test.dart`：`F22 · TreazureBackButton、TreazureBottomSheetShell 与统一 Toast`（3 个用例全绿） |
| **F23** | `fixed` | `app/lib/ui/widgets/transaction_row.dart:181-315` 启用 `showFullDate`、`actorName` + `isSharedBook` 及 `showSyncBadges` 渲染，列表金额统一改为 `MoneySize.list`（`15/21 Bold`），退款徽标改用 `t.softMint`；`note_image_sheet.dart:245-301` 禁用 `TextField` 冗余边框并改用手账描边移除圆钮。 | `app/test/ui/shared_widgets_spec_test.dart`：`F23 · TreazureTransactionRow 参数生效与字阶 + NoteImageSheet 边框`（2 个用例全绿） |
| **F24** | `fixed` | `app/lib/ui/widgets/luo_xiaohei_assets.dart:412-514` 统一 `NotchedMascotHeroCard` 绘制完整圆角矩形（`notchHeight = 0`）；`treazure_plugins.dart:684-1065` 将 `showTreazureDateTimePicker` 改为贴底抽屉，补齐「今天 / 昨天 / 前天」快捷项及 `ListWheelScrollView` 年月/时分滚轮选择。 | `app/test/ui/shared_widgets_spec_test.dart`：`F24 · NotchedMascotHeroCard 统一完整矩形 + 日期时间贴底抽屉快捷项与滚轮`（2 个用例全绿） |

### Group F · `app-controller-storage`（commits `cad0d93`, `10191eb` / merge `df0620a`）

| 编号 | 状态 | 代码落点与核验证据 | 测试覆盖证据 |
|---|---|---|---|
| **F25** | `partial` | **已落地**：`app/lib/app/treazure_controller.dart:404-408, 658-671, 1746-1751` 实现 `monthlyBudgetFor`/`setMonthlyBudget` 按 `'$bookId:$yearMonth'` 复合键读写并兼容回退旧 `bookId` 键；`migrateDeletedAccountTransactions` 开头校验 `fromAccountId == toAccountId` 或目标账户不存在/已删除，抛出 `LedgerValidationException('请选择一个未删除的目标账户')`；`session_storage.dart:63-66` 同步更新文档说明。<br>**Partial 原因**：代码实现完整，且按月隔离与正常迁移已在 `F01`/`F08` UI 测试中间接走通；但尚缺独立控制器单元测试直接断言「跨月（如 2026-11 vs 2026-12）预算互不影响 + 旧键回退」以及「自迁移/迁移至已删账户抛出 `LedgerValidationException`」。 | 间接覆盖：`app/test/ui/ledger_boundaries_test.dart`（`F01`）、`app/test/ui/stats_assets_f06_f09_test.dart`（`F08`）；缺 controller 级直测用例 |

### Group G · `app-sync-protocol`（commits `6c45b12`, `4c05b55`, `5fdcb16` / merge `7994c79`）

| 编号 | 状态 | 代码落点与核验证据 | 测试覆盖证据 |
|---|---|---|---|
| **F26** | `partial` | **已落地**：<br>①服务端：`V3__account_credit_fields.sql` 新增 `accounts.credit_limit` / `accounts.repayment_day` 列及 CHECK 约束；`SyncTable.ACCOUNTS` 与 `SyncRowCodec.validateEffective` 纳入两列并校验范围（`credit_limit ∈ [1, MAX_AMOUNT]`、`repayment_day ∈ [1, 31]`、仅 `CREDIT` 可设）；`PullService` / `SyncSnapshotService` / `RestoreService` 通过 `SyncTable.values()` 自动涵盖；<br>②客户端：`accounts_table.dart` 新增 `repaymentDay`，`app_database.dart` 升级 schema v4（含 `from3To4` 迁移与 `schema_v4.dart`），`row_codec.dart` 纳入 `credit_limit` 与 `repayment_day`；`85cec49` 已补齐 DAO/Controller/UI 读写。<br>**Partial 原因**：端云代码完整落地，但 `app/test/sync/` 尚未补 `SyncRowCodec` 编解码往返单测，服务端 `server/src/test/` 尚未补 push/pull/snapshot 往返及非法值 400 集成测试（仅校验了 DB Schema 与本地 DAO/UI）。 | `app/test/database/schema_test.dart`（`v4 accounts 表包含可空信用卡额度与每月还款日`）、`app/test/database/ledger_dao_test.dart`（`createAccount 支持可选 repaymentDay...`）、`app/test/ui/stats_assets_f06_f09_test.dart`（`F09`）、`server/src/test/.../MigrationSchemaTest.java`（`flywayRecordedAllMigrations`、`v3CreditFieldsAndAvatarKeyPresent`） |
| **F27** | `partial` | **已落地（服务端）**：`V3__account_credit_fields.sql` 新增 `users.avatar_key VARCHAR(32)`；`AuthController.java` 新增 `@PatchMapping("/me")` 并在 `GET/PATCH /api/v1/auth/me` 返回 `avatar_key`；`AuthService.java` 实现 `updateProfile`（校验非空请求体、`displayName` 1–64 码点、`avatarKey` 9 项白名单）；新增 `ProfileUpdateRequest`、`UserProfile`、`UserProfileRepository`。<br>**Partial 原因**：<br>①服务端 `AuthApiTest.java` 尚缺 `PATCH /api/v1/auth/me` 的 401/400/200 及成员列表回显测试；<br>②客户端 `PATCH /api/v1/auth/me` 接线正在独立 worktree 在途实施（按本次门禁范围不计入失败，见第 4 节）。 | `server/src/test/.../MigrationSchemaTest.java`（`v3CreditFieldsAndAvatarKeyPresent` 校验 `users.avatar_key` 列） |

---

## 4. 已知遗留与范围外事项（单列，不计入本次门禁失败）

1. **借入 / 借出（borrow/lend）领域缺失（产品决策项）**：
   - 现状：客户端与服务端均 0 实现（账户类型白名单仍为 `CASH / DEBIT / CREDIT / EWALLET / INVEST`），资产页 Hero 为「总资产 / 总负债」双格，无 `E2 · 借入与借出明细`（`38:2328`）与借贷计入净资产公式。
   - 归属：已纳入 **PD-03**，需产品拍板后独立排期。
2. **PD-01 … PD-04 待用户/产品决策**：
   - **PD-01（跨月退款计算口径）**：SHARE-30 M6 现金口径 vs 原型全期原单净额口径；拍板后需同步修复跨月全退显示与统计排行/环图口径差异（`C-03`）。
   - **PD-02（个人账户归属与账户级显式共享）**：`accounts.book_id` 随账本归属 vs 账户独立归个人 + `38:4443` 按账户显式共享。
   - **PD-03（借入 / 借出个人债务领域）**：是否纳入 v1、独立债务表 vs 扩展账户类型、结清流水与端云同步策略。
   - **PD-04（多币种 & 深色模式 v1 定位）**：确认保留现有多币种与「夜手账」深色模式作为增强能力，或裁剪范围。
3. **F27 客户端接线在途**：
   - 个人资料抽屉（`mine_profile_sheet`）已于 `F11` 预留入口，服务端 `PATCH /api/v1/auth/me` 已于 `F27` 合入 `develop`；客户端修改昵称/头像调用 `PATCH /api/v1/auth/me` 的接线任务正在独立 worktree 进行，本次门禁按约定不计入失败。

---

## 5. 后续加固建议（非阻塞，可在收尾迭代顺手补齐）

1. 为 **F25** 补 2 个 controller 单元测试：跨月预算独立读写/旧键回退、`migrateDeletedAccountTransactions` 自迁移与已删目标抛出 `LedgerValidationException`。
2. 为 **F26** 补客户端 `SyncRowCodec` 往返单测 + 服务端 `SyncApiTest` `credit_limit`/`repayment_day` push/pull/snapshot 往返与非法值拒收集成测试。
3. 为 **F27** 在服务端 `AuthApiTest` 补 `PATCH /api/v1/auth/me` 鉴权/校验/落库与成员列表同步测试（可随在途客户端接线验收一并补齐）。
4. 如后续决定打包品牌数字字体（**F21**），可引入 `Plus Jakarta Sans` Bold/ExtraBold 子集至 `app/pubspec.yaml`；若维持系统字体策略，当前 `fontFamilyFallback` 实现已足够稳定。
