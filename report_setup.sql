create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  athlete_id uuid not null references public.athlete_accounts (id) on delete cascade,
  media_id uuid references public.athlete_media (id) on delete cascade,
  reason text not null check (char_length(reason) between 3 and 300),
  created_at timestamptz not null default now()
);
alter table public.reports enable row level security;

drop policy if exists "send report" on public.reports;
create policy "send report" on public.reports for insert to authenticated with check (
  reporter_id = (select auth.uid())
  and public.can_view_athlete(athlete_id::text)
  and (media_id is null or exists (select 1 from public.athlete_media m
       where m.id = reports.media_id and m.athlete_id = reports.athlete_id)));
drop policy if exists "admin reads reports" on public.reports;
create policy "admin reads reports" on public.reports for select to authenticated using (public.is_admin());
drop policy if exists "admin clears reports" on public.reports;
create policy "admin clears reports" on public.reports for delete to authenticated using (public.is_admin());
grant select, insert, delete on public.reports to authenticated;
