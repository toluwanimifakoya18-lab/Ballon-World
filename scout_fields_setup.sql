alter table public.athlete_accounts
  add column if not exists organisation text check (char_length(organisation) <= 80),
  add column if not exists scout_sports text check (char_length(scout_sports) <= 100),
  add column if not exists state text check (char_length(state) <= 40);

create or replace function public.scout_from_signup() returns trigger
language plpgsql security definer set search_path = '' as $$
declare s jsonb;
begin
  if new.role in ('scout','agent') then
    select raw_user_meta_data -> 'scout' into s from auth.users where id = new.id;
    new.organisation := s ->> 'organisation';
    new.scout_sports := s ->> 'scout_sports';
    new.state := s ->> 'state';
  end if;
  return new;
end;
$$;
drop trigger if exists ballon_scout_on_signup on public.athlete_accounts;
create trigger ballon_scout_on_signup before insert on public.athlete_accounts
  for each row execute function public.scout_from_signup();

-- A change sends the scout back for approval.
create or replace function public.update_scout(org text, sports text, new_state text) returns void
language sql security definer set search_path = '' as $$
  update public.athlete_accounts set organisation = org, scout_sports = sports, state = new_state, approved = false
  where id = (select auth.uid()) and role in ('scout','agent')
    and (organisation, scout_sports, state) is distinct from (org, sports, new_state);
$$;
revoke execute on function public.update_scout(text,text,text) from public, anon;
grant execute on function public.update_scout(text,text,text) to authenticated;

create or replace function public.admin_list() returns jsonb
language sql security definer stable set search_path = '' as $$
  select coalesce(jsonb_agg(to_jsonb(x) order by x.approved, x.created_at), '[]'::jsonb) from (
    select a.id, a.role, a.full_name, a.child_name, a.dob, a.parent_email, a.approved, a.created_at,
      a.organisation, a.scout_sports, a.state,
      u.email, p.sport, p.position, p.location, p.bio, p.skills, p.video_url, p.has_photo
    from public.athlete_accounts a
    join auth.users u on u.id = a.id
    left join public.athlete_profiles p on p.id = a.id
    where public.is_admin()
  ) x;
$$;
