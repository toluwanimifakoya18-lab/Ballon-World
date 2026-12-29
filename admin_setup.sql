create table if not exists public.admins (id uuid primary key references auth.users (id) on delete cascade);
alter table public.admins enable row level security;  -- no policies: website users cannot read or change it

create or replace function public.is_admin() returns boolean
language sql security definer stable set search_path = '' as $$
  select exists (select 1 from public.admins where id = (select auth.uid()));
$$;

create or replace function public.admin_list() returns jsonb
language sql security definer stable set search_path = '' as $$
  select coalesce(jsonb_agg(to_jsonb(x) order by x.approved, x.created_at), '[]'::jsonb) from (
    select a.id, a.role, a.full_name, a.child_name, a.dob, a.parent_email, a.approved, a.created_at,
      u.email, p.sport, p.position, p.location, p.bio, p.skills, p.video_url, p.has_photo
    from public.athlete_accounts a
    join auth.users u on u.id = a.id
    left join public.athlete_profiles p on p.id = a.id
    where public.is_admin()
  ) x;
$$;

create or replace function public.admin_set_approved(account uuid, value boolean) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not public.is_admin() then raise exception 'Not allowed'; end if;
  update public.athlete_accounts set approved = value where id = account;
end;
$$;

revoke execute on function public.is_admin(), public.admin_list(), public.admin_set_approved(uuid, boolean) from public, anon;
grant execute on function public.is_admin(), public.admin_list(), public.admin_set_approved(uuid, boolean) to authenticated;

-- A saved profile change sends the athlete back for review.
create or replace function public.recheck_profile() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  update public.athlete_accounts set approved = false where id = new.id;
  return new;
end;
$$;
drop trigger if exists recheck_on_change on public.athlete_profiles;
create trigger recheck_on_change after insert or update on public.athlete_profiles
  for each row execute function public.recheck_profile();

drop policy if exists "admin views photos" on storage.objects;
create policy "admin views photos" on storage.objects
  for select to authenticated using (bucket_id = 'athlete-photos' and public.is_admin());

-- Make yourself admin: put your account's email here.
insert into public.admins (id)
  select id from auth.users where email = 'YOUR-EMAIL-HERE'
  on conflict do nothing;
