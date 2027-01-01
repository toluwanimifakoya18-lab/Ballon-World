create table if not exists public.announcements (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.athlete_accounts (id) on delete cascade,
  sport text not null, state text,
  title text not null check (char_length(title) between 3 and 80),
  body text not null check (char_length(body) between 10 and 1000),
  for_minors boolean not null default false,  -- only the admin can switch this on
  created_at timestamptz not null default now()
);
create table if not exists public.announcement_flags (
  announcement_id uuid references public.announcements (id) on delete cascade,
  user_id uuid references auth.users (id) on delete cascade,
  primary key (announcement_id, user_id)
);
alter table public.announcements enable row level security;  -- reached only through the functions below
alter table public.announcement_flags enable row level security;

create or replace function public.announce(a_title text, a_body text, a_sport text, a_state text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_approved_scout() then raise exception 'Only approved scouts and agents can post'; end if;
  if (select count(*) from public.announcements where author_id = (select auth.uid())
      and created_at > now() - interval '1 day') >= 5 then raise exception 'Limit of 5 announcements a day'; end if;
  insert into public.announcements (author_id, title, body, sport, state)
  values ((select auth.uid()), a_title, a_body, a_sport, nullif(a_state, ''));
end;
$$;

create or replace function public.announcement_list() returns table
  (id uuid, author text, organisation text, sport text, state text, title text, body text,
   mine boolean, for_minors boolean, flags bigint, created_at timestamptz)
language sql security definer stable set search_path = '' as $$
  select n.id, s.full_name, s.organisation, n.sport, n.state, n.title, n.body,
    n.author_id = (select auth.uid()), n.for_minors,
    case when public.is_admin() then (select count(*) from public.announcement_flags f where f.announcement_id = n.id) else 0 end,
    n.created_at
  from public.announcements n join public.athlete_accounts s on s.id = n.author_id
  where public.is_admin() or n.author_id = (select auth.uid()) or (s.approved and exists (
    select 1 from public.athlete_accounts me join public.athlete_profiles p on p.id = me.id
    where me.id = (select auth.uid()) and me.approved and lower(p.sport) = lower(n.sport)
      and (n.state is null or p.location = n.state)
      and (n.for_minors or age(me.dob) >= interval '18 years')))
  order by n.created_at desc limit 100;
$$;

create or replace function public.announcement_action(item uuid, what text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if what = 'delete' then
    delete from public.announcements where id = item and (author_id = (select auth.uid()) or public.is_admin());
  elsif what = 'minors' and public.is_admin() then
    update public.announcements set for_minors = not for_minors where id = item;
  elsif what = 'report' then
    insert into public.announcement_flags values (item, (select auth.uid())) on conflict do nothing;
  end if;
end;
$$;

revoke execute on function public.announce(text,text,text,text), public.announcement_list(), public.announcement_action(uuid,text) from public, anon;
grant execute on function public.announce(text,text,text,text), public.announcement_list(), public.announcement_action(uuid,text) to authenticated;
