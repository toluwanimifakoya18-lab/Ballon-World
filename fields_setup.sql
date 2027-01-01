alter table public.athlete_profiles
  add column if not exists level text check (char_length(level) <= 30),
  add column if not exists height_cm int check (height_cm between 80 and 250),
  add column if not exists dominant text check (char_length(dominant) <= 10);

-- Save the profile filled in at sign-up.
create or replace function public.profile_from_signup() returns trigger
language plpgsql security definer set search_path = '' as $$
declare p jsonb;
begin
  select raw_user_meta_data -> 'profile' into p from auth.users where id = new.id;
  if new.role = 'athlete' and coalesce(p ->> 'sport', '') <> '' then
    insert into public.athlete_profiles (id, sport, position, location, level, height_cm, dominant, skills, bio, video_url)
    values (new.id, p ->> 'sport', p ->> 'position', p ->> 'location', p ->> 'level',
      nullif(p ->> 'height_cm', '')::int, p ->> 'dominant', p ->> 'skills', p ->> 'bio', coalesce(p ->> 'video_url', ''));
  end if;
  return new;
end;
$$;
drop trigger if exists ballon_profile_on_signup on public.athlete_accounts;
create trigger ballon_profile_on_signup after insert on public.athlete_accounts
  for each row execute function public.profile_from_signup();

-- Show the new details to scouts.
drop function if exists public.search_athletes(text, text, text);
create function public.search_athletes(q_sport text, q_position text, q_location text)
returns table (id uuid, name text, age_group text, sport text, pos text, location text, bio text,
  skills text, video_url text, has_photo boolean, level text, height_cm int, dominant text)
language sql security definer stable set search_path = '' as $$
  select a.id,
    case when age(a.dob) < interval '18 years'
      then split_part(trim(coalesce(nullif(a.child_name,''), a.full_name)), ' ', 1) else a.full_name end,
    case when age(a.dob) < interval '18 years' then 'Under 18' else '18 and above' end,
    p.sport, p.position, p.location, p.bio, p.skills, p.video_url, p.has_photo, p.level, p.height_cm, p.dominant
  from public.athlete_profiles p join public.athlete_accounts a on a.id = p.id
  where public.is_approved_scout() and a.approved and a.role = 'athlete'
    and p.sport ilike '%' || q_sport || '%' and coalesce(p.position,'') ilike '%' || q_position || '%'
    and coalesce(p.location,'') ilike '%' || q_location || '%'
  limit 50;
$$;
revoke execute on function public.search_athletes(text,text,text) from public, anon;
grant execute on function public.search_athletes(text,text,text) to authenticated;
