-- BACKEND_SPEC 4.3-4.5; F-03/F-04/F-05/F-08.
-- File only: review before applying. No legacy tables/columns or rows are deleted.
begin;

alter table public.entries
  alter column user_id set default auth.uid(),
  drop constraint entries_emotion_check,
  drop constraint entries_intensity_check,
  drop constraint entries_score_check,
  add constraint entries_emotion_check check (
    emotion in ('joy', 'sadness', 'neutral', 'anger', 'anxiety', 'love', 'excited')
  ),
  add constraint entries_intensity_check check (intensity between 1 and 5),
  add constraint entries_score_check check (score between -5 and 5),
  add column factors text[] not null default '{}',
  add constraint entries_factors_check check (cardinality(factors) <= 5);

-- Time-dependent validation belongs in a trigger, not an immutable CHECK.
create function public.validate_entry_created_at()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $$
begin
  if new.created_at > statement_timestamp() + interval '5 minutes' then
    raise exception 'entries.created_at must not be more than 5 minutes in the future'
      using errcode = '23514';
  end if;
  return new;
end;
$$;
revoke all on function public.validate_entry_created_at() from public, anon;

create trigger entries_validate_created_at
before insert or update on public.entries
for each row execute function public.validate_entry_created_at();

-- A CHECK cannot contain a subquery, so validate each array element here.
create function public.valid_feedback_suggestions(items text[])
returns boolean
language sql
immutable
strict
security invoker
set search_path = ''
as $$
  select cardinality(items) <= 10 and not exists (
    select 1 from unnest(items) as s(value)
    where value is null or btrim(value) = '' or char_length(value) not between 1 and 100
  );
$$;
revoke all on function public.valid_feedback_suggestions(text[]) from public, anon;
grant execute on function public.valid_feedback_suggestions(text[]) to authenticated;

create table public.ai_feedback (
  entry_id uuid primary key references public.entries(id) on delete cascade,
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  comment text not null check (char_length(btrim(comment)) > 0),
  suggestions text[] not null default '{}' check (public.valid_feedback_suggestions(suggestions)),
  created_at timestamptz not null default now()
);

alter table public.todos
  alter column user_id set default auth.uid(),
  add column entry_id uuid references public.entries(id) on delete set null,
  add column remind_at timestamptz;

create index if not exists entries_user_id_created_at_idx
  on public.entries (user_id, created_at desc);
create index ai_feedback_user_id_idx on public.ai_feedback (user_id);
create index todos_entry_id_idx on public.todos (entry_id);

alter table public.entries enable row level security;
alter table public.ai_feedback enable row level security;
alter table public.todos enable row level security;

-- Remove inherited PUBLIC grants as well as direct anonymous grants.
-- TRUNCATE bypasses RLS, so authenticated receives only the four CRUD privileges.
revoke all on table public.entries, public.ai_feedback, public.todos
  from public, anon, authenticated;
grant select, insert, update, delete on table public.entries, public.ai_feedback, public.todos
  to authenticated;

drop policy entries_owner_all on public.entries;
create policy entries_owner_select on public.entries for select to authenticated
  using ((select auth.uid()) = user_id);
create policy entries_owner_insert on public.entries for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy entries_owner_update on public.entries for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy entries_owner_delete on public.entries for delete to authenticated
  using ((select auth.uid()) = user_id);

create policy ai_feedback_owner_select on public.ai_feedback for select to authenticated
  using ((select auth.uid()) = user_id);
create policy ai_feedback_owner_insert on public.ai_feedback for insert to authenticated
  with check (
    (select auth.uid()) = user_id and exists (
      select 1 from public.entries e
      where e.id = ai_feedback.entry_id and e.user_id = (select auth.uid())
    )
  );
create policy ai_feedback_owner_update on public.ai_feedback for update to authenticated
  using ((select auth.uid()) = user_id)
  with check (
    (select auth.uid()) = user_id and exists (
      select 1 from public.entries e
      where e.id = ai_feedback.entry_id and e.user_id = (select auth.uid())
    )
  );
create policy ai_feedback_owner_delete on public.ai_feedback for delete to authenticated
  using ((select auth.uid()) = user_id);

drop policy todos_owner_all on public.todos;
create policy todos_owner_select on public.todos for select to authenticated
  using ((select auth.uid()) = user_id);
create policy todos_owner_insert on public.todos for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy todos_owner_update on public.todos for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy todos_owner_delete on public.todos for delete to authenticated
  using ((select auth.uid()) = user_id);

commit;
