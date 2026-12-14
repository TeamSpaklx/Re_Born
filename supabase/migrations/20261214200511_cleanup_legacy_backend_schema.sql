-- BACKEND_SPEC 7: backend-team legacy objects only.
-- User confirmed CSV backup and team review on 2026-12-15 (KST).
-- DESTRUCTIVE when applied: removes all rows in the four legacy tables.
-- This file is for human review/application, not automatic production execution.
begin;

-- Dropping these columns also removes their FKs and dependent local indexes.
alter table public.entries drop column if exists person_id restrict;
alter table public.todos
  drop column if exists person_id restrict,
  drop column if exists insight_id restrict;

-- A single DROP allows references among the listed legacy tables.
-- RESTRICT rejects unexpected references from objects outside this list.
drop table if exists
  public.index_history, public.insights, public.people, public.diary restrict;

commit;
