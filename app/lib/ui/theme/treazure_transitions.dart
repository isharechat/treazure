/// Treazure 全应用统一 GPU 合成转场与连贯动效体系。
///
/// 设计原则：
/// - 所有转场全程仅驱动 GPU 合成层（Slide / Fade / Scale / Align / Size / Rotation），
///   零 CPU 帧同步重绘，单次动画耗时严格控制在 160ms–220ms 之间；
/// - 零 `Timer` / `Future.delayed`，彻底避免测试环境挂起或内存泄漏；
/// - 尊重 `MediaQuery.disableAnimationsOf(context)`。
library;

import 'package:material_ui/material_ui.dart';

/// 全局统一页面切换转场：新页面横向轻量滑入 + 微缩放 + 淡入；底层旧页面轻微视差左移与退远。
class TreazurePageTransitionsBuilder extends PageTransitionsBuilder {
  const TreazurePageTransitionsBuilder();

  static final Animatable<Offset> _inSlideTween = Tween<Offset>(
    begin: const Offset(0.07, 0.0),
    end: Offset.zero,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  static final Animatable<double> _inScaleTween = Tween<double>(
    begin: 0.985,
    end: 1.0,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  static final Animatable<double> _inFadeTween = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).chain(CurveTween(curve: const Interval(0.0, 0.85, curve: Curves.easeOut)));

  static final Animatable<Offset> _outSlideTween = Tween<Offset>(
    begin: Offset.zero,
    end: const Offset(-0.035, 0.0),
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  static final Animatable<double> _outScaleTween = Tween<double>(
    begin: 1.0,
    end: 0.975,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }

    return RepaintBoundary(
      child: SlideTransition(
        position: _outSlideTween.animate(secondaryAnimation),
        child: ScaleTransition(
          scale: _outScaleTween.animate(secondaryAnimation),
          child: SlideTransition(
            position: _inSlideTween.animate(animation),
            child: ScaleTransition(
              scale: _inScaleTween.animate(animation),
              child: FadeTransition(
                opacity: _inFadeTween.animate(animation),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 模态级全屏编辑器专用路由（如「记一笔」、账单编辑、跨币种转账）：自底微升 + 微缩 + 淡入。
class TreazureModalPageRoute<T> extends PageRouteBuilder<T> {
  static final Animatable<Offset> _inSlideTween = Tween<Offset>(
    begin: const Offset(0.0, 0.07),
    end: Offset.zero,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  static final Animatable<double> _inScaleTween = Tween<double>(
    begin: 0.97,
    end: 1.0,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  static final Animatable<double> _inFadeTween = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).chain(CurveTween(curve: const Interval(0.0, 0.82, curve: Curves.easeOut)));

  static final Animatable<double> _outScaleTween = Tween<double>(
    begin: 1.0,
    end: 0.975,
  ).chain(CurveTween(curve: Curves.easeOutCubic));

  TreazureModalPageRoute({
    required WidgetBuilder builder,
    super.settings,
  }) : super(
         transitionDuration: const Duration(milliseconds: 220),
         reverseTransitionDuration: const Duration(milliseconds: 180),
         pageBuilder: (context, _, _) => builder(context),
         transitionsBuilder: (context, animation, secondaryAnimation, child) {
           if (MediaQuery.disableAnimationsOf(context)) {
             return child;
           }
           return RepaintBoundary(
             child: ScaleTransition(
               scale: _outScaleTween.animate(secondaryAnimation),
               child: SlideTransition(
                 position: _inSlideTween.animate(animation),
                 child: ScaleTransition(
                   scale: _inScaleTween.animate(animation),
                   child: FadeTransition(
                     opacity: _inFadeTween.animate(animation),
                     child: child,
                   ),
                 ),
               ),
             ),
           );
         },
       );
}

final Animatable<double> _dialogFadeTween = Tween<double>(
  begin: 0.0,
  end: 1.0,
).chain(CurveTween(curve: const Interval(0.0, 0.8, curve: Curves.easeOut)));

final Animatable<Offset> _dialogSlideTween = Tween<Offset>(
  begin: const Offset(0.0, 0.025),
  end: Offset.zero,
).chain(CurveTween(curve: Curves.easeOutCubic));

final Animatable<double> _dialogScaleTween = Tween<double>(
  begin: 0.93,
  end: 1.0,
).chain(CurveTween(curve: Curves.easeOutCubic));

/// 统一弹框过渡动画（0.93 -> 1.0 缩放 + 微上滑 + 淡入，200ms）。
Widget buildTreazureDialogTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  if (MediaQuery.disableAnimationsOf(context)) {
    return child;
  }
  return FadeTransition(
    opacity: _dialogFadeTween.animate(animation),
    child: SlideTransition(
      position: _dialogSlideTween.animate(animation),
      child: ScaleTransition(
        scale: _dialogScaleTween.animate(animation),
        child: RepaintBoundary(child: child),
      ),
    ),
  );
}

/// 统一弹出手账弹窗（替代裸 `showDialog`，全应用保持一致弹性缩放浮入）。
Future<T?> showTreazureDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  String? barrierLabel,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: barrierLabel ?? '关闭弹窗',
    barrierColor: Colors.black.withValues(alpha: 0.42),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (dialogCtx, _, _) => builder(dialogCtx),
    transitionBuilder: buildTreazureDialogTransition,
  );
}

const AnimationStyle kTreazureSheetAnimationStyle = AnimationStyle(
  duration: Duration(milliseconds: 220),
  reverseDuration: Duration(milliseconds: 180),
  curve: Curves.easeOutCubic,
  reverseCurve: Curves.easeInCubic,
);

/// 统一底部浮层抽屉（带透明底与一致的 `220ms` 顺滑弹出曲线）。
Future<T?> showTreazureModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: kTreazureSheetAnimationStyle,
    builder: builder,
  );
}

/// 页内方向性内容切换容器（用于月份步进、周期切换、收支类型与表单模式切换）。
class TreazureDirectionalSwitcher extends StatelessWidget {
  const TreazureDirectionalSwitcher({
    super.key,
    required this.child,
    this.direction = 1,
    this.duration = const Duration(milliseconds: 180),
    this.slideOffset = 0.05,
    this.alignment = Alignment.center,
  });

  final Widget child;
  final int direction;
  final Duration duration;
  final double slideOffset;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final dir = direction >= 0 ? 1.0 : -1.0;
    return ClipRect(
      child: AnimatedSwitcher(
        duration: duration,
        reverseDuration: const Duration(milliseconds: 140),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (currentChild, previousChildren) {
          return Stack(
            alignment: alignment,
            children: [
              ...previousChildren,
              ?currentChild,
            ],
          );
        },
        transitionBuilder: (widget, anim) {
          if (MediaQuery.disableAnimationsOf(context)) {
            return widget;
          }
          final isIncoming = widget.key == child.key;
          final beginDx = isIncoming ? slideOffset * dir : -slideOffset * dir;
          return FadeTransition(
            opacity: anim,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: Offset(beginDx, 0.0),
                end: Offset.zero,
              ).animate(anim),
              child: widget,
            ),
          );
        },
        child: child,
      ),
    );
  }
}

/// 折叠展开容器（展开时平滑撑开高度并淡入；收起时完全卸载子节点，保持无障碍树与测试洁净）。
class TreazureAnimatedCollapse extends StatelessWidget {
  const TreazureAnimatedCollapse({
    super.key,
    required this.expanded,
    required this.child,
    this.duration = const Duration(milliseconds: 180),
    this.alignment = Alignment.topCenter,
  });

  final bool expanded;
  final Widget child;
  final Duration duration;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: duration,
      reverseDuration: const Duration(milliseconds: 150),
      curve: Curves.easeOutCubic,
      alignment: alignment,
      clipBehavior: Clip.hardEdge,
      child: expanded
          ? _CollapseFadeIn(duration: duration, child: child)
          : const SizedBox.shrink(),
    );
  }
}

class _CollapseFadeIn extends StatelessWidget {
  const _CollapseFadeIn({required this.duration, required this.child});

  final Duration duration;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: duration,
      curve: Curves.easeOut,
      builder: (context, value, content) =>
          Opacity(opacity: value, child: content),
      child: child,
    );
  }
}

/// 通用滑动胶囊分段控制器：底色胶囊跟随选中项平滑滑动（200ms `Curves.easeOutCubic`），可选顶部随动挂件。
class TreazureSlidingSegmentOption<T> {
  const TreazureSlidingSegmentOption({
    required this.value,
    required this.label,
    required this.activeColor,
    this.activeTextColor,
    this.inactiveTextColor,
    this.indicatorBorder,
  });

  final T value;
  final String label;
  final Color activeColor;
  final Color? activeTextColor;
  final Color? inactiveTextColor;
  final Border? indicatorBorder;
}

class TreazureSlidingSegment<T> extends StatelessWidget {
  const TreazureSlidingSegment({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.enabled = true,
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 2.0,
    this.padding = const EdgeInsets.all(3),
    this.itemPadding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    this.shadows = const [],
    this.textStyle,
    this.topFloatingBadge,
    this.topBadgeOffset = -12.0,
    this.duration = const Duration(milliseconds: 200),
  });

  final T value;
  final List<TreazureSlidingSegmentOption<T>> options;
  final ValueChanged<T> onChanged;
  final bool enabled;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderWidth;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry itemPadding;
  final List<BoxShadow> shadows;
  final TextStyle? textStyle;
  final Widget? topFloatingBadge;
  final double topBadgeOffset;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    assert(options.isNotEmpty);
    var selectedIdx = 0;
    for (var i = 0; i < options.length; i++) {
      if (options[i].value == value) {
        selectedIdx = i;
        break;
      }
    }
    final activeOpt = options[selectedIdx];
    final count = options.length;
    final alignX = count <= 1 ? 0.0 : -1.0 + 2.0 * (selectedIdx / (count - 1));
    final effectiveStyle = textStyle ?? Theme.of(context).textTheme.labelMedium;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(
          color: borderColor ?? Theme.of(context).colorScheme.onSurface,
          width: borderWidth,
        ),
        boxShadow: shadows,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final hasBoundedWidth = constraints.hasBoundedWidth &&
              constraints.maxWidth.isFinite;
          final slotWidth = hasBoundedWidth
              ? constraints.maxWidth / count
              : null;

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: AnimatedAlign(
                  alignment: Alignment(alignX, 0),
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  child: FractionallySizedBox(
                    widthFactor: 1.0 / count,
                    heightFactor: 1.0,
                    child: AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        color: activeOpt.activeColor,
                        borderRadius: BorderRadius.circular(9999),
                        border: activeOpt.indicatorBorder,
                      ),
                    ),
                  ),
                ),
              ),
              if (topFloatingBadge != null && slotWidth != null)
                AnimatedPositioned(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  top: topBadgeOffset,
                  left: selectedIdx * slotWidth,
                  width: slotWidth,
                  child: Center(child: IgnorePointer(child: topFloatingBadge!)),
                ),
              Row(
                mainAxisSize:
                    hasBoundedWidth ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  for (var i = 0; i < options.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: enabled ? () => onChanged(options[i].value) : null,
                        child: Container(
                          padding: itemPadding,
                          alignment: Alignment.center,
                          child: Text(
                            options[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: effectiveStyle?.copyWith(
                              color: i == selectedIdx
                                  ? activeOpt.activeTextColor
                                  : options[i].inactiveTextColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 安全的 `Hero` 共享图标容器（飞渡过程包裹透明 `Material`，避免装饰/字体样式突变）。
class TreazureHeroIcon extends StatelessWidget {
  const TreazureHeroIcon({
    super.key,
    required this.tag,
    required this.child,
  });

  final Object tag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Hero(
      tag: tag,
      flightShuttleBuilder: (
        flightContext,
        animation,
        flightDirection,
        fromHeroContext,
        toHeroContext,
      ) {
        final target = flightDirection == HeroFlightDirection.push
            ? toHeroContext.widget
            : fromHeroContext.widget;
        return Material(
          type: MaterialType.transparency,
          child: (target is Hero) ? target.child : child,
        );
      },
      child: child,
    );
  }
}
