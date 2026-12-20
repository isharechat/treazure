/// Treazure 主题基础插件组件库（1:1 对齐 Stitch `Treazure · 主题基础插件规范`）。
///
/// 包含：
/// - [TreazureRefreshBox]：零拉伸独立滑出刷新托盘（彻底隔离下方卡片/SVG，不发生垂直形变）；
/// - [TreazureLoadingView]：罗小黑/嘿咻手账加载动效（替代原生 Material 转圈）；
/// - [TreazureDropdownField]：2px 可可描边触发器 + 底部手账风单选浮层（替代原生 DropdownButtonFormField）；
/// - [showTreazureDateTimePicker] / [showTreazureDateRangePicker]：手账日历 + 时间步进器 + 快捷区间胶囊。
library;

import 'package:material_ui/material_ui.dart';

import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import 'luo_xiaohei_assets.dart';
import 'tactile_components.dart';

// ─────────────────────────────────────────────────────────────────────────────
// 1. 零拉伸下拉刷新组件 TreazureRefreshBox
// ─────────────────────────────────────────────────────────────────────────────

enum _RefreshStage { idle, pulling, refreshing, done }

class TreazureRefreshBox extends StatefulWidget {
  const TreazureRefreshBox({
    super.key,
    required this.onRefresh,
    required this.child,
    this.enabled = true,
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final bool enabled;

  @override
  State<TreazureRefreshBox> createState() => _TreazureRefreshBoxState();
}

class _TreazureRefreshBoxState extends State<TreazureRefreshBox>
    with SingleTickerProviderStateMixin {
  static const double _triggerThreshold = 54.0;
  static const double _maxTrayExtent = 80.0;
  static const double _refreshHoldHeight = 68.0;

  late final AnimationController _settleController;
  _RefreshStage _stage = _RefreshStage.idle;
  double _pullExtent = 0.0;
  bool _pointerDown = false;

  @override
  void initState() {
    super.initState();
    _settleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..addStatusListener((status) {
      if (status == AnimationStatus.completed &&
          mounted &&
          _stage == _RefreshStage.done) {
        setState(() {
          _stage = _RefreshStage.idle;
          _pullExtent = 0.0;
        });
      }
    });
  }

  @override
  void dispose() {
    _settleController.dispose();
    super.dispose();
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (!widget.enabled) return false;
    if (_stage == _RefreshStage.refreshing || _stage == _RefreshStage.done) {
      return false;
    }

    if (notification is OverscrollNotification &&
        notification.metrics.axis == Axis.vertical) {
      if (notification.overscroll < 0 &&
          notification.metrics.pixels <=
              notification.metrics.minScrollExtent + 0.5) {
        final next = (_pullExtent + (-notification.overscroll) * 0.65).clamp(
          0.0,
          _maxTrayExtent,
        );
        if (next != _pullExtent || _stage != _RefreshStage.pulling) {
          setState(() {
            _stage = next > 0 ? _RefreshStage.pulling : _RefreshStage.idle;
            _pullExtent = next;
          });
        }
      } else if (notification.overscroll > 0 && _pullExtent > 0) {
        _collapsePull();
      }
    } else if (notification is ScrollUpdateNotification &&
        notification.metrics.axis == Axis.vertical) {
      if (notification.metrics.pixels < notification.metrics.minScrollExtent) {
        final negative =
            notification.metrics.minScrollExtent - notification.metrics.pixels;
        final next = (negative * 0.7).clamp(0.0, _maxTrayExtent);
        setState(() {
          _stage = next > 0 ? _RefreshStage.pulling : _RefreshStage.idle;
          _pullExtent = next;
        });
      } else if (_pullExtent > 0 && (notification.scrollDelta ?? 0) > 0) {
        final next = (_pullExtent - notification.scrollDelta!).clamp(
          0.0,
          _maxTrayExtent,
        );
        setState(() {
          _pullExtent = next;
          _stage = next > 0 ? _RefreshStage.pulling : _RefreshStage.idle;
        });
      }
    } else if (notification is ScrollEndNotification) {
      _maybeRelease();
    }

    return false;
  }

  void _maybeRelease() {
    if (!mounted || !widget.enabled) return;
    if (_stage != _RefreshStage.pulling) return;

    if (_pullExtent >= _triggerThreshold) {
      _startRefresh();
    } else if (_pullExtent > 0) {
      _collapsePull();
    }
  }

  void _collapsePull() {
    setState(() {
      _stage = _RefreshStage.idle;
      _pullExtent = 0.0;
    });
  }

  Future<void> _startRefresh() async {
    setState(() {
      _stage = _RefreshStage.refreshing;
      _pullExtent = _refreshHoldHeight;
    });
    try {
      await widget.onRefresh();
    } finally {
      if (mounted) {
        setState(() {
          _stage = _RefreshStage.done;
          _pullExtent = _refreshHoldHeight;
        });
        _settleController.forward(from: 0.0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final trayHeight = switch (_stage) {
      _RefreshStage.idle => 0.0,
      _RefreshStage.pulling => _pullExtent,
      _RefreshStage.refreshing => _refreshHoldHeight,
      _RefreshStage.done => _refreshHoldHeight,
    };

    return Listener(
      onPointerDown: (_) => _pointerDown = true,
      onPointerUp: (_) {
        _pointerDown = false;
        _maybeRelease();
      },
      onPointerCancel: (_) {
        _pointerDown = false;
        _maybeRelease();
      },
      child: Column(
        children: [
          AnimatedContainer(
            duration: _pointerDown && _stage == _RefreshStage.pulling
                ? Duration.zero
                : const Duration(milliseconds: 200),
            curve: TreazureMotion.standardCurve,
            height: trayHeight,
            child: ClipRect(
              child: OverflowBox(
                minHeight: _refreshHoldHeight,
                maxHeight: _refreshHoldHeight,
                alignment: Alignment.bottomCenter,
                child: _RefreshTrayCard(
                  stage: _stage,
                  armed: _pullExtent >= _triggerThreshold,
                ),
              ),
            ),
          ),
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: _handleScrollNotification,
              child: widget.child,
            ),
          ),
        ],
      ),
    );
  }
}

class _RefreshTrayCard extends StatelessWidget {
  const _RefreshTrayCard({required this.stage, required this.armed});

  final _RefreshStage stage;
  final bool armed;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);

    final (bg, borderColor, textColor, label, badgeText) = switch (stage) {
      _RefreshStage.idle || _RefreshStage.pulling =>
        armed
            ? (
                t.butter,
                t.ink,
                t.onAccentInk,
                '松手召唤嘿咻同步…',
                '已就绪',
              )
            : (
                t.surfaceSunken,
                t.divider,
                t.ink,
                '继续下拉召唤嘿咻同步…',
                '下拉刷新',
              ),
      _RefreshStage.refreshing => (
        t.butter,
        t.ink,
        t.onAccentInk,
        '嘿咻空间同步中…',
        '同步中',
      ),
      _RefreshStage.done => (
        t.mint,
        t.ink,
        t.mintInk,
        '✓ 已对齐最新账本',
        '已完成',
      ),
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
          border: Border.all(
            color: borderColor,
            width: TreazureTheme.strokeRegular,
          ),
        ),
        child: Row(
          children: [
            if (stage == _RefreshStage.done)
              Icon(Icons.check_circle_rounded, size: 22, color: t.mintInk)
            else
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: t.heroBlack,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: LuoIllustration(
                  asset: stage == _RefreshStage.refreshing
                      ? LuoAsset.heixiuFront
                      : (armed ? LuoAsset.luoXiaoheiSit : LuoAsset.heixiuPeek),
                  width: 18,
                  height: 18,
                ),
              ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: t.labelLg.copyWith(color: textColor),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: stage == _RefreshStage.pulling && !armed
                    ? t.divider
                    : t.surface,
                borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
                border: stage == _RefreshStage.pulling && !armed
                    ? null
                    : Border.all(
                        color: t.ink,
                        width: TreazureTheme.strokeHairline,
                      ),
              ),
              child: Text(
                badgeText,
                style: t.labelSm.copyWith(
                  color: stage == _RefreshStage.done ? t.mintInk : textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2. 主题加载状态组件 TreazureLoadingView
// ─────────────────────────────────────────────────────────────────────────────

class TreazureLoadingView extends StatefulWidget {
  const TreazureLoadingView({
    super.key,
    this.message = '正在翻开手账…',
  });

  final String message;

  @override
  State<TreazureLoadingView> createState() => _TreazureLoadingViewState();
}

class _TreazureLoadingViewState extends State<TreazureLoadingView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce;
  late final CurvedAnimation _bounceCurve;
  late final Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _bounce = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _bounceCurve = CurvedAnimation(parent: _bounce, curve: Curves.easeInOut);
    _slideAnim = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(0, -0.08),
    ).animate(_bounceCurve);
  }

  @override
  void dispose() {
    _bounceCurve.dispose();
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Center(
      child: RepaintBoundary(
        child: TactileCard(
          radius: TreazureTheme.radiusXl,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SlideTransition(
                position: _slideAnim,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: t.butter,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: t.ink,
                      width: TreazureTheme.strokeRegular,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: const LuoIllustration(
                    asset: LuoAsset.heixiuFront,
                    width: 32,
                    height: 30,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(widget.message, style: t.labelLg),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 3. 主题下拉框与底部手账选项浮层 TreazureDropdownField
// ─────────────────────────────────────────────────────────────────────────────

class TreazureDropdownOption<T> {
  const TreazureDropdownOption({
    required this.value,
    required this.label,
    this.subtitle,
  });

  final T value;
  final String label;
  final String? subtitle;
}

class TreazureDropdownField<T> extends StatelessWidget {
  const TreazureDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hintText = '请选择',
    this.sheetTitle,
    this.enabled = true,
  });

  final String label;
  final T value;
  final List<TreazureDropdownOption<T>> options;
  final ValueChanged<T>? onChanged;
  final String hintText;
  final String? sheetTitle;
  final bool enabled;

  Future<void> _openSheet(BuildContext context) async {
    final selected = await showTreazureModalSheet<({T value})>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final t = TreazureTheme.of(sheetCtx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetCtx).size.height * 0.68,
              ),
              child: TactileCard(
                radius: TreazureTheme.radiusXl,
                padding: const EdgeInsets.all(TreazureTheme.spaceMd),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: t.divider, width: 1.5),
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: t.lavenderSoft,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: t.ink,
                                width: TreazureTheme.strokeRegular,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const LuoIllustration(
                              asset: LuoAsset.heixiuMiniBadge,
                              width: 20,
                              height: 18,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              sheetTitle ?? label,
                              style: t.headlineSm,
                            ),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.of(sheetCtx).pop(),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: t.surfaceSunken,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: t.ink,
                                  width: TreazureTheme.strokeRegular,
                                ),
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: t.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < options.length; i++) ...[
                              if (i > 0) const SizedBox(height: 8),
                              _DropdownOptionTile<T>(
                                option: options[i],
                                selected: options[i].value == value,
                                onTap: () => Navigator.of(sheetCtx).pop(
                                  (value: options[i].value),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    if (selected != null) {
      onChanged?.call(selected.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final isInteractive = enabled && onChanged != null;
    TreazureDropdownOption<T>? current;
    for (final opt in options) {
      if (opt.value == value) {
        current = opt;
        break;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Text(
            label,
            style: t.labelSm.copyWith(
              color: isInteractive ? t.inkSoft : t.readOnlyInk,
            ),
          ),
        ),
        GestureDetector(
          onTap: isInteractive ? () => _openSheet(context) : null,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isInteractive ? t.surface : t.readOnlySurface,
              borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
              border: Border.all(
                color: isInteractive ? t.ink : t.readOnlyInk,
                width: TreazureTheme.strokeRegular,
              ),
              boxShadow: isInteractive ? t.hardSm : const [],
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    current?.label ?? hintText,
                    style: t.labelLg.copyWith(
                      color: current == null
                          ? t.inkSoft
                          : (isInteractive ? t.ink : t.readOnlyInk),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.expand_more_rounded,
                  size: 20,
                  color: isInteractive ? t.inkSoft : t.readOnlyInk,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DropdownOptionTile<T> extends StatelessWidget {
  const _DropdownOptionTile({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final TreazureDropdownOption<T> option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: selected ? t.mint : t.surfaceSunken,
          borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
          border: Border.all(
            color: selected ? t.ink : t.divider,
            width: TreazureTheme.strokeRegular,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.label,
                    style: selected
                        ? t.labelLg.copyWith(color: t.mintInk)
                        : t.bodyMd.copyWith(color: t.ink),
                  ),
                  if (option.subtitle != null)
                    Text(
                      option.subtitle!,
                      style: t.bodySm.copyWith(
                        color: selected ? t.mintInk : t.inkSoft,
                      ),
                    ),
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_rounded, size: 20, color: t.mintInk),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 4. 主题日期时间 & 区间选择器（替代系统默认 showDatePicker / TimePicker / RangePicker）
// ─────────────────────────────────────────────────────────────────────────────

Future<DateTime?> showTreazureDateTimePicker(
  BuildContext context, {
  required DateTime initialDateTime,
  DateTime? firstDate,
  DateTime? lastDate,
}) {
  return showTreazureModalSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    builder: (ctx) => _TreazureDateDialog(
      mode: _CalendarMode.singleDateTime,
      initialDateTime: initialDateTime,
      firstDate: firstDate ?? DateTime(2000),
      lastDate: lastDate ?? DateTime(2100, 12, 31),
    ),
  );
}

Future<DateTimeRange?> showTreazureDateRangePicker(
  BuildContext context, {
  required DateTimeRange initialRange,
  DateTime? firstDate,
  DateTime? lastDate,
}) {
  return showTreazureModalSheet<DateTimeRange>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    builder: (ctx) => _TreazureDateDialog(
      mode: _CalendarMode.dateRange,
      initialRange: initialRange,
      firstDate: firstDate ?? DateTime(2000),
      lastDate: lastDate ?? DateTime(2100, 12, 31),
    ),
  );
}

enum _CalendarMode { singleDateTime, dateRange }

class _TreazureDateDialog extends StatefulWidget {
  const _TreazureDateDialog({
    required this.mode,
    this.initialDateTime,
    this.initialRange,
    required this.firstDate,
    required this.lastDate,
  });

  final _CalendarMode mode;
  final DateTime? initialDateTime;
  final DateTimeRange? initialRange;
  final DateTime firstDate;
  final DateTime lastDate;

  @override
  State<_TreazureDateDialog> createState() => _TreazureDateDialogState();
}

class _TreazureDateDialogState extends State<_TreazureDateDialog> {
  late int _displayYear;
  late int _displayMonth;
  int _monthDir = 1;

  // singleDateTime state
  late DateTime _selectedDate;
  late int _hour;
  late int _minute;

  // dateRange state
  late DateTime _rangeStart;
  late DateTime _rangeEnd;
  bool _awaitingEnd = false;
  String? _activePreset;
  bool _showDateWheel = false;
  bool _showTimeWheel = false;
  FixedExtentScrollController? _yearWheelCtrl;
  FixedExtentScrollController? _monthWheelCtrl;
  FixedExtentScrollController? _hourWheelCtrl;
  FixedExtentScrollController? _minuteWheelCtrl;

  int get _minYear => widget.firstDate.year;
  int get _maxYear => widget.lastDate.year;
  int get _yearCount => (_maxYear - _minYear + 1).clamp(1, 300);

  @override
  void dispose() {
    _yearWheelCtrl?.dispose();
    _monthWheelCtrl?.dispose();
    _hourWheelCtrl?.dispose();
    _minuteWheelCtrl?.dispose();
    super.dispose();
  }

  void _syncDateWheels() {
    final yearIndex = (_displayYear - _minYear).clamp(0, _yearCount - 1);
    final monthIndex = (_displayMonth - 1).clamp(0, 11);
    if (_yearWheelCtrl?.hasClients == true &&
        _yearWheelCtrl!.selectedItem != yearIndex) {
      _yearWheelCtrl!.jumpToItem(yearIndex);
    }
    if (_monthWheelCtrl?.hasClients == true &&
        _monthWheelCtrl!.selectedItem != monthIndex) {
      _monthWheelCtrl!.jumpToItem(monthIndex);
    }
  }

  void _syncTimeWheels() {
    if (_hourWheelCtrl?.hasClients == true &&
        _hourWheelCtrl!.selectedItem != _hour) {
      _hourWheelCtrl!.jumpToItem(_hour);
    }
    if (_minuteWheelCtrl?.hasClients == true &&
        _minuteWheelCtrl!.selectedItem != _minute) {
      _minuteWheelCtrl!.jumpToItem(_minute);
    }
  }

  void _toggleDateWheel() {
    setState(() {
      _showDateWheel = !_showDateWheel;
      if (_showDateWheel) {
        _showTimeWheel = false;
        _yearWheelCtrl?.dispose();
        _monthWheelCtrl?.dispose();
        _yearWheelCtrl = FixedExtentScrollController(
          initialItem: (_displayYear - _minYear).clamp(0, _yearCount - 1),
        );
        _monthWheelCtrl = FixedExtentScrollController(
          initialItem: (_displayMonth - 1).clamp(0, 11),
        );
      }
    });
  }

  void _toggleTimeWheel() {
    setState(() {
      _showTimeWheel = !_showTimeWheel;
      if (_showTimeWheel) {
        _showDateWheel = false;
        _hourWheelCtrl?.dispose();
        _minuteWheelCtrl?.dispose();
        _hourWheelCtrl = FixedExtentScrollController(initialItem: _hour);
        _minuteWheelCtrl = FixedExtentScrollController(initialItem: _minute);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.mode == _CalendarMode.singleDateTime) {
      final dt = widget.initialDateTime ?? DateTime.now();
      _selectedDate = DateTime(dt.year, dt.month, dt.day);
      _hour = dt.hour;
      _minute = dt.minute;
      _displayYear = dt.year;
      _displayMonth = dt.month;
      _rangeStart = _selectedDate;
      _rangeEnd = _selectedDate;
    } else {
      final r = widget.initialRange!;
      _rangeStart = DateTime(r.start.year, r.start.month, r.start.day);
      _rangeEnd = DateTime(r.end.year, r.end.month, r.end.day);
      _selectedDate = _rangeStart;
      _hour = 0;
      _minute = 0;
      _displayYear = _rangeEnd.year;
      _displayMonth = _rangeEnd.month;
    }
  }

  void _stepMonth(int delta) {
    final next = DateTime(_displayYear, _displayMonth + delta, 1);
    if (next.year < _minYear || next.year > _maxYear) return;
    setState(() {
      _monthDir = delta >= 0 ? 1 : -1;
      _displayYear = next.year;
      _displayMonth = next.month;
    });
    _syncDateWheels();
  }

  void _applyQuickDate(int offset) {
    final now = DateTime.now();
    final day = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: offset));
    if (day.isBefore(widget.firstDate) || day.isAfter(widget.lastDate)) return;
    setState(() {
      _displayYear = day.year;
      _displayMonth = day.month;
      if (widget.mode == _CalendarMode.singleDateTime) {
        _selectedDate = day;
      }
    });
    _syncDateWheels();
  }

  void _jumpToday() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _displayYear = today.year;
      _displayMonth = today.month;
      if (widget.mode == _CalendarMode.singleDateTime) {
        _selectedDate = today;
      } else {
        _rangeStart = today;
        _rangeEnd = today;
        _awaitingEnd = false;
        _activePreset = null;
      }
    });
    _syncDateWheels();
  }

  void _applyPreset(String id) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    late DateTime s;
    late DateTime e;
    switch (id) {
      case '7d':
        s = today.subtract(const Duration(days: 6));
        e = today;
      case '30d':
        s = today.subtract(const Duration(days: 29));
        e = today;
      case 'this_month':
        s = DateTime(today.year, today.month, 1);
        e = DateTime(today.year, today.month + 1, 0);
      case 'last_month':
        s = DateTime(today.year, today.month - 1, 1);
        e = DateTime(today.year, today.month, 0);
      default:
        s = today;
        e = today;
    }
    setState(() {
      _activePreset = id;
      _rangeStart = s;
      _rangeEnd = e;
      _awaitingEnd = false;
      _displayYear = e.year;
      _displayMonth = e.month;
    });
  }

  void _onTapDay(DateTime day) {
    if (day.isBefore(widget.firstDate) || day.isAfter(widget.lastDate)) return;
    setState(() {
      _displayYear = day.year;
      _displayMonth = day.month;
      if (widget.mode == _CalendarMode.singleDateTime) {
        _selectedDate = day;
      } else {
        _activePreset = null;
        if (!_awaitingEnd) {
          _rangeStart = day;
          _rangeEnd = day;
          _awaitingEnd = true;
        } else {
          if (day.isBefore(_rangeStart)) {
            _rangeEnd = _rangeStart;
            _rangeStart = day;
          } else {
            _rangeEnd = day;
          }
          _awaitingEnd = false;
        }
      }
    });
  }

  List<DateTime> _buildGridDays() {
    final firstOfMonth = DateTime(_displayYear, _displayMonth, 1);
    final leading = firstOfMonth.weekday - 1; // 周一 = 1 -> 0 格前导
    final start = firstOfMonth.subtract(Duration(days: leading));
    final daysInMonth = DateTime(_displayYear, _displayMonth + 1, 0).day;
    final totalCells = (leading + daysInMonth) > 35 ? 42 : 35;
    return [
      for (var i = 0; i < totalCells; i++) start.add(Duration(days: i)),
    ];
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _buildWheelFrame(TreazureTheme t, {required Key key, required Widget child}) {
    return Container(
      key: key,
      height: 120,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
        border: Border.all(
          color: t.divider,
          width: TreazureTheme.strokeHairline,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          IgnorePointer(
            child: Container(
              height: 36,
              decoration: BoxDecoration(
                color: t.butter.withValues(alpha: t.isDark ? 0.22 : 0.65),
                borderRadius: BorderRadius.circular(TreazureTheme.radiusSm),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }

  Widget _buildDateWheel(TreazureTheme t) {
    return _buildWheelFrame(
      t,
      key: const Key('treazure_date_year_month_wheel'),
      child: Row(
        children: [
          Expanded(
            child: ListWheelScrollView.useDelegate(
              controller: _yearWheelCtrl,
              itemExtent: 36,
              diameterRatio: 1.5,
              perspective: 0.002,
              physics: const FixedExtentScrollPhysics(),
              onSelectedItemChanged: (index) {
                final year = _minYear + index;
                if (year != _displayYear) {
                  setState(() => _displayYear = year);
                }
              },
              childDelegate: ListWheelChildBuilderDelegate(
                childCount: _yearCount,
                builder: (context, index) => Center(
                  child: Text(
                    '${_minYear + index}年',
                    style: t.controlLabel.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListWheelScrollView.useDelegate(
              controller: _monthWheelCtrl,
              itemExtent: 36,
              diameterRatio: 1.5,
              perspective: 0.002,
              physics: const FixedExtentScrollPhysics(),
              onSelectedItemChanged: (index) {
                final month = index + 1;
                if (month != _displayMonth) {
                  setState(() => _displayMonth = month);
                }
              },
              childDelegate: ListWheelChildBuilderDelegate(
                childCount: 12,
                builder: (context, index) => Center(
                  child: Text(
                    '${index + 1}月',
                    style: t.controlLabel.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeWheel(TreazureTheme t) {
    return _buildWheelFrame(
      t,
      key: const Key('treazure_time_hour_minute_wheel'),
      child: Row(
        children: [
          Expanded(
            child: ListWheelScrollView.useDelegate(
              controller: _hourWheelCtrl,
              itemExtent: 36,
              diameterRatio: 1.5,
              perspective: 0.002,
              physics: const FixedExtentScrollPhysics(),
              onSelectedItemChanged: (value) {
                if (value != _hour) {
                  setState(() => _hour = value);
                }
              },
              childDelegate: ListWheelChildBuilderDelegate(
                childCount: 24,
                builder: (context, index) => Center(
                  child: Text(
                    '${index.toString().padLeft(2, '0')} 时',
                    style: t.controlLabel.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListWheelScrollView.useDelegate(
              controller: _minuteWheelCtrl,
              itemExtent: 36,
              diameterRatio: 1.5,
              perspective: 0.002,
              physics: const FixedExtentScrollPhysics(),
              onSelectedItemChanged: (value) {
                if (value != _minute) {
                  setState(() => _minute = value);
                }
              },
              childDelegate: ListWheelChildBuilderDelegate(
                childCount: 60,
                builder: (context, index) => Center(
                  child: Text(
                    '${index.toString().padLeft(2, '0')} 分',
                    style: t.controlLabel.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final cells = _buildGridDays();
    final weeks = cells.length ~/ 7;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return TreazureBottomSheetShell(
      maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      child: Center(
        heightFactor: 1.0,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 390),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 顶部：年/月切换 + 区间模式的今天按钮
                Row(
                  children: [
                    _SquareNavBtn(
                      key: const Key('treazure_date_prev_year'),
                      icon: Icons.keyboard_double_arrow_left_rounded,
                      onTap: () => _stepMonth(-12),
                    ),
                    const SizedBox(width: 4),
                    _SquareNavBtn(
                      key: const Key('treazure_date_prev_month'),
                      icon: Icons.chevron_left_rounded,
                      onTap: () => _stepMonth(-1),
                    ),
                    Expanded(
                      child: Center(
                        child: TreazureDirectionalSwitcher(
                          direction: _monthDir,
                          duration: const Duration(milliseconds: 160),
                          child: GestureDetector(
                            key: const Key('treazure_date_month_year_toggle'),
                            behavior: HitTestBehavior.opaque,
                            onTap: _toggleDateWheel,
                            child: Container(
                              key: ValueKey(
                                'cal_${_displayYear}_$_displayMonth',
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _showDateWheel
                                    ? t.butter
                                    : t.surface,
                                borderRadius: BorderRadius.circular(
                                  TreazureTheme.radiusPill,
                                ),
                                border: Border.all(
                                  color: _showDateWheel ? t.ink : t.divider,
                                  width: TreazureTheme.strokeHairline,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      '$_displayYear年$_displayMonth月',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: t.controlLabel.copyWith(
                                        color: _showDateWheel
                                            ? t.onAccentInk
                                            : t.ink,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    _showDateWheel
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    size: 16,
                                    color: _showDateWheel
                                        ? t.onAccentInk
                                        : t.inkSoft,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    _SquareNavBtn(
                      key: const Key('treazure_date_next_month'),
                      icon: Icons.chevron_right_rounded,
                      onTap: () => _stepMonth(1),
                    ),
                    const SizedBox(width: 4),
                    _SquareNavBtn(
                      key: const Key('treazure_date_next_year'),
                      icon: Icons.keyboard_double_arrow_right_rounded,
                      onTap: () => _stepMonth(12),
                    ),
                    if (widget.mode == _CalendarMode.dateRange) ...[
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: _jumpToday,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: t.butter,
                            borderRadius: BorderRadius.circular(
                              TreazureTheme.radiusPill,
                            ),
                            border: Border.all(
                              color: t.ink,
                              width: TreazureTheme.strokeRegular,
                            ),
                            boxShadow: t.hardSm,
                          ),
                          child: Text(
                            '今天',
                            style: t.labelMd.copyWith(color: t.onAccentInk),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (_showDateWheel) ...[
                  const SizedBox(height: 10),
                  _buildDateWheel(t),
                ],
                if (widget.mode == _CalendarMode.singleDateTime) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final quick in const [
                        (offset: 0, label: '今天'),
                        (offset: 1, label: '昨天'),
                        (offset: 2, label: '前天'),
                      ])
                        Builder(
                          builder: (_) {
                            final targetDay = today.subtract(
                              Duration(days: quick.offset),
                            );
                            final selected = _sameDay(_selectedDate, targetDay);
                            return GestureDetector(
                              key: Key('treazure_date_quick_${quick.offset}'),
                              onTap: () => _applyQuickDate(quick.offset),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: selected ? t.softMint : t.surface,
                                  borderRadius: BorderRadius.circular(
                                    TreazureTheme.radiusPill,
                                  ),
                                  border: Border.all(
                                    color: selected ? t.ink : t.divider,
                                    width: selected
                                        ? TreazureTheme.strokeRegular
                                        : TreazureTheme.strokeHairline,
                                  ),
                                ),
                                child: Text(
                                  quick.label,
                                  style: t.controlLabel.copyWith(
                                    color: selected
                                        ? (t.isDark ? t.ink : t.mintInk)
                                        : t.ink,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 14),

                    // 星期栏
                    Row(
                      children: [
                        for (final wd in const [
                          '一',
                          '二',
                          '三',
                          '四',
                          '五',
                          '六',
                          '日',
                        ])
                          Expanded(
                            child: Center(
                              child: Text(
                                wd,
                                style: t.labelMd.copyWith(color: t.inkSoft),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),

                    // 7 列手账日历网格
                    for (var w = 0; w < weeks; w++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            for (var d = 0; d < 7; d++)
                              Expanded(
                                child: _buildDayCell(
                                  t,
                                  cells[w * 7 + d],
                                  today: today,
                                ),
                              ),
                          ],
                        ),
                      ),

                    if (widget.mode == _CalendarMode.dateRange) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final preset in const [
                            (id: '7d', label: '近7天'),
                            (id: '30d', label: '近30天'),
                            (id: 'this_month', label: '本月'),
                            (id: 'last_month', label: '上月'),
                          ])
                            GestureDetector(
                              onTap: () => _applyPreset(preset.id),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: _activePreset == preset.id
                                      ? t.lavenderSoft
                                      : t.surfaceSunken,
                                  borderRadius: BorderRadius.circular(
                                    TreazureTheme.radiusPill,
                                  ),
                                  border: Border.all(
                                    color: _activePreset == preset.id
                                        ? t.ink
                                        : t.divider,
                                    width: TreazureTheme.strokeRegular,
                                  ),
                                ),
                                child: Text(
                                  preset.label,
                                  style: t.labelMd.copyWith(
                                    color: _activePreset == preset.id
                                        ? t.onAccentInk
                                        : t.ink,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: t.butter,
                          borderRadius: BorderRadius.circular(
                            TreazureTheme.radiusMd,
                          ),
                          border: Border.all(
                            color: t.ink,
                            width: TreazureTheme.strokeHairline,
                          ),
                        ),
                        child: Text(
                          '已选区间：${_rangeStart.year}年${_rangeStart.month}月${_rangeStart.day}日  →  ${_rangeEnd.year}年${_rangeEnd.month}月${_rangeEnd.day}日',
                          key: const Key('treazure_date_range_summary'),
                          textAlign: TextAlign.center,
                          style: t.labelMd.copyWith(
                            color: t.onAccentInk,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 8),
                      // 内嵌时间步进条
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: t.surfaceSunken,
                          borderRadius: BorderRadius.circular(
                            TreazureTheme.radiusMd,
                          ),
                          border: Border.all(
                            color: t.divider,
                            width: TreazureTheme.strokeRegular,
                          ),
                        ),
                        child: Row(
                          children: [
                            GestureDetector(
                              key: const Key('treazure_date_time_toggle'),
                              behavior: HitTestBehavior.opaque,
                              onTap: _toggleTimeWheel,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.schedule_rounded,
                                    size: 15,
                                    color: _showTimeWheel ? t.ink : t.inkSoft,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '时间',
                                    style: t.labelMd.copyWith(
                                      color: _showTimeWheel ? t.ink : t.inkSoft,
                                    ),
                                  ),
                                  Icon(
                                    _showTimeWheel
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    size: 16,
                                    color: _showTimeWheel ? t.ink : t.inkSoft,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            _TimeStepButton(
                              label: '-',
                              onTap: () {
                                setState(() => _hour = (_hour - 1 + 24) % 24);
                                _syncTimeWheels();
                              },
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _hour.toString().padLeft(2, '0'),
                              style: t.headlineSm.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            _TimeStepButton(
                              label: '+',
                              onTap: () {
                                setState(() => _hour = (_hour + 1) % 24);
                                _syncTimeWheels();
                              },
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 5),
                              child: Text(':', style: t.headlineSm),
                            ),
                            _TimeStepButton(
                              label: '-',
                              onTap: () {
                                setState(
                                  () => _minute = (_minute - 1 + 60) % 60,
                                );
                                _syncTimeWheels();
                              },
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _minute.toString().padLeft(2, '0'),
                              style: t.headlineSm.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            _TimeStepButton(
                              label: '+',
                              onTap: () {
                                setState(() => _minute = (_minute + 1) % 60);
                                _syncTimeWheels();
                              },
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTap: () {
                                final current = DateTime.now();
                                setState(() {
                                  _hour = current.hour;
                                  _minute = current.minute;
                                });
                                _syncTimeWheels();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: t.surface,
                                  borderRadius: BorderRadius.circular(
                                    TreazureTheme.radiusPill,
                                  ),
                                  border: Border.all(
                                    color: t.ink,
                                    width: TreazureTheme.strokeRegular,
                                  ),
                                ),
                                child: Text('现在', style: t.labelSm),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_showTimeWheel) ...[
                        const SizedBox(height: 8),
                        _buildTimeWheel(t),
                      ],
                    ],
                    const SizedBox(height: 14),

                    // 底部 2 列：取消 / 确认
                    Row(
                      children: [
                        Expanded(
                          child: TactileButton(
                            label: '取消',
                            variant: TactileButtonVariant.secondary,
                            expanded: true,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TactileButton(
                            key: const Key('treazure_date_confirm_button'),
                            label: '确认',
                            expanded: true,
                            onPressed: () {
                              if (widget.mode == _CalendarMode.singleDateTime) {
                                Navigator.of(context).pop(
                                  DateTime(
                                    _selectedDate.year,
                                    _selectedDate.month,
                                    _selectedDate.day,
                                    _hour,
                                    _minute,
                                  ),
                                );
                              } else {
                                Navigator.of(context).pop(
                                  DateTimeRange(
                                    start: _rangeStart,
                                    end: _rangeEnd,
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
  }

  Widget _buildDayCell(
    TreazureTheme t,
    DateTime day, {
    required DateTime today,
  }) {
    final inMonth = day.month == _displayMonth;
    final isEndpoint = widget.mode == _CalendarMode.singleDateTime
        ? _sameDay(day, _selectedDate)
        : (_sameDay(day, _rangeStart) || _sameDay(day, _rangeEnd));
    final isInRangeBand =
        widget.mode == _CalendarMode.dateRange &&
        !day.isBefore(_rangeStart) &&
        !day.isAfter(_rangeEnd);
    final isToday = _sameDay(day, today);
    final isStart = _sameDay(day, _rangeStart);
    final isEnd = _sameDay(day, _rangeEnd);

    BorderRadius? bandRadius;
    if (widget.mode == _CalendarMode.dateRange && isInRangeBand) {
      if (isStart && isEnd) {
        bandRadius = BorderRadius.circular(TreazureTheme.radiusPill);
      } else if (isStart) {
        bandRadius = const BorderRadius.horizontal(
          left: Radius.circular(TreazureTheme.radiusPill),
        );
      } else if (isEnd) {
        bandRadius = const BorderRadius.horizontal(
          right: Radius.circular(TreazureTheme.radiusPill),
        );
      }
    }

    return GestureDetector(
      key: Key('treazure_date_day_${day.year}_${day.month}_${day.day}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => _onTapDay(day),
      child: Container(
        height: 36,
        decoration: isInRangeBand
            ? BoxDecoration(color: t.butter, borderRadius: bandRadius)
            : null,
        alignment: Alignment.center,
        child: Container(
          width: 32,
          height: 32,
          decoration: isEndpoint
              ? BoxDecoration(
                  color: t.mint,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: t.ink,
                    width: TreazureTheme.strokeRegular,
                  ),
                )
              : (isToday && !isInRangeBand
                    ? BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: t.inkSoft,
                          width: TreazureTheme.strokeHairline,
                        ),
                      )
                    : null),
          alignment: Alignment.center,
          child: Text(
            '${day.day}',
            style: t.labelMd.copyWith(
              color: isEndpoint
                  ? t.mintInk
                  : (isInRangeBand
                        ? t.onAccentInk
                        : (inMonth ? t.ink : t.inkFaint)),
              fontWeight: isEndpoint ? FontWeight.w800 : FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _SquareNavBtn extends StatelessWidget {
  const _SquareNavBtn({super.key, required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: t.surfaceSunken,
          borderRadius: BorderRadius.circular(TreazureTheme.radiusSm),
          border: Border.all(color: t.ink, width: TreazureTheme.strokeRegular),
        ),
        child: Icon(icon, size: 17, color: t.ink),
      ),
    );
  }
}

class _TimeStepButton extends StatelessWidget {
  const _TimeStepButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(TreazureTheme.radiusSm),
          border: Border.all(color: t.ink, width: TreazureTheme.strokeRegular),
        ),
        alignment: Alignment.center,
        child: Text(label, style: t.labelLg),
      ),
    );
  }
}
