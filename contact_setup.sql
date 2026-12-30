create table if not exists public.contact_requests (
  id uuid primary key default gen_random_uuid(),
  scout_id uuid not null default auth.uid() references public.athlete_accounts (id) on delete cascade,
  athlete_id uuid not null references public.athlete_accounts (id) on delete cascade,
  message text not null check (char_length(message) between 10 and 500),
  status text not null default 'pending' check (status in ('pending','accepted','declined','reported')),
  unique (scout_id, athlete_id)
);
alter table public.contact_requests enable row level security;  -- reached only through the functions below

create or replace function public.send_request(athlete uuid, note text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_approved_scout() or not exists (select 1 from public.athlete_accounts
      where id = athlete and role = 'athlete' and approved and age(dob) >= interval '18 years') then
    raise exception 'You cannot contact this athlete';
  end if;
  insert into public.contact_requests (athlete_id, message) values (athlete, note);
exception when unique_violation then
  raise exception 'You have already sent this athlete a request';
end;
$$;

-- Emails are shared only after the athlete accepts.
create or replace function public.my_requests() returns table
  (id uuid, mine_to_answer boolean, scout text, athlete text, message text, status text, scout_email text, athlete_email text)
language sql security definer stable set search_path = '' as $$
  select r.id, r.athlete_id = (select auth.uid()), s.full_name, a.full_name, r.message, r.status,
    case when r.status = 'accepted' or public.is_admin() then su.email::text end,
    case when r.status = 'accepted' or public.is_admin() then au.email::text end
  from public.contact_requests r
  join public.athlete_accounts s on s.id = r.scout_id
  join public.athlete_accounts a on a.id = r.athlete_id
  join auth.users su on su.id = r.scout_id
  join auth.users au on au.id = r.athlete_id
  where (select auth.uid()) in (r.scout_id, r.athlete_id) or public.is_admin();
$$;

create or replace function public.answer_request(request uuid, answer text) returns void
language sql security definer set search_path = '' as $$
  update public.contact_requests set status = answer
  where id = request and athlete_id = (select auth.uid()) and status in ('pending','accepted');
$$;

revoke execute on function public.send_request(uuid,text), public.my_requests(), public.answer_request(uuid,text) from public, anon;
grant execute on function public.send_request(uuid,text), public.my_requests(), public.answer_request(uuid,text) to authenticated;
