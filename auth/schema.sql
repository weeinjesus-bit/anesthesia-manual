-- ANE & SUM access control schema
-- Run this in Supabase SQL Editor in a NEW project.
-- Do not put service_role keys or employee lists in this repository.

create table if not exists public.app_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.manual_access (
  user_id uuid primary key references auth.users(id) on delete cascade,
  employee_no text not null unique,
  full_name text not null,
  department text not null,
  status text not null default 'pending'
    check (status in ('pending', 'approved', 'rejected', 'disabled')),
  requested_at timestamptz not null default now(),
  reviewed_at timestamptz,
  reviewed_by uuid references auth.users(id),
  last_seen_at timestamptz
);

alter table public.app_admins enable row level security;
alter table public.manual_access enable row level security;

create or replace function public.is_manual_admin()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.app_admins a where a.user_id = auth.uid()
  );
$$;

create or replace function public.request_manual_access(
  p_employee_no text,
  p_full_name text,
  p_department text
)
returns text
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
  v_status text;
begin
  if v_uid is null then
    raise exception '인증 후 신청할 수 있습니다.';
  end if;

  if length(trim(coalesce(p_employee_no, ''))) not between 3 and 20
     or length(trim(coalesce(p_full_name, ''))) not between 2 and 80
     or length(trim(coalesce(p_department, ''))) not between 2 and 100 then
    raise exception '입력 내용을 확인해 주세요.';
  end if;

  insert into public.manual_access(user_id, employee_no, full_name, department)
  values (v_uid, trim(p_employee_no), trim(p_full_name), trim(p_department))
  on conflict (user_id) do nothing;

  select status into v_status
  from public.manual_access where user_id = v_uid;

  if v_status is null then
    raise exception '이미 사용 중인 사번입니다. 관리자에게 문의해 주세요.';
  end if;

  return v_status;
end;
$$;

create or replace function public.admin_list_manual_access()
returns table (
  user_id uuid,
  employee_no text,
  full_name text,
  department text,
  status text,
  requested_at timestamptz,
  reviewed_at timestamptz,
  last_seen_at timestamptz
)
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if not public.is_manual_admin() then
    raise exception '관리자 권한이 필요합니다.';
  end if;

  return query
  select m.user_id, m.employee_no, m.full_name, m.department,
         m.status, m.requested_at, m.reviewed_at, m.last_seen_at
  from public.manual_access m
  order by
    case when m.status = 'pending' then 0 else 1 end,
    m.requested_at desc;
end;
$$;

create or replace function public.admin_set_manual_access(
  p_user_id uuid,
  p_status text
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if not public.is_manual_admin() then
    raise exception '관리자 권한이 필요합니다.';
  end if;

  if p_status not in ('approved', 'rejected', 'disabled', 'pending') then
    raise exception '허용되지 않은 상태입니다.';
  end if;

  update public.manual_access
  set status = p_status,
      reviewed_at = now(),
      reviewed_by = auth.uid()
  where user_id = p_user_id;

  if not found then
    raise exception '대상 사용자를 찾을 수 없습니다.';
  end if;
end;
$$;

create or replace function public.check_manual_access()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select public.is_manual_admin()
    or exists (
      select 1 from public.manual_access m
      where m.user_id = auth.uid() and m.status = 'approved'
    );
$$;

create policy "users can read own access row or admins can read all"
on public.manual_access for select to authenticated
using (user_id = auth.uid() or public.is_manual_admin());

revoke all on public.manual_access from anon, authenticated;
grant select on public.manual_access to authenticated;
revoke all on function public.request_manual_access(text,text,text) from public;
revoke all on function public.admin_list_manual_access() from public;
revoke all on function public.admin_set_manual_access(uuid,text) from public;
revoke all on function public.check_manual_access() from public;
grant execute on function public.request_manual_access(text,text,text) to authenticated;
grant execute on function public.admin_list_manual_access() to authenticated;
grant execute on function public.admin_set_manual_access(uuid,text) to authenticated;
grant execute on function public.check_manual_access() to authenticated;

-- Create a PRIVATE Storage bucket named "anesthesia-manual" in the Supabase dashboard.
-- Then add this policy for authenticated, approved users:
create policy "approved staff can read private manual files"
on storage.objects for select to authenticated
using (
  bucket_id = 'anesthesia-manual'
  and public.check_manual_access()
);

-- Bootstrap the first administrator manually AFTER creating their Auth user:
-- insert into public.app_admins(user_id)
-- select id from auth.users where email = 'YOUR_APPROVED_ADMIN_EMAIL';
-- Never expose the Supabase service_role key in browser code or GitHub.
