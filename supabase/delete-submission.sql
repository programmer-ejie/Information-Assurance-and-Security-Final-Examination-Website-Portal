-- Delete a submitted attempt and reset its associated records atomically.
create table if not exists private.exam_resets (
 user_id uuid primary key references auth.users(id) on delete cascade,
 reset_at timestamptz not null default now()
);
revoke all on private.exam_resets from public, anon, authenticated;
create or replace function public.admin_delete_exam_submission(candidate_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
 if not public.is_exam_admin() then raise exception 'Not authorized' using errcode='42501'; end if;
 perform 1 from public.exam_attempts where user_id=candidate_id and status='submitted' for update;
 if not found then raise exception 'Submitted examination not found'; end if;
 delete from private.exam_scores where user_id=candidate_id;
 delete from private.exam_interruptions where user_id=candidate_id;
 delete from public.exam_attempts where user_id=candidate_id and status='submitted';
 insert into private.exam_resets(user_id,reset_at) values(candidate_id,clock_timestamp())
 on conflict(user_id) do update set reset_at=excluded.reset_at;
end $$;
create or replace function public.my_exam_reset() returns timestamptz
language sql stable security definer set search_path = '' as $$
 select reset_at from private.exam_resets where user_id=auth.uid()
$$;
revoke all on function public.admin_delete_exam_submission(uuid), public.my_exam_reset() from public, anon;
grant execute on function public.admin_delete_exam_submission(uuid), public.my_exam_reset() to authenticated;
