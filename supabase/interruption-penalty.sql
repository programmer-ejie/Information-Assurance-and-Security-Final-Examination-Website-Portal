create table if not exists private.exam_interruptions (
 id uuid primary key, user_id uuid not null references auth.users(id) on delete cascade,
 occurred_at timestamptz not null default now()
);
revoke all on private.exam_interruptions from public, anon, authenticated;
create or replace function public.record_exam_interruption(event_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
 if auth.uid() is null or exists(select 1 from public.exam_attempts where user_id=auth.uid() and status='submitted') then raise exception 'No active examination'; end if;
 insert into private.exam_interruptions(id,user_id) values(event_id,auth.uid()) on conflict(id) do nothing;
end $$;
create or replace function public.admin_exam_penalty(candidate_id uuid) returns integer
language plpgsql stable security definer set search_path = '' as $$
begin
 if not public.is_exam_admin() then raise exception 'Not authorized' using errcode='42501'; end if;
 return (select count(*)::integer * 3 from private.exam_interruptions where user_id=candidate_id);
end $$;
revoke all on function public.record_exam_interruption(uuid), public.admin_exam_penalty(uuid) from public, anon;
grant execute on function public.record_exam_interruption(uuid), public.admin_exam_penalty(uuid) to authenticated;

-- Students can read only their own total deduction.
create or replace function public.my_exam_penalty() returns integer
language sql stable security definer set search_path = '' as $$
 select count(*)::integer * 3 from private.exam_interruptions where user_id = auth.uid()
$$;
revoke all on function public.my_exam_penalty() from public, anon;
grant execute on function public.my_exam_penalty() to authenticated;
