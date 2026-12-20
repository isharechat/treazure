# ADR-0001：仓库对象格式从 SHA-256 迁移到 SHA-1

- 状态：已接受（用户 2026-12-20 批准）
- 日期：2026-12-20

## 背景

本仓库建仓时使用了 SHA-256 对象格式（`extensions.objectFormat=sha256`）。GitHub 接受推送且 `ls-remote` 正常，但 GitHub Actions runner 的 git 仅支持 SHA-1（checkout 报 `mismatched algorithms: client sha1; server sha256`），导致 CI 完全不可用，服务端 `mvn test` 与客户端套件只能依赖本地手动执行。

迁移窗口评估：`develop` 55 个提交、`main` 1 个提交、0 tag、0 外部协作者、0 开放 PR——处于历史最低迁移成本时点。

## 决策

一次性将仓库转为 SHA-1：

1. 旧 SHA-256 仓库重命名归档为 `isharechat/treazure-sha256-archive`（只读保留）。
2. `git fast-export` / `git fast-import` 迁移 `develop`、`main`、`share28/preserved-wip` 到新建的 SHA-1 仓库 `isharechat/treazure`（public，默认分支 main）。提交历史、作者、时间、message 100% 保留；全部 commit SHA 变化。
3. 本地主检出替换为新仓库；`share28/preserved-wip`（仅本地分支）随迁移保留；未追踪的 `build/` 审计产物手工复制保留。
4. 移除 ci.yml 中的 SHA-256 阻塞注释与 checkout `ref` workaround。

## 后果

- CI 恢复：push/PR 自动触发服务端 + 客户端双门禁。
- 所有历史 commit SHA 变化；旧 worktree（`~/orca/workspaces/treazure/*`）失效，后续派发重建。
- 旧归档仓库保留完整 SHA-256 历史备查。