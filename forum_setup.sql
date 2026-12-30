create table if not exists public.forum_posts (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.athlete_accounts (id) on delete cascade,
  parent_id uuid references public.forum_posts (id) on delete cascade,
  body text not null check (char_length(body) between 3 and 1000),
  created_at timestamptz not null default now()
);
create table if not exists public.forum_flags (
  post_id uuid references public.forum_posts (id) on delete cascade,
  user_id uuid references auth.users (id) on delete cascade,
  primary key (post_id, user_id)
);
alter table public.forum_posts enable row level security;  -- reached only through the functions below
alter table public.forum_flags enable row level security;

create or replace function public.is_adult() returns boolean
language sql security definer stable set search_path = '' as $$
  select exists (select 1 from public.athlete_accounts where id = (select auth.uid()) and age(dob) >= interval '18 years');
$$;

create or replace function public.forum_list() returns table
  (id uuid, parent_id uuid, author text, body text, mine boolean, flags bigint, created_at timestamptz)
language sql security definer stable set search_path = '' as $$
  select p.id, p.parent_id, a.full_name, p.body, p.author_id = (select auth.uid()),
    case when public.is_admin() then (select count(*) from public.forum_flags f where f.post_id = p.id) else 0 end,
    p.created_at
  from public.forum_posts p join public.athlete_accounts a on a.id = p.author_id
  where public.is_adult() or public.is_admin()
  order by p.created_at;
$$;

create or replace function public.forum_add(text_body text, reply_to uuid default null) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_adult() then raise exception 'Forums are for adults only'; end if;
  insert into public.forum_posts (author_id, parent_id, body) values ((select auth.uid()), reply_to, text_body);
end;
$$;

create or replace function public.forum_delete(post uuid) returns void
language sql security definer set search_path = '' as $$
  delete from public.forum_posts where id = post and (author_id = (select auth.uid()) or public.is_admin());
$$;

create or replace function public.forum_flag(post uuid) returns void
language sql security definer set search_path = '' as $$
  insert into public.forum_flags select post, (select auth.uid()) where public.is_adult() on conflict do nothing;
$$;

revoke execute on function public.is_adult(), public.forum_list(), public.forum_add(text,uuid), public.forum_delete(uuid), public.forum_flag(uuid) from public, anon;
grant execute on function public.is_adult(), public.forum_list(), public.forum_add(text,uuid), public.forum_delete(uuid), public.forum_flag(uuid) to authenticated;
