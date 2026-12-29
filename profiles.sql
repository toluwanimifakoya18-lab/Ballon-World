create table if not exists public.athlete_accounts (
  id uuid primary key references auth.users (id) on delete cascade,
  role text not null check (role in ('athlete','scout','agent')),
  full_name text not null,
  child_name text,
  dob date not null,
  parent_email text,
  approved boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.athlete_accounts enable row level security;
drop policy if exists "read own account" on public.athlete_accounts;
create policy "read own account" on public.athlete_accounts
  for select to authenticated using ((select auth.uid()) = id);

create or replace function public.ballon_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  m jsonb := new.raw_user_meta_data;
  v_role text := m ->> 'role';
  v_dob date := (m ->> 'dob')::date;
  v_parent boolean := coalesce((m ->> 'opened_by_parent')::boolean, false);
  v_age int;
begin
  if v_role is null or v_dob is null or v_dob > current_date then
    raise exception 'Role and date of birth are required';
  end if;
  v_age := extract(year from age(v_dob));

  if v_parent then
    if v_role <> 'athlete' or v_age >= 18 or coalesce(m ->> 'child_name','') = '' then
      raise exception 'Invalid child profile';
    end if;
  elsif v_role <> 'athlete' and v_age < 18 then
    raise exception 'Scouts and agents must be 18 or above';
  elsif v_age < 16 then
    raise exception 'Under 16s need a parent to open the profile';
  elsif v_age < 18 and (coalesce(m ->> 'parent_email','') = ''
        or lower(m ->> 'parent_email') = lower(new.email)) then
    raise exception 'A parent email is required';
  end if;

  insert into public.athlete_accounts
    (id, role, full_name, child_name, dob, parent_email, approved)
  values (new.id, v_role, m ->> 'full_name', m ->> 'child_name', v_dob,
          m ->> 'parent_email',
          v_role = 'athlete' and v_age >= 18 and not v_parent);
  return new;
end;
$$;

drop trigger if exists ballon_on_signup on auth.users;
create trigger ballon_on_signup
  after insert on auth.users
  for each row execute function public.ballon_new_user(); 