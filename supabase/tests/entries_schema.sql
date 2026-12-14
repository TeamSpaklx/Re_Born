-- Run only on a disposable database after the entries/feedback/todos migration.
-- Requires two fixture users below in auth.users. Rolls back all test data.
begin;

create function pg_temp.expect_error(statement text, expected_state text)
returns void language plpgsql as $$
begin
  begin
    execute statement;
  exception when others then
    if sqlstate = expected_state then return; end if;
    raise;
  end;
  raise exception 'Expected SQLSTATE %, statement succeeded: %', expected_state, statement;
end;
$$;

set local role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true);

insert into public.entries (id, body, emotion, intensity, score, factors, created_at)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'schema test', 'love', 5, 5,
  array['친구'], now() - interval '1 day');

insert into public.entries (body, emotion, intensity, score)
select 'emotion test', emotion, 5, -5
from unnest(array['joy','sadness','neutral','anger','anxiety','love','excited']) emotion;

do $$ begin
  assert (select count(*) = 8 from public.entries);
  assert (select bool_and(user_id = auth.uid()) from public.entries);
end $$;

select pg_temp.expect_error($q$insert into public.entries (body,emotion,intensity,score)
  values (' ', 'joy', 1, 1)$q$, '23514');
select pg_temp.expect_error($q$insert into public.entries (body,emotion,intensity,score)
  values (repeat('x',2001), 'joy', 1, 1)$q$, '23514');
select pg_temp.expect_error($q$update public.entries set intensity = 6$q$, '23514');
select pg_temp.expect_error($q$update public.entries set intensity = 0$q$, '23514');
select pg_temp.expect_error($q$update public.entries set score = -6$q$, '23514');
select pg_temp.expect_error($q$update public.entries set score = 6$q$, '23514');
select pg_temp.expect_error($q$update public.entries set emotion = 'gratitude'$q$, '23514');
select pg_temp.expect_error($q$update public.entries set factors = array['1','2','3','4','5','6']$q$, '23514');
select pg_temp.expect_error($q$insert into public.entries (body,emotion,intensity,score,created_at)
  values ('future', 'joy', 1, 1, now() + interval '6 minutes')$q$, '23514');
select pg_temp.expect_error($q$update public.entries set created_at = now() + interval '6 minutes'$q$, '23514');
update public.entries set created_at = now() + interval '4 minutes'
where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

insert into public.ai_feedback (entry_id, comment, suggestions)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '차분히 쉬어 가세요.', array['산책하기']);
select pg_temp.expect_error($q$update public.ai_feedback set suggestions = array_fill('x'::text,array[11])$q$, '23514');
select pg_temp.expect_error($q$update public.ai_feedback set suggestions = array[repeat('x',101)]$q$, '23514');
select pg_temp.expect_error($q$update public.ai_feedback set suggestions = array[' ' || repeat('x',100)]$q$, '23514');
select pg_temp.expect_error($q$update public.ai_feedback set suggestions = array['']$q$, '23514');
select pg_temp.expect_error($q$update public.ai_feedback set suggestions = array[null]::text[]$q$, '23514');
select pg_temp.expect_error($q$update public.ai_feedback set comment = ' '$q$, '23514');
update public.ai_feedback set suggestions = '{}';

insert into public.todos (title, entry_id, remind_at)
values ('산책하기', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', now() + interval '1 day');
update public.todos set done = true, done_at = now();
select pg_temp.expect_error($q$update public.todos set title = ''$q$, '23514');
select pg_temp.expect_error($q$update public.todos set title = repeat('x',101)$q$, '23514');
select pg_temp.expect_error($q$update public.entries set user_id = '22222222-2222-2222-2222-222222222222'$q$, '42501');
select pg_temp.expect_error($q$update public.todos set user_id = '22222222-2222-2222-2222-222222222222'$q$, '42501');
select pg_temp.expect_error($q$update public.ai_feedback set user_id = '22222222-2222-2222-2222-222222222222'$q$, '42501');
select pg_temp.expect_error('truncate public.entries cascade', '42501');

select set_config('request.jwt.claim.sub', '22222222-2222-2222-2222-222222222222', true);
do $$ begin
  assert (select count(*) = 0 from public.entries);
  assert (select count(*) = 0 from public.ai_feedback);
  assert (select count(*) = 0 from public.todos);
end $$;
-- B cannot attach feedback to A's entry, even with B's own user_id.
select pg_temp.expect_error($q$insert into public.ai_feedback (entry_id,comment)
  values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa','not mine')$q$, '42501');
insert into public.entries (id,body,emotion,intensity,score)
values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb','B entry','neutral',1,0);
insert into public.ai_feedback (entry_id,comment)
values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb','B feedback');
update public.entries set body = 'cannot change A' where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
delete from public.todos;

select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', true);
select pg_temp.expect_error($q$update public.ai_feedback
  set entry_id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'$q$, '42501');
do $$ begin
  assert (select body = 'schema test' from public.entries where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
  assert (select count(*) = 1 from public.todos);
  assert (select bool_and(user_id = auth.uid()) from public.ai_feedback);
end $$;
delete from public.entries where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
do $$ begin
  assert (select count(*) = 0 from public.ai_feedback);
  assert (select entry_id is null and done and remind_at is not null from public.todos);
end $$;
delete from public.todos;

set local role anon;
select pg_temp.expect_error('select * from public.entries', '42501');
select pg_temp.expect_error('select * from public.ai_feedback', '42501');
select pg_temp.expect_error('select * from public.todos', '42501');
reset role;
rollback;
