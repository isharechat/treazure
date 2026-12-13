/// 纯整数金额展示与单手自定义数字键盘组件。
///
/// 硬规则：
/// - 全程使用最小货币单位 `int`，严禁 `double`；
/// - 强制 `FontFeature.tabularFigures()`；
/// - 支持 13 位极限长数字换行不截断（禁止省略号）；
/// - 币种符号与数字间保持 2px 间距。
library;

import 'package:material_ui/material_ui.dart';

import '../../domain/ledger/money.dart';
import '../theme/treazure_theme.dart';

enum MoneySize { xl, lg, md, sm }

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
      MoneySize.sm => t.labelLg.copyWith(
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    };

    // 长数字（>=11 位整数部分）在卡片中自动降级一号字阶并允许换行，绝不省略号截断。
    final isVeryLong = parts.digits.length >= 13;
    final effectiveStyle = (isVeryLong && size == MoneySize.xl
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

/// 记一笔自定义单手数字键盘（纯字符串小数/整数缓冲 → `parseMinorUnitsInput`）。
class AmountKeypad extends StatelessWidget {
  const AmountKeypad({
    super.key,
    required this.rawInput,
    required this.currency,
    required this.onChanged,
    required this.onConfirm,
    this.confirmLabel = '保存这笔账',
    this.confirmEnabled = true,
  });

  final String rawInput;
  final String currency;
  final ValueChanged<String> onChanged;
  final VoidCallback onConfirm;
  final String confirmLabel;
  final bool confirmEnabled;

  void _appendDigit(String digit) {
    final spec = currencySpecOf(currency);
    if (rawInput == '0' && digit != '.') {
      onChanged(digit);
      return;
    }
    final dotIndex = rawInput.indexOf('.');
    if (dotIndex >= 0) {
      final fracLen = rawInput.length - dotIndex - 1;
      if (fracLen >= spec.decimals) return;
    }
    if (rawInput.replaceAll('.', '').length >= 13) return;
    onChanged('$rawInput$digit');
  }

  void _appendDot() {
    final spec = currencySpecOf(currency);
    if (spec.decimals == 0) return;
    if (rawInput.contains('.')) return;
    onChanged(rawInput.isEmpty ? '0.' : '$rawInput.');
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
      Color? bg,
      Color? fg,
      IconData? icon,
    }) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: InkWell(
            borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
            onTap: onTap,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bg ?? t.surface,
                borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
                border: Border.all(
                  color: t.ink,
                  width: TreazureTheme.strokeHairline,
                ),
                boxShadow: t.hardSm,
              ),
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
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(TreazureTheme.spaceXs),
      decoration: BoxDecoration(
        color: t.surfaceSunken,
        borderRadius: BorderRadius.circular(TreazureTheme.radiusLg),
        border: Border.all(color: t.ink, width: TreazureTheme.strokeRegular),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              keyTile('1', onTap: () => _appendDigit('1')),
              keyTile('2', onTap: () => _appendDigit('2')),
              keyTile('3', onTap: () => _appendDigit('3')),
              keyTile(
                '退格',
                icon: Icons.backspace_outlined,
                bg: t.butter,
                fg: t.onAccentInk,
                onTap: _backspace,
              ),
            ],
          ),
          Row(
            children: [
              keyTile('4', onTap: () => _appendDigit('4')),
              keyTile('5', onTap: () => _appendDigit('5')),
              keyTile('6', onTap: () => _appendDigit('6')),
              keyTile('清空', bg: t.surface, onTap: _clear),
            ],
          ),
          Row(
            children: [
              keyTile('7', onTap: () => _appendDigit('7')),
              keyTile('8', onTap: () => _appendDigit('8')),
              keyTile('9', onTap: () => _appendDigit('9')),
              keyTile('00', onTap: () {
                _appendDigit('0');
                _appendDigit('0');
              }),
            ],
          ),
          Row(
            children: [
              keyTile(
                spec.decimals > 0 ? '.' : '·',
                onTap: spec.decimals > 0 ? _appendDot : null,
              ),
              keyTile('0', onTap: () => _appendDigit('0')),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
                    onTap: confirmEnabled ? onConfirm : null,
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: confirmEnabled ? t.mint : t.readOnlySurface,
                        borderRadius: BorderRadius.circular(
                          TreazureTheme.radiusMd,
                        ),
                        border: Border.all(
                          color: confirmEnabled ? t.ink : t.readOnlyInk,
                          width: TreazureTheme.strokeRegular,
                        ),
                        boxShadow: confirmEnabled ? t.hardMd : const [],
                      ),
                      child: Text(
                        confirmLabel,
                        style: t.labelLg.copyWith(
                          color: confirmEnabled ? t.onAccentInk : t.readOnlyInk,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
