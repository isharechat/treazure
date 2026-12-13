/// 公共贴纸风组件：硬描边卡片、弹性按压按钮、状态胶囊、成员头像、常驻横幅与强确认弹窗。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/treazure_theme.dart';

/// 2px 可可/奶油硬描边 + 硬阴影卡片。
class TactileCard extends StatelessWidget {
  const TactileCard({
    super.key,
    required this.child,
    this.backgroundColor,
    this.borderColor,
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
        (readOnly
            ? t.readOnlySurface
            : (sunken ? t.surfaceSunken : t.surface));
    final border =
        borderColor ??
        (sunken ? t.divider : (readOnly ? t.readOnlyInk : t.ink));
    final strokeWidth = sunken
        ? TreazureTheme.strokeHairline
        : TreazureTheme.strokeRegular;
    final shadows = (!showShadow || sunken || readOnly) ? const <BoxShadow>[] : t.hardMd;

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

enum TactileButtonVariant { primary, secondary, danger, butter, ghost }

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
  });

  final String label;
  final VoidCallback? onPressed;
  final TactileButtonVariant variant;
  final IconData? icon;
  final String? disabledReason;
  final bool compact;
  final bool expanded;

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
        case TactileButtonVariant.ghost:
          bg = Colors.transparent;
          fg = t.inkSoft;
          border = t.divider;
      }
    }

    final pad = compact
        ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
        : const EdgeInsets.symmetric(horizontal: 16, vertical: 12);
    final hasShadow = enabled && variant != TactileButtonVariant.ghost;

    final buttonBox = Container(
      width: expanded ? double.infinity : null,
      padding: pad,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
        border: Border.all(
          color: border,
          width: variant == TactileButtonVariant.ghost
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
              style: (compact ? t.labelMd : t.labelLg).copyWith(color: fg),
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
        Text(
          disabledReason!,
          style: t.bodySm.copyWith(color: t.readOnlyInk),
        ),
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
        border: Border.all(
          color: border,
          width: TreazureTheme.strokeHairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: fg),
            const SizedBox(width: 4),
          ],
          Text(label, style: t.labelSm.copyWith(color: fg)),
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
    final initial = trimmed.isEmpty ? '友' : String.fromCharCode(trimmed.runes.first);
    final avatarBg = isRemoved
        ? t.readOnlySurface
        : (isOwner ? t.butter : t.lavenderSoft);
    final fg = isRemoved
        ? t.readOnlyInk
        : (isOwner ? t.onAccentInk : t.ink);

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
        Opacity(
          opacity: 0.72,
          child: IgnorePointer(child: child),
        ),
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
  required Widget body,
  required String confirmLabel,
  String cancelLabel = '先不操作',
  bool dangerous = true,
}) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: cancelLabel,
    transitionDuration: TreazureMotion.sheetDuration,
    pageBuilder: (dialogContext, _, _) {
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
                    Text(title, style: t.headlineMd),
                    const SizedBox(height: 12),
                    DefaultTextStyle(style: t.bodyMd, child: body),
                    const SizedBox(height: 20),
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
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (context, anim, _, child) {
      final curved = CurvedAnimation(
        parent: anim,
        curve: TreazureMotion.standardCurve,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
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
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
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
                          await Clipboard.setData(
                            ClipboardData(text: content),
                          );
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
