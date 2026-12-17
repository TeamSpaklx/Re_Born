-- profiles 정책을 entries·todos·ai_feedback과 같은 방식으로 맞춘다.
-- 1) 대상을 public이 아니라 authenticated로 좁힌다(anon은 이미 테이블 권한이 없지만 정책에서도 막는다).
-- 2) auth.uid()를 (select auth.uid())로 감싸 행마다 다시 계산하지 않게 한다(Supabase 성능 경고 auth_rls_initplan).
-- 접근 범위는 그대로다: 본인 행만 읽기·추가·수정·삭제. 앱의 upsert(insert + select + update)도 그대로 된다.

begin;

drop policy if exists profiles_owner_all on public.profiles;

create policy profiles_owner_select on public.profiles for select to authenticated
  using ((select auth.uid()) = user_id);
create policy profiles_owner_insert on public.profiles for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy profiles_owner_update on public.profiles for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy profiles_owner_delete on public.profiles for delete to authenticated
  using ((select auth.uid()) = user_id);

commit;
