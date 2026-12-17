// Disposable PostgreSQL only (no network, no production database). Pass the PGlite module path as argv[2].
// Verifies supabase/migrations/20261217113914_tighten_profiles_rls.sql keeps profiles owner-only.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
if (!process.argv[2]) throw new Error('Pass the temporary @electric-sql/pglite package path. See docs/BACKEND_SPEC.md.');
const { PGlite } = require(path.resolve(process.argv[2]));
const read = file => fs.readFileSync(file, 'utf8');
const A = '11111111-1111-1111-1111-111111111111';
const B = '22222222-2222-2222-2222-222222222222';

(async () => {
  const db = new PGlite();
  try {
    await db.exec(`
      create role anon;
      create role authenticated;
      create schema auth;
      create table auth.users (id uuid primary key);
      create function auth.uid() returns uuid language sql stable as
        $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
      grant usage on schema auth to authenticated, anon;
      insert into auth.users values ('${A}'), ('${B}');
    `);
    await db.exec(read('supabase/migrations/20261024090000_create_reborn_schema.sql'));
    // Live grants: anon has none, authenticated has row privileges.
    await db.exec(`
      revoke all on public.profiles from anon;
      grant usage on schema public to anon, authenticated;
      grant select, insert, update, delete on public.profiles to authenticated;
      insert into public.profiles (user_id, nickname) values ('${B}', 'B');
    `);
    await db.exec(read('supabase/migrations/20261217113914_tighten_profiles_rls.sql'));

    const policies = (await db.query(`select policyname, cmd, roles::text as roles, qual, with_check
      from pg_policies where schemaname = 'public' and tablename = 'profiles' order by policyname`)).rows;
    assert.deepEqual(policies.map(p => [p.policyname, p.cmd, p.roles]), [
      ['profiles_owner_delete', 'DELETE', '{authenticated}'],
      ['profiles_owner_insert', 'INSERT', '{authenticated}'],
      ['profiles_owner_select', 'SELECT', '{authenticated}'],
      ['profiles_owner_update', 'UPDATE', '{authenticated}'],
    ]);
    for (const p of policies) {
      for (const expr of [p.qual, p.with_check].filter(Boolean)) {
        assert.match(expr, /SELECT auth\.uid\(\)/, `${p.policyname} wraps auth.uid() in a subquery`);
      }
    }

    const asUser = async (uid, sql) => {
      await db.exec(`set role authenticated; select set_config('request.jwt.claim.sub', '${uid}', false);`);
      try { return await db.query(sql); } finally { await db.exec('reset role;'); }
    };

    // The app's upsert (insert ... on conflict do update) works for the owner.
    await asUser(A, `insert into public.profiles (user_id, nickname) values ('${A}', 'A')
      on conflict (user_id) do update set nickname = excluded.nickname`);
    await asUser(A, `insert into public.profiles (user_id, nickname) values ('${A}', 'A2')
      on conflict (user_id) do update set nickname = excluded.nickname`);
    assert.deepEqual((await asUser(A, 'select user_id, nickname from public.profiles')).rows,
      [{ user_id: A, nickname: 'A2' }], 'owner sees only their own row');

    await assert.rejects(asUser(A, `insert into public.profiles (user_id, nickname) values ('${B}', 'x')
      on conflict (user_id) do update set nickname = excluded.nickname`), e => e.code === '42501',
      'cannot write another user\'s row');
    assert.equal((await asUser(A, `update public.profiles set nickname = 'x' where user_id = '${B}'`)).affectedRows, 0);
    await assert.rejects(asUser(A, `update public.profiles set user_id = '${B}' where user_id = '${A}'`),
      e => e.code === '42501', 'cannot move own row to another user');
    assert.equal((await asUser(A, `delete from public.profiles where user_id = '${B}'`)).affectedRows, 0);
    assert.equal((await db.query(`select nickname from public.profiles where user_id = '${B}'`)).rows[0].nickname, 'B');

    await db.exec('set role anon;');
    await assert.rejects(db.query('select * from public.profiles'), e => e.code === '42501', 'anon has no access');
    await db.exec('reset role;');

    console.log('PASS: profiles policies are authenticated-only, use (select auth.uid()), allow owner upsert, and block other users and anon.');
  } finally {
    await db.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
