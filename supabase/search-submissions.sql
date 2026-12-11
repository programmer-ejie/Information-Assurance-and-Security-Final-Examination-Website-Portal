-- Case-insensitive candidate name contains search; existing admin authorization applies.
create or replace function public.admin_search_exam_submissions(search_name text default '')
returns table(user_id uuid, candidate_name text, section text, exam_data jsonb, submitted_at timestamptz)
language sql stable security invoker set search_path = '' as $$
 select s.user_id, s.candidate_name, s.section, s.exam_data, s.submitted_at
 from public.admin_exam_submissions() s
 where s.candidate_name ilike '%' || replace(replace(replace(coalesce(search_name, ''), chr(92), chr(92)||chr(92)), '%', chr(92)||'%'), '_', chr(92)||'_') || '%'
 order by s.submitted_at desc
$$;
revoke all on function public.admin_search_exam_submissions(text) from public, anon;
grant execute on function public.admin_search_exam_submissions(text) to authenticated;
