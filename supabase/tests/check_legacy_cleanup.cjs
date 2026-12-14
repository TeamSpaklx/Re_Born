// Disposable PostgreSQL only. Pass the temporary PGlite module path as argv[2].
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
if (!process.argv[2]) throw new Error('Pass the temporary @electric-sql/pglite package path. See docs/LEGACY_SCHEMA_CLEANUP_REVIEW.md.');
const { PGlite } = require(path.resolve(process.argv[2]));
const read = file => fs.readFileSync(file, 'utf8');
const cleanup = read('supabase/migrations/20261214200511_cleanup_legacy_backend_schema.sql');
const uid = '11111111-1111-1111-1111-111111111111';

async function fixture() {
  const db = new PGlite();
  await db.exec(`
    create role anon;
    create role authenticated;
    create schema auth;
    create table auth.users (id uuid primary key);
    create function auth.uid() returns uuid language sql stable as
      $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
    grant usage on schema auth to authenticated, anon;
    insert into auth.users values ('${uid}');
    -- Minimal legacy diary fixture: the migration drops the whole table.
    create table public.diary (id integer primary key, body text);
    insert into public.diary select i, 'legacy diary' from generate_series(1, 10) i;
  `);
  await db.exec(read('supabase/migrations/20261024090000_create_reborn_schema.sql'));
  await db.exec(read('supabase/migrations/20261214192159_align_entries_feedback_todos.sql'));
  await db.exec(`
    insert into public.profiles (user_id,nickname) values ('${uid}','keep profile');
    insert into public.people (id,user_id,name,relation_type) values
      ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','${uid}','old person','friend'),
      ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb','${uid}','other person','family');
    insert into public.entries (id,user_id,body,person_id,emotion,intensity,score,factors) values
      ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee','${uid}','keep entry','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','joy',5,5,array['친구']);
    insert into public.insights (id,user_id,type,person_id,message,evidence_index_from,evidence_index_to) values
      ('cccccccc-cccc-cccc-cccc-cccccccccccc','${uid}','recovery','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','old insight',10,20);
    insert into public.index_history (user_id,person_id,date,index,entry_count) values
      ('${uid}','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',current_date,20,1);
    insert into public.todos (id,user_id,title,person_id,insight_id,entry_id,remind_at) values
      ('dddddddd-dddd-dddd-dddd-dddddddddddd','${uid}','keep todo','aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa',
       'cccccccc-cccc-cccc-cccc-cccccccccccc','eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee',now()+interval '1 day');
    insert into public.ai_feedback (entry_id,user_id,comment,suggestions) values
      ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee','${uid}','keep comment',array['쉬기']);
  `);
  return db;
}

async function snapshot(db) {
  return (await db.query(`select jsonb_build_object(
    'entries',(select jsonb_agg(to_jsonb(e)-'person_id') from public.entries e),
    'todos',(select jsonb_agg(to_jsonb(t)-'person_id'-'insight_id') from public.todos t),
    'feedback',(select jsonb_agg(to_jsonb(f)) from public.ai_feedback f),
    'profiles',(select jsonb_agg(to_jsonb(p)) from public.profiles p),
    'users',(select jsonb_agg(to_jsonb(u)) from auth.users u),
    'policies',(select jsonb_agg(to_jsonb(p) order by tablename,policyname) from pg_policies p
      where schemaname='public' and tablename in ('entries','todos','ai_feedback','profiles')),
    'rls',(select jsonb_agg(jsonb_build_array(relname,relrowsecurity) order by relname) from pg_class
      where oid in ('public.entries'::regclass,'public.todos'::regclass,'public.ai_feedback'::regclass,'public.profiles'::regclass))
    ) as data`)).rows[0].data;
}

(async () => {
  const db = await fixture();
  try {
    const before = await snapshot(db);
    await db.exec(cleanup);
    assert.deepEqual(await snapshot(db), before, 'current rows, policies and RLS must survive');
    const removed = (await db.query(`select
      to_regclass('public.people') is null and to_regclass('public.diary') is null and
      to_regclass('public.index_history') is null and to_regclass('public.insights') is null and
      to_regclass('public.entries_user_id_person_id_created_at_idx') is null and
      not exists (select 1 from information_schema.columns where table_schema='public' and
        ((table_name='entries' and column_name='person_id') or
         (table_name='todos' and column_name in ('person_id','insight_id')))) as ok`)).rows[0].ok;
    assert.equal(removed, true);
    // IF EXISTS makes a deliberate re-run harmless to current rows.
    await db.exec(cleanup);
    assert.deepEqual(await snapshot(db), before);
    // Reuse stage 1 constraints/RLS/ownership tests against the cleaned schema.
    await db.exec(`delete from public.entries; delete from public.todos;
      insert into auth.users values ('22222222-2222-2222-2222-222222222222');`);
    await db.exec(read('supabase/tests/entries_schema.sql'));
    console.log('PASS: cleanup removes only legacy objects, preserves current rows/RLS, supports re-run, and passes schema regressions.');
  } finally {
    await db.close();
  }

  const blocked = await fixture();
  try {
    await blocked.exec('create view public.unexpected_legacy_view as select id from public.people;');
    const before = await snapshot(blocked);
    await assert.rejects(blocked.exec(cleanup), error => error.code === '2BP01');
    await blocked.exec('rollback;');
    assert.deepEqual(await snapshot(blocked), before);
    assert.equal((await blocked.query(`select exists (select 1 from information_schema.columns
      where table_schema='public' and table_name='entries' and column_name='person_id') as ok`)).rows[0].ok, true);
    assert.equal((await blocked.query('select count(*)::int as count from public.diary')).rows[0].count, 10);
    console.log('PASS: unexpected external view blocks DROP and rolls back earlier column removals and legacy data loss.');
  } finally {
    await blocked.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
