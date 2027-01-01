-- 1. Chats close if either person loses approval.
create or replace function public.in_chat(chat uuid) returns boolean
language sql security definer stable set search_path = '' as $$
  select exists (select 1 from public.contact_requests r
    join public.athlete_accounts s on s.id = r.scout_id and s.approved
    join public.athlete_accounts a on a.id = r.athlete_id and a.approved
    where r.id = chat and r.status = 'accepted' and (select auth.uid()) in (r.scout_id, r.athlete_id));
$$;

-- 2. Slow down spam: 15 messages or 5 forum posts per minute.
create or replace function public.limit_rate() returns trigger
language plpgsql security definer set search_path = '' as $$
declare recent int;
begin
  if tg_table_name = 'messages' then
    new.created_at := now();
    select count(*) into recent from public.messages
      where sender_id = new.sender_id and created_at > now() - interval '1 minute';
    if recent >= 15 then raise exception 'Too many messages. Wait a minute.'; end if;
  else
    new.created_at := now();
    select count(*) into recent from public.forum_posts
      where author_id = new.author_id and created_at > now() - interval '1 minute';
    if recent >= 5 then raise exception 'Too many posts. Wait a minute.'; end if;
  end if;
  return new;
end;
$$;
drop trigger if exists rate_messages on public.messages;
create trigger rate_messages before insert on public.messages for each row execute function public.limit_rate();
drop trigger if exists rate_posts on public.forum_posts;
create trigger rate_posts before insert on public.forum_posts for each row execute function public.limit_rate();

-- 3. Lock any table left without row level security (such as an old one).
do $$
declare t record;
begin
  for t in select schemaname, tablename from pg_tables
           where schemaname in ('public', 'backup') and not rowsecurity loop
    execute format('alter table %I.%I enable row level security', t.schemaname, t.tablename);
  end loop;
end $$;
