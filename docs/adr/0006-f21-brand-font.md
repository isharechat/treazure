# ADR-0006：F21 品牌字体仅打包 Plus Jakarta Sans 用于金额

- 状态：已接受（用户 2026-12-20 批准）
- 日期：2026-12-20

## 背景

F21 门禁判定 partial：设计令牌/字阶/键盘规格已对齐，但品牌字体未打包，金额数字依赖 `fontFamilyFallback` 系统回退。完整 Noto Sans SC 打包需增加 15–25MB；iOS/Android 原生中文字体质量已足够高。

## 决策

- 仅打包 OFL-1.1 授权的 `Plus Jakarta Sans`（Bold 700 / ExtraBold 800，约 120–160KB）用于全 App 金额样式（`amountXl/Lg/Md/Sub/List`），对齐原型几何等宽数字观感。
- 中文正文维持系统字体回退，不打包 Noto Sans SC；保留 `amountFontFallback`。
- 回归验证 320×568 极窄屏与 `visual_capture_test.dart` 无溢出。

## 后果

包体增量可忽略（压缩后 ~70KB）；金额视觉 100% 对齐原型；中文渲染依赖系统字体（可接受）。
