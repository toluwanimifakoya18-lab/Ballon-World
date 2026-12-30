create table if not exists public.sellers (
  id uuid primary key default auth.uid() references public.athlete_accounts (id) on delete cascade,
  business_name text not null check (char_length(business_name) between 2 and 80),
  approved boolean not null default false
);
alter table public.sellers enable row level security;
drop policy if exists "apply" on public.sellers;
create policy "apply" on public.sellers for insert to authenticated with check (
  id = (select auth.uid()) and not approved and exists (select 1 from public.athlete_accounts a
    where a.id = (select auth.uid()) and age(a.dob) >= interval '18 years'));  -- a child profile has the child's dob, so it is refused
drop policy if exists "see sellers" on public.sellers;
create policy "see sellers" on public.sellers for select to authenticated using (id = (select auth.uid()) or public.is_admin());
drop policy if exists "admin approves sellers" on public.sellers;
create policy "admin approves sellers" on public.sellers for update to authenticated using (public.is_admin()) with check (public.is_admin());
grant select, insert, update on public.sellers to authenticated;

create or replace function public.is_seller() returns boolean
language sql security definer stable set search_path = '' as $$
  select exists (select 1 from public.sellers where id = (select auth.uid()) and approved);
$$;

alter table public.products add column if not exists seller_id uuid default auth.uid() references auth.users (id) on delete cascade;
drop policy if exists "sellers add own" on public.products;
create policy "sellers add own" on public.products for insert to authenticated with check (
  public.is_seller() and seller_id = (select auth.uid())
  and (photo_path is null or split_part(photo_path, '/', 1) = (select auth.uid())::text));
drop policy if exists "sellers delete own" on public.products;
create policy "sellers delete own" on public.products for delete to authenticated
  using (public.is_seller() and seller_id = (select auth.uid()));
drop policy if exists "sellers upload product photos" on storage.objects;
create policy "sellers upload product photos" on storage.objects for insert to authenticated with check (
  bucket_id = 'product-photos' and public.is_seller() and (storage.foldername(name))[1] = (select auth.uid())::text);

create table if not exists public.product_reports (
  id uuid primary key default gen_random_uuid(),
  product_id uuid not null references public.products (id) on delete cascade,
  reporter_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  reason text not null check (char_length(reason) between 3 and 300)
);
alter table public.product_reports enable row level security;
drop policy if exists "report product" on public.product_reports;
create policy "report product" on public.product_reports for insert to authenticated with check (reporter_id = (select auth.uid()));
drop policy if exists "admin reads product reports" on public.product_reports;
create policy "admin reads product reports" on public.product_reports for select to authenticated using (public.is_admin());
drop policy if exists "admin clears product reports" on public.product_reports;
create policy "admin clears product reports" on public.product_reports for delete to authenticated using (public.is_admin());
grant select, insert, delete on public.product_reports to authenticated;
