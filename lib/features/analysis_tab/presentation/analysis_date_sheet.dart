import 'package:flutter/widgets.dart';

import '../../../core/utils/dates.dart';
import '../../../shared/widgets/app_bottom_sheet.dart';
import '../../../shared/widgets/month_calendar.dart';
import '../../entries/models/entry.dart';
import '../../entries/presentation/widgets/emotion_face.dart';

/// 분석 탭 "날짜로 이동" 바텀시트: 달력에서 날짜 하나를 고르면 그 날짜를 돌려준다(닫으면 null).
/// 일기를 쓴 날에는 그날 감정 캐릭터가 붙는다. 오늘 이후는 고를 수 없다.
Future<DateTime?> showAnalysisDatePicker(
  BuildContext context, {
  required DateTime initial,
  required DateTime today,
  required List<Entry> entries,
}) {
  return showAppBottomSheet<DateTime>(
    context,
    title: '날짜로 이동',
    message: '고른 날짜가 들어 있는 기간의 평균을 보여 줘요.',
    builder: (context) =>
        _DatePickBody(initial: initial, today: today, entries: entries),
  );
}

class _DatePickBody extends StatefulWidget {
  const _DatePickBody({
    required this.initial,
    required this.today,
    required this.entries,
  });

  final DateTime initial;
  final DateTime today;
  final List<Entry> entries;

  @override
  State<_DatePickBody> createState() => _DatePickBodyState();
}

class _DatePickBodyState extends State<_DatePickBody> {
  late DateTime _month = DateTime(widget.initial.year, widget.initial.month);
  late final Map<DateTime, Entry> _firstByDay = {
    for (final e in widget.entries.reversed) dateOnly(e.createdAt): e,
  };

  @override
  Widget build(BuildContext context) {
    final oldest = widget.entries.isEmpty
        ? null
        : widget.entries
              .map((e) => e.createdAt)
              .reduce((a, b) => a.isBefore(b) ? a : b);
    return MonthCalendar(
      month: _month,
      selected: widget.initial,
      today: widget.today,
      earliest: oldest,
      onSelected: (d) => Navigator.of(context).pop(d),
      onMonthChanged: (m) => setState(() => _month = m),
      markerFor: (day) {
        final e = _firstByDay[dateOnly(day)];
        return e == null ? null : EmotionFace(emotion: e.emotion, size: 28);
      },
      markerLabelFor: (day) => _firstByDay[dateOnly(day)]?.emotion.label,
    );
  }
}
