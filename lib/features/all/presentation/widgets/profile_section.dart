import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../../app/data_providers.dart';
import '../../../../app/theme/app_assets.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/platform/image_picker_service.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../../shared/widgets/pressable.dart';
import '../../../../shared/widgets/app_dialogs.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/cta_button.dart';
import '../../../../shared/widgets/profile_row.dart';
import '../../../../shared/widgets/summary_card.dart';
import '../../../../shared/widgets/user_avatar.dart';
import '../../../auth/models/auth_validator.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../../entries/presentation/entries_providers.dart';
import '../../../analysis/record_streak_calculator.dart';
import '../../../../core/providers/clock_provider.dart';
import '../../../security/presentation/app_lock_controller.dart';
import '../../../settings/presentation/settings_providers.dart';

/// 마이 탭 맨 위: 프로필 행(닉네임·이메일, 누르면 닉네임 변경)과 요약 카드(총 기록·연속 기록·최장 연속).
class ProfileSection extends ConsumerWidget {
  const ProfileSection({super.key});

  Future<void> _editNickname(
    BuildContext context,
    WidgetRef ref,
    String current,
    String? currentPhoto,
  ) async {
    final result = await showAppBottomSheet<_ProfileEditResult>(
      context,
      title: '프로필 편집',
      builder: (context) => _ProfileEditSheet(
        initialNickname: current,
        initialPhoto: currentPhoto,
      ),
    );
    // 시트가 "저장"에서 이미 저장했다. 닫기만 했으면(null) 아무것도 바뀌지 않았다.
    if (result == null || !context.mounted) return;
    if (result.profileChanged) {
      showAppToast(context, '프로필이 변경되었어요', success: true);
    } else if (result.nicknameChanged) {
      showAppToast(context, '닉네임을 바꿨어요', success: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nickname = ref.watch(settingsProvider).value?.nickname ?? '';
    final photo = ref.watch(settingsProvider).value?.profileImagePath;
    final email = ref.watch(sessionProvider)?.email;
    final entries = ref.watch(entriesProvider).value ?? const [];
    final streak = calculateRecordStreak(
      entries.map((e) => e.createdAt),
      ref.watch(clockProvider)(),
    );
    final longest = streak.longest < streak.current
        ? streak.current
        : streak.longest;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard.white(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space16),
          child: ProfileRow(
            title: nickname.isEmpty ? '닉네임을 정해 주세요' : nickname,
            subtitle: email,
            avatar: UserAvatar(photoPath: photo, size: 56),
            onTap: () => _editNickname(context, ref, nickname, photo),
          ),
        ),
        const SizedBox(height: AppSpacing.space12),
        SummaryCard(
          items: [
            SummaryItem(value: '${entries.length}', label: '총 기록'),
            SummaryItem(value: '${streak.current}일', label: '연속 기록'),
            SummaryItem(value: '$longest일', label: '최장 연속'),
          ],
        ),
      ],
    );
  }
}

/// 프로필 편집 시트: 아바타(사진 또는 캐릭터) + 닉네임. 아바타(연필)를 누르면 사진 찍기·앨범에서 선택·
/// 기본으로 되돌리기를 고르는 작은 시트가 뜬다.
/// 고른 사진은 시트 안 미리보기만 바뀐다. 사진과 닉네임은 "저장"을 눌러야 함께 저장되고,
/// 저장하지 않고 닫으면 둘 다 그대로다.
class _ProfileEditSheet extends ConsumerStatefulWidget {
  const _ProfileEditSheet({
    required this.initialNickname,
    required this.initialPhoto,
  });

  final String initialNickname;
  final String? initialPhoto;

  @override
  ConsumerState<_ProfileEditSheet> createState() => _ProfileEditSheetState();
}

class _ProfileEditSheetState extends ConsumerState<_ProfileEditSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialNickname,
  );
  String? _error;
  bool _busy = false;

  /// "저장"을 눌러 서버에 쓰는 중.
  bool _saving = false;

  /// 시트 안에서 고른 사진(아직 저장 전). null은 기본 캐릭터.
  late String? _photo = widget.initialPhoto;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pick(PhotoSource source) async {
    if (_busy || _saving) return;
    setState(() => _busy = true);
    try {
      // 사진 앱·카메라에 다녀오는 동안은 앱 잠금이 걸리지 않게 한다.
      final path = await ref
          .read(appLockControllerProvider.notifier)
          .suspendWhile(
            () => ref.read(imagePickerServiceProvider).pick(source),
          );
      if (path != null && mounted) setState(() => _photo = path);
    } on PhotoPickException catch (e) {
      if (mounted) {
        showAppToast(
          context,
          e.source == PhotoSource.camera
              ? '카메라를 쓸 수 없어요. 기기 설정에서 권한을 확인해 주세요.'
              : '앨범을 열 수 없어요. 기기 설정에서 권한을 확인해 주세요.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 아바타(연필)를 눌렀을 때: 사진을 어떻게 바꿀지 고르는 시트.
  Future<void> _openPhotoOptions(String? photo) async {
    if (_busy || _saving) return;
    final choice = await showAppBottomSheet<_PhotoChoice>(
      context,
      title: '프로필 사진',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetActionRow(
            key: const Key('profile-camera'),
            iconAsset: AppAssets.phCameraBold,
            label: '사진 찍기',
            onTap: () => Navigator.of(context).pop(_PhotoChoice.camera),
          ),
          SheetActionRow(
            key: const Key('profile-gallery'),
            iconAsset: AppAssets.phImageBold,
            label: '앨범에서 선택',
            onTap: () => Navigator.of(context).pop(_PhotoChoice.gallery),
          ),
          if (photo != null)
            SheetActionRow(
              key: const Key('profile-reset'),
              iconAsset: AppAssets.phTrashBold,
              label: '기본 캐릭터로 되돌리기',
              destructive: true,
              onTap: () => Navigator.of(context).pop(_PhotoChoice.reset),
            ),
        ],
      ),
    );
    switch (choice) {
      case _PhotoChoice.camera:
        await _pick(PhotoSource.camera);
      case _PhotoChoice.gallery:
        await _pick(PhotoSource.gallery);
      case _PhotoChoice.reset:
        setState(() => _photo = null);
      case null:
        break;
    }
  }

  Future<void> _submit() async {
    if (_busy || _saving) return;
    final error = AuthValidator.validateNickname(_controller.text);
    setState(() => _error = error);
    if (error != null) return;
    final nickname = _controller.text.trim();
    final result = _ProfileEditResult(
      nicknameChanged: nickname != widget.initialNickname,
      profileChanged: _photo != widget.initialPhoto,
    );
    if (!result.nicknameChanged && !result.profileChanged) {
      Navigator.of(context).pop(result);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(settingsActionsProvider)
          .saveProfile(
            nickname: nickname,
            photoChanged: result.profileChanged,
            photo: _photo,
          );
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showAppToast(context, '저장하지 못했어요. 다시 시도해 주세요.');
      }
      return;
    }
    if (mounted) Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final photo = _photo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Semantics(
            button: true,
            label: '프로필 사진 바꾸기',
            excludeSemantics: true,
            onTap: () => _openPhotoOptions(photo),
            child: Pressable(
              key: const Key('profile-photo'),
              onTap: () => _openPhotoOptions(photo),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  UserAvatar(photoPath: photo, size: 96),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: colors.cta,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.cardWhite, width: 2),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: SvgPicture.asset(
                          AppAssets.phPencilSimpleBold,
                          colorFilter: ColorFilter.mode(
                            colors.onCta,
                            BlendMode.srcIn,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.space24),
        AppTextField(
          fieldKey: const Key('nickname-field'),
          controller: _controller,
          label: '닉네임',
          hint: '닉네임',
          errorText: _error,
          helperText: '${AuthValidator.maxNicknameLength}자 이내, 홈 인사에 쓰여요.',
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: AppSpacing.space16),
        CtaButton(
          label: _saving ? '저장 중…' : '저장',
          height: 52,
          onPressed: _busy || _saving ? null : _submit,
        ),
      ],
    );
  }
}

/// 프로필 사진 시트에서 고른 것.
enum _PhotoChoice { camera, gallery, reset }

class _ProfileEditResult {
  const _ProfileEditResult({
    required this.nicknameChanged,
    required this.profileChanged,
  });

  final bool nicknameChanged;
  final bool profileChanged;
}
