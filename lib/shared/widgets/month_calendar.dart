import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/theme/app_assets.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_motion.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';
import '../../core/utils/app_haptics.dart';
import '../../core/utils/dates.dart';
import 'month_header.dart';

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

class _MonthCalendarState extends State<MonthCalendar> {
  static const _weekdays = ['일', '월', '화', '수', '목', '금', '토'];

  /// 밀어 넘길 때 필요한 속도(px/s).
  static const _flingVelocity = 300.0;

  /// 새 달이 들어오는 방향: 1이면 오른쪽에서(다음 달), -1이면 왼쪽에서(이전 달).
  int _direction = 1;

  DateTime get month => widget.month;
  DateTime get selected => widget.selected;
  DateTime get today => widget.today;

  bool get _canGoNext => DateTime(
    month.year,
    month.month + 1,
  ).isBefore(DateTime(today.year, today.month + 1));

  @override
  void didUpdateWidget(MonthCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = DateTime(oldWidget.month.year, oldWidget.month.month);
    final after = DateTime(month.year, month.month);
    if (after != before) _direction = after.isAfter(before) ? 1 : -1;
  }

  void _onSwipe(DragEndDetails details) {
    final v = details.primaryVelocity ?? 0;
    if (v.abs() < _flingVelocity) return;
    if (v < 0) {
      if (!_canGoNext) return;
      AppHaptics.selection();
      widget.onMonthChanged(DateTime(month.year, month.month + 1));
    } else {
      AppHaptics.selection();
      widget.onMonthChanged(DateTime(month.year, month.month - 1));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final first = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leading = first.weekday % 7; // 일요일 시작.
    final rows = ((leading + daysInMonth) / 7).ceil();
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
        GestureDetector(
          key: const Key('month-grid'),
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: _onSwipe,
          child: ClipRect(
            child: AnimatedSwitcher(
              duration: reduceMotion ? Duration.zero : AppMotion.normal,
              switchInCurve: AppMotion.enter,
              transitionBuilder: (child, animation) {
                final incoming = child.key == ValueKey(first);
                final dx = (incoming ? 1.0 : -1.0) * _direction * 0.25;
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: animation.drive(
                      Tween(begin: Offset(dx, 0), end: Offset.zero),
                    ),
                    child: child,
                  ),
                );
              },
              child: Column(
                key: ValueKey(first),
                children: [
                  for (var r = 0; r < rows; r++)
                    Row(
                      children: [
                        for (var c = 0; c < 7; c++)
                          Expanded(
                            child: _cell(
                              context,
                              r * 7 + c - leading + 1,
                              daysInMonth,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _cell(BuildContext context, int day, int daysInMonth) {
    const height = 66.0;
    if (day < 1 || day > daysInMonth) return const SizedBox(height: height);
    final colors = context.colors;
    final date = DateTime(month.year, month.month, day);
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
      child: GestureDetector(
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
