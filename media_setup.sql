create table if not exists public.athlete_media (
  id uuid primary key default gen_random_uuid(),
  athlete_id uuid not null default auth.uid() references public.athlete_accounts (id) on delete cascade,
  path text not null unique,
  kind text not null check (kind in ('photo','video')),
  caption text check (char_length(caption) <= 150),
  approved boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.athlete_media enable row level security;

drop policy if exists "view media" on public.athlete_media;
create policy "view media" on public.athlete_media for select to authenticated using (
  athlete_id = (select auth.uid()) or public.is_admin()
  or (approved and public.can_view_athlete(athlete_id::text)));
drop policy if exists "add own media" on public.athlete_media;
create policy "add own media" on public.athlete_media for insert to authenticated with check (
  athlete_id = (select auth.uid()) and not approved
  and split_part(path, '/', 1) = (select auth.uid())::text
  and exists (select 1 from public.athlete_accounts a where a.id = (select auth.uid()) and a.role = 'athlete'));
drop policy if exists "admin approves media" on public.athlete_media;
create policy "admin approves media" on public.athlete_media for update to authenticated
  using (public.is_admin()) with check (public.is_admin());
drop policy if exists "delete media" on public.athlete_media;
create policy "delete media" on public.athlete_media for delete to authenticated
  using (athlete_id = (select auth.uid()) or public.is_admin());
grant select, insert, delete, update on public.athlete_media to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('athlete-media', 'athlete-media', false, 52428800,
  array['image/jpeg','image/png','video/mp4','video/quicktime','video/webm'])
on conflict (id) do nothing;

drop policy if exists "upload own media" on storage.objects;
create policy "upload own media" on storage.objects for insert to authenticated
  with check (bucket_id = 'athlete-media' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists "view allowed media" on storage.objects;
create policy "view allowed media" on storage.objects for select to authenticated
  using (bucket_id = 'athlete-media' and (
    (storage.foldername(name))[1] = (select auth.uid())::text or public.is_admin()
    or exists (select 1 from public.athlete_media m where m.path = storage.objects.name)));
drop policy if exists "delete media files" on storage.objects;
create policy "delete media files" on storage.objects for delete to authenticated
  using (bucket_id = 'athlete-media' and (
    (storage.foldername(name))[1] = (select auth.uid())::text or public.is_admin()));
