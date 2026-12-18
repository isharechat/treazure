import 'package:material_ui/material_ui.dart';

import '../theme/treazure_theme.dart';

class BookInputSelector {
  const BookInputSelector({
    required this.key,
    required this.label,
    required this.onTap,
    this.fitText = false,
  });

  final Key key;
  final String label;
  final VoidCallback? onTap;
  final bool fitText;
}

/// 底部三模式统一规格选择栏：目标 108×36、间距 13px、14px 居中文字无箭头胶囊；
/// 支出/收入三颗，转账两颗按同尺寸左排；极窄视口按可用宽等比缩放不溢出。
class BookInputSelectorBar extends StatelessWidget {
  const BookInputSelectorBar({super.key, required this.pills});

  static const double targetPillWidth = 108.0;
  static const double pillHeight = 36.0;
  static const double pillSpacing = 13.0;

  final List<BookInputSelector> pills;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final scaledWidth = ((maxW - pillSpacing * 2) / 3).clamp(
          0.0,
          targetPillWidth,
        );
        return Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            for (var i = 0; i < pills.length; i++) ...[
              if (i > 0) const SizedBox(width: pillSpacing),
              SizedBox(
                width: scaledWidth,
                height: pillHeight,
                child: _BottomValuePill(
                  key: pills[i].key,
                  label: pills[i].label,
                  onTap: pills[i].onTap,
                  fitText: pills[i].fitText,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// 底部固定仅当前值的居中文字胶囊（无下拉箭头）。
class _BottomValuePill extends StatelessWidget {
  const _BottomValuePill({
    super.key,
    required this.label,
    required this.onTap,
    this.fitText = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool fitText;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final textWidget = Text(
      label,
      style: t.labelMd.copyWith(
        fontSize: 14,
        color: t.ink,
        fontWeight: FontWeight.w500,
      ),
      maxLines: 1,
      overflow: fitText ? TextOverflow.visible : TextOverflow.ellipsis,
      textAlign: TextAlign.center,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: t.ink, width: TreazureTheme.strokeHairline),
        ),
        child: fitText
            ? FittedBox(fit: BoxFit.scaleDown, child: textWidget)
            : textWidget,
      ),
    );
  }
}
