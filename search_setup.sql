create or replace function public.is_approved_scout() returns boolean
language sql security definer stable set search_path = '' as $$
  select exists (select 1 from public.athlete_accounts
    where id = (select auth.uid()) and role in ('scout','agent') and approved);
$$;

create or replace function public.can_view_athlete(athlete text) returns boolean
language sql security definer stable set search_path = '' as $$
  select public.is_approved_scout() and exists (select 1 from public.athlete_accounts
    where id::text = athlete and role = 'athlete' and approved);
$$;

create or replace function public.search_athletes(q_sport text, q_position text, q_location text)
returns table (id uuid, name text, age_group text, sport text, pos text,
  location text, bio text, skills text, video_url text, has_photo boolean)
language sql security definer stable set search_path = '' as $$
  select a.id,
    case when age(a.dob) < interval '18 years'
      then split_part(trim(coalesce(nullif(a.child_name,''), a.full_name)), ' ', 1)
      else a.full_name end,
    case when age(a.dob) < interval '18 years' then 'Under 18' else '18 and above' end,
    p.sport, p.position, p.location, p.bio, p.skills, p.video_url, p.has_photo
  from public.athlete_profiles p
  join public.athlete_accounts a on a.id = p.id
  where public.is_approved_scout() and a.approved and a.role = 'athlete'
    and p.sport ilike '%' || q_sport || '%'
    and coalesce(p.position,'') ilike '%' || q_position || '%'
    and coalesce(p.location,'') ilike '%' || q_location || '%'
  limit 50;
$$;

revoke execute on function public.is_approved_scout(), public.can_view_athlete(text),
  public.search_athletes(text,text,text) from public, anon;
grant execute on function public.is_approved_scout(), public.can_view_athlete(text),
  public.search_athletes(text,text,text) to authenticated;

drop policy if exists "scouts view approved photos" on storage.objects;
create policy "scouts view approved photos" on storage.objects
  for select to authenticated
  using (bucket_id = 'athlete-photos' and public.can_view_athlete(name));
