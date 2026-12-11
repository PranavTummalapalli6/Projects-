-- Social features: Sign in with Apple accounts (anonymous data merged in), friends, games with scores,
-- results-based ratings, weekly play time, and a per-court board protected by heavy text validation.
-- Social actions require a real (non-anonymous) account. All writes go through validated RPCs.
set search_path = public, extensions;

-- ───────────────────────────── Profiles ─────────────────────────────

alter table public.profiles
  add column if not exists display_name text check (char_length(display_name) between 2 and 30),
  add column if not exists friend_code text unique,
  add column if not exists discoverable boolean not null default true,
  add column if not exists share_hours boolean not null default true,
  add column if not exists rating numeric,
  add column if not exists rated_games int not null default 0;

create or replace function private.is_anonymous() returns boolean
language sql stable as $$
  select coalesce((nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'is_anonymous')::boolean, false)
$$;

create or replace function private.require_account() returns uuid
language plpgsql stable set search_path = public, extensions, pg_temp as $$
declare v uuid := private.require_user();
begin
  if private.is_anonymous() then
    raise exception 'sign in with Apple to use social features' using errcode = '28000', hint = 'sign_in_required';
  end if;
  return v;
end $$;

create or replace function private.new_friend_code() returns text
language plpgsql volatile set search_path = public, extensions, pg_temp as $$
declare c text; alphabet text := '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';
begin
  loop
    c := '';
    for i in 1..8 loop c := c || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1); end loop;
    exit when not exists (select 1 from public.profiles where friend_code = c);
  end loop;
  return c;
end $$;

create or replace function private.band_rating(p_band text) returns numeric
language sql immutable as $$
  select case p_band when 'beginner' then 800 when '2.0-2.5' then 900 when '2.5-3.0' then 1000 when '3.0-3.5' then 1100
                     when '3.5-4.0' then 1200 when '4.0-4.5' then 1300 when '4.5+' then 1400 else 1000 end
$$;

create or replace function private.ensure_profile(p_uid uuid) returns public.profiles
language plpgsql volatile set search_path = public, extensions, pg_temp as $$
declare r public.profiles;
begin
  insert into public.profiles (id, friend_code) values (p_uid, private.new_friend_code()) on conflict (id) do nothing;
  update public.profiles set friend_code = private.new_friend_code() where id = p_uid and friend_code is null;
  select * into r from public.profiles where id = p_uid;
  return r;
end $$;

-- ───────────────────────────── Text validation ─────────────────────────────
-- Heavy automatic validation instead of manual moderation: profanity is masked with asterisks; slurs and
-- derogatory terms block the message and mute the sender from posting for an hour. Matching normalizes
-- case, leetspeak (0→o, 1/!→i, 3→e, 4/@→a, 5/$→s, 7→t, 8→b), repeated letters and spaced-out letters.

create table if not exists private.blocked_terms (
  term text primary key,                   -- leet-normalized, letters only, repeats kept (e.g. 'asshole')
  severity text not null check (severity in ('mask', 'block')),
  collapse_ok boolean not null default true,       -- also match with all repeated letters collapsed
  substring_match boolean not null default false   -- also match inside longer words (long, unambiguous terms)
);

-- Leetspeak → letters, lowercase, letters only. Variants: as typed / runs of 3+ shortened to 2 / fully collapsed.
create or replace function private.norm_raw(p text) returns text language sql immutable as $$
  select regexp_replace(translate(lower(coalesce(p, '')), '01!3@4$57|8', 'oiieaasstib'), '[^a-z]', '', 'g') $$;
create or replace function private.norm_two(p text) returns text language sql immutable as $$
  select regexp_replace(private.norm_raw(p), '(.)\1\1+', '\1\1', 'g') $$;
create or replace function private.norm_one(p text) returns text language sql immutable as $$
  select regexp_replace(private.norm_raw(p), '(.)\1+', '\1', 'g') $$;

create or replace function private.term_hit(p_piece text, p_severity text, p_whole boolean) returns boolean
language sql stable set search_path = public, extensions, pg_temp as $$
  select exists (
    select 1 from private.blocked_terms t
    where t.severity = p_severity and (
      (p_whole and (t.term = private.norm_raw(p_piece) or t.term = private.norm_two(p_piece)
                    or (t.collapse_ok and private.norm_one(t.term) = private.norm_one(p_piece))))
      or (t.substring_match and (position(t.term in private.norm_raw(p_piece)) > 0
                                 or position(t.term in private.norm_two(p_piece)) > 0
                                 or (t.collapse_ok and position(private.norm_one(t.term) in private.norm_one(p_piece)) > 0)))))
$$;

create or replace function private.moderate_text(p_text text) returns jsonb
language plpgsql stable set search_path = public, extensions, pg_temp as $$
declare
  words text[] := regexp_split_to_array(trim(coalesce(p_text, '')), '\s+');
  out_words text[] := '{}';
  w text; masked boolean := false; run text := '';
begin
  -- 1. Block: any word, any run of spaced-out single letters ("s l u r", "s.l.u.r" is one word), or the whole
  --    text squeezed together for long unambiguous terms.
  foreach w in array words loop
    if private.term_hit(w, 'block', true) then return jsonb_build_object('action', 'blocked', 'text', null); end if;
    if char_length(private.norm_raw(w)) = 1 then
      run := run || private.norm_raw(w);
    else
      if char_length(run) >= 3 and private.term_hit(run, 'block', true) then
        return jsonb_build_object('action', 'blocked', 'text', null);
      end if;
      run := '';
    end if;
  end loop;
  if char_length(run) >= 3 and private.term_hit(run, 'block', true) then
    return jsonb_build_object('action', 'blocked', 'text', null);
  end if;
  if private.term_hit(array_to_string(words, ''), 'block', false) then
    return jsonb_build_object('action', 'blocked', 'text', null);
  end if;

  -- 2. Mask profanity word by word; everything else stays exactly as typed.
  foreach w in array words loop
    if private.norm_raw(w) <> '' and private.term_hit(w, 'mask', true) then
      out_words := out_words || regexp_replace(w, '[^[:space:][:punct:]]', '*', 'g');
      masked := true;
    else
      out_words := out_words || w;
    end if;
  end loop;
  return jsonb_build_object('action', case when masked then 'masked' else 'ok' end, 'text', array_to_string(out_words, ' '));
end $$;

-- ───────────────────────────── Friends & blocks ─────────────────────────────

create table if not exists public.friendships (
  id uuid primary key default gen_random_uuid(),
  requester uuid not null references auth.users (id) on delete cascade,
  addressee uuid not null references auth.users (id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted')),
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  check (requester <> addressee)
);
create unique index if not exists friendships_pair on public.friendships (least(requester, addressee), greatest(requester, addressee));

create table if not exists public.user_blocks (
  blocker uuid not null references auth.users (id) on delete cascade,
  blocked uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker, blocked)
);

create or replace function private.are_friends(a uuid, b uuid) returns boolean
language sql stable set search_path = public, extensions, pg_temp as $$
  select exists (select 1 from public.friendships where status = 'accepted'
                 and least(requester, addressee) = least(a, b) and greatest(requester, addressee) = greatest(a, b))
$$;

create or replace function private.is_blocked_between(a uuid, b uuid) returns boolean
language sql stable set search_path = public, extensions, pg_temp as $$
  select exists (select 1 from public.user_blocks where (blocker = a and blocked = b) or (blocker = b and blocked = a))
$$;

-- ───────────────────────────── Games & ratings ─────────────────────────────

create table if not exists public.games (
  id uuid primary key default gen_random_uuid(),
  facility_id uuid references public.facilities (id) on delete set null,
  created_by uuid references auth.users (id) on delete set null,
  format text not null check (format in ('singles', 'doubles')),
  is_challenge boolean not null default false,
  started_at timestamptz not null default now(),
  ended_at timestamptz,
  score_a int check (score_a between 0 and 99),
  score_b int check (score_b between 0 and 99),
  winner text check (winner in ('a', 'b')),
  status text not null default 'in_progress' check (status in ('in_progress', 'pending', 'confirmed', 'disputed')),
  rated boolean not null default false,
  created_at timestamptz not null default now(),
  check (ended_at is null or ended_at > started_at)
);
create index if not exists games_facility on public.games (facility_id, started_at desc);

create table if not exists public.game_players (
  game_id uuid not null references public.games (id) on delete cascade,
  slot int not null check (slot between 0 and 3),
  team text not null check (team in ('a', 'b')),
  user_id uuid references auth.users (id) on delete set null,
  guest_name text check (char_length(guest_name) between 1 and 30),
  confirmed boolean not null default false,
  rating_before numeric,
  rating_after numeric,
  primary key (game_id, slot),
  check ((user_id is null) <> (guest_name is null))
);
create index if not exists game_players_user on public.game_players (user_id);

-- Elo-style update from confirmed results. Teams use the average of registered members; guests count as the
-- registered teammates' average (or 1000). K = 48 for a player's first 10 rated games, then 32.
create or replace function private.apply_ratings(p_game_id uuid) returns void
language plpgsql volatile set search_path = public, extensions, pg_temp as $$
declare
  g public.games; ra numeric; rb numeric; ea numeric; sa numeric; p record; k numeric; cur numeric;
begin
  select * into g from public.games where id = p_game_id for update;
  if not found or g.rated or g.status <> 'confirmed' or g.winner is null then return; end if;
  -- Needs at least one registered player on each side to mean anything.
  if (select count(distinct team) from public.game_players where game_id = g.id and user_id is not null) < 2 then return; end if;

  select avg(coalesce(pr.rating, private.band_rating(pr.skill_band), 1000)) into ra
  from public.game_players gp left join public.profiles pr on pr.id = gp.user_id
  where gp.game_id = g.id and gp.team = 'a' and gp.user_id is not null;
  select avg(coalesce(pr.rating, private.band_rating(pr.skill_band), 1000)) into rb
  from public.game_players gp left join public.profiles pr on pr.id = gp.user_id
  where gp.game_id = g.id and gp.team = 'b' and gp.user_id is not null;
  ea := 1 / (1 + power(10, (rb - ra) / 400));
  sa := case when g.winner = 'a' then 1 else 0 end;

  for p in select gp.slot, gp.team, gp.user_id, pr.rating, pr.skill_band, pr.rated_games
           from public.game_players gp join public.profiles pr on pr.id = gp.user_id
           where gp.game_id = g.id loop
    cur := coalesce(p.rating, private.band_rating(p.skill_band));
    k := case when coalesce(p.rated_games, 0) < 10 then 48 else 32 end;
    update public.game_players set rating_before = cur,
      rating_after = round(cur + k * (case when p.team = 'a' then sa - ea else (1 - sa) - (1 - ea) end), 1)
    where game_id = g.id and slot = p.slot;
    update public.profiles set rating = (select rating_after from public.game_players where game_id = g.id and slot = p.slot),
      rated_games = rated_games + 1
    where id = p.user_id;
  end loop;
  update public.games set rated = true where id = g.id;
end $$;

create or replace function private.maybe_confirm_game(p_game_id uuid) returns void
language plpgsql volatile set search_path = public, extensions, pg_temp as $$
begin
  update public.games g set status = 'confirmed'
  where g.id = p_game_id and g.status = 'pending'
    and not exists (select 1 from public.game_players gp where gp.game_id = g.id and gp.user_id is not null and not gp.confirmed);
  perform private.apply_ratings(p_game_id);
end $$;

-- ───────────────────────────── Court board ─────────────────────────────

create table if not exists public.court_posts (
  id uuid primary key default gen_random_uuid(),
  facility_id uuid not null references public.facilities (id) on delete cascade,
  user_id uuid references auth.users (id) on delete cascade,
  body text not null check (char_length(body) between 1 and 280),
  hidden boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists court_posts_facility on public.court_posts (facility_id, created_at desc);

create table if not exists public.post_reports (
  post_id uuid not null references public.court_posts (id) on delete cascade,
  reporter uuid not null references auth.users (id) on delete cascade,
  reason text check (char_length(reason) <= 200),
  created_at timestamptz not null default now(),
  primary key (post_id, reporter)
);

create table if not exists public.chat_mutes (
  user_id uuid primary key references auth.users (id) on delete cascade,
  muted_until timestamptz not null,
  strikes int not null default 1
);

-- ───────────────────────────── Account merge & deletion ─────────────────────────────

create table if not exists private.merge_tickets (
  ticket text primary key,
  anon_user uuid not null,
  expires_at timestamptz not null
);

do $$
declare t text;
begin
  foreach t in array array['friendships', 'user_blocks', 'games', 'game_players', 'court_posts', 'post_reports', 'chat_mutes'] loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;
revoke insert, update, delete on public.friendships, public.user_blocks, public.games, public.game_players,
  public.court_posts, public.post_reports, public.chat_mutes from anon, authenticated;

-- ───────────────────────────── RPCs: profile ─────────────────────────────

create or replace function public.my_profile() returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_user(); r public.profiles;
begin
  r := private.ensure_profile(v_uid);
  return jsonb_build_object('display_name', r.display_name, 'friend_code', r.friend_code, 'rating', r.rating,
    'rated_games', r.rated_games, 'skill_band', r.skill_band, 'discoverable', r.discoverable, 'share_hours', r.share_hours,
    'is_anonymous', private.is_anonymous(),
    'muted_until', (select muted_until from public.chat_mutes where user_id = v_uid and muted_until > now()));
end $$;

create or replace function public.update_social_profile(
  p_display_name text default null, p_discoverable boolean default null, p_share_hours boolean default null
) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account(); m jsonb; v_name text := nullif(trim(coalesce(p_display_name, '')), '');
begin
  perform private.ensure_profile(v_uid);
  if v_name is not null then
    if char_length(v_name) < 2 or char_length(v_name) > 30 then
      return jsonb_build_object('ok', false, 'reason', 'name_length');
    end if;
    m := private.moderate_text(v_name);
    if m ->> 'action' <> 'ok' then return jsonb_build_object('ok', false, 'reason', 'name_not_allowed'); end if;
  end if;
  update public.profiles set display_name = coalesce(v_name, display_name),
    discoverable = coalesce(p_discoverable, discoverable), share_hours = coalesce(p_share_hours, share_hours)
  where id = v_uid;
  return jsonb_build_object('ok', true);
end $$;

-- Called with the ANONYMOUS session before Sign in with Apple; redeemed by the new account afterwards.
create or replace function public.create_merge_ticket() returns text
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_user(); t text := replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', '');
begin
  if not private.is_anonymous() then return null; end if;
  delete from private.merge_tickets where expires_at < now();
  insert into private.merge_tickets values (t, v_uid, now() + interval '15 minutes');
  return t;
end $$;

create or replace function public.redeem_merge_ticket(p_ticket text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account(); v_old uuid;
begin
  delete from private.merge_tickets where ticket = p_ticket and expires_at > now() returning anon_user into v_old;
  if v_old is null or v_old = v_uid then return jsonb_build_object('merged', false); end if;
  update public.occupancy_reports set user_id = v_uid where user_id = v_old;
  update public.paddle_stack_reports set user_id = v_uid where user_id = v_old;
  update public.surface_reports set user_id = v_uid where user_id = v_old;
  update public.skill_observations set user_id = v_uid where user_id = v_old;
  update public.play_culture_observations set user_id = v_uid where user_id = v_old;
  update public.visits set user_id = v_uid where user_id = v_old;
  update public.presence_events set user_id = v_uid where user_id = v_old;
  update public.facility_issue_reports set user_id = v_uid where user_id = v_old;
  update public.facility_submissions set submitted_by = v_uid where submitted_by = v_old;
  update public.facility_photos set uploaded_by = v_uid where uploaded_by = v_old;
  update public.facilities set created_by = v_uid where created_by = v_old;
  update public.facility_edit_suggestions set user_id = v_uid where user_id = v_old;
  update public.facility_edit_suggestions set supporters = array_replace(supporters, v_old, v_uid) where v_old = any(supporters);
  update public.facility_confirmations c set user_id = v_uid where user_id = v_old
    and not exists (select 1 from public.facility_confirmations d where d.facility_id = c.facility_id and d.user_id = v_uid and d.kind = c.kind);
  -- Keep the longer contributor entitlement and the anonymous profile's preferences if the account has none.
  insert into public.contributor_status (user_id, insights_until, qualifying_contributions, last_contribution_at)
    select v_uid, insights_until, qualifying_contributions, last_contribution_at from public.contributor_status where user_id = v_old
  on conflict (user_id) do update set insights_until = greatest(public.contributor_status.insights_until, excluded.insights_until),
    qualifying_contributions = public.contributor_status.qualifying_contributions + excluded.qualifying_contributions;
  insert into public.profiles (id, skill_band, cost_preference, prefers_competitive, wants_beginner_friendly, passive_visits_enabled,
                               rating_status, share_checkins)
    select v_uid, skill_band, cost_preference, prefers_competitive, wants_beginner_friendly, passive_visits_enabled,
           rating_status, share_checkins from public.profiles where id = v_old
  on conflict (id) do nothing;
  perform private.ensure_profile(v_uid);
  return jsonb_build_object('merged', true);
end $$;

-- Deletes the caller's account. Contributed observations stay (already anonymous: user links are removed by
-- cascade/set-null); profile, friends, games membership, posts and blocks are deleted.
create or replace function public.delete_my_account() returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_user();
begin
  delete from auth.users where id = v_uid;
  return jsonb_build_object('deleted', true);
end $$;

-- ───────────────────────────── RPCs: friends ─────────────────────────────

create or replace function public.send_friend_request(p_friend_code text default null, p_user_id uuid default null) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account(); v_target uuid; f public.friendships;
begin
  perform private.ensure_profile(v_uid);
  if p_friend_code is not null then
    select id into v_target from public.profiles where friend_code = upper(trim(p_friend_code));
  else
    select id into v_target from public.profiles where id = p_user_id and display_name is not null;
  end if;
  if v_target is null then return jsonb_build_object('status', 'not_found'); end if;
  if v_target = v_uid then return jsonb_build_object('status', 'self'); end if;
  if private.is_blocked_between(v_uid, v_target) then return jsonb_build_object('status', 'not_found'); end if;
  if (select count(*) from public.friendships where requester = v_uid and created_at > now() - interval '1 day') >= 50 then
    return jsonb_build_object('status', 'rate_limited');
  end if;
  select * into f from public.friendships
  where least(requester, addressee) = least(v_uid, v_target) and greatest(requester, addressee) = greatest(v_uid, v_target);
  if found then
    if f.status = 'accepted' then return jsonb_build_object('status', 'already_friends'); end if;
    if f.addressee = v_uid then  -- they already asked us: accept
      update public.friendships set status = 'accepted', responded_at = now() where id = f.id;
      return jsonb_build_object('status', 'accepted');
    end if;
    return jsonb_build_object('status', 'pending');
  end if;
  insert into public.friendships (requester, addressee) values (v_uid, v_target);
  return jsonb_build_object('status', 'sent');
end $$;

create or replace function public.respond_friend_request(p_request_id uuid, p_accept boolean) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account();
begin
  if p_accept then
    update public.friendships set status = 'accepted', responded_at = now()
    where id = p_request_id and addressee = v_uid and status = 'pending';
  else
    delete from public.friendships where id = p_request_id and addressee = v_uid and status = 'pending';
  end if;
  return jsonb_build_object('ok', found);
end $$;

create or replace function public.remove_friend(p_user_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account();
begin
  delete from public.friendships
  where least(requester, addressee) = least(v_uid, p_user_id) and greatest(requester, addressee) = greatest(v_uid, p_user_id);
  return jsonb_build_object('ok', found);
end $$;

create or replace function public.block_user(p_user_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account();
begin
  if p_user_id = v_uid then return jsonb_build_object('ok', false); end if;
  insert into public.user_blocks (blocker, blocked) values (v_uid, p_user_id) on conflict do nothing;
  delete from public.friendships
  where least(requester, addressee) = least(v_uid, p_user_id) and greatest(requester, addressee) = greatest(v_uid, p_user_id);
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.unblock_user(p_user_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account();
begin
  delete from public.user_blocks where blocker = v_uid and blocked = p_user_id;
  return jsonb_build_object('ok', true);
end $$;

-- Minutes at courts this week (Monday start, UTC) from check-in visits plus logged game time not inside a visit.
create or replace function private.weekly_minutes(p_uid uuid) returns int
language sql stable set search_path = public, extensions, pg_temp as $$
  select coalesce(round(greatest(
    (select coalesce(sum(extract(epoch from (departure_at - arrival_at))), 0) / 60 from public.visits
       where user_id = p_uid and departure_at is not null and arrival_at >= date_trunc('week', now())),
    (select coalesce(sum(extract(epoch from (g.ended_at - g.started_at))), 0) / 60 from public.games g
       join public.game_players gp on gp.game_id = g.id
       where gp.user_id = p_uid and g.ended_at is not null and g.started_at >= date_trunc('week', now())))), 0)::int
$$;

create or replace function public.list_friends() returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account();
begin
  return jsonb_build_object(
    'friends', coalesce((select jsonb_agg(jsonb_build_object(
        'user_id', p.id, 'display_name', coalesce(p.display_name, 'Player'), 'rating', p.rating, 'skill_band', p.skill_band,
        'weekly_minutes', case when p.share_hours then private.weekly_minutes(p.id) end,
        'games_this_week', case when p.share_hours then (select count(*) from public.game_players gp join public.games g on g.id = gp.game_id
                                where gp.user_id = p.id and g.started_at >= date_trunc('week', now())) end)
        order by p.display_name)
      from public.friendships f join public.profiles p on p.id = case when f.requester = v_uid then f.addressee else f.requester end
      where f.status = 'accepted' and v_uid in (f.requester, f.addressee)), '[]'::jsonb),
    'incoming', coalesce((select jsonb_agg(jsonb_build_object('request_id', f.id, 'user_id', p.id,
        'display_name', coalesce(p.display_name, 'Player')) order by f.created_at desc)
      from public.friendships f join public.profiles p on p.id = f.requester
      where f.addressee = v_uid and f.status = 'pending'), '[]'::jsonb),
    'outgoing', coalesce((select jsonb_agg(jsonb_build_object('request_id', f.id, 'user_id', p.id,
        'display_name', coalesce(p.display_name, 'Player')) order by f.created_at desc)
      from public.friendships f join public.profiles p on p.id = f.addressee
      where f.requester = v_uid and f.status = 'pending'), '[]'::jsonb),
    'my_weekly_minutes', private.weekly_minutes(v_uid));
end $$;

-- People who can be auto-filled into a new game at this court: friends first, then discoverable players who
-- checked in here in the last 45 minutes, plus any ids seen nearby over Bluetooth (p_nearby_ids).
create or replace function public.court_players(p_facility_id uuid, p_nearby_ids uuid[] default '{}') returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account();
begin
  return coalesce((
    select jsonb_agg(x order by (x ->> 'rank')::int, (x ->> 'last_seen_minutes')::numeric nulls last)
    from (
      select jsonb_build_object(
        'user_id', p.id, 'display_name', p.display_name,
        'is_friend', private.are_friends(v_uid, p.id),
        'nearby', p.id = any(coalesce(p_nearby_ids, '{}')),
        'last_seen_minutes', round(extract(epoch from now() - max(pe.at)) / 60),
        'rank', case when p.id = any(coalesce(p_nearby_ids, '{}')) and private.are_friends(v_uid, p.id) then 0
                     when p.id = any(coalesce(p_nearby_ids, '{}')) then 1
                     when private.are_friends(v_uid, p.id) then 2 else 3 end) as x
      from public.profiles p
      left join public.presence_events pe on pe.user_id = p.id and pe.facility_id = p_facility_id and pe.at > now() - interval '45 minutes'
      where p.id <> v_uid and p.display_name is not null
        and not private.is_blocked_between(v_uid, p.id)
        and (p.id = any(coalesce(p_nearby_ids, '{}'))
             or (pe.id is not null and (p.discoverable or private.are_friends(v_uid, p.id))))
      group by p.id, p.display_name
      limit 30) s), '[]'::jsonb);
end $$;

-- ───────────────────────────── RPCs: games ─────────────────────────────

create or replace function public.create_game(
  p_facility_id uuid, p_format text, p_players jsonb, p_is_challenge boolean default false, p_started_at timestamptz default null
) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare
  v_uid uuid := private.require_account(); v_id uuid; p jsonb; n int; v_user uuid; v_guest text; v_slot int := 0; m jsonb;
begin
  if p_format not in ('singles', 'doubles') or jsonb_typeof(p_players) <> 'array' then
    raise exception 'invalid game' using errcode = '22023';
  end if;
  n := jsonb_array_length(p_players);
  if n <> (case p_format when 'singles' then 2 else 4 end) then raise exception 'wrong number of players' using errcode = '22023'; end if;
  if (select count(*) from public.games where created_by = v_uid and created_at > now() - interval '1 day') >= 40 then
    return jsonb_build_object('status', 'rate_limited');
  end if;
  insert into public.games (facility_id, created_by, format, is_challenge, started_at)
  values (p_facility_id, v_uid, p_format, coalesce(p_is_challenge, false), coalesce(least(p_started_at, now()), now()))
  returning id into v_id;
  for p in select * from jsonb_array_elements(p_players) loop
    v_user := nullif(p ->> 'user_id', '')::uuid;
    v_guest := nullif(trim(coalesce(p ->> 'guest_name', '')), '');
    if v_user is null and v_guest is null then v_guest := 'Guest ' || (v_slot + 1); end if;
    if v_guest is not null then
      m := private.moderate_text(v_guest);
      if m ->> 'action' = 'blocked' then v_guest := 'Guest ' || (v_slot + 1); else v_guest := left(m ->> 'text', 30); end if;
    end if;
    if v_user is not null and private.is_blocked_between(v_uid, v_user) then v_user := null; v_guest := 'Guest ' || (v_slot + 1); end if;
    insert into public.game_players (game_id, slot, team, user_id, guest_name, confirmed)
    values (v_id, v_slot, case when p_format = 'singles' then (case when v_slot = 0 then 'a' else 'b' end)
                               else (case when v_slot < 2 then 'a' else 'b' end) end,
            v_user, case when v_user is null then v_guest end, coalesce(v_user = v_uid, false));
    v_slot := v_slot + 1;
  end loop;
  if not exists (select 1 from public.game_players where game_id = v_id and user_id = v_uid) then
    raise exception 'you must be one of the players' using errcode = '22023';
  end if;
  return jsonb_build_object('status', 'created', 'game_id', v_id);
end $$;

create or replace function public.finish_game(p_game_id uuid, p_score_a int, p_score_b int, p_ended_at timestamptz default null) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account(); g public.games; v_status text;
begin
  select * into g from public.games where id = p_game_id and created_by = v_uid for update;
  if not found then return jsonb_build_object('status', 'not_found'); end if;
  if p_score_a is null or p_score_b is null or p_score_a = p_score_b or least(p_score_a, p_score_b) < 0 or greatest(p_score_a, p_score_b) > 99 then
    raise exception 'invalid score' using errcode = '22023';
  end if;
  v_status := case when exists (select 1 from public.game_players where game_id = g.id and user_id is not null and user_id <> v_uid)
                   then 'pending' else 'confirmed' end;
  update public.games set score_a = p_score_a, score_b = p_score_b, winner = case when p_score_a > p_score_b then 'a' else 'b' end,
    ended_at = greatest(coalesce(least(p_ended_at, now()), now()), started_at + interval '1 minute'), status = v_status
  where id = g.id;
  if v_status = 'confirmed' then perform private.apply_ratings(g.id); end if;
  return jsonb_build_object('status', v_status);
end $$;

create or replace function public.confirm_game(p_game_id uuid, p_agree boolean) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account();
begin
  if not exists (select 1 from public.game_players gp join public.games g on g.id = gp.game_id
                 where gp.game_id = p_game_id and gp.user_id = v_uid and g.status = 'pending') then
    return jsonb_build_object('status', 'not_found');
  end if;
  if p_agree then
    update public.game_players set confirmed = true where game_id = p_game_id and user_id = v_uid;
    perform private.maybe_confirm_game(p_game_id);
  else
    update public.games set status = 'disputed' where id = p_game_id;
  end if;
  return jsonb_build_object('status', (select status from public.games where id = p_game_id));
end $$;

create or replace function public.my_games(p_limit int default 50) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account();
begin
  return coalesce((select jsonb_agg(x order by (x ->> 'started_at') desc) from (
    select jsonb_build_object(
      'id', g.id, 'facility_id', g.facility_id, 'facility_name', f.name, 'format', g.format, 'is_challenge', g.is_challenge,
      'started_at', g.started_at, 'ended_at', g.ended_at, 'score_a', g.score_a, 'score_b', g.score_b, 'winner', g.winner,
      'status', g.status, 'my_team', me.team, 'needs_my_confirmation', g.status = 'pending' and not me.confirmed,
      'my_rating_change', case when me.rating_after is not null then me.rating_after - me.rating_before end,
      'players', (select jsonb_agg(jsonb_build_object('slot', gp.slot, 'team', gp.team, 'user_id', gp.user_id,
                    'name', coalesce(pr.display_name, gp.guest_name, 'Player'), 'is_me', gp.user_id = v_uid) order by gp.slot)
                  from public.game_players gp left join public.profiles pr on pr.id = gp.user_id where gp.game_id = g.id)) as x
    from public.games g join public.game_players me on me.game_id = g.id and me.user_id = v_uid
    left join public.facilities f on f.id = g.facility_id
    order by g.started_at desc limit least(greatest(coalesce(p_limit, 50), 1), 200)) s), '[]'::jsonb);
end $$;

-- ───────────────────────────── RPCs: court board ─────────────────────────────

create or replace function public.post_message(p_facility_id uuid, p_body text) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account(); v_until timestamptz; m jsonb; v_id uuid; v_body text := trim(coalesce(p_body, ''));
begin
  select muted_until into v_until from public.chat_mutes where user_id = v_uid and muted_until > now();
  if v_until is not null then return jsonb_build_object('status', 'muted', 'muted_until', v_until); end if;
  if char_length(v_body) = 0 or char_length(v_body) > 280 then return jsonb_build_object('status', 'invalid_length'); end if;
  if (select display_name from public.profiles where id = v_uid) is null then return jsonb_build_object('status', 'name_required'); end if;
  if (select count(*) from public.court_posts where user_id = v_uid and created_at > now() - interval '1 minute') >= 3 then
    return jsonb_build_object('status', 'rate_limited');
  end if;
  if not exists (select 1 from public.facilities where id = p_facility_id) then return jsonb_build_object('status', 'not_found'); end if;
  m := private.moderate_text(v_body);
  if m ->> 'action' = 'blocked' then
    insert into public.chat_mutes (user_id, muted_until) values (v_uid, now() + interval '1 hour')
    on conflict (user_id) do update set muted_until = now() + interval '1 hour', strikes = public.chat_mutes.strikes + 1
    returning muted_until into v_until;
    return jsonb_build_object('status', 'blocked', 'muted_until', v_until);
  end if;
  insert into public.court_posts (facility_id, user_id, body) values (p_facility_id, v_uid, m ->> 'text') returning id into v_id;
  return jsonb_build_object('status', case when m ->> 'action' = 'masked' then 'masked' else 'posted' end,
                            'post_id', v_id, 'text', m ->> 'text');
end $$;

create or replace function public.list_posts(p_facility_id uuid, p_friends_only boolean default false, p_limit int default 50) returns jsonb
language plpgsql stable security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := auth.uid();
begin
  return coalesce((select jsonb_agg(x order by (x ->> 'created_at') desc) from (
    select jsonb_build_object('id', cp.id, 'user_id', cp.user_id, 'display_name', coalesce(p.display_name, 'Player'),
      'body', cp.body, 'created_at', cp.created_at, 'is_mine', cp.user_id = v_uid,
      'is_friend', v_uid is not null and private.are_friends(v_uid, cp.user_id)) as x
    from public.court_posts cp left join public.profiles p on p.id = cp.user_id
    where cp.facility_id = p_facility_id and not cp.hidden and cp.created_at > now() - interval '30 days'
      and (v_uid is null or not private.is_blocked_between(v_uid, cp.user_id))
      and (v_uid is null or not exists (select 1 from public.post_reports r where r.post_id = cp.id and r.reporter = v_uid))
      and (not coalesce(p_friends_only, false) or (v_uid is not null and (cp.user_id = v_uid or private.are_friends(v_uid, cp.user_id))))
    order by cp.created_at desc limit least(greatest(coalesce(p_limit, 50), 1), 100)) s), '[]'::jsonb);
end $$;

-- Two independent reports hide a post for everyone; the reporter stops seeing it immediately.
create or replace function public.report_post(p_post_id uuid, p_reason text default null) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account(); n int;
begin
  insert into public.post_reports (post_id, reporter, reason) values (p_post_id, v_uid, left(p_reason, 200)) on conflict do nothing;
  select count(*) into n from public.post_reports where post_id = p_post_id;
  if n >= 2 then update public.court_posts set hidden = true where id = p_post_id; end if;
  return jsonb_build_object('ok', true, 'hidden', n >= 2);
end $$;

create or replace function public.delete_post(p_post_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, extensions, pg_temp as $$
declare v_uid uuid := private.require_account();
begin
  delete from public.court_posts where id = p_post_id and user_id = v_uid;
  return jsonb_build_object('ok', found);
end $$;

-- ───────────────────────────── Jobs ─────────────────────────────

-- Opponents have 48 hours to dispute; unanswered results are confirmed and rated.
create or replace function private.autoconfirm_games() returns int
language plpgsql volatile set search_path = public, extensions, pg_temp as $$
declare g record; n int := 0;
begin
  for g in select id from public.games where status = 'pending' and ended_at < now() - interval '48 hours' loop
    update public.games set status = 'confirmed' where id = g.id;
    perform private.apply_ratings(g.id);
    n := n + 1;
  end loop;
  return n;
end $$;

do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('autoconfirm-games', '7 * * * *', 'select private.autoconfirm_games()');
  end if;
end $$;

-- ───────────────────────────── Grants ─────────────────────────────

revoke execute on all functions in schema private from public, anon, authenticated;
do $$
declare f text;
begin
  foreach f in array array[
    'public.my_profile()', 'public.update_social_profile(text, boolean, boolean)', 'public.create_merge_ticket()',
    'public.redeem_merge_ticket(text)', 'public.delete_my_account()', 'public.send_friend_request(text, uuid)',
    'public.respond_friend_request(uuid, boolean)', 'public.remove_friend(uuid)', 'public.block_user(uuid)',
    'public.unblock_user(uuid)', 'public.list_friends()', 'public.court_players(uuid, uuid[])',
    'public.create_game(uuid, text, jsonb, boolean, timestamptz)', 'public.finish_game(uuid, int, int, timestamptz)',
    'public.confirm_game(uuid, boolean)', 'public.my_games(int)', 'public.post_message(uuid, text)',
    'public.report_post(uuid, text)', 'public.delete_post(uuid)']
  loop
    execute format('revoke execute on function %s from public, anon', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
revoke execute on function public.list_posts(uuid, boolean, int) from public;
grant execute on function public.list_posts(uuid, boolean, int) to anon, authenticated;
