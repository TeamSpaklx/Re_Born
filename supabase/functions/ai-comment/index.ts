// BACKEND_SPEC 6.1. 인증 구조는 delete-account와 동일하며 DB에는 쓰지 않는다.
import { withSupabase } from 'npm:@supabase/server@1.10.0'
import { handleAiComment } from './handler.ts'

export default {
  fetch: withSupabase(
    { auth: 'user' },
    async (req, ctx) => handleAiComment(req, ctx.userClaims?.id),
  ),
}
