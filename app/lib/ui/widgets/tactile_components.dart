/// 公共贴纸风组件：硬描边卡片、弹性按压按钮、状态胶囊、成员头像、常驻横幅与强确认弹窗。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';

/// 2px 可可/奶油硬描边 + 硬阴影卡片。
class TactileCard extends StatelessWidget {
  const TactileCard({
    super.key,
    required this.child,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth,
    this.padding = const EdgeInsets.all(TreazureTheme.spaceMd),
    this.radius = TreazureTheme.radiusLg,
    this.sunken = false,
    this.readOnly = false,
    this.showShadow = true,
    this.onTap,
  });

  final Widget child;
  final Color? backgroundColor;
  final Color? borderColor;
  final double? borderWidth;
  final EdgeInsetsGeometry padding;
  final double radius;
  final bool sunken;
  final bool readOnly;
  final bool showShadow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final bg =
        backgroundColor ??
        (readOnly ? t.readOnlySurface : (sunken ? t.surfaceSunken : t.surface));
    final border =
        borderColor ??
        (sunken ? t.divider : (readOnly ? t.readOnlyInk : t.ink));
    final strokeWidth =
        borderWidth ??
        (sunken ? TreazureTheme.strokeHairline : TreazureTheme.strokeRegular);
    final shadows = (!showShadow || sunken || readOnly)
        ? const <BoxShadow>[]
        : t.hardMd;

    final box = Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border, width: strokeWidth),
        boxShadow: shadows,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(radius),
        child: Padding(padding: padding, child: child),
      ),
    );

    if (onTap == null) return box;
    return _TactilePressWrapper(
      onTap: onTap,
      enabled: true,
      hasShadow: shadows.isNotEmpty,
      borderRadius: BorderRadius.circular(radius),
      child: box,
    );
  }
}

/// 统一的手账风顶部返回按钮，供二级页和抽屉标题复用。
class TreazureBackButton extends StatelessWidget {
  const TreazureBackButton({
    super.key,
    this.onPressed,
    this.tooltip = '返回',
    this.icon = Icons.arrow_back_rounded,
  });

  final VoidCallback? onPressed;
  final String tooltip;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final callback = onPressed ?? () => Navigator.of(context).maybePop();
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: GestureDetector(
          key: const Key('treazure_back_button'),
          behavior: HitTestBehavior.opaque,
          onTap: callback,
          child: Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
              border: Border.all(
                color: t.ink,
                width: TreazureTheme.strokeRegular,
              ),
              boxShadow: t.hardSm,
            ),
            child: Icon(icon, size: 20, color: t.ink),
          ),
        ),
      ),
    );
  }
}

/// 统一贴底抽屉壳，包含规范底板、拖柄和底部安全区。
class TreazureBottomSheetShell extends StatelessWidget {
  const TreazureBottomSheetShell({
    super.key,
    required this.child,
    this.maxHeight,
    this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 14),
    this.containerKey,
    this.showHandle = true,
    this.backgroundColor,
  });

  final Widget child;
  final double? maxHeight;
  final EdgeInsetsGeometry padding;
  final Key? containerKey;
  final bool showHandle;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight ?? double.infinity),
        child: Container(
          key: containerKey,
          width: double.infinity,
          decoration: BoxDecoration(
            color: backgroundColor ?? t.sheetCanvas,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(TreazureTheme.radiusXl),
            ),
            border: Border(
              top: BorderSide(color: t.ink, width: TreazureTheme.strokeRegular),
              left: BorderSide(
                color: t.ink,
                width: TreazureTheme.strokeRegular,
              ),
              right: BorderSide(
                color: t.ink,
                width: TreazureTheme.strokeRegular,
              ),
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: padding,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showHandle) ...[
                      Center(
                        child: Container(
                          key: const Key('treazure_bottom_sheet_handle'),
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: t.inkFaint.withValues(alpha: 0.48),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Flexible(child: child),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 虚拟化列表专用的卡片切片（支持首行顶圆角、尾行底圆角、中间行无缝衔接与内部分割线）。
class TreazureCardSlice extends StatelessWidget {
  const TreazureCardSlice({
    super.key,
    required this.child,
    required this.isFirst,
    required this.isLast,
    this.radius = TreazureTheme.radiusXl,
    this.readOnly = false,
    this.dividerThickness = 1.5,
  });

  final Widget child;
  final bool isFirst;
  final bool isLast;
  final double radius;
  final bool readOnly;
  final double dividerThickness;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final bg = readOnly ? t.readOnlySurface : t.surface;
    final border = readOnly ? t.readOnlyInk : t.ink;

    if (isFirst && isLast) {
      return TactileCard(
        readOnly: readOnly,
        radius: radius,
        padding: EdgeInsets.zero,
        child: child,
      );
    }

    final clipRadius = BorderRadius.vertical(
      top: isFirst ? Radius.circular(radius) : Radius.zero,
      bottom: isLast ? Radius.circular(radius) : Radius.zero,
    );

    return ClipRRect(
      borderRadius: clipRadius,
      child: CustomPaint(
        painter: _TreazureCardSlicePainter(
          backgroundColor: bg,
          borderColor: border,
          dividerColor: t.divider,
          strokeWidth: TreazureTheme.strokeRegular,
          dividerThickness: dividerThickness,
          radius: radius,
          isFirst: isFirst,
          isLast: isLast,
        ),
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );
  }
}

class _TreazureCardSlicePainter extends CustomPainter {
  const _TreazureCardSlicePainter({
    required this.backgroundColor,
    required this.borderColor,
    required this.dividerColor,
    required this.strokeWidth,
    required this.dividerThickness,
    required this.radius,
    required this.isFirst,
    required this.isLast,
  });

  final Color backgroundColor;
  final Color borderColor;
  final Color dividerColor;
  final double strokeWidth;
  final double dividerThickness;
  final double radius;
  final bool isFirst;
  final bool isLast;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndCorners(
      rect,
      topLeft: isFirst ? Radius.circular(radius) : Radius.zero,
      topRight: isFirst ? Radius.circular(radius) : Radius.zero,
      bottomLeft: isLast ? Radius.circular(radius) : Radius.zero,
      bottomRight: isLast ? Radius.circular(radius) : Radius.zero,
    );
    canvas.drawRRect(rrect, Paint()..color = backgroundColor);

    final half = strokeWidth / 2;
    if (!isLast) {
      final divY = size.height - dividerThickness / 2;
      canvas.drawLine(
        Offset(strokeWidth, divY),
        Offset(size.width - strokeWidth, divY),
        Paint()
          ..color = dividerColor
          ..strokeWidth = dividerThickness,
      );
    }

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    if (isFirst) {
      final r = radius - half;
      final path = Path()
        ..moveTo(half, size.height)
        ..lineTo(half, half + r)
        ..arcToPoint(Offset(half + r, half), radius: Radius.circular(r))
        ..lineTo(size.width - half - r, half)
        ..arcToPoint(
          Offset(size.width - half, half + r),
          radius: Radius.circular(r),
        )
        ..lineTo(size.width - half, size.height);
      canvas.drawPath(path, borderPaint);
    } else if (isLast) {
      final r = radius - half;
      final path = Path()
        ..moveTo(half, 0)
        ..lineTo(half, size.height - half - r)
        ..arcToPoint(
          Offset(half + r, size.height - half),
          radius: Radius.circular(r),
          clockwise: false,
        )
        ..lineTo(size.width - half - r, size.height - half)
        ..arcToPoint(
          Offset(size.width - half, size.height - half - r),
          radius: Radius.circular(r),
          clockwise: false,
        )
        ..lineTo(size.width - half, 0);
      canvas.drawPath(path, borderPaint);
    } else {
      canvas.drawLine(Offset(half, 0), Offset(half, size.height), borderPaint);
      canvas.drawLine(
        Offset(size.width - half, 0),
        Offset(size.width - half, size.height),
        borderPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TreazureCardSlicePainter oldDelegate) =>
      oldDelegate.backgroundColor != backgroundColor ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.dividerColor != dividerColor ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.dividerThickness != dividerThickness ||
      oldDelegate.radius != radius ||
      oldDelegate.isFirst != isFirst ||
      oldDelegate.isLast != isLast;
}

enum TactileButtonVariant { primary, secondary, danger, butter, gold, ghost }

/// 主/次/危险/奶油黄贴纸按钮：按压位移 `(2px, 3px)` + 阴影塌缩，120ms 弹性曲线。
/// 置灰时保留入口、去阴影并显示禁用态样式。
class TactileButton extends StatelessWidget {
  const TactileButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = TactileButtonVariant.primary,
    this.icon,
    this.disabledReason,
    this.compact = false,
    this.expanded = false,
    this.subtle = false,
    this.backgroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final TactileButtonVariant variant;
  final IconData? icon;
  final String? disabledReason;
  final bool compact;
  final bool expanded;
  final bool subtle;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final enabled = onPressed != null;

    final Color bg;
    final Color fg;
    final Color border;
    if (!enabled) {
      bg = t.readOnlySurface;
      fg = t.readOnlyInk;
      border = t.readOnlyInk;
    } else {
      switch (variant) {
        case TactileButtonVariant.primary:
          bg = t.mint;
          fg = t.onAccentInk;
          border = t.ink;
        case TactileButtonVariant.secondary:
          bg = t.surface;
          fg = t.ink;
          border = t.ink;
        case TactileButtonVariant.danger:
          bg = t.coral;
          fg = t.onAccentInk;
          border = t.ink;
        case TactileButtonVariant.butter:
          bg = t.butter;
          fg = t.onAccentInk;
          border = t.ink;
        case TactileButtonVariant.gold:
          bg = t.isDark ? t.butterDeep : const Color(0xFFF7D877);
          fg = t.onAccentInk;
          border = t.ink;
        case TactileButtonVariant.ghost:
          bg = Colors.transparent;
          fg = t.inkSoft;
          border = t.divider;
      }
    }

    final pad = subtle
        ? EdgeInsets.symmetric(
            horizontal: expanded ? 4 : 16,
            vertical: compact ? 8 : 11,
          )
        : compact
        ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
        : const EdgeInsets.symmetric(horizontal: 16, vertical: 12);
    final hasShadow =
        !subtle && enabled && variant != TactileButtonVariant.ghost;
    final quietDanger =
        subtle && enabled && variant == TactileButtonVariant.danger;

    final buttonBox = Container(
      width: expanded ? double.infinity : null,
      padding: pad,
      decoration: BoxDecoration(
        color: enabled
            ? (backgroundColor ?? (quietDanger ? t.canvas : bg))
            : bg,
        borderRadius: BorderRadius.circular(
          subtle ? 18 : TreazureTheme.radiusMd,
        ),
        border: Border.all(
          color: subtle ? t.divider : border,
          width: subtle
              ? 1
              : variant == TactileButtonVariant.ghost
              ? TreazureTheme.strokeHairline
              : TreazureTheme.strokeRegular,
        ),
        boxShadow: hasShadow ? (compact ? t.hardSm : t.hardMd) : const [],
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 16 : 18, color: fg),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: (compact ? t.labelMd : t.labelLg).copyWith(
                color: quietDanger ? t.coralInk : fg,
              ),
            ),
          ),
        ],
      ),
    );

    final interactive = _TactilePressWrapper(
      onTap: onPressed,
      enabled: enabled,
      hasShadow: hasShadow,
      borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
      child: buttonBox,
    );

    if (disabledReason == null || enabled) return interactive;
    return Column(
      crossAxisAlignment: expanded
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        interactive,
        const SizedBox(height: 4),
        Text(disabledReason!, style: t.bodySm.copyWith(color: t.readOnlyInk)),
      ],
    );
  }
}

class _TactilePressWrapper extends StatefulWidget {
  const _TactilePressWrapper({
    required this.child,
    required this.onTap,
    required this.enabled,
    required this.hasShadow,
    required this.borderRadius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;
  final bool hasShadow;
  final BorderRadius borderRadius;

  @override
  State<_TactilePressWrapper> createState() => _TactilePressWrapperState();
}

class _TactilePressWrapperState extends State<_TactilePressWrapper> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (!widget.enabled || _pressed == next) return;
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) {
      return widget.child;
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: TreazureMotion.pressDuration,
        curve: TreazureMotion.pressCurve,
        transform: Matrix4.translationValues(
          _pressed && widget.hasShadow ? 2.0 : 0.0,
          _pressed && widget.hasShadow ? 3.0 : 0.0,
          0.0,
        ),
        child: widget.child,
      ),
    );
  }
}

/// 药丸形状态标签。
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.accentColor,
    this.icon,
    this.readOnly = false,
  });

  final String label;
  final Color accentColor;
  final IconData? icon;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final bg = readOnly ? t.readOnlySurface : t.pillBackground(accentColor);
    final fg = readOnly ? t.readOnlyInk : t.pillForeground(accentColor);
    final border = readOnly ? t.readOnlyInk : t.ink;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
        border: Border.all(color: border, width: TreazureTheme.strokeHairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(label, style: t.labelSm.copyWith(color: fg)),
          ),
        ],
      ),
    );
  }
}

/// 成员头像 + 昵称（绝不展示邮箱或手机号）。
class MemberBadge extends StatelessWidget {
  const MemberBadge({
    super.key,
    required this.displayName,
    this.isOwner = false,
    this.isRemoved = false,
    this.compact = false,
  });

  final String displayName;
  final bool isOwner;
  final bool isRemoved;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final trimmed = displayName.trim();
    final initial = trimmed.isEmpty
        ? '友'
        : String.fromCharCode(trimmed.runes.first);
    final avatarBg = isRemoved
        ? t.readOnlySurface
        : (isOwner ? t.butter : t.lavenderSoft);
    final fg = isRemoved ? t.readOnlyInk : (isOwner ? t.onAccentInk : t.ink);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: compact ? 22 : 28,
          height: compact ? 22 : 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: avatarBg,
            shape: BoxShape.circle,
            border: Border.all(
              color: isRemoved ? t.readOnlyInk : t.ink,
              width: TreazureTheme.strokeHairline,
            ),
          ),
          child: Text(
            initial,
            style: (compact ? t.labelSm : t.labelMd).copyWith(color: fg),
          ),
        ),
        SizedBox(width: compact ? 6 : 8),
        Flexible(
          child: Text(
            trimmed.isEmpty ? '成员' : trimmed,
            overflow: TextOverflow.ellipsis,
            style: (compact ? t.labelSm : t.labelMd).copyWith(
              color: isRemoved ? t.readOnlyInk : t.ink,
            ),
          ),
        ),
      ],
    );
  }
}

/// 顶部常驻决策横幅（带 2px 描边 + 硬阴影，含结论 + 明确动作，不用 toast 承载）。
class StickyBanner extends StatelessWidget {
  const StickyBanner({
    super.key,
    required this.title,
    this.subtitle,
    required this.accentColor,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
    this.leadingIllustration,
  });

  final String title;
  final String? subtitle;
  final Color accentColor;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Widget? leadingIllustration;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final fg = t.onAccentInk;

    return AnimatedSize(
      duration: TreazureMotion.bannerDuration,
      curve: TreazureMotion.standardCurve,
      child: Container(
        margin: const EdgeInsets.only(bottom: TreazureTheme.spaceSm),
        padding: const EdgeInsets.all(TreazureTheme.spaceSm),
        decoration: BoxDecoration(
          color: accentColor,
          borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
          border: Border.all(color: t.ink, width: TreazureTheme.strokeRegular),
          boxShadow: t.hardMd,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (leadingIllustration != null) ...[
                  leadingIllustration!,
                  const SizedBox(width: 10),
                ] else if (icon != null) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(icon, size: 18, color: fg),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: t.labelLg.copyWith(color: fg)),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          subtitle!,
                          style: t.bodySm.copyWith(
                            color: fg.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (actionLabel != null || secondaryLabel != null) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (actionLabel != null && onAction != null)
                    TactileButton(
                      label: actionLabel!,
                      onPressed: onAction,
                      compact: true,
                      variant: TactileButtonVariant.secondary,
                    ),
                  if (secondaryLabel != null && onSecondary != null)
                    TactileButton(
                      label: secondaryLabel!,
                      onPressed: onSecondary,
                      compact: true,
                      variant: TactileButtonVariant.primary,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 所有者专属功能置灰包装：保留入口 + 去掉硬阴影 + 展示原因说明。
class OwnerOnlyGate extends StatelessWidget {
  const OwnerOnlyGate({
    super.key,
    required this.isOwner,
    required this.reason,
    required this.child,
  });

  final bool isOwner;
  final String reason;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (isOwner) return child;
    final t = TreazureTheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Opacity(opacity: 0.72, child: IgnorePointer(child: child)),
        const SizedBox(height: 4),
        Row(
          children: [
            Icon(Icons.lock_outline, size: 14, color: t.readOnlyInk),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                reason,
                style: t.bodySm.copyWith(color: t.readOnlyInk),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 强确认弹窗：一句结论标题 + 具体影响明细 + 动作动词主按钮（绝不写「确定」）。
Future<bool> showCriticalConfirmDialog(
  BuildContext context, {
  required String title,
  Widget? body,
  required String confirmLabel,
  String cancelLabel = '先不操作',
  bool dangerous = true,
}) async {
  final result = await showTreazureDialog<bool>(
    context: context,
    barrierLabel: cancelLabel,
    builder: (dialogContext) {
      final t = TreazureTheme.of(dialogContext);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(TreazureTheme.spaceMd),
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: TactileCard(
                radius: TreazureTheme.radiusXl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      title,
                      style: t.headlineMd,
                      textAlign: body == null ? TextAlign.center : null,
                    ),
                    if (body != null) ...[
                      const SizedBox(height: 12),
                      DefaultTextStyle(style: t.bodyMd, child: body),
                    ],
                    const SizedBox(height: 20),
                    if (body == null)
                      Row(
                        children: [
                          Expanded(
                            child: TactileButton(
                              label: cancelLabel,
                              expanded: true,
                              subtle: true,
                              variant: TactileButtonVariant.secondary,
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(false),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TactileButton(
                              label: confirmLabel,
                              backgroundColor: dangerous && !t.isDark
                                  ? const Color(0xFFF9DEDA)
                                  : null,
                              expanded: true,
                              subtle: true,
                              variant: dangerous
                                  ? TactileButtonVariant.danger
                                  : TactileButtonVariant.primary,
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(true),
                            ),
                          ),
                        ],
                      )
                    else ...[
                      TactileButton(
                        label: confirmLabel,
                        expanded: true,
                        variant: dangerous
                            ? TactileButtonVariant.danger
                            : TactileButtonVariant.primary,
                        onPressed: () => Navigator.of(dialogContext).pop(true),
                      ),
                      const SizedBox(height: 10),
                      TactileButton(
                        label: cancelLabel,
                        expanded: true,
                        variant: TactileButtonVariant.secondary,
                        onPressed: () => Navigator.of(dialogContext).pop(false),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  return result ?? false;
}

/// 导出内容展示与一键复制面板（JSON / CSV / 7 天同步日志）。
Future<void> showExportPreviewSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required String content,
}) async {
  await showTreazureModalSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final t = TreazureTheme.of(sheetCtx);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(TreazureTheme.spaceMd),
          child: TactileCard(
            radius: TreazureTheme.radiusXl,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: t.headlineMd),
                const SizedBox(height: 4),
                Text(subtitle, style: t.bodySm),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: t.surfaceSunken,
                      borderRadius: BorderRadius.circular(
                        TreazureTheme.radiusMd,
                      ),
                      border: Border.all(
                        color: t.divider,
                        width: TreazureTheme.strokeHairline,
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        content.isEmpty ? '暂无记录' : content,
                        style: t.bodySm.copyWith(fontFamily: 'monospace'),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TactileButton(
                        label: '复制内容',
                        icon: Icons.copy_rounded,
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: content));
                          if (sheetCtx.mounted) {
                            Navigator.of(sheetCtx).pop();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TactileButton(
                        label: '关闭',
                        variant: TactileButtonVariant.secondary,
                        onPressed: () => Navigator.of(sheetCtx).pop(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// 顶部炭黑胶囊 Toast（还原 Stitch 核心-3 / 核心-5 轻反馈）。
void showTreazureToast(BuildContext context, String message) {
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _TreazureToastOverlay(
      message: message,
      onDone: () {
        if (entry.mounted) entry.remove();
      },
    ),
  );
  overlay.insert(entry);
}

/// 记账保存成功深棕胶囊反馈（「✓ 已保存」，自动消失）。
void showTreazureSavedToast(BuildContext context, {String message = '✓ 已保存'}) {
  final overlay = Overlay.maybeOf(context);
  if (overlay == null) return;
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) {
      final t = TreazureTheme.of(ctx);
      return _TreazureToastOverlay(
        toastKey: const Key('tx_saved_toast'),
        message: message,
        backgroundColor: t.isDark ? t.surfaceSunken : t.ink,
        textColor: TreazureTheme.of(ctx).butterLight,
        showIcon: false,
        onDone: () {
          if (entry.mounted) entry.remove();
        },
      );
    },
  );
  overlay.insert(entry);
}

class _TreazureToastOverlay extends StatefulWidget {
  const _TreazureToastOverlay({
    this.toastKey,
    required this.message,
    this.backgroundColor,
    this.textColor,
    this.showIcon = true,
    required this.onDone,
  });

  final Key? toastKey;
  final String message;
  final Color? backgroundColor;
  final Color? textColor;
  final bool showIcon;
  final VoidCallback onDone;

  @override
  State<_TreazureToastOverlay> createState() => _TreazureToastOverlayState();
}

class _TreazureToastOverlayState extends State<_TreazureToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 2200),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            widget.onDone();
          }
        });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Positioned(
      top: MediaQuery.of(context).padding.top + 14,
      left: 24,
      right: 24,
      child: IgnorePointer(
        child: Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              key: widget.toastKey,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(
                color: widget.backgroundColor ?? t.heroBlack,
                borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
                border: Border.all(
                  color: t.ink,
                  width: TreazureTheme.strokeRegular,
                ),
                boxShadow: t.hardMd,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.showIcon) ...[
                    Icon(Icons.check_circle_rounded, size: 16, color: t.mint),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      widget.message,
                      style: t.labelMd.copyWith(
                        color: widget.textColor ?? t.butterLight,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 还原 Stitch #139 错误弹窗与异常提示（珊瑚警告徽标 + 可可描边 + 重试/排查指南）。
Future<void> showTreazureErrorDialog(
  BuildContext context, {
  required String title,
  required String message,
  String retryLabel = '重试连接',
  VoidCallback? onRetry,
  String? guideLabel = '查看排查指南',
  VoidCallback? onGuide,
}) async {
  await showTreazureDialog<void>(
    context: context,
    barrierLabel: '关闭',
    builder: (dialogContext) {
      final t = TreazureTheme.of(dialogContext);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(TreazureTheme.spaceMd),
          child: Material(
            color: Colors.transparent,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: TactileCard(
                radius: TreazureTheme.radiusXl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: t.coralSoft,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: t.ink,
                              width: TreazureTheme.strokeRegular,
                            ),
                          ),
                          child: Icon(
                            Icons.warning_amber_rounded,
                            color: t.coralInk,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(title, style: t.headlineMd)),
                        IconButton(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(message, style: t.bodyMd),
                    const SizedBox(height: 16),
                    if (onRetry != null) ...[
                      TactileButton(
                        label: retryLabel,
                        icon: Icons.refresh_rounded,
                        expanded: true,
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                          onRetry();
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (onGuide != null && guideLabel != null) ...[
                      TactileButton(
                        label: guideLabel,
                        icon: Icons.help_outline_rounded,
                        variant: TactileButtonVariant.secondary,
                        expanded: true,
                        onPressed: () {
                          Navigator.of(dialogContext).pop();
                          onGuide();
                        },
                      ),
                    ] else
                      TactileButton(
                        label: '知道了',
                        variant: TactileButtonVariant.secondary,
                        expanded: true,
                        onPressed: () => Navigator.of(dialogContext).pop(),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
