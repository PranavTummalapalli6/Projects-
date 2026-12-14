-- Bodh core schema.
-- Security model: every table has Row Level Security on and NO policies for anon/authenticated,
-- so the REST API cannot read or write tables directly. All access goes through the
-- SECURITY DEFINER functions below, which use auth.uid() and enforce friendship, blocking,
-- privacy settings and rate limits. The iOS app only ever holds the anon key and the user's
-- own access token; the service-role key is never shipped.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------- tables

create table public.quotes (
  id text primary key,
  scripture text not null check (scripture in ('bhagavadGita', 'valmikiRamayana')),
  citation text not null,
  content_version text not null
);

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 40),
  friend_code text not null unique check (friend_code ~ '^BODH-[2-9A-HJ-NP-Z]{6}$'),
  share_daily_verse boolean not null default false,
  share_activity boolean not null default true,
  accept_requests boolean not null default true,
  seed text check (seed is null or char_length(seed) between 8 and 64),
  created_at timestamptz not null default now()
);

create table public.user_days (
  user_id uuid not null references public.profiles (id) on delete cascade,
  day_key text not null check (day_key ~ '^\d{4}-\d{2}-\d{2}$'),
  quote_id text not null references public.quotes (id),
  reveal text not null check (reveal in (
    'royalElephant','bananaLeaf','dancingPeacock','wisdomPack','bloomingLotus','flute',
    'bengalTiger','pichwaiCow','floatingDiya','rangoli','palmLeafManuscript','monsoon',
    'himalayanSunrise','templeDoors','stepwell','banyanTree','riverJourney','jaliWindow',
    'silkTextile','pottersWheel','mangoGrove','conchShell','goldenMandala','indianKite')),
  time_zone text not null check (char_length(time_zone) <= 64),
  content_version text not null check (char_length(content_version) <= 32),
  assigned_at timestamptz not null,
  revealed_at timestamptz,
  primary key (user_id, day_key)
);

create table public.favorites (
  user_id uuid not null references public.profiles (id) on delete cascade,
  quote_id text not null references public.quotes (id),
  created_at timestamptz not null default now(),
  primary key (user_id, quote_id)
);

create table public.friend_requests (
  id uuid primary key default gen_random_uuid(),
  from_id uuid not null references public.profiles (id) on delete cascade,
  to_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (from_id, to_id),
  check (from_id <> to_id)
);

-- One row per pair, smaller uuid first.
create table public.friendships (
  user_a uuid not null references public.profiles (id) on delete cascade,
  user_b uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_a, user_b),
  check (user_a < user_b)
);

create table public.blocks (
  blocker uuid not null references public.profiles (id) on delete cascade,
  blocked uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker, blocked)
);

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter uuid references public.profiles (id) on delete set null,
  reported uuid references public.profiles (id) on delete set null,
  reported_name text,
  reason text not null check (reason in ('spam','harassment','impersonation','inappropriate_name','other')),
  details text check (char_length(details) <= 500),
  created_at timestamptz not null default now(),
  reviewed_at timestamptz
);

create table public.invites (
  id uuid primary key default gen_random_uuid(),
  inviter uuid not null references public.profiles (id) on delete cascade,
  token_hash bytea not null unique,
  expires_at timestamptz not null,
  used_by uuid references public.profiles (id) on delete set null,
  used_at timestamptz
);

create table public.reactions (
  reactor uuid not null references public.profiles (id) on delete cascade,
  owner uuid not null references public.profiles (id) on delete cascade,
  day_key text not null,
  emoji text not null check (emoji in ('🙏','🪷','✨','❤️','🔥')),
  created_at timestamptz not null default now(),
  primary key (reactor, owner, day_key)
);

create table public.rate_events (
  user_id uuid not null,
  action text not null,
  created_at timestamptz not null default now()
);
create index rate_events_lookup on public.rate_events (user_id, action, created_at);
create index user_days_recent on public.user_days (user_id, day_key desc);
create index friend_requests_to on public.friend_requests (to_id);
create index friendships_b on public.friendships (user_b);
create index reactions_owner on public.reactions (owner, day_key);

do $$
declare t text;
begin
  foreach t in array array['quotes','profiles','user_days','favorites','friend_requests','friendships',
                           'blocks','reports','invites','reactions','rate_events'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('alter table public.%I force row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;

-- ---------------------------------------------------------------- helpers (not callable by clients)

create function public._uid() returns uuid
language plpgsql stable security definer set search_path = '' as $$
declare u uuid := auth.uid();
begin
  if u is null then raise exception 'bodh: Please sign in.' using errcode = '28000'; end if;
  return u;
end $$;

create function public._rate(p_action text, p_max int, p_window interval) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._uid(); n int;
begin
  delete from public.rate_events where created_at < now() - interval '2 days';
  select count(*) into n from public.rate_events
   where user_id = u and action = p_action and created_at > now() - p_window;
  if n >= p_max then raise exception 'bodh: rate_limited' using errcode = 'P0001'; end if;
  insert into public.rate_events (user_id, action) values (u, p_action);
end $$;

create function public._are_friends(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.friendships where user_a = least(a, b) and user_b = greatest(a, b));
$$;

create function public._blocked_either(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.blocks where (blocker = a and blocked = b) or (blocker = b and blocked = a));
$$;

create function public._befriend(a uuid, b uuid) returns void
language sql security definer set search_path = '' as $$
  insert into public.friendships (user_a, user_b) values (least(a, b), greatest(a, b)) on conflict do nothing;
  delete from public.friend_requests where (from_id = a and to_id = b) or (from_id = b and to_id = a);
$$;

create function public._new_friend_code() returns text
language plpgsql volatile security definer set search_path = '' as $$
declare
  alphabet constant text := '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
  code text; b bytea; i int;
begin
  loop
    b := extensions.gen_random_bytes(6);
    code := 'BODH-';
    for i in 0..5 loop code := code || substr(alphabet, (get_byte(b, i) % 32) + 1, 1); end loop;
    exit when not exists (select 1 from public.profiles where friend_code = code);
  end loop;
  return code;
end $$;

create function public._profile_json(p public.profiles) returns jsonb
language sql immutable as $$
  select jsonb_build_object('id', p.id, 'display_name', p.display_name, 'friend_code', p.friend_code,
    'share_daily_verse', p.share_daily_verse, 'share_activity', p.share_activity,
    'accept_requests', p.accept_requests);
$$;

-- ---------------------------------------------------------------- profile

create function public.ensure_profile(p_display_name text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._uid(); p public.profiles; name text;
begin
  select * into p from public.profiles where id = u;
  if not found then
    name := nullif(btrim(coalesce(p_display_name, '')), '');
    name := left(coalesce(name, 'Friend'), 40);
    insert into public.profiles (id, display_name, friend_code)
    values (u, name, public._new_friend_code()) returning * into p;
  end if;
  return public._profile_json(p);
end $$;

create function public.update_profile(p_display_name text, p_share_daily_verse boolean,
                                      p_share_activity boolean, p_accept_requests boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._uid(); p public.profiles; name text := btrim(coalesce(p_display_name, ''));
begin
  if char_length(name) not between 1 and 40 then raise exception 'bodh: Names must be 1 to 40 characters.'; end if;
  update public.profiles set display_name = name, share_daily_verse = coalesce(p_share_daily_verse, false),
         share_activity = coalesce(p_share_activity, false), accept_requests = coalesce(p_accept_requests, true)
   where id = u returning * into p;
  if not found then raise exception 'bodh: Profile not found.'; end if;
  return public._profile_json(p);
end $$;

-- ---------------------------------------------------------------- friends

create function public.send_friend_request(p_code text) returns text
language plpgsql security definer set search_path = '' as $$
-- Returns 'sent', 'friends' (they had already asked you) or 'invalid_code'. A bad code is a return
-- value, not an error, so the rate-limit record is committed and guessing codes stays throttled.
declare u uuid := public._uid(); target public.profiles;
begin
  perform public._rate('friend_request', 20, interval '1 hour');
  select * into target from public.profiles where friend_code = upper(btrim(p_code));
  -- Missing code, closed requests and blocks all look the same, so codes cannot be probed.
  if not found or not target.accept_requests or public._blocked_either(u, target.id) then
    return 'invalid_code';
  end if;
  if target.id = u then raise exception 'bodh: That is your own code.'; end if;
  if public._are_friends(u, target.id) then raise exception 'bodh: You are already friends.'; end if;
  if exists (select 1 from public.friend_requests where from_id = target.id and to_id = u) then
    perform public._befriend(u, target.id);
    return 'friends';
  end if;
  insert into public.friend_requests (from_id, to_id) values (u, target.id) on conflict do nothing;
  return 'sent';
end $$;

create function public.list_friend_requests() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'id', r.id, 'other_id', o.id, 'other_name', o.display_name,
           'incoming', r.to_id = public._uid(), 'created_at', r.created_at) order by r.created_at desc), '[]'::jsonb)
    from public.friend_requests r
    join public.profiles o on o.id = case when r.to_id = public._uid() then r.from_id else r.to_id end
   where (r.to_id = public._uid() or r.from_id = public._uid())
     and not public._blocked_either(r.from_id, r.to_id);
$$;

create function public.respond_friend_request(p_request uuid, p_accept boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._uid(); r public.friend_requests;
begin
  select * into r from public.friend_requests where id = p_request and to_id = u;
  if not found then raise exception 'bodh: That request is no longer available.'; end if;
  if p_accept and not public._blocked_either(u, r.from_id) then
    perform public._befriend(u, r.from_id);
  else
    delete from public.friend_requests where id = r.id;
  end if;
end $$;

create function public.remove_friend(p_friend uuid) returns void
language sql security definer set search_path = '' as $$
  delete from public.friendships where user_a = least(public._uid(), p_friend) and user_b = greatest(public._uid(), p_friend);
$$;

create function public.block_user(p_user uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._uid();
begin
  if p_user = u then return; end if;
  insert into public.blocks (blocker, blocked) values (u, p_user) on conflict do nothing;
  delete from public.friendships where user_a = least(u, p_user) and user_b = greatest(u, p_user);
  delete from public.friend_requests where (from_id = u and to_id = p_user) or (from_id = p_user and to_id = u);
  delete from public.reactions where (reactor = u and owner = p_user) or (reactor = p_user and owner = u);
end $$;

create function public.report_user(p_user uuid, p_reason text, p_details text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._uid();
begin
  perform public._rate('report', 10, interval '1 day');
  if not (public._are_friends(u, p_user) or exists (select 1 from public.friend_requests
          where (from_id = p_user and to_id = u) or (from_id = u and to_id = p_user))) then
    raise exception 'bodh: You can only report people you are connected with.';
  end if;
  insert into public.reports (reporter, reported, reported_name, reason, details)
  select u, p_user, p.display_name, p_reason, left(p_details, 500) from public.profiles p where p.id = p_user;
end $$;

-- ---------------------------------------------------------------- invites

create function public.create_invite() returns text
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._uid(); token text;
begin
  perform public._rate('invite', 20, interval '1 day');
  if not exists (select 1 from public.profiles where id = u) then raise exception 'bodh: Profile not found.'; end if;
  token := translate(encode(extensions.gen_random_bytes(18), 'base64'), '+/', '-_');
  insert into public.invites (inviter, token_hash, expires_at)
  values (u, extensions.digest(token, 'sha256'), now() + interval '7 days');
  return token;  -- only the hash is stored
end $$;

create function public.accept_invite(p_token text) returns text
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._uid(); inv public.invites; inviter_name text;
begin
  perform public._rate('accept_invite', 20, interval '1 hour');
  select * into inv from public.invites
   where token_hash = extensions.digest(coalesce(p_token, ''), 'sha256') for update;
  if not found or inv.used_at is not null or inv.expires_at < now() then
    raise exception 'bodh: This invite link has expired or was already used.';
  end if;
  if inv.inviter = u then raise exception 'bodh: This is your own invite link.'; end if;
  if public._blocked_either(u, inv.inviter) then raise exception 'bodh: This invite link has expired or was already used.'; end if;
  update public.invites set used_by = u, used_at = now() where id = inv.id;
  perform public._befriend(u, inv.inviter);
  select display_name into inviter_name from public.profiles where id = inv.inviter;
  return inviter_name;
end $$;

-- ---------------------------------------------------------------- days, feed, reactions

create function public.record_day(p_day_key text, p_quote_id text, p_reveal text, p_time_zone text,
                                  p_content_version text, p_assigned_at timestamptz, p_revealed_at timestamptz default null)
returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._uid();
begin
  perform public._rate('record_day', 200, interval '1 hour');
  -- An assignment is immutable once recorded; only the first reveal time is kept.
  insert into public.user_days (user_id, day_key, quote_id, reveal, time_zone, content_version, assigned_at, revealed_at)
  values (u, p_day_key, p_quote_id, p_reveal, p_time_zone, p_content_version, p_assigned_at, p_revealed_at)
  on conflict (user_id, day_key) do update
     set revealed_at = coalesce(public.user_days.revealed_at, excluded.revealed_at);
end $$;

create function public.friend_feed() returns jsonb
language sql stable security definer set search_path = '' as $$
  with me as (select public._uid() as id),
  friends as (
    select case when f.user_a = me.id then f.user_b else f.user_a end as fid
      from public.friendships f, me where me.id in (f.user_a, f.user_b)
  ),
  latest as (
    select distinct on (d.user_id) d.*
      from public.user_days d join friends on friends.fid = d.user_id
     where d.day_key >= to_char((now() at time zone 'utc')::date - 1, 'YYYY-MM-DD')
     order by d.user_id, d.day_key desc
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'friend_id', p.id,
    'display_name', p.display_name,
    'day_key', case when p.share_daily_verse or p.share_activity then l.day_key end,
    -- The verse and reveal are only shown once the friend has revealed it, and only if they share.
    'quote_id', case when p.share_daily_verse and l.revealed_at is not null then l.quote_id end,
    'reveal', case when p.share_daily_verse and l.revealed_at is not null then l.reveal end,
    'revealed_at', case when p.share_daily_verse or p.share_activity then l.revealed_at end,
    'reactions', case when p.share_daily_verse or p.share_activity then (
        select jsonb_object_agg(emoji, n) from (
          select r.emoji, count(*) n from public.reactions r
           where r.owner = p.id and r.day_key = l.day_key group by r.emoji) x) end,
    'my_reaction', (select r.emoji from public.reactions r, me
                     where r.owner = p.id and r.day_key = l.day_key and r.reactor = me.id)
  ) order by p.display_name), '[]'::jsonb)
  from friends join public.profiles p on p.id = friends.fid
  left join latest l on l.user_id = p.id;
$$;

create function public.set_reaction(p_friend uuid, p_day_key text, p_emoji text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._uid(); fp public.profiles;
begin
  perform public._rate('reaction', 120, interval '1 hour');
  if not public._are_friends(u, p_friend) then raise exception 'bodh: You can only react to friends.'; end if;
  select * into fp from public.profiles where id = p_friend;
  if not (fp.share_daily_verse or fp.share_activity)
     or not exists (select 1 from public.user_days where user_id = p_friend and day_key = p_day_key and revealed_at is not null) then
    raise exception 'bodh: There is nothing to react to yet.';
  end if;
  if p_emoji is null then
    delete from public.reactions where reactor = u and owner = p_friend and day_key = p_day_key;
  else
    insert into public.reactions (reactor, owner, day_key, emoji) values (u, p_friend, p_day_key, p_emoji)
    on conflict (reactor, owner, day_key) do update set emoji = excluded.emoji, created_at = now();
  end if;
end $$;

-- ---------------------------------------------------------------- sync

create function public.set_favorite(p_quote_id text, p_on boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._uid();
begin
  perform public._rate('favorite', 300, interval '1 hour');
  if p_on then
    insert into public.favorites (user_id, quote_id) values (u, p_quote_id) on conflict do nothing;
  else
    delete from public.favorites where user_id = u and quote_id = p_quote_id;
  end if;
end $$;

create function public.set_seed(p_seed text) returns void
language sql security definer set search_path = '' as $$
  update public.profiles set seed = p_seed where id = public._uid() and seed is null;
$$;

create function public.my_sync() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'seed', (select seed from public.profiles where id = public._uid()),
    'days', coalesce((select jsonb_agg(jsonb_build_object('day_key', day_key, 'quote_id', quote_id, 'reveal', reveal,
               'time_zone', time_zone, 'content_version', content_version, 'assigned_at', assigned_at,
               'revealed_at', revealed_at) order by day_key)
             from public.user_days where user_id = public._uid()), '[]'::jsonb),
    'favorites', coalesce((select jsonb_agg(jsonb_build_object('quote_id', quote_id, 'created_at', created_at))
             from public.favorites where user_id = public._uid()), '[]'::jsonb));
$$;

-- ---------------------------------------------------------------- account deletion

create function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
declare u uuid := public._uid();
begin
  delete from public.rate_events where user_id = u;
  -- Cascades remove the profile, days, favourites, friendships, requests, blocks, reactions and invites.
  -- Reports keep only the reported name and reason, with the reporter link cleared.
  delete from auth.users where id = u;
end $$;

-- ---------------------------------------------------------------- keep-alive (anon, returns nothing personal)

create function public.keepalive() returns integer
language sql stable security definer set search_path = '' as $$
  select count(*)::int from public.quotes;
$$;

-- ---------------------------------------------------------------- grants

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function
  public.ensure_profile(text), public.update_profile(text, boolean, boolean, boolean),
  public.send_friend_request(text), public.list_friend_requests(), public.respond_friend_request(uuid, boolean),
  public.remove_friend(uuid), public.block_user(uuid), public.report_user(uuid, text, text),
  public.create_invite(), public.accept_invite(text),
  public.record_day(text, text, text, text, text, timestamptz, timestamptz),
  public.friend_feed(), public.set_reaction(uuid, text, text),
  public.set_favorite(text, boolean), public.set_seed(text), public.my_sync(),
  public.delete_my_account()
to authenticated;
grant execute on function public.keepalive() to anon, authenticated;

-- New functions created later should not be callable by default.
alter default privileges in schema public revoke execute on functions from public, anon, authenticated;
