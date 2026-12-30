create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) <= 80),
  price_naira integer not null check (price_naira > 0),
  description text check (char_length(description) <= 300),
  photo_path text,
  created_at timestamptz not null default now()
);
alter table public.products enable row level security;

drop policy if exists "anyone can browse" on public.products;
create policy "anyone can browse" on public.products for select to anon, authenticated using (true);
drop policy if exists "admin manages products" on public.products;
create policy "admin manages products" on public.products for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

grant usage on schema public to anon, authenticated;
grant select on public.products to anon, authenticated;
grant insert, delete on public.products to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-photos', 'product-photos', true, 2097152, array['image/jpeg','image/png'])
on conflict (id) do nothing;

drop policy if exists "admin uploads product photos" on storage.objects;
create policy "admin uploads product photos" on storage.objects for insert to authenticated
  with check (bucket_id = 'product-photos' and public.is_admin());
