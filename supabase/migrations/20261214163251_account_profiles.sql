-- 계정 백엔드: profiles 열 추가, 가입할 때 프로필 자동 생성, 계정 사진 저장소.
-- 명세: docs/BACKEND_SPEC.md 4.1, 4.2, 7

alter table public.profiles
  add column if not exists profile_image text,
  add column if not exists comment_tone text not null default 'warm'
    check (comment_tone in ('warm', 'plain')),
  add column if not exists notification_ai_comment boolean not null default true,
  add column if not exists notification_todo_reminder boolean not null default true,
  add column if not exists custom_factors jsonb not null default '[]'::jsonb
    check (jsonb_typeof(custom_factors) = 'array');

alter table public.profiles
  drop constraint if exists profiles_nickname_length;
alter table public.profiles
  add constraint profiles_nickname_length check (char_length(nickname) <= 12);

-- 지금 앱과 관련 없는 예전 열은 지운다(명세 7장).
alter table public.profiles
  drop column if exists consent_privacy,
  drop column if exists consent_ai_analysis,
  drop column if exists consent_analytics,
  drop column if exists notification_insight;

-- 로그인하지 않은 사용자에게는 권한이 필요 없다.
revoke all on public.profiles from anon;
revoke truncate, references, trigger on public.profiles from authenticated;

-- 가입하면 프로필 행을 만든다. 함수는 API에 드러나지 않는 스키마에 둔다.
create schema if not exists private;

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (user_id, nickname)
  values (
    new.id,
    left(btrim(coalesce(new.raw_user_meta_data ->> 'nickname', '')), 12)
  )
  on conflict (user_id) do nothing;
  return new;
end;
$$;

revoke all on function private.handle_new_user() from public, anon, authenticated;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

-- 이미 가입한 계정의 프로필을 채운다.
insert into public.profiles (user_id, nickname)
select id, left(btrim(coalesce(raw_user_meta_data ->> 'nickname', '')), 12)
from auth.users
on conflict (user_id) do nothing;

-- 계정 사진: 비공개 버킷, 본인 폴더({user_id}/...)만 다룬다. 5MB 이하 이미지.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'avatars', 'avatars', false, 5242880,
  array['image/jpeg', 'image/png', 'image/webp', 'image/heic']
)
on conflict (id) do nothing;

drop policy if exists avatars_owner_all on storage.objects;
create policy avatars_owner_all on storage.objects
  for all to authenticated
  using (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  )
  with check (
    bucket_id = 'avatars'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
