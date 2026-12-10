-- Restrict the administrator list to database-managed account IDs.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
create table if not exists private.exam_admins (user_id uuid primary key references auth.users(id) on delete cascade);
revoke all on private.exam_admins from public, anon, authenticated;
insert into private.exam_admins(user_id)
select id from auth.users where email = 'admin-ejieflorida@students.campusshield.invalid'
on conflict do nothing;
create or replace function public.is_exam_admin() returns boolean
language sql stable security definer set search_path = ''
as $$ select exists(select 1 from private.exam_admins where user_id = auth.uid()) $$;
revoke all on function public.is_exam_admin() from public, anon;
grant execute on function public.is_exam_admin() to authenticated;
create or replace function public.admin_exam_submissions()
returns table(user_id uuid, candidate_name text, section text, exam_data jsonb, submitted_at timestamptz)
language plpgsql stable security definer set search_path = '' as $$
begin
 if not public.is_exam_admin() then raise exception 'Not authorized' using errcode = '42501'; end if;
 return query select a.user_id, coalesce(u.raw_user_meta_data->>'candidate_name', a.exam_data->>'name', ''), coalesce(u.raw_user_meta_data->>'section', a.exam_data->>'section', ''), a.exam_data, a.submitted_at
 from public.exam_attempts a join auth.users u on u.id=a.user_id where a.status='submitted' order by a.submitted_at desc;
end $$;
revoke all on function public.admin_exam_submissions() from public, anon;
grant execute on function public.admin_exam_submissions() to authenticated;
-- Instructor scores are stored separately from locked student submissions.
create table if not exists private.exam_scores (
 user_id uuid primary key references auth.users(id) on delete cascade,
 scores jsonb not null default '{}'::jsonb check (jsonb_typeof(scores)='object'),
 updated_at timestamptz not null default now()
);
revoke all on private.exam_scores from public, anon, authenticated;
create or replace function public.admin_get_exam_scores(candidate_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
 if not public.is_exam_admin() then raise exception 'Not authorized' using errcode='42501'; end if;
 return coalesce((select scores from private.exam_scores where user_id=candidate_id), '{}'::jsonb);
end $$;
create or replace function public.admin_save_exam_scores(candidate_id uuid, score_data jsonb) returns void
language plpgsql security definer set search_path = '' as $$
begin
 if not public.is_exam_admin() then raise exception 'Not authorized' using errcode='42501'; end if;
 if jsonb_typeof(score_data) is distinct from 'object' then raise exception 'Invalid scores'; end if;
 if exists (select 1 from jsonb_each(score_data) x where jsonb_typeof(x.value) <> 'number' or (x.value::text)::numeric < 0 or (x.value::text)::numeric > 100) then raise exception 'Scores must be between 0 and 100'; end if;
 if not exists(select 1 from public.exam_attempts where user_id=candidate_id and status='submitted') then raise exception 'Submission not found'; end if;
 insert into private.exam_scores(user_id,scores,updated_at) values(candidate_id,score_data,now()) on conflict(user_id) do update set scores=excluded.scores,updated_at=excluded.updated_at;
end $$;
revoke all on function public.admin_get_exam_scores(uuid) from public, anon;
revoke all on function public.admin_save_exam_scores(uuid,jsonb) from public, anon;
grant execute on function public.admin_get_exam_scores(uuid), public.admin_save_exam_scores(uuid,jsonb) to authenticated;
