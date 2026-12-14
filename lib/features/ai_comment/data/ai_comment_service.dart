import '../../entries/models/entry.dart';
import '../models/ai_feedback.dart';

/// 일기를 AI로 분석해 코멘트와 행동 제안을 받아 오는 곳.
///
/// 로그인 환경은 SupabaseAiCommentService가 Edge Function을 호출한다.
/// 둘러보기·Supabase 없는 테스트에서는 FakeAiCommentService가 앱 안 문장 풀에서 고른다.
/// 외부 AI API 키는 서버에만 두고 앱 코드에는 넣지 않는다.
abstract interface class AiCommentService {
  /// 실패하면 예외를 던진다. 기록은 `failed`가 되고 "다시 분석"으로 재시도한다.
  Future<AiFeedback> analyze(Entry entry, {required CommentTone tone});
}
