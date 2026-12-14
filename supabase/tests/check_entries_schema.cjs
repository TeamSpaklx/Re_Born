// Disposable PostgreSQL verification; no network or production database access.
const fs = require('node:fs');
const path = require('node:path');
if (!process.argv[2]) {
  throw new Error('Pass the absolute path to the temporary @electric-sql/pglite package. See docs/ENTRIES_SCHEMA_REVIEW.md.');
}
const { PGlite } = require(path.resolve(process.argv[2]));
(async () => {
  const db = new PGlite();
  await db.exec(`
    create role anon;
    create role authenticated;
    create schema auth;
    create table auth.users (id uuid primary key);
    create function auth.uid() returns uuid language sql stable as
      $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
    grant usage on schema auth to authenticated, anon;
    insert into auth.users values ('11111111-1111-1111-1111-111111111111'), ('22222222-2222-2222-2222-222222222222');
  `);
  await db.exec(fs.readFileSync('supabase/migrations/20261024090000_create_reborn_schema.sql', 'utf8'));
  // Reproduce the live DB's inspected legacy constraint and broad grants.
  await db.exec(`alter table public.entries drop constraint entries_emotion_check;
    alter table public.entries add constraint entries_emotion_check check
      (emotion in ('joy','gratitude','excitement','calm','hurt','anxiety','anger','sadness'));
    grant all on public.entries, public.todos to anon, authenticated;`);
  await db.exec(fs.readFileSync('supabase/migrations/20261214192159_align_entries_feedback_todos.sql', 'utf8'));
  await db.exec(fs.readFileSync('supabase/tests/entries_schema.sql', 'utf8'));
  console.log('PASS: migration applied to legacy fixture; constraints, defaults, RLS, ownership, cascades, and anon/TRUNCATE denial verified.');
  await db.close();
})().catch(error => { console.error(error); process.exitCode = 1; });
