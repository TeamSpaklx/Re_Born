// 계정 삭제 (docs/BACKEND_SPEC.md 6.2).
// 로그인한 사용자 본인만, 비밀번호를 다시 확인한 뒤 사진과 Auth 계정을 지운다.
// 테이블 행은 auth.users 삭제와 함께 cascade로 지워진다.
import { createClient } from 'npm:@supabase/supabase-js@2'
import { withSupabase } from 'npm:@supabase/server@1'

const BUCKET = 'avatars'

// 새 방식 publishable key를 먼저 쓰고, 없으면 예전 anon key를 쓴다.
const publishableKey = () => {
  const named = Deno.env.get('SUPABASE_PUBLISHABLE_KEYS')
  return named ? JSON.parse(named).default : Deno.env.get('SUPABASE_ANON_KEY')!
}

const fail = (status: number, code: string) =>
  Response.json({ error: { code } }, { status })

export default {
  fetch: withSupabase({ auth: 'user' }, async (req, ctx) => {
    if (req.method !== 'POST') return fail(400, 'invalid_input')

    const body = await req.json().catch(() => null)
    const password = body?.password
    if (typeof password !== 'string' || password.length === 0) {
      return fail(400, 'invalid_input')
    }

    const userId = ctx.userClaims?.id
    if (!userId) return fail(401, 'unauthorized')

    const admin = ctx.supabaseAdmin
    const { data: found, error: findError } = await admin.auth.admin.getUserById(userId)
    const email = found?.user?.email
    if (findError || !email) return fail(500, 'delete_failed')

    // 비밀번호 확인용 로그인은 따로 만든 client로 한다(관리자 client의 상태를 바꾸지 않게).
    const verifier = createClient(
      Deno.env.get('SUPABASE_URL')!,
      publishableKey(),
      { auth: { persistSession: false, autoRefreshToken: false } },
    )
    const { error: passwordError } = await verifier.auth.signInWithPassword({
      email,
      password,
    })
    if (passwordError) {
      return passwordError.code === 'invalid_credentials'
        ? fail(403, 'invalid_password')
        : fail(500, 'delete_failed')
    }

    // 사진이 남아 있으면 계정 삭제가 거절되므로 먼저 지운다.
    const storage = admin.storage.from(BUCKET)
    for (;;) {
      const { data: files, error: listError } = await storage.list(userId, { limit: 100 })
      if (listError) return fail(500, 'delete_failed')
      if (!files || files.length === 0) break
      const { data: removed, error: removeError } = await storage.remove(
        files.map((file) => `${userId}/${file.name}`),
      )
      if (removeError || !removed?.length) return fail(500, 'delete_failed')
    }

    const { error: deleteError } = await admin.auth.admin.deleteUser(userId)
    if (deleteError) return fail(500, 'delete_failed')

    return Response.json({ deleted: true })
  }),
}
