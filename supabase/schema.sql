-- Run once in the Supabase SQL Editor on a new project.
create table public.exam_attempts (
  user_id uuid primary key references auth.users(id) on delete restrict,
  exam_data jsonb not null default '{}'::jsonb check (jsonb_typeof(exam_data) = 'object'),
  status text not null default 'draft' check (status in ('draft', 'submitted')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  submitted_at timestamptz
);

alter table public.exam_attempts enable row level security;
revoke all on public.exam_attempts from anon, authenticated;
grant select, insert, update on public.exam_attempts to authenticated;

create policy "Students read their own attempt" on public.exam_attempts for select to authenticated using ((select auth.uid()) = user_id);
create policy "Students create their own attempt" on public.exam_attempts for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Students update their own draft" on public.exam_attempts for update to authenticated using ((select auth.uid()) = user_id and status = 'draft') with check ((select auth.uid()) = user_id);

create function public.guard_exam_attempt() returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' then
    if old.status = 'submitted' then raise exception 'Submitted examinations are locked'; end if;
    if new.user_id <> old.user_id then raise exception 'Attempt owner cannot be changed'; end if;
    new.created_at := old.created_at;
  else
    new.created_at := now();
  end if;
  new.updated_at := now();
  if new.status = 'submitted' then
    new.submitted_at := now();
  else
    new.submitted_at := null;
  end if;
  return new;
end;
$$;
create trigger guard_exam_attempt before insert or update on public.exam_attempts for each row execute function public.guard_exam_attempt();
