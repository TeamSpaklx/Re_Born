import 'package:flutter/cupertino.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';
import 'app_bottom_sheet.dart';
import 'cta_button.dart';

/// 년·월을 고르는 바텀시트: 년 · 월 두 개의 휠과 아래 "이동" 버튼.
/// [earliest]~[latest] 달만 고를 수 있고(마지막 해는 [latest] 달까지), "이동"을 누르면 그 달의 1일,
/// 바깥을 눌러 닫으면 null을 돌려준다. 모양은 시각 선택 시트(`showAppTimePickerSheet`)와 같다.
Future<DateTime?> showAppMonthPickerSheet(
  BuildContext context, {
  required DateTime initial,
  required DateTime latest,
  DateTime? earliest,
}) {
  final last = DateTime(latest.year, latest.month);
  final first = earliest == null
      ? DateTime(last.year - 2, last.month)
      : DateTime(earliest.year, earliest.month);
  final start = DateTime(initial.year, initial.month);
  return showAppBottomSheet<DateTime>(
    context,
    title: '언제로 갈까요?',
    builder: (context) => _MonthPickerBody(
      first: first.isAfter(last) ? last : first,
      last: last,
      initial: start.isAfter(last)
          ? last
          : start.isBefore(first)
          ? first
          : start,
    ),
  );
}

class _MonthPickerBody extends StatefulWidget {
  const _MonthPickerBody({
    required this.first,
    required this.last,
    required this.initial,
  });

  final DateTime first;
  final DateTime last;
  final DateTime initial;

  @override
  State<_MonthPickerBody> createState() => _MonthPickerBodyState();
}

class _MonthPickerBodyState extends State<_MonthPickerBody> {
  static const _wheelHeight = 200.0;
  static const _itemExtent = 40.0;

  late int _year = widget.initial.year;
  late int _month = widget.initial.month;
  late final _yearController = FixedExtentScrollController(
    initialItem: widget.initial.year - widget.first.year,
  );
  late final _monthController = FixedExtentScrollController(
    initialItem: _month - _minMonth(_year),
  );

  int get _yearCount => widget.last.year - widget.first.year + 1;

  /// 그 해에 고를 수 있는 첫 달·마지막 달.
  int _minMonth(int year) => year == widget.first.year ? widget.first.month : 1;
  int _maxMonth(int year) => year == widget.last.year ? widget.last.month : 12;

  @override
  void dispose() {
    _yearController.dispose();
    _monthController.dispose();
    super.dispose();
  }

  void _onYearChanged(int index) {
    final year = widget.first.year + index;
    final min = _minMonth(year);
    final max = _maxMonth(year);
    final month = _month.clamp(min, max);
    setState(() {
      _year = year;
      _month = month;
    });
    // 해가 바뀌면 고를 수 있는 달 수가 달라지므로 월 휠 위치를 다시 맞춘다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_monthController.hasClients) {
        _monthController.jumpToItem(month - min);
      }
    });
  }

  Widget _wheel({
    required Key key,
    required FixedExtentScrollController controller,
    required int count,
    required String Function(int) label,
    required ValueChanged<int> onChanged,
  }) {
    final colors = context.colors;
    return Expanded(
      child: CupertinoPicker(
        key: key,
        scrollController: controller,
        itemExtent: _itemExtent,
        selectionOverlay: const SizedBox.shrink(),
        onSelectedItemChanged: onChanged,
        children: [
          for (var i = 0; i < count; i++)
            Center(
              child: Text(
                label(i),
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
    final min = _minMonth(_year);
    final monthCount = _maxMonth(_year) - min + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          key: const Key('month-picker-wheel'),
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
                    key: const Key('month-picker-year'),
                    controller: _yearController,
                    count: _yearCount,
                    label: (i) => '${widget.first.year + i}년',
                    onChanged: _onYearChanged,
                  ),
                  _wheel(
                    key: const Key('month-picker-month'),
                    controller: _monthController,
                    count: monthCount,
                    label: (i) => '${min + i}월',
                    onChanged: (i) => setState(() => _month = min + i),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.space16),
        CtaButton(
          key: const Key('month-picker-go'),
          label: '이동',
          height: 52,
          onPressed: () => Navigator.of(context).pop(DateTime(_year, _month)),
        ),
      ],
    );
  }
}
