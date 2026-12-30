create table if not exists public.athlete_profiles (
  id uuid primary key references public.athlete_accounts (id) on delete cascade,
  sport text not null check (char_length(sport) <= 40),
  position text check (char_length(position) <= 40),
  location text check (char_length(location) <= 60),
  bio text check (char_length(bio) <= 500),
  skills text check (char_length(skills) <= 200),
  video_url text check (video_url = '' or video_url ~ '^https://(www\.)?(youtube\.com|youtu\.be)/'),
  has_photo boolean not null default false
);
alter table public.athlete_profiles enable row level security;

drop policy if exists "own athlete profile" on public.athlete_profiles;
create policy "own athlete profile" on public.athlete_profiles
  for all to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id and exists (
    select 1 from public.athlete_accounts a where a.id = (select auth.uid()) and a.role = 'athlete'));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('athlete-photos', 'athlete-photos', false, 2097152, array['image/jpeg','image/png'])
on conflict (id) do nothing;

drop policy if exists "own athlete photo" on storage.objects;
create policy "own athlete photo" on storage.objects
  for all to authenticated
  using (bucket_id = 'athlete-photos' and name = (select auth.uid())::text)
  with check (bucket_id = 'athlete-photos' and name = (select auth.uid())::text);

  grant usage on schema public to authenticated;
grant select on public.athlete_accounts to authenticated;
grant select, insert, update on public.athlete_profiles to authenticated;
