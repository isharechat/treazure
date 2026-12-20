/// 纯整数金额展示与单手自定义数字键盘组件。
///
/// 硬规则：
/// - 全程使用最小货币单位 `int`，严禁 `double`；
/// - 强制 `FontFeature.tabularFigures()`；
/// - 支持 13 位极限长数字换行不截断（禁止省略号）；
/// - 币种符号与数字间保持 2px 间距；
/// - 贴纸风 4 列键盘（1-9/0/./⌫/+/− + 跨两行探头嘿咻「保存」键）。
library;

import 'package:material_ui/material_ui.dart';

import '../../domain/ledger/money.dart';
import '../theme/treazure_theme.dart';
import 'luo_xiaohei_assets.dart';

enum MoneySize { xl, lg, md, list, sm }

class MoneyText extends StatelessWidget {
  const MoneyText({
    super.key,
    required this.minorUnits,
    this.currency = 'CNY',
    this.size = MoneySize.md,
    this.signed = false,
    this.includeSymbol = true,
    this.color,
    this.textAlign = TextAlign.start,
  });

  final int minorUnits;
  final String currency;
  final MoneySize size;
  final bool signed;
  final bool includeSymbol;
  final Color? color;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final parts = splitFormattedMoney(
      minorUnits,
      currency: currency,
      signed: signed,
      includeSymbol: includeSymbol,
    );

    final baseStyle = switch (size) {
      MoneySize.xl => t.amountXl,
      MoneySize.lg => t.amountLg,
      MoneySize.md => t.amountMd,
      MoneySize.list => t.amountList,
      MoneySize.sm => t.labelLg.copyWith(
        fontFamilyFallback: TreazureTheme.amountFontFallback,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    };

    // 长数字（>=11 位整数部分）在卡片中自动降级一号字阶并允许换行，绝不省略号截断。
    final isVeryLong = parts.digits.length >= 13;
    final effectiveStyle =
        (isVeryLong && size == MoneySize.xl
                ? t.amountLg
                : (isVeryLong && size == MoneySize.lg ? t.amountMd : baseStyle))
            .copyWith(color: color ?? baseStyle.color);

    return Text.rich(
      TextSpan(
        children: [
          if (parts.prefix.isNotEmpty) ...[
            TextSpan(text: parts.prefix),
            const WidgetSpan(child: SizedBox(width: 2)),
          ],
          TextSpan(text: parts.digits),
        ],
      ),
      style: effectiveStyle,
      textAlign: textAlign,
      softWrap: true,
    );
  }
}

/// Shared summary tile: both statistics and assets use one component and type scale.
class SummaryMoneyCell extends StatelessWidget {
  const SummaryMoneyCell({
    super.key,
    this.masked = false,
    required this.label,
    required this.fill,
    required this.amountKey,
    required this.minorUnits,
    required this.currency,
    required this.labelColor,
    required this.valueColor,
  });

  final bool masked;
  final String label;
  final Color fill;
  final Key amountKey;
  final int minorUnits;
  final String currency;
  final Color labelColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.labelSm.copyWith(color: labelColor),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: masked
                  ? Text(
                      '****',
                      key: amountKey,
                      style: t.amountMd.copyWith(color: valueColor),
                    )
                  : MoneyText(
                      key: amountKey,
                      minorUnits: minorUnits,
                      currency: currency,
                      size: MoneySize.md,
                      color: valueColor,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 记一笔自定义单手贴纸数字键盘（支持 `+`/`-` 纯整数计算 + 跨两行探头嘿咻保存键）。
class AmountKeypad extends StatelessWidget {
  const AmountKeypad({
    super.key,
    required String rawInput,
    this.readInput,
    required this.currency,
    required this.onChanged,
    required this.onConfirm,
    this.confirmLabel = '保存',
    this.confirmEnabled = true,
  }) : _initialInput = rawInput;

  // A second tap can arrive before the parent paints the first one.
  final String _initialInput;
  final String Function()? readInput;
  String get rawInput => readInput?.call() ?? _initialInput;
  final String currency;
  final ValueChanged<String> onChanged;
  final VoidCallback onConfirm;
  final String confirmLabel;
  final bool confirmEnabled;

  String get _currentSegment {
    final idxPlus = rawInput.lastIndexOf('+');
    final idxMinus = rawInput.lastIndexOf('-');
    final idx = idxPlus > idxMinus ? idxPlus : idxMinus;
    return idx >= 0 ? rawInput.substring(idx + 1) : rawInput;
  }

  void _appendDigit(String digit) {
    final spec = currencySpecOf(currency);
    final seg = _currentSegment;
    if (seg == '0') {
      final prefix = rawInput.substring(0, rawInput.length - 1);
      onChanged('$prefix$digit');
      return;
    }
    final dotIndex = seg.indexOf('.');
    if (dotIndex >= 0) {
      final fracLen = seg.length - dotIndex - 1;
      if (fracLen >= spec.decimals) return;
    }
    if (seg.replaceAll('.', '').length >= 13) return;
    onChanged('$rawInput$digit');
  }

  void _appendOperator(String op) {
    if (rawInput.isEmpty) return;
    if (rawInput.endsWith('+') ||
        rawInput.endsWith('-') ||
        rawInput.endsWith('.')) {
      onChanged('${rawInput.substring(0, rawInput.length - 1)}$op');
      return;
    }
    onChanged('$rawInput$op');
  }

  void _appendDot() {
    final spec = currencySpecOf(currency);
    if (spec.decimals == 0) return;
    final seg = _currentSegment;
    if (seg.contains('.')) return;
    onChanged(seg.isEmpty ? '${rawInput}0.' : '$rawInput.');
  }

  void _backspace() {
    if (rawInput.isEmpty) return;
    onChanged(rawInput.substring(0, rawInput.length - 1));
  }

  void _clear() => onChanged('');

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final spec = currencySpecOf(currency);

    Widget keyTile(
      String label, {
      VoidCallback? onTap,
      VoidCallback? onLongPress,
      Color? bg,
      Color? fg,
      IconData? icon,
      String? semantics,
    }) {
      return Padding(
        padding: const EdgeInsets.all(4),
        child: _KeypadPressTile(
          label: semantics ?? label,
          onTap: onTap,
          onLongPress: onLongPress,
          height: 50,
          bg: bg ?? t.surface,
          borderColor: t.ink,
          shadows: t.hardMd,
          child: icon != null
              ? Icon(icon, size: 20, color: fg ?? t.ink)
              : Text(
                  label,
                  style: t.headlineSm.copyWith(
                    color: fg ?? t.ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
        ),
      );
    }

    return RepaintBoundary(
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
        decoration: BoxDecoration(
          color: t.surfaceSunken,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(
            top: BorderSide(color: t.ink, width: TreazureTheme.strokeRegular),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: keyTile('1', onTap: () => _appendDigit('1'))),
                  Expanded(child: keyTile('2', onTap: () => _appendDigit('2'))),
                  Expanded(child: keyTile('3', onTap: () => _appendDigit('3'))),
                  Expanded(
                    child: keyTile(
                      '退格',
                      semantics: '退格（长按清空）',
                      icon: Icons.backspace_outlined,
                      bg: t.butterLight,
                      fg: t.onAccentInk,
                      onTap: _backspace,
                      onLongPress: _clear,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(child: keyTile('4', onTap: () => _appendDigit('4'))),
                  Expanded(child: keyTile('5', onTap: () => _appendDigit('5'))),
                  Expanded(child: keyTile('6', onTap: () => _appendDigit('6'))),
                  Expanded(
                    child: keyTile(
                      '+',
                      bg: t.butterLight,
                      fg: t.onAccentInk,
                      onTap: () => _appendOperator('+'),
                    ),
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: keyTile(
                                '7',
                                onTap: () => _appendDigit('7'),
                              ),
                            ),
                            Expanded(
                              child: keyTile(
                                '8',
                                onTap: () => _appendDigit('8'),
                              ),
                            ),
                            Expanded(
                              child: keyTile(
                                '9',
                                onTap: () => _appendDigit('9'),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: keyTile(
                                '-',
                                bg: t.butterLight,
                                fg: t.onAccentInk,
                                onTap: () => _appendOperator('-'),
                              ),
                            ),
                            Expanded(
                              child: keyTile(
                                '0',
                                onTap: () => _appendDigit('0'),
                              ),
                            ),
                            Expanded(
                              child: keyTile(
                                spec.decimals > 0 ? '.' : '·',
                                onTap: spec.decimals > 0 ? _appendDot : null,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: _KeypadPressTile(
                        key: const Key('tx_save_button'),
                        label: confirmLabel,
                        onTap: confirmEnabled ? onConfirm : null,
                        height: 108,
                        bg: confirmEnabled ? t.mint : t.readOnlySurface,
                        borderColor: confirmEnabled ? t.ink : t.readOnlyInk,
                        shadows: confirmEnabled ? t.hardMd : const [],
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (confirmEnabled)
                              const LuoIllustration(
                                asset: LuoAsset.heixiuPeek,
                                width: 34,
                                height: 28,
                              ),
                            const SizedBox(height: 2),
                            Text(
                              confirmLabel,
                              textAlign: TextAlign.center,
                              style: t.labelLg.copyWith(
                                color: confirmEnabled
                                    ? t.onAccentInk
                                    : t.readOnlyInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KeypadPressTile extends StatefulWidget {
  const _KeypadPressTile({
    super.key,
    required this.label,
    required this.onTap,
    this.onLongPress,
    required this.height,
    required this.bg,
    required this.borderColor,
    required this.shadows,
    required this.child,
  });

  final String label;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double height;
  final Color bg;
  final Color borderColor;
  final List<BoxShadow> shadows;
  final Widget child;

  @override
  State<_KeypadPressTile> createState() => _KeypadPressTileState();
}

class _KeypadPressTileState extends State<_KeypadPressTile> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      label: widget.label,
      button: true,
      enabled: enabled,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: Container(
          transform: _pressed && !MediaQuery.disableAnimationsOf(context)
              ? Matrix4.translationValues(2, 3, 0)
              : null,
          height: widget.height,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.bg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: widget.borderColor,
              width: TreazureTheme.strokeRegular,
            ),
            boxShadow: _pressed ? const [] : widget.shadows,
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
