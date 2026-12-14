import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show TimeOfDay;

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';
import 'app_bottom_sheet.dart';
import 'cta_button.dart';

/// 시각을 고르는 바텀시트: 오전/오후 · 시 · 분 세 개의 휠과 아래 "저장" 버튼.
/// 저장하면 고른 시각, 바깥을 눌러 닫으면 null을 돌려준다.
///
/// 머티리얼 시계(`showTimePicker`) 대신 이 시트를 쓴다(AGENTS UI 규칙).
/// `CupertinoDatePicker`는 앱에 한국어 지역화가 없어 "AM/PM"으로 나오므로,
/// `CupertinoPicker` 세 개로 직접 만들어 글자를 한국어로 둔다.
Future<TimeOfDay?> showAppTimePickerSheet(
  BuildContext context, {
  required String title,
  required TimeOfDay initial,
}) {
  return showAppBottomSheet<TimeOfDay>(
    context,
    title: title,
    builder: (context) => _TimePickerBody(initial: initial),
  );
}

class _TimePickerBody extends StatefulWidget {
  const _TimePickerBody({required this.initial});

  final TimeOfDay initial;

  @override
  State<_TimePickerBody> createState() => _TimePickerBodyState();
}

class _TimePickerBodyState extends State<_TimePickerBody> {
  static const _wheelHeight = 200.0;
  static const _itemExtent = 40.0;

  /// 0 오전, 1 오후.
  late int _period = widget.initial.hour < 12 ? 0 : 1;

  /// 1~12 중 하나의 위치(0 = 12시, 1 = 1시 … 11 = 11시).
  late int _hourIndex = widget.initial.hour % 12;
  late int _minute = widget.initial.minute;

  TimeOfDay get _value =>
      TimeOfDay(hour: _period * 12 + _hourIndex, minute: _minute);

  Widget _wheel({
    required Key key,
    required int initial,
    required int count,
    required String Function(int) label,
    required ValueChanged<int> onChanged,
    bool looping = false,
  }) {
    final colors = context.colors;
    return Expanded(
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
          key: const Key('time-picker-wheel'),
          height: _wheelHeight,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // 가운데 선택 줄(세 휠에 걸쳐 하나로).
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
                    key: const Key('time-picker-period'),
                    initial: _period,
                    count: 2,
                    label: (i) => i == 0 ? '오전' : '오후',
                    onChanged: (i) => setState(() => _period = i),
                  ),
                  _wheel(
                    key: const Key('time-picker-hour'),
                    initial: _hourIndex,
                    count: 12,
                    looping: true,
                    label: (i) => '${i == 0 ? 12 : i}시',
                    onChanged: (i) => setState(() => _hourIndex = i),
                  ),
                  _wheel(
                    key: const Key('time-picker-minute'),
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
          key: const Key('time-picker-save'),
          label: '저장',
          height: 52,
          onPressed: () => Navigator.of(context).pop(_value),
        ),
      ],
    );
  }
}
