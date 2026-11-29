import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/app_bottom_sheet.dart';
import '../../../shared/widgets/app_dialogs.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/choice_chip_button.dart';
import '../../../shared/widgets/cta_button.dart';
import '../../entries/models/factor.dart';
import '../../settings/presentation/settings_providers.dart';

/// 작성 화면의 "무엇 때문이었나요?": 이모지+글자 칩을 1~5개 고른다(필수).
/// 기본 요인 뒤에 직접 만든 요인(✏️)이 오고, 끝의 "＋ 직접 추가"로 새 요인을 만든다.
/// 직접 만든 요인은 길게 눌러 지울 수 있다(이미 쓴 일기의 글자는 남는다). (추정 디자인)
class FactorPicker extends ConsumerWidget {
  const FactorPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  /// 고른 요인 이름(고른 순서).
  final List<String> selected;
  final ValueChanged<List<String>> onChanged;

  void _toggle(BuildContext context, String label) {
    if (selected.contains(label)) {
      onChanged([
        for (final l in selected)
          if (l != label) l,
      ]);
      return;
    }
    if (selected.length >= Factor.maxPerEntry) {
      showAppToast(context, '최대 ${Factor.maxPerEntry}개까지 고를 수 있어요');
      return;
    }
    onChanged([...selected, label]);
  }

  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    List<Factor> custom,
  ) async {
    final label = await showAppBottomSheet<String>(
      context,
      title: '요인 직접 추가',
      message: '${Factor.maxLabelLength}자 이내로 적어 주세요. 다음 기록부터 칩으로 보여요.',
      builder: (_) => _AddFactorBody(existing: custom),
    );
    if (label == null) return;
    await ref.read(settingsActionsProvider).addCustomFactor(label);
    if (!context.mounted) return;
    if (selected.length < Factor.maxPerEntry) onChanged([...selected, label]);
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, Factor f) async {
    final ok = await showAppConfirmDialog(
      context,
      title: "'${f.label}' 요인을 지울까요?",
      message: '이미 쓴 기록에 고른 요인은 그대로 남아요.',
      confirmLabel: '지우기',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(settingsActionsProvider).removeCustomFactor(f.label);
    if (selected.contains(f.label)) {
      onChanged([
        for (final l in selected)
          if (l != f.label) l,
      ]);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final custom =
        ref.watch(settingsProvider).value?.customFactors ?? const <Factor>[];
    return Wrap(
      spacing: AppSpacing.space8,
      runSpacing: AppSpacing.space8,
      children: [
        for (final f in Factor.presets)
          ChoiceChipButton(
            key: Key('factor-${f.label}'),
            leading: f.emoji,
            label: f.label,
            selected: selected.contains(f.label),
            onTap: () => _toggle(context, f.label),
          ),
        for (final f in custom)
          ChoiceChipButton(
            key: Key('factor-${f.label}'),
            leading: f.emoji,
            label: f.label,
            selected: selected.contains(f.label),
            onTap: () => _toggle(context, f.label),
            onLongPress: () => _remove(context, ref, f),
          ),
        ChoiceChipButton(
          key: const Key('factor-add'),
          leading: '＋',
          label: '직접 추가',
          selected: false,
          onTap: () => _add(context, ref, custom),
        ),
      ],
    );
  }
}

class _AddFactorBody extends StatefulWidget {
  const _AddFactorBody({required this.existing});

  final List<Factor> existing;

  @override
  State<_AddFactorBody> createState() => _AddFactorBodyState();
}

class _AddFactorBodyState extends State<_AddFactorBody> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = Factor.validateLabel(_controller.text, widget.existing);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppTextField(
          fieldKey: const Key('factor-add-field'),
          controller: _controller,
          hint: '예: 동아리',
          errorText: _error,
          autofocus: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: AppSpacing.space16),
        CtaButton(
          key: const Key('factor-add-save'),
          label: '추가',
          height: 52,
          onPressed: _submit,
        ),
      ],
    );
  }
}
