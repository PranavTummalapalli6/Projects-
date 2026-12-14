\set ON_ERROR_STOP on
-- Test helpers (owned by the superuser, callable by the test roles).
create schema t;
grant usage on schema t to anon, authenticated;
create function t.as_user(u uuid) returns void language sql as
  $$ select set_config('request.jwt.claim.sub', coalesce(u::text, ''), false) $$;
create function t.expect_error(stmt text, pattern text) returns void language plpgsql as $$
begin
  execute stmt;
  raise exception 'expected error matching % from: %', pattern, stmt;
exception when others then
  if sqlerrm not like '%' || pattern || '%' then raise exception 'wrong error for %: % (wanted %)', stmt, sqlerrm, pattern; end if;
end $$;
grant execute on all functions in schema t to anon, authenticated;

insert into auth.users values ('00000000-0000-0000-0000-00000000000a'), ('00000000-0000-0000-0000-00000000000b'),
                              ('00000000-0000-0000-0000-00000000000c');
\set A '''00000000-0000-0000-0000-00000000000a'''
\set B '''00000000-0000-0000-0000-00000000000b'''
\set C '''00000000-0000-0000-0000-00000000000c'''

set role anon;
select t.expect_error('select public.ensure_profile(''x'')', 'permission denied');
select t.expect_error('select * from public.profiles', 'permission denied');
select public.keepalive() > 0 as keepalive_ok \gset
\if :keepalive_ok
\else
  \echo 'keepalive returned 0'
  select 1/0;
\endif

set role authenticated;
select t.as_user(:A); select public.ensure_profile('Asha');
select t.as_user(:B); select public.ensure_profile('Bharat');
select t.as_user(:C); select public.ensure_profile(null);
-- Tables are closed to clients even when signed in.
select t.expect_error('select * from public.profiles', 'permission denied');
select t.expect_error('insert into public.friendships values (''00000000-0000-0000-0000-00000000000a'',''00000000-0000-0000-0000-00000000000b'')', 'permission denied');
select t.expect_error('select public._befriend(''00000000-0000-0000-0000-00000000000a'',''00000000-0000-0000-0000-00000000000c'')', 'permission denied');

-- Friend request by code, accepted.
reset role; select friend_code as a_code from public.profiles where id = :A \gset
set role authenticated;
select t.as_user(:B); select public.send_friend_request(lower(:'a_code'));
do $$ begin assert public.send_friend_request('BODH-ZZZZZZ') = 'invalid_code'; end $$;
select t.as_user(:A);
do $$ declare r jsonb := public.list_friend_requests(); begin
  assert jsonb_array_length(r) = 1 and (r->0->>'incoming')::bool and r->0->>'other_name' = 'Bharat', r::text;
  perform public.respond_friend_request((r->0->>'id')::uuid, true);
  assert jsonb_array_length(public.list_friend_requests()) = 0;
end $$;

-- B reveals; A sees activity but not the verse (sharing is off by default).
select t.as_user(:B);
select public.record_day('2026-12-12', 'BG-02-047', 'bloomingLotus', 'Asia/Kolkata', '2026.12.1', now(), null);
select t.as_user(:A);
do $$ declare f jsonb := public.friend_feed(); begin
  assert jsonb_array_length(f) = 1, f::text;
  assert f->0->>'quote_id' is null and f->0->>'revealed_at' is null, 'unrevealed day must not show: ' || f::text;
end $$;
select t.as_user(:B);
select public.record_day('2026-12-12', 'BG-02-047', 'bloomingLotus', 'Asia/Kolkata', '2026.12.1', now(), now());
-- The assignment cannot be rewritten.
select public.record_day('2026-12-12', 'BG-02-003', 'flute', 'Asia/Kolkata', '2026.12.1', now(), now());
select t.as_user(:A);
do $$ declare f jsonb := public.friend_feed(); begin
  assert f->0->>'quote_id' is null and f->0->>'reveal' is null, 'verse leaked with sharing off: ' || f::text;
  assert f->0->>'revealed_at' is not null, 'activity should show';
end $$;
select t.as_user(:B);
select public.update_profile('Bharat', true, true, true);
select t.as_user(:A);
do $$ declare f jsonb := public.friend_feed(); begin
  assert f->0->>'quote_id' = 'BG-02-047' and f->0->>'reveal' = 'bloomingLotus', 'immutable day + shared verse: ' || f::text;
end $$;
select public.set_reaction(:B, '2026-12-12', '🙏');
select t.expect_error('select public.set_reaction(''00000000-0000-0000-0000-00000000000b'', ''2026-12-12'', ''💩'')', 'check');
do $$ declare f jsonb := public.friend_feed(); begin
  assert f->0->'reactions'->>'🙏' = '1' and f->0->>'my_reaction' = '🙏', f::text;
end $$;

-- C is not a friend: cannot react, sees nothing.
select t.as_user(:C);
select t.expect_error('select public.set_reaction(''00000000-0000-0000-0000-00000000000b'', ''2026-12-12'', ''🙏'')', 'only react to friends');
do $$ begin assert jsonb_array_length(public.friend_feed()) = 0; end $$;
select t.expect_error('select public.report_user(''00000000-0000-0000-0000-00000000000b'', ''spam'', null)', 'connected with');

-- Invite links: single use, never your own.
select t.as_user(:A); select public.create_invite() as tok \gset
select t.expect_error(format('select public.accept_invite(%L)', :'tok'), 'your own invite');
select t.as_user(:C);
select public.accept_invite(:'tok') = 'Asha' as accepted \gset
select t.as_user(:B);
select t.expect_error(format('select public.accept_invite(%L)', :'tok'), 'expired or was already used');
reset role;
-- Only a 32-byte hash is stored, never the token.
select count(*) = 1 as hashed from public.invites where length(token_hash) = 32 and token_hash = extensions.digest(:'tok', 'sha256') \gset
\if :hashed
\else
  select 1/0;
\endif
set role authenticated;

-- Blocking removes the friendship and hides codes.
select t.as_user(:A); select public.block_user(:C);
select t.as_user(:C);
do $$ begin assert jsonb_array_length(public.friend_feed()) = 0; end $$;
select public.send_friend_request(:'a_code') = 'invalid_code' as blocked_hidden \gset
\if :blocked_hidden
\else
  select 1/0;
\endif

-- Rate limit on friend requests (20 per hour; C has used 1 above). Failed guesses count too.
do $$ begin
  for i in 1..19 loop assert public.send_friend_request('BODH-ZZZZZZ') = 'invalid_code'; end loop;
end $$;
select t.expect_error('select public.send_friend_request(''BODH-ZZZZZZ'')', 'rate_limited');

-- Sync round trip.
select t.as_user(:B);
select public.set_seed('seed-abcdef-123'); select public.set_seed('another-seed-999');
select public.set_favorite('BG-02-047', true);
do $$ declare s jsonb := public.my_sync(); begin
  assert s->>'seed' = 'seed-abcdef-123', 'seed is set once: ' || s::text;
  assert jsonb_array_length(s->'days') = 1 and s->'days'->0->>'quote_id' = 'BG-02-047';
  assert jsonb_array_length(s->'favorites') = 1;
end $$;

-- Reports from a friend work; account deletion cascades.
select t.as_user(:A); select public.report_user(:B, 'spam', 'test');
select t.as_user(:B); select public.delete_my_account();
reset role;
do $$ begin
  assert not exists (select 1 from public.profiles where id = '00000000-0000-0000-0000-00000000000b');
  assert not exists (select 1 from public.user_days where user_id = '00000000-0000-0000-0000-00000000000b');
  assert not exists (select 1 from public.friendships);
  assert (select count(*) from public.reactions) = 0;
  assert (select reported from public.reports limit 1) is null and (select reported_name from public.reports limit 1) = 'Bharat';
end $$;
set role anon;
select t.as_user(null);
select t.expect_error('select public.friend_feed()', 'permission denied');
\echo ALL SCENARIOS PASSED
