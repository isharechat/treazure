# Treazure v1 本机复测

从 `app/` 运行，正常应用入口为 `lib/main.dart`。下文使用本地合成账本，不要连接正式服务、登录真实账号或在日用设备上执行自动操作。原始记录和包保存在 `build/validation-v1/`，运行 `flutter clean` 前请先另存。

## 代码与功能

```sh
flutter analyze --no-pub
flutter test --no-pub -j 1 -r expanded
flutter test --no-pub -j 1 test/database/refund_integrity_test.dart test/ui/ledger_boundaries_test.dart test/ui/permissions_and_tabs_test.dart test/ui/tab_transition_perf_test.dart
flutter test --no-pub --dart-define=TREAZURE_CAPTURE_SHOTS=true --dart-define=TREAZURE_CAPTURE_DIR="$PWD/build/visual-retest" test/ui/visual_capture_test.dart
```

不设置 `TREAZURE_E2E_URL` 时，多客户端联调会跳过。完整验收使用 `TEST_ALL=1 python3 tool/local_e2e.py`，依赖本机已有的 `postgres:17` 和 `treazure-e2e-server:latest` 镜像。脚本使用随机测试密钥、临时容器和内存中的 PostgreSQL 数据目录，只监听回环地址。测试会注册多个合成账号。脚本未读取生产配置。

- 录入 12.078，确认显示并保存 12.07。连续切换支出、收入、转账，切到最后一行分类，拖动抽屉后反向拖回，前后台往返，双击保存只落一笔。
- 在同一明细上编辑、放弃、再保存。删除前可取消，删除后可撤销。对 10.01 的支出并发提交两笔 5.01 仅允许一笔，删除后补退会占用可退额度。恢复超额时原删除状态及余额不变。
- 退款跨年到账，按各自时间查找。检查搜索账户入口、收支和退款筛选。只确认抽屉内的子项后系统返回，结果保持原样，点查看结果后才应用。统计下钻保留日期、币种、账户与账本。
- 账单与资产来回 20 次，核对高亮位置和点击区域，保留两个页面的状态。系统减少动态效果打开后重复。相机或相册拒绝时文字草稿可提交，附件列表不出现空记录。恢复网络后主动重试同步。

## Android ARM64 发布测量

仅限新建的隔离 AVD，1080×2400、420 dpi、手势导航。以下示例中的序列号固定对应本次独立 AVD `treazureqa`，先核对设备名。不同分辨率需先适配操作坐标。全程保持同一设备、同一账本、同一渲染器，测量和录屏分开。

```sh
set -e
export ANDROID_SERIAL=emulator-5592
adb -s "$ANDROID_SERIAL" emu avd name | grep -qx treazureqa
OUT="$(mktemp -d)"
# 仅首次准备空白游客环境时执行以下三行
flutter build apk --release --no-pub --target-platform android-arm64 -t tool/measure_release.dart --dart-define=ISOLATED_EMPTY_GUEST=true
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell am start -W -n com.isharechat.treazure/.MainActivity
# 等待应用完成建账后，确认日志和屏幕账本符合预期
adb logcat -d --pid="$(adb shell pidof com.isharechat.treazure)" -s flutter:I | grep 'TZ_SEEDED 1002'
# 以下步骤分别在待比较的版本执行，每次使用独立的 OUT 目录
flutter build apk --release --no-pub --target-platform android-arm64 -t tool/measure_release.dart
adb install -r build/app/outputs/flutter-apk/app-release.apk
python3 tool/android_scenarios.py frames --serial "$ANDROID_SERIAL" --rounds 3 --out "$OUT/frames"
flutter build apk --release --no-pub --target-platform android-arm64
adb install -r build/app/outputs/flutter-apk/app-release.apk
python3 tool/android_scenarios.py memory --serial "$ANDROID_SERIAL" --rounds 3 --out "$OUT/memory"
python3 tool/android_scenarios.py check --serial "$ANDROID_SERIAL" --rounds 1 --out "$OUT/diagnostics"
```

`frames` 的帧记录只存在于测量入口，`memory` 和交付使用普通包。每轮六组真实输入，后台按 Home 后第 30 至 120 秒每 5 秒采样。脚本核对 PID 与是否回到前台，三轮各 19 点。读每个 JSONL 最后一行的 PSS/RSS 最大字节值和 `pss_pass`，脚本完成不代表符合预算。分段的 `check` 另外保存截图及系统内存摘要，不能替代正式轮次。帧率使用实际刷新率。验收比较各场景 build、raster 的 p95、p99、任一阶段超预算帧比例和明显卡顿，还应复核帧数变化、totalSpan 及系统返回。

## iOS

```sh
flutter build ios --release --no-pub --no-codesign
flutter build ios --simulator --debug --no-pub -t tool/ios_simulator_smoke.dart
# SIM 必须指向另建的空白 QA 模拟器
xcrun simctl install "$SIM" build/ios/iphonesimulator/Runner.app
SIMCTL_CHILD_TREAZURE_QA=1 xcrun simctl launch --console "$SIM" com.isharechat.treazure
# 等待 TZ_SIM done。另开一个终端，指定同一个 SIM 并在 app/ 下运行
xcrun simctl install "$SIM" build/ios/iphonesimulator/Runner.app
python3 tool/ios_simulator_footprint.py --sim "$SIM" --out "$(mktemp -d)"
flutter build ios --simulator --debug --no-pub
xcrun simctl install "$SIM" build/ios/iphonesimulator/Runner.app
xcrun simctl launch "$SIM" com.isharechat.treazure
```

独立入口只允许 iOS 模拟器中的空游客环境，记录 12.34、详情编辑取消、全额退款、资产和统计往返，等待 `TZ_SIM done`。可在同一测试账本用 `SIMCTL_CHILD_TREAZURE_REPLAY=1` 再次启动该入口执行不保存的前台操作。最终用 `flutter build ios --simulator --debug --no-pub` 生成普通模拟器包，覆盖安装后复查本地记录。模拟器 Debug 只用于开发诊断。真机须另用签名 Release，使用 Instruments 或系统进程工具记录 physical footprint，按同一窗口独立三轮，禁止套用 Android 的 PSS 或 RSS。
