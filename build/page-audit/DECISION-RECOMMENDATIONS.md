# Treazure 遗留决策事项最优方案建议（只读分析 · 基于 develop `7727034`）

> 来源：agy（Antigravity）决策分析 handoff `ctx_f95de78e3907` / task `task_eac2a2dcc990`，2026-12-20
> 状态：待用户拍板

## 一、推荐汇总表

| # | 决策事项 | 推荐方案 | 优先级 / 时机 | 预估工作量 | 风险等级 |
|---|---|---|---|---|---|
| 1 | **SHA-256 仓库 vs CI 门禁** | **选项 A：一次性转为 SHA-1**（重建远端仓库 + `fast-export/fast-import`） | **立即执行（最高优先）** | ~15 分钟 | 低（需重建本地 worktree） |
| 2 | **PD-01 跨月退款口径** | **选项 B：原型全期原单净额口径**（同步根治 `C-03` 两处数据矛盾） | **v1 发布前必做** | 0.5–1 人日（S/M） | 低（纯客户端，无 DB/协议变更） |
| 3 | **PD-02 账户归属与显式共享** | **v1 保持 `accounts.book_id` 随账本归属** + 收口占位入口；`38:4443` 排入 v1.5 只读投影或 v2 架构演进 | **v1 拍板定调 + 轻量收口** | v1 收口 0.5 人日（v1.5 共享 3–4 人日） | 低（避免动摇同步/快照基座） |
| 4 | **PD-03 借入/借出个人债务** | **v1 不纳入**（排入 v1.5/v2，采用独立 `debts` 表而非扩展 `accounts`） | **延后至 v1.5/v2** | 若纳入需 5–7 人日（L） | 纳入 v1 风险高（牵动全栈同步） |
| 5 | **PD-04 多币种与深色模式定位** | **保留为 v1 已落地增强能力**（更新设计规范口径，不裁剪） | **立即确认（零代码改动）** | 0 人日 | 无 |
| 6 | **F21 品牌字体** | **轻量打包 `Plus Jakarta Sans`（Bold/ExtraBold ~150KB）用于金额；中文维持系统字体回退**（不打包 Noto Sans SC） | **可选（v1 精修项）** | 0.5 人日（S） | 低（需回归 320×568 窄屏溢出） |
| 7 | **F25/F26/F27 测试加固** | **现在派 2 个并行只测 Worker 补齐**（将 3 项 `partial` 清零为 `fixed`） | **建议立即执行** | 0.5 人日（2 组并行） | 极低（纯测试，不改生产代码） |

## 二、逐项详细分析与执行步骤

### 1. SHA-256 仓库 vs CI 门禁
- **推荐方案**：**选项 A — 一次性将仓库转为 SHA-1，恢复 GitHub Actions 自动化 CI**。
- **理由**：
  1. 当前处于**历史最低迁移成本窗口**：`develop` 仅 52 个提交、`main` 仅 1 个提交、0 tag、0 外部协作者、0 开放 PR。一旦后续发版打 tag 或多人协作，重写成本将指数级上升。
  2. 选项 B（本地门禁）强依赖本机 Docker Desktop 与人工/Agent 纪律，无法为 PR/push 提供自动化防线；且 SHA-256 仓库在 GitHub 生态（Actions、Dependabot、部分工具链）长期存在隐性兼容问题。
  3. 选项 C（等 runner 支持）无明确排期，不具备工程可控性。
- **成本与风险**：
  - 耗时约 15 分钟；提交历史、作者、时间、commit message 100% 无损保留，但全部 commit SHA 会变化。
  - **关键注意点**：GitHub 仓库的对象格式在建仓时固定，**无法直接将 SHA-1 历史 force-push 到既有 SHA-256 远端**，必须先将旧远端重命名归档（或删除重建）为新的 SHA-1 仓库；同时需先清理/合入所有本地 Orca worktree，迁移后重新 clone 主检出并重建 worktree。
- **批准后的执行步骤**：
  1. 确认所有在途 worktree 分支均已合入 `develop` 且无未提交改动（`git worktree list`）。
  2. 本地导出并导入新 SHA-1 仓库：
     ```sh
     mkdir -p /tmp/treazure-sha1 && cd /tmp/treazure-sha1
     git init --object-format=sha1
     git -C /Users/kyle/Projects.localized/treazure fast-export --all | git fast-import
     git checkout develop
     ```
  3. GitHub 侧将旧 SHA-256 仓库重命名为 `treazure-sha256-archive`（保留只读备份），新建同名 SHA-1 空仓库 `treazure`，推送 `main` 与 `develop`：
     ```sh
     git remote add origin <new-sha1-remote-url>
     git push -u origin main develop
     ```
  4. 将 `/Users/kyle/Projects.localized/treazure` 备份移走并重新 clone 新 SHA-1 仓库（同步清理旧 Orca worktree）。
  5. 简化 `.github/workflows/ci.yml`（移除 SHA-256 阻塞注释与 `ref` workaround），push 触发一次 CI 验证双端全绿。

### 2. PD-01 跨月退款口径（含 C-03 数据矛盾）
- **推荐方案**：**选项 B — 采用正式原型「全期原单净额口径」**，并同步消除 `C-03` 两处数据矛盾。
- **理由**：
  1. **会计与视觉自洽**：当前 SHARE-30 M6 混合口径直接引发 `C-03` 两处矛盾：① 跨月全额退款原单同时显示「全额退款」徽标和非零毛额 `-¥XX`；② `stats_page.dart` 中 `expenseTotal` 扣减跨月退款，但分类构成 `breakdownItems` 未扣减，导致「分类排行之和 ≠ 环图总支出」，甚至退款月可能出现负支出。
  2. **用户心智与原型一致**：个人/家庭记账场景下，12 月底买衣服退货到 1 月初，用户预期是「12 月服饰净支出归零」，而非「12 月服饰虚高 + 1 月总支出变负」；同时对齐 Figma 原型 `3:2` / `46:10360` / `48:10878`。
  3. **账户余额依然准确**：退款行本身仍按实际到账时间计入账户实时余额 SUM，现金流与账面余额 100% 精确；且代码更简洁（无需维护 `sameMonthRefundedAmount` / `isCrossMonthRefund` 分支）。
- **成本与风险**：
  - 工作量约 0.5–1 人日（纯客户端改动，零 DB 迁移、零服务端改动）。
  - 唯一业务权衡：历史月份支出统计会随跨月退款回溯减少（适合家庭记账心智；若需要不可变关账月才选现金口径）。
- **批准后的执行步骤**：
  1. `app/lib/app/treazure_controller.dart`：`TransactionView.netExpenseAmount` 统一用全期 `refundedAmount` 计算净支出，移除 `sameMonthRefundedAmount` 对净额的隔离（保留 `isRefund` 行对账户余额的实时影响）。
  2. `app/lib/ui/pages/ledger_home_page.dart` 与 `app/lib/ui/pages/stats_page.dart`：移除在退款月从 `expenseByCur` / `expenseTotal` 二次扣减跨月退款的分支，确保 `sum(分类排行) == 环图总支出` 恒成立且支出永不为负。
  3. `app/lib/ui/widgets/transaction_row.dart` 与 `app/lib/ui/pages/transaction_detail_page.dart`：核对跨月全额退款原单恒显 `¥0.00 + 全额退款`。
  4. 更新测试：`app/test/ui/refund_flow_test.dart`（替换原 M6 断言为全期净额 + 跨月全退 `¥0.00` + 账户余额回款断言）与 `app/test/ui/stats_filter_test.dart`（新增跨月退款场景 `分类排行之和 == expenseTotal` 断言），跑 `dart analyze` + `flutter test`。

### 3. PD-02 账户归属与账户级显式共享（`38:4443`）
- **推荐方案**：**v1 保持 `accounts.book_id` 随账本归属（选项 A）+ 轻量收口占位入口；将 `38:4443` 按账户显式共享留待 v1.5（只读投影接口）或 v2（独立账户架构）**。
- **理由**：
  1. 现有端云架构（客户端按账本分库的 Drift SQLite、服务端 `V2__sync_schema.sql`、`SyncTable.ACCOUNTS`、快照导出/还原、冲突消解与外键约束）全部以 `book_id` 为原子隔离边界，且刚通过 289+93 项验证。
  2. 若强行在 v1 将 `accounts` 迁至 `user_id` 独立归属，会破坏单库快照/纪元还原边界，且共享账本中引用他人私有账户的交易外键/权限模型极其复杂，工期需 2–3 周、回归风险极高。
  3. 现有 `app/lib/domain/ledger/shared_assets.dart` 已实现 fail-closed 守卫；若 v1.5 需要上线「家人已共享视图 + `38:4443` 勾选」，可在**不改 `accounts.book_id` 同步模型**的前提下，通过服务端只读投影表 `account_shares` + `GET/PUT /api/v1/shared-assets` 轻量实现（仅 3–4 人日）。
- **成本与风险**：
  - v1 仅需 0.5 人日（极低风险），完全保全当前已验证的同步与快照稳定性。
- **批准后的执行步骤**：
  1. 在文档/ADR 记录 v1 决策：`accounts` 归属 `book_id`，保留 `shared_assets.dart` fail-closed 守卫。
  2. `app/lib/ui/pages/accounts_page.dart`：收口顶栏「资产共享 ›」入口文案或空态说明（明确提示「当前仅展示本账本账户，家人资产共享将于后续版本开放」），避免误导。
  3. （若批准 v1.5 轻量共享）：新增服务端 `V4__account_shares.sql` 与 `SharedAssetsController`，客户端在 `accounts_page.dart` 新增 `38:4443` 勾选抽屉并接入 `SharedAssetsFeed(isBackendAuthorized: true)`。

### 4. PD-03 借入 / 借出个人债务领域
- **推荐方案**：**v1 不纳入（延后至 v1.5 / v2）；后续实现采用独立 `debts` 表而非扩展 `accounts` 类型**。
- **理由**：
  1. 当前全栈 0 实现，引入借入/借出需新增对手方、方向（借入/借出）、部分结清/全额结清、与现金账户联动、端云同步、快照/还原与冲突合并，改动横跨客户端 Drift v5 + 服务端 Flyway V4 + `SyncTable` + `AccountsPage` Hero 重排。
  2. 在 Wave 1+2 门禁已 PASS 的节点塞入全新领域模型，会显著拉长发布周期并引入同步回归风险；且不采用扩展 `accounts` 表是因为债务实体包含对手方/结清态，硬塞进账户表会污染记一笔账户选择、余额校准与统计口径。
- **成本与风险**：
  - v1 延后：0 成本、0 风险。
  - 若决定 v1.5/v2 纳入的最小可行范围（MVP，约 **5–7 人日**）：
    - 数据模型：服务端 `V4__debts.sql` + `SyncTable.DEBTS`；客户端 Drift v5 `debts` 表（`id, book_id, direction[BORROW|LEND], counterparty, amount, settled_amount, currency, occurred_at, note, is_deleted`）。
    - 结清策略：提供「记一笔还款/收款」累加 `settled_amount`，并可选同步生成一笔关联资金账户流水。
    - UI：`AccountsPage` Hero 扩展为 2×2 四宫格（`总资产 = 资金 + 总借出待收`、`总负债 = 信用卡 + 总借入待还`）+ 新增 `E2 · 借入与借出明细` 抽屉。

### 5. PD-04 多币种与深色模式（「夜手账」）在 v1 的定位
- **推荐方案**：**保留两者作为 v1 已落地增强能力（选项 A）**，不做裁剪。
- **理由**：
  1. 多币种独立统计、跨币种转账与 `TreazureTheme.dark` 均已深度实现并通过全量测试；Wave 1+2（F08/F13/F15/F21/F22）已将深色模式对比度缺陷全部清零。
  2. 反向裁剪反而需要 2–3 人日破坏性删改并推翻大量既有单测，且会降低用户对系统深色模式与多币种场景的实际体验。
- **成本与风险**：0 人日，零风险。
- **批准后的执行步骤**：无需代码改动；仅在设计/产品基线文档中将 `3:560` 的「仅浅色/仅人民币」标注更新为「默认浅色（支持跟随系统/夜手账）+ 默认 CNY（支持多币种独立统计）」。

### 6. F21 品牌字体（打包 `.ttf` vs 系统字体回退）
- **推荐方案**：**折中方案 — 仅打包 `Plus Jakarta Sans`（Bold 700 + ExtraBold 800）用于全 App 金额样式；中文正文维持系统字体回退（不打包 `Noto Sans SC`）**。（若追求绝对零包体增量，也可直接接受当前纯回退方案结项。）
- **理由**：
  1. 完整 `Noto Sans SC`（多字重）会增加 **15–25 MB** 安装包体积，而 iOS（PingFang SC）与 Android（Noto Sans CJK）原生系统字体本身质量极高，打包中文收益远低于成本。
  2. `Plus Jakarta Sans`（仅拉丁数字/标点 2 个字重）仅增重 **~120–160 KB**（压缩后 ~70 KB），即可让记账软件视觉核心——金额、结余、键盘与列表数字 100% 对齐 Figma `3:560` 几何等宽数字观感。
- **成本与风险**：
  - 工作量约 0.5 人日；唯一风险是 `Plus Jakarta Sans` 字宽与系统字体略有差异，需验证 320×568 极窄屏与 `visual_capture_test.dart` 无溢出。
- **批准后的执行步骤**：
  1. 引入 OFL-1.1 授权的 `PlusJakartaSans-Bold.ttf`、`PlusJakartaSans-ExtraBold.ttf` 与 `OFL.txt` 至 `app/assets/fonts/`。
  2. 在 `app/pubspec.yaml` 声明 `fonts: family: PlusJakartaSans`（700/800）。
  3. 在 `app/lib/ui/theme/treazure_theme.dart` 为 `amountXl` / `amountLg` / `amountMd` / `amountSub` / `amountList` 指定 `fontFamily: 'PlusJakartaSans'` 并保留 `amountFontFallback`。
  4. 更新 `app/test/ui/shared_widgets_spec_test.dart` 断言并运行 `cd app && dart analyze --fatal-infos --fatal-warnings && flutter test --reporter=compact`。

### 7. F25 / F26 / F27 测试加固
- **推荐方案**：**现在派 2 个文件正交的并行 Worker 补齐**，将门禁报告中 3 项测试类 `partial` 一次性清零为 `fixed`。
- **理由**：
  1. F25/F26/F27（含已合入的 `9b4af22` 客户端 PATCH 接线）生产代码均已落地，但同步协议字段（`credit_limit`/`repayment_day`）与公开认证写入端点（`PATCH /api/v1/auth/me`）缺直接契约测试，后续重构容易引入静默回归。
  2. 纯测试增补、零生产代码改动、总耗时仅 ~0.5 人日，双 Worker 完全文件不相交，合并零冲突。
- **成本与风险**：约 0.5 人日（并行）；风险极低（服务端测试需本地 Docker Desktop 运行）。
- **批准后的拆分与执行步骤**：
  - **Worker T1（客户端测试：F25 + F26 Client）**
    - 独占文件：
      - `app/test/ui/controller_flows_test.dart`：新增 F25 测试组，直测 `monthlyBudgetFor`/`setMonthlyBudget` 跨月隔离（`2026-11` vs `2026-12`）与旧 `bookId` 键兼容回退，以及 `migrateDeletedAccountTransactions` 自迁移/迁移至已删账户抛出 `LedgerValidationException`。
      - `app/test/sync/sync_components_test.dart`：在 `SyncRowCodec` 组新增 `accounts` 表 `credit_limit` / `repayment_day` 编解码往返、老服务端缺键不覆盖与 `sameSyncFields`/`diffWireFields` 校验。
    - 验收命令：`cd app && dart analyze --fatal-infos --fatal-warnings && flutter test test/ui/controller_flows_test.dart test/sync/sync_components_test.dart --reporter=compact`
  - **Worker T2（服务端测试：F26 Server + F27 Server）**
    - 独占文件：
      - `server/src/test/java/com/isharechat/treazure/server/SyncPushApiTest.java`：新增 `CREDIT` 账户 `credit_limit`/`repayment_day` 合法 push 及非法值（`<=0`、`0`/`32`、非 `CREDIT` 设值）行级拒收用例。
      - `server/src/test/java/com/isharechat/treazure/server/SyncPullSnapshotApiTest.java`：新增 `credit_limit`/`repayment_day` pull 下发与快照导出/还原往返无损用例。
      - `server/src/test/java/com/isharechat/treazure/server/AuthApiTest.java`：新增 `PATCH /api/v1/auth/me` 鉴权（401）、参数校验（空体/空昵称/超 64 字/非法 `avatar_key` 返回 400）、成功更新后 `GET /auth/me` 与成员列表返回新昵称/头像校验。
    - 验收命令：`cd server && mvn -B test -Dtest=AuthApiTest,SyncPushApiTest,SyncPullSnapshotApiTest`