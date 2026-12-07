import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';
import '../../core/utils/app_haptics.dart';
import '../../core/utils/dates.dart';
import 'month_header.dart';
import 'pressable.dart';

/// 월 달력: 위에 달 머리줄([MonthHeader]: 이전·다음 달, 제목을 누르면 년·월 시트, "오늘"),
/// 요일 줄, 날짜 격자. 날짜 아래에 [markerFor]가 돌려주는 작은 표시(감정 캐릭터 등)를 놓는다.
/// 선택한 날은 핑크 원, 오늘은 핑크 글자. 격자를 좌우로 밀면 이전·다음 달로 넘어간다(미래 달 제외).
/// (docs/DESIGN_SYSTEM.md 7.6, 기록 탭)
class MonthCalendar extends StatefulWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.selected,
    required this.today,
    required this.onSelected,
    required this.onMonthChanged,
    this.markerFor,
    this.markerLabelFor,
    this.onToday,
    this.earliest,
  });

  /// 보여 줄 달(아무 날짜나 넣으면 그 달).
  final DateTime month;
  final DateTime selected;
  final DateTime today;
  final ValueChanged<DateTime> onSelected;
  final ValueChanged<DateTime> onMonthChanged;
  final Widget? Function(DateTime day)? markerFor;

  /// 화면 낭독기가 날짜 뒤에 읽을 표시 설명(예: "슬픔"). 표시가 그림뿐이라 따로 받는다.
  final String? Function(DateTime day)? markerLabelFor;

  /// "오늘" 버튼을 눌렀을 때(다른 달을 볼 때만 보인다). null이면 버튼 없음.
  final VoidCallback? onToday;

  /// 년·월 시트에서 고를 수 있는 가장 이른 달.
  final DateTime? earliest;

  @override
  State<MonthCalendar> createState() => _MonthCalendarState();
}

class _MonthCalendarState extends State<MonthCalendar>
    with SingleTickerProviderStateMixin {
  static const _weekdays = ['일', '월', '화', '수', '목', '금', '토'];
  static const _cellHeight = 66.0;

  /// 이 속도(px/s) 이상으로 튕기면 끈 거리와 상관없이 넘긴다.
  static const _flingVelocity = 300.0;

  /// 격자를 옆으로 민 거리(px). 0이면 이번 달이 제자리. 손가락·스프링이 이 값을 움직인다.
  late final AnimationController _offset = AnimationController.unbounded(
    vsync: this,
  )..addListener(() => setState(() {}));

  /// 격자 폭(마지막 레이아웃 값). 넘김 판정과 스프링 목표에 쓴다.
  double _width = 0;

  /// 손을 떼며 넘기기로 한 달. 부모가 그 달로 바꿔 주면 [didUpdateWidget]이 위치를 이어 받는다.
  DateTime? _committing;

  /// 손을 뗀 속도(px/s). 넘긴 뒤 스프링이 이어 받는다.
  double _releaseVelocity = 0;

  /// 버튼·시트로 이웃이 아닌 달로 갔을 때 옆에 같이 그릴 이전 달. null이면 밀린 쪽의 이웃 달.
  DateTime? _companion;

  DateTime get month => widget.month;
  DateTime get selected => widget.selected;
  DateTime get today => widget.today;

  DateTime get _first => DateTime(month.year, month.month);

  bool get _canGoNext => DateTime(
    month.year,
    month.month + 1,
  ).isBefore(DateTime(today.year, today.month + 1));

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  @override
  void didUpdateWidget(MonthCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = DateTime(oldWidget.month.year, oldWidget.month.month);
    final after = _first;
    if (after == before) return;
    final forward = after.isAfter(before);
    if (_committing == after) {
      // 손을 떼며 넘긴 달: 지금 보이는 위치 그대로 새 달 기준으로 바꿔 스프링으로 마저 간다.
      _committing = null;
      _companion = null;
      _offset.value += forward ? _width : -_width;
      _settle(velocity: _releaseVelocity);
      return;
    }
    // 화살표·년월 시트·"오늘": 새 달이 진행 방향에서 들어온다.
    _committing = null;
    if (_reduceMotion || _width == 0) {
      _companion = null;
      _offset.value = 0;
      return;
    }
    _companion = before;
    _offset.value = forward ? _width : -_width;
    _settle();
  }

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  /// 제자리(0)로 스프링. 손을 뗀 속도를 이어 받는다.
  void _settle({double velocity = 0}) {
    if (_reduceMotion) {
      _offset.value = 0;
      _companion = null;
      return;
    }
    _offset
        .animateWith(
          SpringSimulation(AppMotion.pageSpring, _offset.value, 0, velocity),
        )
        .whenComplete(() {
          // 스프링은 0에 한없이 가까워지기만 하므로 끝나면 정확히 맞춘다.
          if (!mounted) return;
          _offset.value = 0;
          setState(() => _companion = null);
        });
  }

  void _onDragStart(DragStartDetails _) {
    // 움직이는 중에도 잡으면 그 자리에서 이어서 끈다.
    _offset.stop();
    _companion = null;
    _committing = null;
  }

  void _onDragUpdate(DragUpdateDetails d) {
    final raw = _offset.value + d.primaryDelta!;
    if (raw < 0 && !_canGoNext) {
      // 미래 달은 없다: 끈 거리보다 덜 따라오는 고무줄 저항.
      final pulled = _unRubber(_offset.value) + d.primaryDelta!;
      _offset.value = pulled < 0 ? _rubber(pulled) : pulled;
      return;
    }
    _offset.value = raw.clamp(-_width, _width);
  }

  /// 끌기가 끝나지 않고 취소됐을 때(시작 전 탭·플랫폼 취소 등): 밀려 있으면 이번 달로 돌려놓는다.
  void _onDragCancel() {
    if (_offset.value != 0 && !_offset.isAnimating && _committing == null) {
      _settle();
    }
  }

  double _rubber(double x) {
    const c = AppMotion.rubberBand;
    return x * _width * c / (_width + c * x.abs());
  }

  double _unRubber(double y) {
    if (y >= 0) return y;
    const c = AppMotion.rubberBand;
    // _rubber의 역함수(음수 구간).
    return y * _width / (c * _width + c * y);
  }

  void _onDragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    final dx = _offset.value;
    final goNext =
        _canGoNext && dx < 0 && (dx < -_width / 2 || v < -_flingVelocity);
    final goPrev = dx > 0 && (dx > _width / 2 || v > _flingVelocity);
    if (!goNext && !goPrev) {
      _settle(velocity: v);
      return;
    }
    final target = DateTime(month.year, month.month + (goNext ? 1 : -1));
    AppHaptics.selection();
    _committing = target;
    _releaseVelocity = v;
    widget.onMonthChanged(target);
    // 부모가 다음 프레임까지 달을 바꾸지 않았으면 제자리로.
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || _committing != target) return;
        _committing = null;
        _settle(velocity: v);
      })
      ..scheduleFrame();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonthHeader(
          month: month,
          today: today,
          earliest: widget.earliest,
          onMonthChanged: widget.onMonthChanged,
          onToday: widget.onToday,
        ),
        const SizedBox(height: AppSpacing.space8),
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: SizedBox(
                  height: 28,
                  child: Center(
                    child: Text(
                      _weekdays[i],
                      style: AppTextStyles.body.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            _width = constraints.maxWidth;
            final dx = _offset.value;
            final companion = dx == 0
                ? null
                : _companion ??
                      (dx > 0
                          ? DateTime(month.year, month.month - 1)
                          : _canGoNext
                          ? DateTime(month.year, month.month + 1)
                          : null);
            final progress = _width == 0
                ? 0.0
                : (dx.abs() / _width).clamp(0.0, 1.0);
            final height = companion == null
                ? _gridHeight(_first)
                : lerpDouble(
                    _gridHeight(_first),
                    _gridHeight(companion),
                    progress,
                  )!;
            return GestureDetector(
              key: const Key('month-grid'),
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: _onDragStart,
              onHorizontalDragUpdate: _onDragUpdate,
              onHorizontalDragEnd: _onDragEnd,
              onHorizontalDragCancel: _onDragCancel,
              child: ClipRect(
                child: SizedBox(
                  width: _width,
                  height: height,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (companion != null)
                        _page(
                          context,
                          companion,
                          dx > 0 ? dx - _width : dx + _width,
                          interactive: false,
                        ),
                      _page(context, _first, dx, interactive: true),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  static int _rows(DateTime m) {
    final leading = DateTime(m.year, m.month).weekday % 7; // 일요일 시작.
    final days = DateTime(m.year, m.month + 1, 0).day;
    return ((leading + days) / 7).ceil();
  }

  static double _gridHeight(DateTime m) => _rows(m) * _cellHeight;

  /// 한 달 격자를 [left]에 놓는다. 넘기는 동안 이번 달과 옆 달이 자리를 바꿔도
  /// 같은 위젯 구조·키를 유지해 눌림 상태가 끊기지 않게 한다. 옆 달은 눌리지 않고 낭독되지 않는다.
  Widget _page(
    BuildContext context,
    DateTime m,
    double left, {
    required bool interactive,
  }) => Positioned(
    key: ValueKey(m),
    top: 0,
    left: left,
    width: _width,
    child: IgnorePointer(
      ignoring: !interactive,
      child: ExcludeSemantics(
        excluding: !interactive,
        child: _grid(context, m),
      ),
    ),
  );

  Widget _grid(BuildContext context, DateTime m) {
    final leading = DateTime(m.year, m.month).weekday % 7;
    final daysInMonth = DateTime(m.year, m.month + 1, 0).day;
    return Column(
      children: [
        for (var r = 0; r < _rows(m); r++)
          Row(
            children: [
              for (var c = 0; c < 7; c++)
                Expanded(
                  child: _cell(
                    context,
                    m,
                    r * 7 + c - leading + 1,
                    daysInMonth,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _cell(BuildContext context, DateTime m, int day, int daysInMonth) {
    const height = _cellHeight;
    if (day < 1 || day > daysInMonth) return const SizedBox(height: height);
    final colors = context.colors;
    final date = DateTime(m.year, m.month, day);
    final isSelected = dateOnly(date) == dateOnly(selected);
    final isToday = dateOnly(date) == dateOnly(today);
    final isFuture = date.isAfter(dateOnly(today));
    final marker = widget.markerFor?.call(date);

    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${date.month}월 $day일${isToday ? ', 오늘' : ''}'
          '${widget.markerLabelFor?.call(date) == null ? '' : ', ${widget.markerLabelFor!(date)}'}',
      excludeSemantics: true,
      onTap: isFuture ? null : () => widget.onSelected(date),
      child: Pressable(
        feedback: PressFeedback.fade,
        key: Key('day-${date.year}-${date.month}-$day'),
        behavior: HitTestBehavior.opaque,
        onTap: isFuture
            ? null
            : () {
                AppHaptics.selection();
                widget.onSelected(date);
              },
        child: SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: AppMotion.fast,
                width: 28,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? colors.cta : Colors.transparent,
                ),
                child: Text(
                  '$day',
                  style: AppTextStyles.body.copyWith(
                    color: isSelected
                        ? colors.onCta
                        : isFuture
                        ? colors.textSecondary.withValues(alpha: 0.4)
                        : isToday
                        ? colors.brand
                        : colors.textBlack,
                    fontWeight: isToday || isSelected
                        ? FontWeight.w700
                        : FontWeight.w500,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(height: 28, child: marker),
            ],
          ),
        ),
      ),
    );
  }
}
