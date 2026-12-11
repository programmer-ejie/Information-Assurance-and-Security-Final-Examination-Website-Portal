-- Record the first time a student starts the current examination.
create table if not exists private.exam_starts (
 user_id uuid primary key references auth.users(id) on delete cascade,
 started_at timestamptz not null default now()
);
revoke all on private.exam_starts from public, anon, authenticated;
create or replace function public.start_exam() returns timestamptz
language plpgsql security definer set search_path = '' as $$
declare started timestamptz;
begin
 if auth.uid() is null then raise exception 'Not authorized' using errcode='42501'; end if;
 if exists(select 1 from public.exam_attempts where user_id=auth.uid() and status='submitted') then raise exception 'Examination already submitted'; end if;
 insert into private.exam_starts(user_id) values(auth.uid()) on conflict(user_id) do nothing;
 select started_at into started from private.exam_starts where user_id=auth.uid();
 return started;
end $$;
create or replace function public.admin_exam_in_progress(search_name text default '')
returns table(user_id uuid, candidate_name text, section text, exam_set text, started_at timestamptz, deduction integer)
language plpgsql stable security definer set search_path = '' as $$
begin
 if not public.is_exam_admin() then raise exception 'Not authorized' using errcode='42501'; end if;
 return query select s.user_id, coalesce(u.raw_user_meta_data->>'candidate_name', a.exam_data->>'name', ''), coalesce(u.raw_user_meta_data->>'section', a.exam_data->>'section', ''), coalesce(a.exam_data->>'set','A'), s.started_at, (select count(*)::integer * 3 from private.exam_interruptions i where i.user_id=s.user_id)
 from private.exam_starts s join auth.users u on u.id=s.user_id left join public.exam_attempts a on a.user_id=s.user_id
 where (a.status is null or a.status='draft') and coalesce(u.raw_user_meta_data->>'candidate_name',a.exam_data->>'name','') ilike '%' || replace(replace(replace(coalesce(search_name,''),chr(92),chr(92)||chr(92)),'%',chr(92)||'%'),'_',chr(92)||'_') || '%'
 order by s.started_at desc;
end $$;
revoke all on function public.start_exam(), public.admin_exam_in_progress(text) from public, anon;
grant execute on function public.start_exam(), public.admin_exam_in_progress(text) to authenticated;
-- Reset the start time when an administrator deletes a submitted attempt.
create or replace function public.admin_delete_exam_submission(candidate_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
 if not public.is_exam_admin() then raise exception 'Not authorized' using errcode='42501'; end if;
 perform 1 from public.exam_attempts where user_id=candidate_id and status='submitted' for update;
 if not found then raise exception 'Submitted examination not found'; end if;
 delete from private.exam_scores where user_id=candidate_id;
 delete from private.exam_interruptions where user_id=candidate_id;
 delete from private.exam_starts where user_id=candidate_id;
 delete from public.exam_attempts where user_id=candidate_id and status='submitted';
 insert into private.exam_resets(user_id,reset_at) values(candidate_id,clock_timestamp()) on conflict(user_id) do update set reset_at=excluded.reset_at;
end $$;
