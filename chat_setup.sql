create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.contact_requests (id) on delete cascade,
  sender_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  body text not null check (char_length(body) between 1 and 1000),
  created_at timestamptz not null default now()
);
alter table public.messages enable row level security;

create or replace function public.in_chat(chat uuid) returns boolean
language sql security definer stable set search_path = '' as $$
  select exists (select 1 from public.contact_requests where id = chat and status = 'accepted'
    and (select auth.uid()) in (scout_id, athlete_id));
$$;
create or replace function public.chat_reported(chat uuid) returns boolean
language sql security definer stable set search_path = '' as $$
  select exists (select 1 from public.contact_requests where id = chat and status = 'reported');
$$;

drop policy if exists "read messages" on public.messages;
create policy "read messages" on public.messages for select to authenticated
  using (public.in_chat(request_id) or (public.is_admin() and public.chat_reported(request_id)));
drop policy if exists "send messages" on public.messages;
create policy "send messages" on public.messages for insert to authenticated
  with check (sender_id = (select auth.uid()) and public.in_chat(request_id));
grant select, insert on public.messages to authenticated;

create or replace function public.report_chat(chat uuid) returns void
language sql security definer set search_path = '' as $$
  update public.contact_requests set status = 'reported' where id = chat and (select auth.uid()) in (scout_id, athlete_id);
$$;

-- Approved adult athletes can now send requests to other adult athletes too.
create or replace function public.send_request(athlete uuid, note text) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := (select auth.uid());
begin
  if athlete = me
    or not exists (select 1 from public.athlete_accounts where id = me and approved and age(dob) >= interval '18 years')
    or not exists (select 1 from public.athlete_accounts where id = athlete and role = 'athlete' and approved and age(dob) >= interval '18 years')
    or exists (select 1 from public.contact_requests where scout_id = athlete and athlete_id = me) then
    raise exception 'You cannot send this request (check Requests)';
  end if;
  insert into public.contact_requests (athlete_id, message) values (athlete, note);
exception when unique_violation then
  raise exception 'You have already sent this athlete a request';
end;
$$;

create or replace function public.athlete_directory() returns table (id uuid, name text, sport text, location text)
language sql security definer stable set search_path = '' as $$
  select a.id, a.full_name, p.sport, p.location
  from public.athlete_accounts a join public.athlete_profiles p on p.id = a.id
  where a.approved and a.role = 'athlete' and age(a.dob) >= interval '18 years' and a.id <> (select auth.uid())
    and exists (select 1 from public.athlete_accounts me where me.id = (select auth.uid())
      and me.role = 'athlete' and me.approved and age(me.dob) >= interval '18 years')
  limit 100;
$$;

revoke execute on function public.in_chat(uuid), public.chat_reported(uuid), public.report_chat(uuid), public.athlete_directory() from public, anon;
grant execute on function public.in_chat(uuid), public.chat_reported(uuid), public.report_chat(uuid), public.athlete_directory() to authenticated;
