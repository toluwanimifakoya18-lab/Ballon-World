create table if not exists public.media_views (
  media_id uuid not null references public.athlete_media (id) on delete cascade,
  viewer_id uuid not null references auth.users (id) on delete cascade,
  primary key (media_id, viewer_id)
);
alter table public.media_views enable row level security;  -- reached only through the functions below

create or replace function public.record_view(media uuid) returns void
language sql security definer set search_path = '' as $$
  insert into public.media_views (media_id, viewer_id)
  select m.id, (select auth.uid()) from public.athlete_media m
  where m.id = media and m.athlete_id <> (select auth.uid()) and m.approved
    and (public.can_view_athlete(m.athlete_id::text) or public.is_admin())
  on conflict do nothing;
$$;

create or replace function public.view_counts() returns table (media_id uuid, views bigint)
language sql security definer stable set search_path = '' as $$
  select m.id, count(v.viewer_id) from public.athlete_media m
  left join public.media_views v on v.media_id = m.id
  where m.athlete_id = (select auth.uid()) or public.is_admin()
  group by m.id;
$$;

revoke execute on function public.record_view(uuid), public.view_counts() from public, anon;
grant execute on function public.record_view(uuid), public.view_counts() to authenticated;
