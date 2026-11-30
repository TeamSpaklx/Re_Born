import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_motion.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/utils/app_haptics.dart';
import '../../../shared/widgets/app_bottom_sheet.dart';
import '../../../shared/widgets/app_dialogs.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/choice_chip_button.dart';
import '../../../shared/widgets/cta_button.dart';
import '../../../shared/widgets/pressable.dart';
import '../../entries/models/factor.dart';
import '../../settings/presentation/settings_providers.dart';

/// 작성 화면의 "무엇 때문이었나요?": 이모지+글자 칩을 1~5개 고른다(필수).
/// 기본 요인 뒤에 직접 만든 요인이 오고, 끝의 "＋ 직접 추가"로 아이콘(격자 또는 직접 넣은 이모지)과 이름을 정해 새 요인을 만든다.
/// 직접 만든 요인을 길게 누르면 "요인 수정" 시트에서 아이콘·이름을 바꾸거나 지운다
/// (지워도 이미 쓴 일기의 글자는 남고, 이름을 바꾸면 그 요인을 고른 일기도 새 이름이 된다). (추정 디자인)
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
    final result = await showAppBottomSheet<_FactorSheetResult>(
      context,
      title: '요인 직접 추가',
      message:
          '아이콘을 고르고 ${Factor.maxLabelLength}자 이내로 적어 주세요. 다음 기록부터 칩으로 보여요.',
      builder: (_) => _FactorEditBody(existing: custom),
    );
    if (result == null || result.delete) return;
    await ref
        .read(settingsActionsProvider)
        .addCustomFactor(result.label, emoji: result.emoji);
    if (!context.mounted) return;
    if (selected.length < Factor.maxPerEntry) {
      onChanged([...selected, result.label]);
    }
  }

  /// 직접 만든 요인을 길게 누르면: 같은 시트를 "요인 수정"으로 열어 아이콘·이름을 바꾸거나 지운다.
  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Factor f,
    List<Factor> custom,
  ) async {
    final result = await showAppBottomSheet<_FactorSheetResult>(
      context,
      title: '요인 수정',
      message: '이름을 바꾸면 이 요인을 고른 기록에도 새 이름이 보여요.',
      builder: (_) => _FactorEditBody(existing: custom, initial: f),
    );
    if (result == null || !context.mounted) return;
    if (result.delete) {
      await _remove(context, ref, f);
      return;
    }
    await ref
        .read(settingsActionsProvider)
        .updateCustomFactor(f.label, label: result.label, emoji: result.emoji);
    if (result.label != f.label && selected.contains(f.label)) {
      onChanged([for (final l in selected) l == f.label ? result.label : l]);
    }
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
            onLongPress: () => _edit(context, ref, f, custom),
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

/// 요인 시트가 돌려주는 값: 고른 아이콘·이름, 또는 "요인 지우기"를 눌렀는지.
class _FactorSheetResult {
  const _FactorSheetResult({
    this.emoji = Factor.customEmoji,
    this.label = '',
    this.delete = false,
  });

  final String emoji;
  final String label;
  final bool delete;
}

/// 요인 추가·수정 시트 내용: 아이콘 미리보기 + 이름 입력칸, 아이콘 격자(마지막 칸 "직접"은 이모지 입력칸을 연다),
/// 추가/저장 버튼. 수정이면 아래에 "요인 지우기". (추정 디자인)
class _FactorEditBody extends StatefulWidget {
  const _FactorEditBody({required this.existing, this.initial});

  final List<Factor> existing;

  /// 고치는 요인. null이면 새로 추가.
  final Factor? initial;

  @override
  State<_FactorEditBody> createState() => _FactorEditBodyState();
}

class _FactorEditBodyState extends State<_FactorEditBody> {
  late final _label = TextEditingController(text: widget.initial?.label);
  late final _emojiInput = TextEditingController(
    text: _isChoice(widget.initial?.emoji) ? null : widget.initial?.emoji,
  );
  late String _emoji = widget.initial?.emoji ?? Factor.customEmoji;
  late bool _typing = !_isChoice(widget.initial?.emoji);
  String? _labelError;
  String? _emojiError;

  bool get _editing => widget.initial != null;

  static bool _isChoice(String? emoji) =>
      emoji == null || Factor.iconChoices.contains(emoji);

  @override
  void dispose() {
    _label.dispose();
    _emojiInput.dispose();
    super.dispose();
  }

  void _pick(String emoji) {
    AppHaptics.selection();
    setState(() {
      _emoji = emoji;
      _typing = false;
      _emojiError = null;
    });
  }

  void _onEmojiTyped(String text) {
    final error = text.trim().isEmpty ? null : Factor.validateEmoji(text);
    setState(() {
      _emojiError = error;
      if (error == null && text.trim().isNotEmpty) _emoji = text.trim();
    });
  }

  void _submit() {
    final labelError = Factor.validateLabel(
      _label.text,
      widget.existing,
      editing: widget.initial?.label,
    );
    final emojiError = _typing ? Factor.validateEmoji(_emojiInput.text) : null;
    if (labelError != null || emojiError != null) {
      setState(() {
        _labelError = labelError;
        _emojiError = emojiError;
      });
      return;
    }
    Navigator.of(
      context,
    ).pop(_FactorSheetResult(emoji: _emoji, label: _label.text.trim()));
  }

  Widget _cell({
    required Key key,
    required String semantics,
    required bool selected,
    required VoidCallback onTap,
    required Widget child,
  }) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: semantics,
      excludeSemantics: true,
      child: Pressable(
        key: key,
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          width: _cellSize,
          height: _cellSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? colors.ctaSoft : colors.chip,
            borderRadius: BorderRadius.circular(AppRadii.card / 2),
            border: Border.all(
              color: selected ? colors.brand : Colors.transparent,
              width: 2,
            ),
          ),
          child: child,
        ),
      ),
    );
  }

  static const _cellSize = 44.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              label: '고른 아이콘 $_emoji',
              excludeSemantics: true,
              child: Container(
                key: const Key('factor-icon-preview'),
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: colors.chip,
                  borderRadius: BorderRadius.circular(AppRadii.card / 2),
                ),
                child: Text(_emoji, style: AppTextStyles.emojiLarge),
              ),
            ),
            const SizedBox(width: AppSpacing.space12),
            Expanded(
              child: AppTextField(
                fieldKey: const Key('factor-add-field'),
                controller: _label,
                hint: '예: 동아리',
                errorText: _labelError,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                onChanged: (_) {
                  if (_labelError != null) setState(() => _labelError = null);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.space16),
        Wrap(
          spacing: AppSpacing.space8,
          runSpacing: AppSpacing.space8,
          children: [
            for (final e in Factor.iconChoices)
              _cell(
                key: Key('factor-icon-$e'),
                semantics: '아이콘 $e',
                selected: !_typing && _emoji == e,
                onTap: () => _pick(e),
                child: Text(e, style: AppTextStyles.emojiMedium),
              ),
            _cell(
              key: const Key('factor-icon-custom'),
              semantics: '아이콘 직접 넣기',
              selected: _typing,
              onTap: () {
                AppHaptics.selection();
                setState(() => _typing = true);
              },
              child: Text(
                '직접',
                style: AppTextStyles.chipLabel.copyWith(
                  color: colors.textStrong,
                ),
              ),
            ),
          ],
        ),
        if (_typing) ...[
          const SizedBox(height: AppSpacing.space12),
          AppTextField(
            fieldKey: const Key('factor-icon-field'),
            controller: _emojiInput,
            hint: '이모지 하나 (키보드의 이모지 버튼)',
            errorText: _emojiError,
            autofocus: true,
            onChanged: _onEmojiTyped,
          ),
        ],
        const SizedBox(height: AppSpacing.space16),
        CtaButton(
          key: const Key('factor-add-save'),
          label: _editing ? '저장' : '추가',
          height: 52,
          onPressed: _submit,
        ),
        if (_editing) ...[
          const SizedBox(height: AppSpacing.space8),
          CtaButton(
            key: const Key('factor-delete'),
            label: '요인 지우기',
            height: 52,
            variant: CtaVariant.destructive,
            onPressed: () => Navigator.of(
              context,
            ).pop(const _FactorSheetResult(delete: true)),
          ),
        ],
      ],
    );
  }
}
