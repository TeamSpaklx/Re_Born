import 'package:flutter/cupertino.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';
import '../../core/utils/dates.dart';
import 'app_bottom_sheet.dart';
import 'cta_button.dart';

/// 날짜·시각을 고르는 바텀시트: 날짜 · 오전/오후 · 시 · 분 네 개의 휠과 아래 버튼.
/// 날짜는 [now]부터 [days]일 전까지("오늘", "어제", "11월 27일 (금)")이고, 미래 시각을 고르면
/// [now]로 맞춰 돌려준다. 바깥을 눌러 닫으면 null. 모양은 `showAppTimePickerSheet`와 같다.
Future<DateTime?> showAppDateTimePickerSheet(
  BuildContext context, {
  required String title,
  required DateTime initial,
  required DateTime now,
  int days = 30,
  String confirmLabel = '확인',
}) {
  return showAppBottomSheet<DateTime>(
    context,
    title: title,
    builder: (context) => _DateTimePickerBody(
      initial: initial.isAfter(now) ? now : initial,
      now: now,
      days: days,
      confirmLabel: confirmLabel,
    ),
  );
}

/// 휠의 날짜 글자: 오늘 / 어제 / "11월 27일 (금)".
String dateWheelLabel(DateTime day, DateTime today) {
  const weekdays = ['월', '화', '수', '목', '금', '토', '일'];
  final diff = daysBetween(day, today);
  if (diff == 0) return '오늘';
  if (diff == 1) return '어제';
  return '${day.month}월 ${day.day}일 (${weekdays[day.weekday - 1]})';
}

class _DateTimePickerBody extends StatefulWidget {
  const _DateTimePickerBody({
    required this.initial,
    required this.now,
    required this.days,
    required this.confirmLabel,
  });

  final DateTime initial;
  final DateTime now;
  final int days;
  final String confirmLabel;

  @override
  State<_DateTimePickerBody> createState() => _DateTimePickerBodyState();
}

class _DateTimePickerBodyState extends State<_DateTimePickerBody> {
  static const _wheelHeight = 200.0;
  static const _itemExtent = 40.0;

  late final DateTime _today = dateOnly(widget.now);

  /// 날짜 휠 위치: 0이 가장 오래된 날, 마지막이 오늘.
  late int _dayIndex = (widget.days - 1 - daysBetween(widget.initial, _today))
      .clamp(0, widget.days - 1);
  late int _period = widget.initial.hour < 12 ? 0 : 1;
  late int _hourIndex = widget.initial.hour % 12;
  late int _minute = widget.initial.minute;

  DateTime _dayAt(int index) => DateTime(
    _today.year,
    _today.month,
    _today.day - (widget.days - 1 - index),
  );

  DateTime get _value {
    final day = _dayAt(_dayIndex);
    final picked = DateTime(
      day.year,
      day.month,
      day.day,
      _period * 12 + _hourIndex,
      _minute,
    );
    return picked.isAfter(widget.now) ? widget.now : picked;
  }

  Widget _wheel({
    required Key key,
    required int initial,
    required int count,
    required String Function(int) label,
    required ValueChanged<int> onChanged,
    bool looping = false,
    int flex = 1,
  }) {
    final colors = context.colors;
    return Expanded(
      flex: flex,
      child: CupertinoPicker(
        key: key,
        scrollController: FixedExtentScrollController(initialItem: initial),
        itemExtent: _itemExtent,
        looping: looping,
        selectionOverlay: const SizedBox.shrink(),
        onSelectedItemChanged: onChanged,
        children: [
          for (var i = 0; i < count; i++)
            Center(
              child: Text(
                label(i),
                maxLines: 1,
                style: AppTextStyles.groupTitle.copyWith(
                  color: colors.textBlack,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          key: const Key('date-time-picker-wheel'),
          height: _wheelHeight,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                height: _itemExtent,
                decoration: BoxDecoration(
                  color: colors.chip,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              Row(
                children: [
                  _wheel(
                    key: const Key('date-time-picker-day'),
                    initial: _dayIndex,
                    count: widget.days,
                    flex: 2,
                    label: (i) => dateWheelLabel(_dayAt(i), _today),
                    onChanged: (i) => setState(() => _dayIndex = i),
                  ),
                  _wheel(
                    key: const Key('date-time-picker-period'),
                    initial: _period,
                    count: 2,
                    label: (i) => i == 0 ? '오전' : '오후',
                    onChanged: (i) => setState(() => _period = i),
                  ),
                  _wheel(
                    key: const Key('date-time-picker-hour'),
                    initial: _hourIndex,
                    count: 12,
                    looping: true,
                    label: (i) => '${i == 0 ? 12 : i}시',
                    onChanged: (i) => setState(() => _hourIndex = i),
                  ),
                  _wheel(
                    key: const Key('date-time-picker-minute'),
                    initial: _minute,
                    count: 60,
                    looping: true,
                    label: (i) => '${i.toString().padLeft(2, '0')}분',
                    onChanged: (i) => setState(() => _minute = i),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.space16),
        CtaButton(
          key: const Key('date-time-picker-save'),
          label: widget.confirmLabel,
          height: 52,
          onPressed: () => Navigator.of(context).pop(_value),
        ),
      ],
    );
  }
}
